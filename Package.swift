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
    targets: [
        .target(
            name: "MacPadCore",
            path: "Sources/MacPadCore"
        ),
        .executableTarget(
            name: "MacPadApp",
            dependencies: ["MacPadCore"],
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
