// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Calm",
    platforms: [.macOS("15.4")],
    targets: [
        .target(name: "CalmKit"),
        .executableTarget(name: "Calm", dependencies: ["CalmKit"]),
        .testTarget(name: "CalmKitTests", dependencies: ["CalmKit"]),
    ],
    swiftLanguageModes: [.v5]
)
