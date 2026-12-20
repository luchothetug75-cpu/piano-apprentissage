// Écoute des notes jouées sur le clavier (toutes les entrées MIDI du Mac).

import Foundation
import CoreMIDI

final class EntreeMIDI {
    /// Appelé sur le fil principal : (note, vélocité). Vélocité 0 = note relâchée.
    var quandNote: ((Int, Int) -> Void)?
    /// Appelé sur le fil principal : (numéro de contrôleur, valeur), par exemple 64 = pédale de sustain.
    var quandControleur: ((Int, Int) -> Void)?

    private var client = MIDIClientRef()
    private var port = MIDIPortRef()

    func demarrer() {
        MIDIClientCreateWithBlock("PianoApp" as CFString, &client) { [weak self] _ in
            // Un appareil a été branché ou débranché : on se reconnecte à toutes les sources.
            DispatchQueue.main.async { self?.connecterSources() }
        }
        MIDIInputPortCreateWithBlock(client, "Entrée" as CFString, &port) { [weak self] listePaquets, _ in
            self?.lire(listePaquets)
        }
        connecterSources()
    }

    private func connecterSources() {
        for index in 0..<MIDIGetNumberOfSources() {
            let source = MIDIGetSource(index)
            MIDIPortDisconnectSource(port, source)
            MIDIPortConnectSource(port, source, nil)
        }
    }

    private func lire(_ listePaquets: UnsafePointer<MIDIPacketList>) {
        var evenements: [(Int, Int)] = []
        var controleurs: [(Int, Int)] = []
        for paquet in listePaquets.unsafeSequence() {
            let octets = withUnsafeBytes(of: paquet.pointee.data) { Array($0.prefix(Int(paquet.pointee.length))) }
            var i = 0
            while i < octets.count {
                let statut = octets[i] & 0xF0
                if (statut == 0x90 || statut == 0x80) && i + 2 < octets.count {
                    let note = Int(octets[i + 1])
                    let velocite = statut == 0x90 ? Int(octets[i + 2]) : 0
                    evenements.append((note, velocite))
                    i += 3
                } else if statut == 0xB0 && i + 2 < octets.count {
                    controleurs.append((Int(octets[i + 1]), Int(octets[i + 2])))
                    i += 3
                } else {
                    i += 1
                }
            }
        }
        guard !evenements.isEmpty || !controleurs.isEmpty else { return }
        DispatchQueue.main.async { [weak self] in
            for (note, velocite) in evenements { self?.quandNote?(note, velocite) }
            for (numero, valeur) in controleurs { self?.quandControleur?(numero, valeur) }
        }
    }
}
