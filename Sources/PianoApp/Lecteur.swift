// Le cœur de l'appli : lecture audio du morceau, tempo, boucle, pistes muettes,
// calcul des touches à allumer (écran + clavier).

import Foundation
import AVFoundation
import AudioToolbox

@MainActor
final class Lecteur: ObservableObject {
    @Published private(set) var morceau: Morceau?
    @Published private(set) var position: Double = 0 // secondes dans le morceau
    @Published private(set) var enLecture = false
    @Published var tempo: Double = 1.0 {
        didSet { sequenceur?.rate = Float(tempo) }
    }
    @Published var boucleDebut: Double?
    @Published var boucleFin: Double?
    @Published var boucleActive = false
    @Published var lumieresActives = true {
        didSet { if !lumieresActives { LightGuide.partage.eteindre() } }
    }
    @Published private(set) var etatLumieres = "Lumières non connectées"
    @Published private(set) var touchesEnfonceesParMoi: Set<Int> = []
    @Published private(set) var pedaleEnfoncee = false
    /// Décalage d'octave : le clavier de 49 touches « glisse » de N octaves vers l'aigu (N > 0) ou le grave.
    /// Les notes que tu joues sont transposées d'autant, pour que le son corresponde au morceau.
    @Published var decalageOctave = 0 {
        didSet { mettreAJourLumieres() }
    }
    private var notesQueJeFaisSonner: [Int: Int] = [:] // touche physique → note jouée par le synthé
    @Published var erreur: String?
    /// Volume général (0 à 1), mémorisé entre deux lancements.
    @Published var volume: Double = UserDefaults.standard.object(forKey: "volume") as? Double ?? 0.8 {
        didSet {
            appliquerVolume()
            UserDefaults.standard.set(volume, forKey: "volume")
        }
    }
    /// Volume du morceau seul et de ce que tu joues (0,5 = niveau d'origine, 1 = +18 dB).
    @Published var volumeMorceau: Double = UserDefaults.standard.object(forKey: "volumeMorceau") as? Double ?? 0.5 {
        didSet {
            gainMorceau.globalGain = Self.gainEnDecibels(volumeMorceau)
            UserDefaults.standard.set(volumeMorceau, forKey: "volumeMorceau")
        }
    }
    @Published var volumeJeu: Double = UserDefaults.standard.object(forKey: "volumeJeu") as? Double ?? 0.8 {
        didSet {
            gainJeu.globalGain = Self.gainEnDecibels(volumeJeu)
            UserDefaults.standard.set(volumeJeu, forKey: "volumeJeu")
        }
    }
    /// Cartes son disponibles, et celle choisie (UID vide = sortie par défaut de macOS).
    @Published private(set) var sorties: [SortieAudio] = []
    @Published private(set) var sortieChoisie: String = UserDefaults.standard.string(forKey: "sortieAudio") ?? ""
    /// Affiche la fenêtre de choix d'un fichier MIDI.
    @Published var choixFichier = false
    /// Le Mac joue aussi un son de piano quand tu appuies sur une touche.
    @Published var entendreMesNotes = true

    /// Temps d'avance (secondes) pendant lequel une note à venir s'allume faiblement.
    let avanceLumiere = 0.5

    private let moteur = AVAudioEngine()
    /// Deux synthés séparés : un pour le morceau, un pour ce que tu joues, chacun avec son volume.
    private let synthe: AVAudioUnitMIDIInstrument      // le morceau
    private let syntheJeu: AVAudioUnitMIDIInstrument   // ton clavier
    private let gainMorceau = AVAudioUnitEQ(numberOfBands: 0)
    private let gainJeu = AVAudioUnitEQ(numberOfBands: 0)
    private let melange = AVAudioMixerNode()
    /// Le synthé de macOS sort un son faible : on l'amplifie, puis un limiteur évite la saturation.
    private let amplification = AVAudioUnitEQ(numberOfBands: 0)
    private let limiteur = AVAudioUnitEffect(audioComponentDescription: AudioComponentDescription(
        componentType: kAudioUnitType_Effect,
        componentSubType: kAudioUnitSubType_PeakLimiter,
        componentManufacturer: kAudioUnitManufacturer_Apple,
        componentFlags: 0, componentFlagsMask: 0))
    /// Gain maximal (en dB) quand le curseur de volume est tout à droite.
    private let gainMaximal: Float = 18
    private var sequenceur: AVAudioSequencer?
    private let entreeMIDI = EntreeMIDI()
    private var minuterie: Timer?
    private let canalMesNotes: UInt8 = 15

