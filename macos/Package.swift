// swift-tools-version: 6.0
import PackageDescription

// Strict Swift 6 concurrency everywhere; warnings fail the build.
let strict: [SwiftSetting] = [
    .swiftLanguageMode(.v6),
    .unsafeFlags(["-warnings-as-errors"]),
]

let package = Package(
    name: "ShadowCode",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "ShadowCode", targets: ["ShadowCode"]),
        .executable(name: "shadowcode-watchdog", targets: ["ShadowCodeWatchdog"]),
    ],
    targets: [
        // Layers 2-5: coordinator, adapters, inference and tool services, persistence.
        // No SwiftUI here; the UI layer depends on this, never the other way round.
        .target(
            name: "ShadowCodeKit",
            path: "Sources/ShadowCodeKit",
            swiftSettings: strict,
            linkerSettings: [.linkedLibrary("sqlite3")]
        ),
        // Layer 1: SwiftUI/AppKit views and main-actor view models.
        .target(
            name: "ShadowCodeApp",
            dependencies: ["ShadowCodeKit"],
            path: "Sources/ShadowCodeApp",
            swiftSettings: strict
        ),
        .executableTarget(
            name: "ShadowCode",
            dependencies: ["ShadowCodeApp"],
            path: "Sources/ShadowCode",
            swiftSettings: strict
        ),
        // Parent-death watchdog that every helper process runs under.
        .executableTarget(
            name: "ShadowCodeWatchdog",
            path: "Sources/ShadowCodeWatchdog",
            swiftSettings: strict
        ),
        // Development tool (not shipped): renders the icon set and agent badge masters.
        .executableTarget(
            name: "ShadowCodeArtwork",
            dependencies: ["ShadowCodeApp", "ShadowCodeKit"],
            path: "Sources/ShadowCodeArtwork",
            swiftSettings: strict
        ),
        .testTarget(
            name: "ShadowCodeKitTests",
            dependencies: ["ShadowCodeKit", "ShadowCodeWatchdog"],
            path: "Tests/ShadowCodeKitTests",
            swiftSettings: strict
        ),
        .testTarget(
            name: "ShadowCodeAppTests",
            dependencies: ["ShadowCodeApp", "ShadowCodeKit"],
            path: "Tests/ShadowCodeAppTests",
            swiftSettings: strict
        ),
    ]
)
