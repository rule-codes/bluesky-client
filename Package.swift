// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "bluesky-client",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Bluesky Client", targets: ["Bluesky Client"])
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/bluesky", branch: "main", traits: ["HTTPClient"])
    ],
    targets: [
        .target(
            name: "Bluesky Client",
            dependencies: [
                .product(name: "Bluesky", package: "bluesky"),
                .product(name: "Bluesky HTTP Client", package: "bluesky"),
            ]
        )
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
