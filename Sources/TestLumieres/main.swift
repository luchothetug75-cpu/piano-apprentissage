// Test des lumières (light guide) du Komplete Kontrol S49 MK2.
//
// Protocole repris du projet open source SynthesiaKontrol (licence MIT) :
// - USB vendor 0x17CC, produit 0x1610 (S49 MK2)
// - rapport [0xA0, 0x00, 0x00] pour passer en mode "light guide"
// - rapport [0x81] + 49 octets : un octet de couleur par touche (0 = éteint)

import Foundation
import IOKit.hid

let vendorID = 0x17CC
let productID = 0x1610
let nombreDeTouches = 49
let noteLaPlusGrave = 36 // première touche du S49 (Do)

// Quelques couleurs de la palette du MK2 (valeurs reprises de SynthesiaKontrol)
let vert: UInt8 = 0x1D
let bleu: UInt8 = 0x2D

func hex(_ code: IOReturn) -> String {
    String(format: "0x%08X", UInt32(bitPattern: code))
}

func envoyer(_ appareil: IOHIDDevice, _ octets: [UInt8]) -> IOReturn {
    octets.withUnsafeBufferPointer { tampon in
        IOHIDDeviceSetReport(appareil, kIOHIDReportTypeOutput, CFIndex(octets[0]),
                             tampon.baseAddress!, tampon.count)
    }
}

func allumer(_ appareil: IOHIDDevice, _ touches: [UInt8]) {
    let resultat = envoyer(appareil, [0x81] + touches)
    if resultat != kIOReturnSuccess {
        print("  ⚠️ Envoi refusé par le clavier (code \(hex(resultat)))")
    }
}

func eteindreTout(_ appareil: IOHIDDevice) {
    allumer(appareil, [UInt8](repeating: 0, count: nombreDeTouches))
}

func pause(_ secondes: Double) {
    Thread.sleep(forTimeInterval: secondes)
}

// 1. Trouver le clavier
func entier(_ appareil: IOHIDDevice, _ cle: String) -> Int {
    IOHIDDeviceGetProperty(appareil, cle as CFString) as? Int ?? 0
}
func texte(_ appareil: IOHIDDevice, _ cle: String) -> String {
    IOHIDDeviceGetProperty(appareil, cle as CFString) as? String ?? "?"
}

print("Recherche du Komplete Kontrol S49 MK2…")
let gestionnaire = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
IOHIDManagerSetDeviceMatching(gestionnaire, nil) // tous les appareils USB HID, pour le diagnostic
let ouvertureGestionnaire = IOHIDManagerOpen(gestionnaire, IOOptionBits(kIOHIDOptionsTypeNone))
if ouvertureGestionnaire != kIOReturnSuccess {
    print("⚠️ Accès USB partiel (code \(hex(ouvertureGestionnaire))).")
    print("   Si le test échoue : Réglages Système > Confidentialité et sécurité > Surveillance de l'entrée,")
    print("   autorise Terminal, quitte Terminal, rouvre-le et relance.")
}

let tousLesAppareils = (IOHIDManagerCopyDevices(gestionnaire) as? Set<IOHIDDevice>) ?? []
let appareilsNI = tousLesAppareils.filter { entier($0, kIOHIDVendorIDKey) == vendorID }

if appareilsNI.isEmpty {
    print("❌ Aucun appareil Native Instruments vu par macOS.")
    print("   Voici les appareils USB HID visibles (copie cette liste à Claude) :")
    var deja = Set<String>()
    for a in tousLesAppareils {
        let ligne = String(format: "   - %@ (vendor 0x%04X, produit 0x%04X)",
                           texte(a, kIOHIDProductKey), entier(a, kIOHIDVendorIDKey), entier(a, kIOHIDProductIDKey))
        if deja.insert(ligne).inserted { print(ligne) }
    }
    print("   Vérifie que le clavier est branché en USB directement au Mac et allumé.")
    exit(1)
}

// Le S49 MK2 en premier, puis les autres appareils NI au cas où l'identifiant diffère.
let appareils = appareilsNI.filter { entier($0, kIOHIDProductIDKey) == productID }
    + appareilsNI.filter { entier($0, kIOHIDProductIDKey) != productID }

// Le clavier peut exposer plusieurs interfaces : on prend celle qui accepte le mode light guide.
var clavier: IOHIDDevice?
for appareil in appareils {
    print(String(format: "Interface trouvée : %@ (produit 0x%04X, usage page 0x%04X, rapport de sortie max : %d octets)",
                 texte(appareil, kIOHIDProductKey), entier(appareil, kIOHIDProductIDKey),
                 entier(appareil, kIOHIDPrimaryUsagePageKey), entier(appareil, kIOHIDMaxOutputReportSizeKey)))
    let ouverture = IOHIDDeviceOpen(appareil, IOOptionBits(kIOHIDOptionsTypeNone))
    if ouverture != kIOReturnSuccess {
        print("  ⚠️ Impossible d'ouvrir cette interface (code \(hex(ouverture)))")
        continue
    }
    let modeLumiere = envoyer(appareil, [0xA0, 0x00, 0x00])
    if modeLumiere == kIOReturnSuccess {
        clavier = appareil
        break
    }
    print("  ⚠️ Mode light guide refusé sur cette interface (code \(hex(modeLumiere)))")
}

guard let clavier else {
    print("❌ Aucune interface n'accepte les lumières.")
    print("   Quitte Komplete Kontrol et tout logiciel Native Instruments, débranche/rebranche le clavier, puis relance.")
    exit(1)
}
print("✅ Clavier connecté.\n")
eteindreTout(clavier)

// 2. Chenillard vert de gauche à droite
print("Test 1/4 : une lumière verte parcourt le clavier de gauche à droite…")
for i in 0..<nombreDeTouches {
    var touches = [UInt8](repeating: 0, count: nombreDeTouches)
    touches[i] = vert
    allumer(clavier, touches)
    pause(0.06)
}
eteindreTout(clavier)
pause(0.5)

// 3. Accord de Do majeur autour du Do central (notes MIDI 60, 64, 67)
print("Test 2/4 : accord de Do majeur (Do, Mi, Sol) autour du Do central, en bleu, 4 secondes…")
var accord = [UInt8](repeating: 0, count: nombreDeTouches)
for note in [60, 64, 67] {
    accord[note - noteLaPlusGrave] = bleu
}
allumer(clavier, accord)
pause(4)
eteindreTout(clavier)
pause(0.5)

// 4. Palette de couleurs : chaque touche prend une valeur différente
print("Test 3/4 : palette, valeurs 1 à 49 (touche la plus grave = 1), 8 secondes…")
allumer(clavier, (0..<nombreDeTouches).map { UInt8($0 + 1) })
pause(8)
print("Test 4/4 : palette, valeurs 50 à 98 (touche la plus grave = 50), 8 secondes…")
allumer(clavier, (0..<nombreDeTouches).map { UInt8($0 + 50) })
pause(8)

eteindreTout(clavier)
IOHIDDeviceClose(clavier, IOOptionBits(kIOHIDOptionsTypeNone))
print("\n✅ Test terminé. Dis à Claude ce que tu as vu à chaque étape (une photo de la palette aide beaucoup).")
