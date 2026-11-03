// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Keyhole",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Keyhole", targets: ["Keyhole"]),
        .executable(name: "keyhole-cli", targets: ["keyhole-cli"]),
    ],
    targets: [
        .target(name: "KeyholeCore", linkerSettings: [.linkedFramework("Security")]),
        .executableTarget(name: "Keyhole", dependencies: ["KeyholeCore"]),
        .executableTarget(name: "keyhole-cli", dependencies: ["KeyholeCore"]),
    ],
    swiftLanguageModes: [.v5]
)
