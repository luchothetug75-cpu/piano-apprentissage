// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PianoApprentissage",
    platforms: [.macOS(.v13)],
    targets: [
        // L'appli : `swift run PianoApp`
        .executableTarget(name: "PianoApp", path: "Sources/PianoApp"),
        // Le petit test des lumières de l'étape 1 : `swift run TestLumieres`
        .executableTarget(name: "TestLumieres", path: "Sources/TestLumieres"),
    ]
)
