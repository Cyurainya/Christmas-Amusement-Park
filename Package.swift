// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ChristmasPlayground",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "ChristmasPlayground", targets: ["ChristmasPlaygroundApp"])
    ],
    targets: [
        .executableTarget(
            name: "ChristmasPlaygroundApp",
            path: "Sources/ChristmasPlaygroundApp",
            resources: [.copy("Resources/Layers"), .copy("Resources/Audio")]
        )
    ]
)
