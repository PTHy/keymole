// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "Keymole",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Keymole", targets: ["Keymole"]),
    ],
    targets: [
        .target(name: "KeymoleCore", exclude: ["AGENTS.md", "CLAUDE.md"], linkerSettings: [.linkedFramework("Security"), .linkedFramework("LocalAuthentication")]),
        .executableTarget(name: "Keymole", dependencies: ["KeymoleCore"], exclude: ["AGENTS.md", "CLAUDE.md"]),
        .testTarget(name: "KeymoleCoreTests", dependencies: ["KeymoleCore"]),
    ],
    swiftLanguageModes: [.v5]
)
