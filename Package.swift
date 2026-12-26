// swift-tools-version: 5.8
import PackageDescription

// macOS 13 Ventura is the minimum: the development Mac runs it and must stay on it.
// Swift 6 is not available there, so complete concurrency checking is enabled explicitly.
let strictConcurrency: [SwiftSetting] = [
    .unsafeFlags(["-strict-concurrency=complete"])
]

let package = Package(
    name: "MacPasteCache",
    platforms: [.macOS(.v13)],
    targets: [
        .target(
            name: "Core",
            swiftSettings: strictConcurrency
        ),
        .target(
            name: "Platform",
            dependencies: ["Core"],
            swiftSettings: strictConcurrency
        ),
        .target(
            name: "Localization",
            dependencies: ["Core"],
            resources: [.copy("Strings")],
            swiftSettings: strictConcurrency
        ),
        .executableTarget(
            name: "MacPasteCache",
            dependencies: ["Core", "Localization", "Platform"],
            swiftSettings: strictConcurrency
        ),
        .testTarget(
            name: "CoreTests",
            dependencies: ["Core"],
            swiftSettings: strictConcurrency
        ),
        .testTarget(
            name: "LocalizationTests",
            dependencies: ["Core", "Localization"],
            swiftSettings: strictConcurrency
        ),
        .testTarget(
            name: "PlatformTests",
            dependencies: ["Core", "Platform"],
            swiftSettings: strictConcurrency
        ),
        .testTarget(
            name: "MacPasteCacheTests",
            dependencies: ["Core", "MacPasteCache", "Platform"],
            swiftSettings: strictConcurrency
        ),
    ]
)
