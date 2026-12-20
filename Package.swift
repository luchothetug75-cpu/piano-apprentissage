// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "TestLumieres",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "TestLumieres", path: "Sources/TestLumieres")
    ]
)
