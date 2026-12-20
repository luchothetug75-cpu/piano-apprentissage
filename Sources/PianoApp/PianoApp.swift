// Point d'entrée de l'appli.

import SwiftUI
import AppKit

final class DelegueAppli: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Lancée avec `swift run`, l'appli doit se déclarer comme une vraie appli avec une fenêtre.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        LightGuide.partage.deconnecter()
    }
}

@main
struct PianoApp: App {
    @NSApplicationDelegateAdaptor(DelegueAppli.self) var delegue
    @StateObject private var lecteur = Lecteur()

    var body: some Scene {
        WindowGroup("Piano apprentissage") {
            VuePrincipale()
                .environmentObject(lecteur)
                .preferredColorScheme(.dark)
        }
    }
}
