// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PixelAdventure",
    platforms: [.iOS(.v16)],
    targets: [
        .executableTarget(
            name: "PixelAdventure",
            path: "Sources/PixelAdventure",
            resources: [.process("Resources")]
        )
    ]
)
