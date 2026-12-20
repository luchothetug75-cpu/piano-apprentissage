// L'interface : barre de commandes, notes qui descendent, clavier à l'écran, pistes.

import SwiftUI
import UniformTypeIdentifiers

enum Couleurs {
    static let droite = Color(red: 0.25, green: 0.85, blue: 0.45)
    static let gauche = Color(red: 0.30, green: 0.55, blue: 1.0)
    static let maTouche = Color(red: 1.0, green: 0.75, blue: 0.2)
    static func main(_ main: Main) -> Color { main == .droite ? droite : gauche }
}

/// Géométrie du clavier de 49 touches (Do 36 à Do 84).
enum Clavier {
    static let premiereNote = LightGuide.noteLaPlusGrave
    static let derniereNote = LightGuide.noteLaPlusGrave + LightGuide.nombreDeTouches - 1

    static func estNoire(_ note: Int) -> Bool {
        [1, 3, 6, 8, 10].contains(note % 12)
    }

    static let nombreDeBlanches = (premiereNote...derniereNote).filter { !estNoire($0) }.count

    /// Position horizontale et largeur d'une touche, pour une largeur totale donnée.
    static func cadre(_ note: Int, largeur: CGFloat) -> (x: CGFloat, largeur: CGFloat) {
        let blanche = largeur / CGFloat(nombreDeBlanches)
        let blanchesAvant = (premiereNote..<note).filter { !estNoire($0) }.count
        if estNoire(note) {
            let noire = blanche * 0.6
            return (CGFloat(blanchesAvant) * blanche - noire / 2, noire)
        }
        return (CGFloat(blanchesAvant) * blanche, blanche)
    }
}

struct VuePrincipale: View {
    @EnvironmentObject var lecteur: Lecteur

    var body: some View {
        HSplitView {
            VStack(spacing: 0) {
                BarreDeCommandes()
                Divider()
                if lecteur.morceau == nil {
                    Accueil()
                } else {
                    NotesQuiDescendent()
                }
                ClavierAEcran()
                    .frame(height: 130)
            }
            .frame(minWidth: 700)
            ListeDesPistes()
                .frame(minWidth: 240, idealWidth: 280, maxWidth: 360)
        }
        .frame(minWidth: 1180, minHeight: 640)
        .fileImporter(isPresented: $lecteur.choixFichier, allowedContentTypes: [.midi]) { resultat in
            if case .success(let url) = resultat { lecteur.ouvrir(url) }
        }
        .alert("Oups", isPresented: Binding(
            get: { lecteur.erreur != nil },
            set: { if !$0 { lecteur.erreur = nil } }
        )) {
            Button("OK") { lecteur.erreur = nil }
        } message: {
            Text(lecteur.erreur ?? "")
        }
    }
}

struct Accueil: View {
    @EnvironmentObject var lecteur: Lecteur
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "pianokeys").font(.system(size: 48)).foregroundStyle(.secondary)
            Text("Ouvre un fichier MIDI pour commencer").font(.title3)
            HStack {
                Button("Ouvrir un fichier MIDI…") { lecteur.choixFichier = true }
                    .keyboardShortcut("o")
                if let exemple = Bundle.main.url(forResource: "au-clair-de-la-lune", withExtension: "mid",
                                                 subdirectory: "Exemples") {
                    Button("Essayer l'exemple (Au clair de la lune)") { lecteur.ouvrir(exemple) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.9))
    }
}