    init() {
        // Synthé General MIDI intégré à macOS : joue tous les instruments du fichier (batterie comprise).
        let description = AudioComponentDescription(
            componentType: kAudioUnitType_MusicDevice,
            componentSubType: kAudioUnitSubType_DLSSynth,
            componentManufacturer: kAudioUnitManufacturer_Apple,
            componentFlags: 0, componentFlagsMask: 0)
        synthe = AVAudioUnitMIDIInstrument(audioComponentDescription: description)
        syntheJeu = AVAudioUnitMIDIInstrument(audioComponentDescription: description)
        for noeud in [synthe, syntheJeu, gainMorceau, gainJeu, melange, amplification, limiteur] as [AVAudioNode] {
            moteur.attach(noeud)
        }
        moteur.connect(synthe, to: gainMorceau, format: nil)
        moteur.connect(syntheJeu, to: gainJeu, format: nil)
        moteur.connect(gainMorceau, to: melange, fromBus: 0, toBus: 0, format: nil)
        moteur.connect(gainJeu, to: melange, fromBus: 0, toBus: 1, format: nil)
        moteur.connect(melange, to: amplification, format: nil)
        moteur.connect(amplification, to: limiteur, format: nil)
        moteur.connect(limiteur, to: moteur.mainMixerNode, format: nil)
        appliquerVolume()
        actualiserSorties()
        if !sortieChoisie.isEmpty, let sortie = SortiesAudio.parUID(sortieChoisie) {
            appliquerSortie(sortie.id)
        }
        do {
            try moteur.start()
        } catch {
            self.erreur = "Le son n'a pas pu démarrer : \(error.localizedDescription)"
        }
        syntheJeu.sendProgramChange(0, onChannel: canalMesNotes) // piano pour ce que tu joues

        entreeMIDI.quandNote = { [weak self] note, velocite in
            self?.noteJouee(note, velocite: velocite)
        }
        entreeMIDI.quandControleur = { [weak self] numero, valeur in
            self?.controleurJoue(numero, valeur: valeur)
        }
        entreeMIDI.demarrer()
        connecterLumieres()

        minuterie = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.avancer() }
        }
    }

    // MARK: - Fichier

    func ouvrir(_ url: URL) {
        pause()
        let acces = url.startAccessingSecurityScopedResource()
        defer { if acces { url.stopAccessingSecurityScopedResource() } }
        do {
            let nouveau = try Morceau.charger(depuis: url)
            // Un seul séquenceur pour toute la vie de l'appli : on recharge le nouveau fichier dedans.
            // (En créer un nouveau à chaque fichier sur le même moteur audio provoque des erreurs.)
            let sequenceur = self.sequenceur ?? AVAudioSequencer(audioEngine: moteur)
            self.sequenceur = sequenceur
            sequenceur.stop()
            sequenceur.currentPositionInSeconds = 0
            if !moteur.isRunning { try moteur.start() }
            try sequenceur.load(from: url, options: .smf_ChannelsToTracks)
            for piste in sequenceur.tracks {
                piste.destinationAudioUnit = synthe
                piste.isMuted = false
            }
            sequenceur.rate = Float(tempo)
            sequenceur.prepareToPlay()
            couperNotesDuMorceau()
            self.morceau = nouveau
            decalageOctave = Self.meilleurDecalage(pour: nouveau)
            position = 0
            boucleDebut = nil
            boucleFin = nil
            boucleActive = false
            erreur = nil
            mettreAJourLumieres()
        } catch {
            let code = (error as NSError).code
            self.erreur = "Impossible d'ouvrir « \(url.lastPathComponent) » : \(error.localizedDescription) (code \(code))"
        }
    }

    /// Curseur 0 → silence, 50 % → son d'origine du synthé, 100 % → +18 dB (limité pour ne pas saturer).
    /// Curseur → gain en dB : 0 = silence, 0,5 = 0 dB, 1 = +18 dB.
    static func gainEnDecibels(_ curseur: Double) -> Float {
        if curseur <= 0.001 { return -96 }
        if curseur <= 0.5 { return max(-96, Float(20 * log10(curseur / 0.5))) }
        return Float((curseur - 0.5) / 0.5) * 18
    }

    private func appliquerVolume() {
        gainMorceau.globalGain = Self.gainEnDecibels(volumeMorceau)
        gainJeu.globalGain = Self.gainEnDecibels(volumeJeu)
        if volume <= 0.5 {
            moteur.mainMixerNode.outputVolume = Float(volume / 0.5)
            amplification.globalGain = 0
        } else {
            moteur.mainMixerNode.outputVolume = 1
            amplification.globalGain = Float((volume - 0.5) / 0.5) * gainMaximal
        }
    }

    // MARK: - Carte son

    func actualiserSorties() {
        sorties = SortiesAudio.liste()
    }

    /// Change la carte son de sortie. UID vide = sortie par défaut de macOS.
    func choisirSortie(_ uid: String) {
        let reprendre = enLecture
        pause()
        moteur.stop()
        if uid.isEmpty {
            appliquerSortie(SortiesAudio.sortieParDefaut())
        } else if let sortie = SortiesAudio.parUID(uid) {
            appliquerSortie(sortie.id)
        }
        sortieChoisie = uid
        UserDefaults.standard.set(uid, forKey: "sortieAudio")
        do {
            try moteur.start()
            syntheJeu.sendProgramChange(0, onChannel: canalMesNotes)
            sequenceur?.prepareToPlay()
            if reprendre { lecture() }
        } catch {
            erreur = "Impossible d'utiliser cette carte son : \(error.localizedDescription)"
        }
    }

    private func appliquerSortie(_ id: AudioDeviceID) {
        guard let unite = moteur.outputNode.audioUnit, id != 0 else { return }
        var identifiant = id
        let resultat = AudioUnitSetProperty(unite, kAudioOutputUnitProperty_CurrentDevice,
                                            kAudioUnitScope_Global, 0, &identifiant,
                                            UInt32(MemoryLayout<AudioDeviceID>.size))
        if resultat != noErr {
            erreur = "La carte son n'a pas pu être sélectionnée (code \(resultat))."
        }
    }

    // MARK: - Transport

    func lectureOuPause() {
        enLecture ? pause() : lecture()
    }

    func lecture() {
        guard let sequenceur, morceau != nil else { return }
        if !moteur.isRunning { try? moteur.start() }
        if let morceau, position >= morceau.duree { allerA(0) }
        do {
            try sequenceur.start()
            enLecture = true
        } catch {
            erreur = "Lecture impossible : \(error.localizedDescription)"
        }
    }

    func pause() {
        sequenceur?.stop()
        enLecture = false
        couperNotesDuMorceau()
    }

    func arreter() {
        pause()
        allerA(boucleActive ? (boucleDebut ?? 0) : 0)
    }

    func allerA(_ secondes: Double) {
        let cible = max(0, min(secondes, morceau?.duree ?? 0))
        sequenceur?.currentPositionInSeconds = cible
        position = cible
        couperNotesDuMorceau()
        mettreAJourLumieres()
    }

    func reculer(_ secondes: Double = 5) { allerA(position - secondes) }
    func avancerDe(_ secondes: Double = 5) { allerA(position + secondes) }

    // MARK: - Boucle

    func marquerDebutBoucle() {
        boucleDebut = position
        if let fin = boucleFin, fin <= position { boucleFin = nil }
        boucleActive = boucleFin != nil
    }

    func marquerFinBoucle() {
        boucleFin = position
        if let debut = boucleDebut, debut >= position { boucleDebut = nil }
        if boucleDebut == nil { boucleDebut = 0 }
        boucleActive = true
    }

    func effacerBoucle() {
        boucleDebut = nil
        boucleFin = nil
        boucleActive = false
    }

    // MARK: - Pistes

    func changerMuette(_ index: Int, _ muette: Bool) {
        morceau?.pistes[index].muette = muette
        if let pistes = sequenceur?.tracks, index < pistes.count {
            pistes[index].isMuted = muette
        }
        couperNotesDuMorceau()
    }

    func changerRole(_ index: Int, _ role: RolePiste) {
        morceau?.pistes[index].role = role
        mettreAJourLumieres()
    }

    // MARK: - Lumières

    func connecterLumieres() {
        etatLumieres = LightGuide.partage.connecter()
    }

    /// Notes du morceau à afficher : en cours (allumées fort) ou à venir (allumées faiblement).
    /// Touche physique du S49 (note MIDI 36 à 84 quand le clavier n'est pas décalé) pour une note du morceau.
    func touchePhysique(_ note: Int) -> Int {
        note - 12 * decalageOctave
    }

    /// Notes du morceau à afficher, par touche physique : en cours (allumées fort) ou à venir (faiblement).
    func touchesDuMorceau() -> [Int: (Main, Bool)] {
        guard let morceau else { return [:] }
        var resultat: [Int: (Main, Bool)] = [:]
        let limite = position + avanceLumiere
        for note in morceau.notes {
            if note.debut > limite { break }
            guard note.fin > position, let main = morceau.main(pour: note) else { continue }
            let touche = touchePhysique(note.note)
            let enCours = note.debut <= position
            if enCours || resultat[touche] == nil {
                resultat[touche] = (main, enCours)
            }
        }
        return resultat
    }

    /// Y a-t-il, dans les prochaines secondes, des notes à jouer plus graves / plus aiguës que le clavier ?
    func notesHorsClavier(dansLes secondes: Double) -> (graves: Bool, aigues: Bool) {
        guard let morceau else { return (false, false) }
        var graves = false
        var aigues = false
        for note in morceau.notes {
            if note.debut > position + secondes { break }
            guard note.fin > position, morceau.main(pour: note) != nil else { continue }
            let touche = touchePhysique(note.note)
            if touche < LightGuide.noteLaPlusGrave { graves = true }
            if touche >= LightGuide.noteLaPlusGrave + LightGuide.nombreDeTouches { aigues = true }
        }
        return (graves, aigues)
    }

    /// Choisit le décalage d'octave (de -3 à +3) qui fait tenir le plus de notes à jouer sur le clavier.
    static func meilleurDecalage(pour morceau: Morceau) -> Int {
        let notes = morceau.notes.filter { morceau.main(pour: $0) != nil }.map(\.note)
        guard !notes.isEmpty else { return 0 }
        let bas = LightGuide.noteLaPlusGrave
        let haut = bas + LightGuide.nombreDeTouches - 1
        let candidats = [0, 1, -1, 2, -2, 3, -3] // à égalité, on garde le plus petit décalage
        return candidats.min { a, b in
            let horsA = notes.filter { !(bas...haut).contains($0 - 12 * a) }.count
            let horsB = notes.filter { !(bas...haut).contains($0 - 12 * b) }.count
            return horsA < horsB
        } ?? 0
    }

    func cadrerAutomatiquement() {
        guard let morceau else { return }
        decalageOctave = Self.meilleurDecalage(pour: morceau)
    }

    private func mettreAJourLumieres() {
        guard lumieresActives else { return }
        var touches = [UInt8](repeating: CouleurLumiere.eteint, count: LightGuide.nombreDeTouches)
        for (note, info) in touchesDuMorceau() {
            let (main, enCours) = info
            let index = note - LightGuide.noteLaPlusGrave
            guard touches.indices.contains(index) else { continue }
            switch (main, enCours) {
            case (.droite, true): touches[index] = CouleurLumiere.mainDroite
            case (.droite, false): touches[index] = CouleurLumiere.mainDroiteAVenir
            case (.gauche, true): touches[index] = CouleurLumiere.mainGauche
            case (.gauche, false): touches[index] = CouleurLumiere.mainGaucheAVenir
            }
        }
        let etaitConnecte = LightGuide.partage.estConnecte
        LightGuide.partage.afficher(touches)
        if etaitConnecte && !LightGuide.partage.estConnecte {
            etatLumieres = "Clavier déconnecté"
        }
    }

    // MARK: - Boucle de rafraîchissement (60 fois par seconde)

    private func avancer() {
        guard let sequenceur, let morceau else { return }
        if enLecture {
            position = sequenceur.currentPositionInSeconds
            if boucleActive, let debut = boucleDebut, let fin = boucleFin, position >= fin {
                allerA(debut)
            } else if position >= morceau.duree + 0.5 {
                pause()
                allerA(boucleActive ? (boucleDebut ?? 0) : 0)
            }
        }
        mettreAJourLumieres()
    }

    // MARK: - Ce que tu joues

    private func noteJouee(_ note: Int, velocite: Int) {
        if velocite > 0 {
            touchesEnfonceesParMoi.insert(note)
            guard entendreMesNotes else { return }
            let sonnante = max(0, min(127, note + 12 * decalageOctave))
            notesQueJeFaisSonner[note] = sonnante
            syntheJeu.startNote(UInt8(sonnante), withVelocity: UInt8(velocite), onChannel: canalMesNotes)
        } else {
            touchesEnfonceesParMoi.remove(note)
            if let sonnante = notesQueJeFaisSonner.removeValue(forKey: note) {
                syntheJeu.stopNote(UInt8(sonnante), onChannel: canalMesNotes)
            }
        }
    }

    private func controleurJoue(_ numero: Int, valeur: Int) {
        // 64 = pédale de sustain, 66 = sostenuto, 67 = sourdine : transmis au son du Mac.
        if numero == 64 { pedaleEnfoncee = valeur >= 64 }
        guard entendreMesNotes, [64, 66, 67].contains(numero) else { return }
        syntheJeu.sendController(UInt8(numero), withValue: UInt8(valeur), onChannel: canalMesNotes)
    }

    /// Évite les notes qui restent bloquées après une pause, un saut ou un mute.
    private func couperNotesDuMorceau() {
        for canal: UInt8 in 0..<16 {
            synthe.sendController(123, withValue: 0, onChannel: canal) // "All notes off"
        }
    }

    func quitter() {
        pause()
        LightGuide.partage.deconnecter()
    }
}
