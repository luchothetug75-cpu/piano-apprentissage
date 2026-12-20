// Lecture d'un fichier MIDI : liste des notes (en secondes) et description des pistes.

import Foundation
import AudioToolbox

struct NoteMorceau {
    let piste: Int
    let note: Int
    let debut: Double // secondes
    let fin: Double   // secondes
}

enum Main {
    case droite, gauche
}

enum RolePiste: String, CaseIterable, Identifiable {
    case mainDroite = "Main droite"
    case mainGauche = "Main gauche"
    case deuxMains = "Deux mains (séparées au Do central)"
    case aucun = "Accompagnement"
    var id: String { rawValue }
}

struct PisteInfo: Identifiable {
    let id: Int
    let nom: String
    let nombreDeNotes: Int
    let notesMoyenne: Double
    let estPiano: Bool
    var muette = false
    var role: RolePiste = .aucun
}

struct Morceau {
    let titre: String
    let notes: [NoteMorceau] // triées par début
    var pistes: [PisteInfo]
    let duree: Double

    /// Options de chargement communes au morceau et au séquenceur audio, pour que les pistes correspondent.
    static let optionsChargement: MusicSequenceLoadFlags = .smf_ChannelsToTracks

    static func charger(depuis url: URL) throws -> Morceau {
        var sequenceOptionnelle: MusicSequence?
        NewMusicSequence(&sequenceOptionnelle)
        guard let sequence = sequenceOptionnelle else { throw ErreurMorceau.lecture }
        defer { DisposeMusicSequence(sequence) }
        guard MusicSequenceFileLoad(sequence, url as CFURL, .midiType, optionsChargement) == noErr else {
            throw ErreurMorceau.lecture
        }

        var nombreDePistes: UInt32 = 0
        MusicSequenceGetTrackCount(sequence, &nombreDePistes)

        var notes: [NoteMorceau] = []
        var pistes: [PisteInfo] = []

        for index in 0..<Int(nombreDePistes) {
            var pisteOptionnelle: MusicTrack?
            MusicSequenceGetIndTrack(sequence, UInt32(index), &pisteOptionnelle)
            guard let piste = pisteOptionnelle else { continue }

            var iterateurOptionnel: MusicEventIterator?
            NewMusicEventIterator(piste, &iterateurOptionnel)
            guard let iterateur = iterateurOptionnel else { continue }
            defer { DisposeMusicEventIterator(iterateur) }

            var canal: Int?
            var programme: Int?
            var nombre = 0
            var sommeHauteurs = 0

            var aEvenement: DarwinBoolean = false
            MusicEventIteratorHasCurrentEvent(iterateur, &aEvenement)
            while aEvenement.boolValue {
                var temps: MusicTimeStamp = 0
                var type: MusicEventType = 0
                var donnees: UnsafeRawPointer?
                var taille: UInt32 = 0
                MusicEventIteratorGetEventInfo(iterateur, &temps, &type, &donnees, &taille)

                if type == kMusicEventType_MIDINoteMessage, let donnees {
                    let message = donnees.load(as: MIDINoteMessage.self)
                    var debut: Float64 = 0
                    var fin: Float64 = 0
                    MusicSequenceGetSecondsForBeats(sequence, temps, &debut)
                    MusicSequenceGetSecondsForBeats(sequence, temps + MusicTimeStamp(message.duration), &fin)
                    notes.append(NoteMorceau(piste: index, note: Int(message.note), debut: debut, fin: fin))
                    canal = canal ?? Int(message.channel)
                    nombre += 1
                    sommeHauteurs += Int(message.note)
                } else if type == kMusicEventType_MIDIChannelMessage, let donnees {
                    let message = donnees.load(as: MIDIChannelMessage.self)
                    if message.status & 0xF0 == 0xC0, programme == nil {
                        programme = Int(message.data1)
                    }
                }
                MusicEventIteratorNextEvent(iterateur)
                MusicEventIteratorHasCurrentEvent(iterateur, &aEvenement)
            }

            let estBatterie = canal == 9
            let nomInstrument = estBatterie ? "Batterie" : Self.familleGM(programme ?? 0)
            let nom = canal.map { "Canal \($0 + 1) · \(nomInstrument)" } ?? "Piste \(index + 1)"
            pistes.append(PisteInfo(
                id: index,
                nom: nom,
                nombreDeNotes: nombre,
                notesMoyenne: nombre > 0 ? Double(sommeHauteurs) / Double(nombre) : 0,
                estPiano: !estBatterie && (programme ?? 0) < 8
            ))
        }

        notes.sort { $0.debut < $1.debut }
        let duree = notes.map(\.fin).max() ?? 0
        var morceau = Morceau(titre: url.deletingPathExtension().lastPathComponent,
                              notes: notes, pistes: pistes, duree: duree)
        morceau.choisirRolesParDefaut()
        return morceau
    }

    /// Devine quelles pistes sont à jouer : les pistes de piano, la plus aiguë à droite.
    mutating func choisirRolesParDefaut() {
        let avecNotes = pistes.filter { $0.nombreDeNotes > 0 }
        var pianos = avecNotes.filter(\.estPiano)
        if pianos.isEmpty, let premiere = avecNotes.first { pianos = [premiere] }
        pianos.sort { $0.notesMoyenne > $1.notesMoyenne }
        if pianos.count == 1 {
            pistes[pianos[0].id].role = .deuxMains
        } else if pianos.count >= 2 {
            pistes[pianos[0].id].role = .mainDroite
            pistes[pianos[1].id].role = .mainGauche
        }
    }

    func main(pour note: NoteMorceau) -> Main? {
        switch pistes[note.piste].role {
        case .mainDroite: return .droite
        case .mainGauche: return .gauche
        case .deuxMains: return note.note >= 60 ? .droite : .gauche
        case .aucun: return nil
        }
    }

    private static func familleGM(_ programme: Int) -> String {
        let familles = ["Piano", "Percussions mélodiques", "Orgue", "Guitare", "Basse", "Cordes",
                        "Ensemble", "Cuivres", "Anches", "Flûtes", "Synthé lead", "Synthé pad",
                        "Effets synthé", "Ethnique", "Percussions", "Effets sonores"]
        return familles[max(0, min(127, programme)) / 8]
    }
}

enum ErreurMorceau: LocalizedError {
    case lecture
    var errorDescription: String? { "Impossible de lire ce fichier MIDI." }
}
