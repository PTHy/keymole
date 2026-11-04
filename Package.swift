// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "Keyhole",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "Keyhole", targets: ["Keyhole"]),
    ],
    targets: [
        .target(name: "KeyholeCore", linkerSettings: [.linkedFramework("Security"), .linkedFramework("LocalAuthentication")]),
        .executableTarget(name: "Keyhole", dependencies: ["KeyholeCore"]),
    ],
    swiftLanguageModes: [.v5]
)
