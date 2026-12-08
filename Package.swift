// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacPadPlus",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "MacPadPlus", targets: ["MacPadApp"])
    ],
    dependencies: [
        // Updates. MIT license. Signs updates with our own key, so no Developer ID.
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.0.0")
    ],
    targets: [
        .target(
            name: "MacPadCore",
            path: "Sources/MacPadCore"
        ),
        .executableTarget(
            name: "MacPadApp",
            dependencies: ["MacPadCore", .product(name: "Sparkle", package: "Sparkle")],
            path: "Sources/MacPadApp"
        ),
        .testTarget(
            name: "MacPadCoreTests",
            dependencies: ["MacPadCore"],
            path: "Tests/MacPadCoreTests"
        )
    ],
    swiftLanguageModes: [.v5]
)
