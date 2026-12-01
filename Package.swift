// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "bradipo",
    // bradipo's text is in English, which a language without its own strings table falls back to.
    defaultLocalization: "en",
    platforms: [.macOS(.v26)],
    targets: [
        // The strings tables of both targets are in its resources, so tests can check them all.
        .target(name: "BradipoCore", resources: [.process("Resources")]),
        .executableTarget(name: "bradipo", dependencies: ["BradipoCore"]),
        .testTarget(name: "BradipoCoreTests", dependencies: ["BradipoCore", "bradipo"]),
    ]
)
