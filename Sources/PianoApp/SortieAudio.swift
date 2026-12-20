// Liste des cartes son (sorties audio) du Mac et choix de celle utilisée par l'appli.

import Foundation
import CoreAudio
import AudioToolbox

struct SortieAudio: Identifiable, Hashable {
    let id: AudioDeviceID
    let uid: String
    let nom: String
}

enum SortiesAudio {
    /// Toutes les sorties audio disponibles (carte son, haut-parleurs, casque…).
    static func liste() -> [SortieAudio] {
        var adresse = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var taille: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &adresse, 0, nil, &taille) == noErr
        else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(taille) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &adresse, 0, nil, &taille, &ids) == noErr
        else { return [] }

        return ids.compactMap { id in
            guard nombreDeCanauxDeSortie(id) > 0,
                  let nom = texte(id, kAudioObjectPropertyName),
                  let uid = texte(id, kAudioDevicePropertyDeviceUID) else { return nil }
            return SortieAudio(id: id, uid: uid, nom: nom)
        }
    }

    /// La sortie choisie dans Réglages Système > Son.
    static func sortieParDefaut() -> AudioDeviceID {
        var adresse = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var id: AudioDeviceID = 0
        var taille = UInt32(MemoryLayout<AudioDeviceID>.size)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &adresse, 0, nil, &taille, &id)
        return id
    }

    static func parUID(_ uid: String) -> SortieAudio? {
        liste().first { $0.uid == uid }
    }

    private static func nombreDeCanauxDeSortie(_ id: AudioDeviceID) -> Int {
        var adresse = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
        var taille: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &adresse, 0, nil, &taille) == noErr, taille > 0 else { return 0 }
        let memoire = UnsafeMutableRawPointer.allocate(byteCount: Int(taille),
                                                       alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { memoire.deallocate() }
        guard AudioObjectGetPropertyData(id, &adresse, 0, nil, &taille, memoire) == noErr else { return 0 }
        let liste = UnsafeMutableAudioBufferListPointer(memoire.assumingMemoryBound(to: AudioBufferList.self))
        return liste.reduce(0) { $0 + Int($1.mNumberChannels) }
    }

    private static func texte(_ id: AudioDeviceID, _ selecteur: AudioObjectPropertySelector) -> String? {
        var adresse = AudioObjectPropertyAddress(
            mSelector: selecteur,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var valeur: Unmanaged<CFString>?
        var taille = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &adresse, 0, nil, &taille, &valeur) == noErr,
              let chaine = valeur?.takeRetainedValue() else { return nil }
        return chaine as String
    }
}
