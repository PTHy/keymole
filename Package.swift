// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "Keymole",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "Keymole", targets: ["Keymole"]),
    ],
    targets: [
        .target(name: "KeymoleCore", linkerSettings: [.linkedFramework("Security"), .linkedFramework("LocalAuthentication")]),
        .executableTarget(name: "Keymole", dependencies: ["KeymoleCore"]),
        .testTarget(name: "KeymoleCoreTests", dependencies: ["KeymoleCore"]),
    ],
    swiftLanguageModes: [.v5]
)
