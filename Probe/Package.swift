// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Probe",
    platforms: [.macOS("15.4")],
    targets: [
        .target(name: "ProbeKit"),
        .executableTarget(name: "CalmProbe", dependencies: ["ProbeKit"]),
        .testTarget(name: "ProbeKitTests", dependencies: ["ProbeKit"]),
    ],
    swiftLanguageModes: [.v5]
)