struct BarreDeCommandes: View {
    @EnvironmentObject var lecteur: Lecteur

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Button { lecteur.choixFichier = true } label: { Label("Ouvrir", systemImage: "folder") }
                    .keyboardShortcut("o")
                Text(lecteur.morceau?.titre ?? "Aucun morceau").font(.headline).lineLimit(1)
                Spacer()
                Image(systemName: "speaker.wave.2").foregroundStyle(.secondary)
                Slider(value: $lecteur.volume, in: 0...1).frame(width: 110)
                    .help("Volume général")
                Picker("Sortie", selection: Binding(
                    get: { lecteur.sortieChoisie },
                    set: { lecteur.choisirSortie($0) }
                )) {
                    Text("Sortie de macOS").tag("")
                    ForEach(lecteur.sorties) { Text($0.nom).tag($0.uid) }
                }
                .frame(width: 200)
                .help("Carte son utilisée par l'appli")
                Button { lecteur.actualiserSorties() } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless)
                    .help("Actualiser la liste des cartes son")
                Divider().frame(height: 20)
                Toggle("Lumières", isOn: $lecteur.lumieresActives).toggleStyle(.switch)
                Text(lecteur.etatLumieres).font(.caption).foregroundStyle(.secondary)
                Button("Reconnecter") { lecteur.connecterLumieres() }
                    .controlSize(.small)
            }
            HStack(spacing: 10) {
                Button { lecteur.arreter() } label: { Image(systemName: "backward.end.fill") }
                Button { lecteur.reculer() } label: { Image(systemName: "gobackward.5") }
                Button { lecteur.lectureOuPause() } label: {
                    Image(systemName: lecteur.enLecture ? "pause.fill" : "play.fill").frame(width: 24)
                }
                .keyboardShortcut(.space, modifiers: [])
                Button { lecteur.avancerDe() } label: { Image(systemName: "goforward.5") }

                Divider().frame(height: 20)
                Text("Tempo")
                Slider(value: $lecteur.tempo, in: 0.25...1.5, step: 0.05).frame(width: 160)
                Text("\(Int((lecteur.tempo * 100).rounded())) %").monospacedDigit().frame(width: 44)
                Button("100 %") { lecteur.tempo = 1.0 }.controlSize(.small)

                Divider().frame(height: 20)
                Text("Octave")
                Button { lecteur.decalageOctave -= 1 } label: { Image(systemName: "minus") }
                    .disabled(lecteur.decalageOctave <= -3)
                Text((lecteur.decalageOctave > 0 ? "+" : "") + "\(lecteur.decalageOctave)")
                    .monospacedDigit().frame(width: 22)
                Button { lecteur.decalageOctave += 1 } label: { Image(systemName: "plus") }
                    .disabled(lecteur.decalageOctave >= 3)
                Button("Auto") { lecteur.cadrerAutomatiquement() }
                    .help("Choisit l'octave où le plus de notes à jouer tiennent sur ton clavier")

                Divider().frame(height: 20)
                Button("Début boucle") { lecteur.marquerDebutBoucle() }
                Button("Fin boucle") { lecteur.marquerFinBoucle() }
                Toggle("Boucle", isOn: $lecteur.boucleActive)
                    .disabled(lecteur.boucleFin == nil)
                if let debut = lecteur.boucleDebut, let fin = lecteur.boucleFin {
                    Text("\(temps(debut)) → \(temps(fin))").font(.caption).monospacedDigit()
                    Button { lecteur.effacerBoucle() } label: { Image(systemName: "xmark.circle") }
                        .buttonStyle(.borderless)
                }
                Spacer()
                Label("Pédale", systemImage: lecteur.pedaleEnfoncee ? "circle.fill" : "circle")
                    .foregroundStyle(lecteur.pedaleEnfoncee ? Couleurs.maTouche : .secondary)
                    .font(.caption)
                    .help("S'allume quand tu appuies sur la pédale de sustain")
            }
            .disabled(lecteur.morceau == nil)
            HStack(spacing: 10) {
                Text(temps(lecteur.position)).monospacedDigit().frame(width: 44, alignment: .trailing)
                Slider(value: Binding(
                    get: { lecteur.position },
                    set: { lecteur.allerA($0) }
                ), in: 0...max(lecteur.morceau?.duree ?? 1, 1))
                Text(temps(lecteur.morceau?.duree ?? 0)).monospacedDigit().frame(width: 44, alignment: .leading)
            }
            .disabled(lecteur.morceau == nil)
        }
        .padding(10)
    }

    private func temps(_ secondes: Double) -> String {
        let total = max(0, Int(secondes))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// Les notes descendent vers le clavier : quand une note touche le bas, c'est le moment de la jouer.
struct NotesQuiDescendent: View {
    @EnvironmentObject var lecteur: Lecteur
    /// Secondes de morceau visibles à l'écran au-dessus du clavier.
    let fenetre: Double = 4

    var body: some View {
        Canvas { contexte, taille in
            contexte.fill(Path(CGRect(origin: .zero, size: taille)), with: .color(Color(white: 0.08)))

            // Repères : une ligne à chaque Do
            for note in stride(from: Clavier.premiereNote, through: Clavier.derniereNote, by: 12) {
                let x = Clavier.cadre(note, largeur: taille.width).x
                contexte.fill(Path(CGRect(x: x, y: 0, width: 1, height: taille.height)),
                              with: .color(Color(white: 0.18)))
            }

            guard let morceau = lecteur.morceau else { return }
            let pixelsParSeconde = taille.height / fenetre
            let maintenant = lecteur.position

            // Zone de boucle
            if let debut = lecteur.boucleDebut, let fin = lecteur.boucleFin {
                for (t, couleur) in [(debut, Color.yellow), (fin, Color.orange)] {
                    let y = taille.height - (t - maintenant) * pixelsParSeconde
                    if y >= 0 && y <= taille.height {
                        contexte.fill(Path(CGRect(x: 0, y: y - 1, width: taille.width, height: 2)),
                                      with: .color(couleur.opacity(0.7)))
                    }
                }
            }

            for note in morceau.notes {
                if note.debut > maintenant + fenetre { break }
                let touche = lecteur.touchePhysique(note.note)
                guard note.fin > maintenant,
                      let main = morceau.main(pour: note),
                      (Clavier.premiereNote...Clavier.derniereNote).contains(touche) else { continue }
                let cadre = Clavier.cadre(touche, largeur: taille.width)
                let bas = taille.height - (note.debut - maintenant) * pixelsParSeconde
                let haut = taille.height - (note.fin - maintenant) * pixelsParSeconde
                let rect = CGRect(x: cadre.x + 1, y: haut, width: cadre.largeur - 2, height: max(4, bas - haut))
                let couleur = Couleurs.main(main)
                contexte.fill(Path(roundedRect: rect, cornerRadius: 4),
                              with: .color(Clavier.estNoire(touche) ? couleur.opacity(0.75) : couleur))
            }

            // Notes hors du clavier : un bandeau lumineux sur le bord concerné.
            let horsClavier = lecteur.notesHorsClavier(dansLes: fenetre)
            for (actif, aGauche) in [(horsClavier.graves, true), (horsClavier.aigues, false)] where actif {
                let rect = CGRect(x: aGauche ? 0 : taille.width - 34, y: 0, width: 34, height: taille.height)
                contexte.fill(Path(rect), with: .linearGradient(
                    Gradient(colors: [Color.red.opacity(aGauche ? 0.55 : 0), Color.red.opacity(aGauche ? 0 : 0.55)]),
                    startPoint: CGPoint(x: rect.minX, y: 0), endPoint: CGPoint(x: rect.maxX, y: 0)))
                contexte.draw(Text(aGauche ? "◀ Octave −" : "Octave + ▶").font(.caption).bold().foregroundColor(.white),
                              at: CGPoint(x: aGauche ? 60 : taille.width - 60, y: 20))
            }
        }
    }
}

struct ClavierAEcran: View {
    @EnvironmentObject var lecteur: Lecteur

    var body: some View {
        Canvas { contexte, taille in
            let aJouer = lecteur.touchesDuMorceau()
            let mesTouches = lecteur.touchesEnfonceesParMoi

            func couleur(_ note: Int, base: Color) -> Color {
                if mesTouches.contains(note) { return Couleurs.maTouche }
                if let info = aJouer[note] {
                    return Couleurs.main(info.0).opacity(info.1 ? 1 : 0.45)
                }
                return base
            }

            let notes = Clavier.premiereNote...Clavier.derniereNote
            for note in notes where !Clavier.estNoire(note) {
                let cadre = Clavier.cadre(note, largeur: taille.width)
                let enfoncee = mesTouches.contains(note)
                let rect = CGRect(x: cadre.x + 0.5, y: enfoncee ? 3 : 0,
                                  width: cadre.largeur - 1, height: taille.height - (enfoncee ? 3 : 0))
                contexte.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(couleur(note, base: .white)))
                if note % 12 == 0 {
                    let octave = (note + 12 * lecteur.decalageOctave) / 12 - 1
                    contexte.draw(Text("Do\(octave)").font(.system(size: 9)).foregroundColor(.gray),
                                  at: CGPoint(x: rect.midX, y: taille.height - 10))
                }
            }
            for note in notes where Clavier.estNoire(note) {
                let cadre = Clavier.cadre(note, largeur: taille.width)
                let rect = CGRect(x: cadre.x, y: 0, width: cadre.largeur, height: taille.height * 0.62)
                contexte.fill(Path(roundedRect: rect, cornerRadius: 2),
                              with: .color(couleur(note, base: Color(white: 0.12))))
            }
        }
        .background(Color.black)
    }
}

