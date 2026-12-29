// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AIBar",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "AIBarCore", targets: ["AIBarCore"]),
        .executable(name: "Cadence", targets: ["AIBar"])
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.9.4")
    ],
    targets: [
        .target(
            name: "AIBarCore",
            dependencies: [],
            path: "Sources/AIBarCore"
        ),
        .executableTarget(
            name: "AIBar",
            dependencies: [
                "AIBarCore",
                .product(name: "Sparkle", package: "Sparkle")
            ],
            path: "Sources/AIBar"
        ),
        .testTarget(
            name: "AIBarCoreTests",
            dependencies: ["AIBarCore"],
            path: "Tests/AIBarCoreTests"
        )
    ]
)
