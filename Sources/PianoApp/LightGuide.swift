// Pilotage des lumières (light guide) du Komplete Kontrol S49 MK2 par USB HID.
// Protocole repris du projet open source SynthesiaKontrol (licence MIT), validé à l'étape 1.

import Foundation
import IOKit.hid

/// Couleurs de la palette du MK2. Un octet par touche, 0 = éteint.
enum CouleurLumiere {
    static let eteint: UInt8 = 0x00
    static let mainDroite: UInt8 = 0x1D       // vert
    static let mainDroiteAVenir: UInt8 = 0x1C // vert plus faible
    static let mainGauche: UInt8 = 0x2D       // bleu
    static let mainGaucheAVenir: UInt8 = 0x2C // bleu plus faible
}

final class LightGuide {
    static let partage = LightGuide()

    static let vendorID = 0x17CC
    static let productID = 0x1610 // S49 MK2
    static let nombreDeTouches = 49
    static let noteLaPlusGrave = 36

    private var gestionnaire: IOHIDManager?
    private var clavier: IOHIDDevice?
    private var dernierEnvoi: [UInt8] = []

    var estConnecte: Bool { clavier != nil }

    /// Cherche le clavier et le passe en mode lumières. Renvoie un message lisible.
    @discardableResult
    func connecter() -> String {
        deconnecter()
        let gestionnaire = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let critere: [String: Any] = [kIOHIDVendorIDKey: Self.vendorID]
        IOHIDManagerSetDeviceMatching(gestionnaire, critere as CFDictionary)
        IOHIDManagerOpen(gestionnaire, IOOptionBits(kIOHIDOptionsTypeNone))
        self.gestionnaire = gestionnaire

        let appareils = (IOHIDManagerCopyDevices(gestionnaire) as? Set<IOHIDDevice>) ?? []
        let produit: (IOHIDDevice) -> Int = {
            IOHIDDeviceGetProperty($0, kIOHIDProductIDKey as CFString) as? Int ?? 0
        }
        let candidats = appareils.filter { produit($0) == Self.productID }
            + appareils.filter { produit($0) != Self.productID }
        if candidats.isEmpty {
            return "Clavier introuvable (branché sur le hub alimenté ?)"
        }
        for appareil in candidats {
            guard IOHIDDeviceOpen(appareil, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else { continue }
            if envoyerRapport(appareil, [0xA0, 0x00, 0x00]) == kIOReturnSuccess {
                clavier = appareil
                dernierEnvoi = []
                eteindre()
                return "Lumières connectées"
            }
            IOHIDDeviceClose(appareil, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        return "Le clavier refuse le mode lumières (quitte Komplete Kontrol et réessaie)"
    }

    func deconnecter() {
        if let clavier {
            eteindre()
            IOHIDDeviceClose(clavier, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        clavier = nil
        gestionnaire = nil
    }

    /// Envoie un octet de couleur par touche (49 valeurs). N'envoie rien si rien n'a changé.
    func afficher(_ touches: [UInt8]) {
        guard let clavier, touches != dernierEnvoi else { return }
        if envoyerRapport(clavier, [0x81] + touches) == kIOReturnSuccess {
            dernierEnvoi = touches
        } else {
            // Clavier débranché ou occupé : on considère la connexion perdue.
            self.clavier = nil
        }
    }

    func eteindre() {
        dernierEnvoi = []
        afficher([UInt8](repeating: CouleurLumiere.eteint, count: Self.nombreDeTouches))
    }

    private func envoyerRapport(_ appareil: IOHIDDevice, _ octets: [UInt8]) -> IOReturn {
        octets.withUnsafeBufferPointer { tampon in
            IOHIDDeviceSetReport(appareil, kIOHIDReportTypeOutput, CFIndex(octets[0]),
                                 tampon.baseAddress!, tampon.count)
        }
    }
}