struct ListeDesPistes: View {
    @EnvironmentObject var lecteur: Lecteur

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Pistes").font(.headline).padding(10)
            Divider()
            if let morceau = lecteur.morceau {
                List {
                    ForEach(morceau.pistes.filter { $0.nombreDeNotes > 0 }) { piste in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(piste.nom).lineLimit(1)
                                Spacer()
                                Toggle(isOn: Binding(
                                    get: { !piste.muette },
                                    set: { lecteur.changerMuette(piste.id, !$0) }
                                )) {
                                    Image(systemName: piste.muette ? "speaker.slash" : "speaker.wave.2")
                                }
                                .toggleStyle(.button)
                                .help("Couper ou remettre le son de cette piste")
                            }
                            Picker("À jouer", selection: Binding(
                                get: { piste.role },
                                set: { lecteur.changerRole(piste.id, $0) }
                            )) {
                                ForEach(RolePiste.allCases) { Text($0.rawValue).tag($0) }
                            }
                            .labelsHidden()
                        }
                        .padding(.vertical, 4)
                    }
                }
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    Text("Astuce : coupe le son des pistes que tu joues toi-même, et joue par-dessus le reste.")
                        .font(.caption).foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        Label("Main droite", systemImage: "circle.fill").foregroundStyle(Couleurs.droite)
                        Label("Main gauche", systemImage: "circle.fill").foregroundStyle(Couleurs.gauche)
                    }
                    .font(.caption)
                }
                .padding(10)
            } else {
                Text("Aucun morceau ouvert").foregroundStyle(.secondary).padding(10)
                Spacer()
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text("Volumes").font(.headline)
                HStack {
                    Text("Morceau").frame(width: 70, alignment: .leading)
                    Slider(value: $lecteur.volumeMorceau, in: 0...1)
                }
                HStack {
                    Text("Mon jeu").frame(width: 70, alignment: .leading)
                    Slider(value: $lecteur.volumeJeu, in: 0...1)
                        .disabled(!lecteur.entendreMesNotes)
                }
                Text("Au milieu : niveau normal. Tout à droite : amplifié.")
                    .font(.caption2).foregroundStyle(.secondary)
                Toggle("Entendre ce que je joue (son du Mac)", isOn: $lecteur.entendreMesNotes)
                    .font(.caption)
            }
            .padding(10)
        }
    }
}
