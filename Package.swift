// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Spectracost",
    platforms: [
        .macOS(.v12),
        .iOS(.v15),
        .tvOS(.v15),
        .watchOS(.v8),
    ],
    products: [
        .library(name: "Spectracost", targets: ["Spectracost"]),
    ],
    targets: [
        .target(
            name: "Spectracost",
            path: "Sources/Spectracost"
        ),
        .testTarget(
            name: "SpectracostTests",
            dependencies: ["Spectracost"],
            path: "Tests/SpectracostTests"
        ),
    ]
)
