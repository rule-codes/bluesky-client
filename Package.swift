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
        .package(url: "https://github.com/rule-codes/bluesky", branch: "main"),
        .package(url: "https://github.com/rule-codes/bluesky-atproto", branch: "main"),
        .package(url: "https://github.com/rule-codes/bluesky-app", branch: "main"),
        .package(url: "https://github.com/rule-codes/http-client", branch: "main"),
        .package(url: "https://github.com/rule-codes/http-router", branch: "main"),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-3986", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-8259", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-9110", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-8601", branch: "main"),
    ],
    targets: [
        .target(
            name: "Bluesky Client",
            dependencies: [
                .product(name: "Bluesky", package: "bluesky"),
                .product(name: "Bluesky Atproto", package: "bluesky-atproto"),
                .product(name: "Bluesky App", package: "bluesky-app"),
                .product(name: "HTTP", package: "http-router"),
                .product(name: "HTTP Client", package: "http-client"),
                .product(name: "Byte", package: "byte"),
                .product(name: "IETF RFC 3986", package: "ietf-rfc-3986"),
                .product(name: "IETF RFC 8259", package: "ietf-rfc-8259"),
                .product(name: "IETF RFC 9110", package: "ietf-rfc-9110"),
            ]
        ),
        .testTarget(
            name: "Bluesky Client Tests",
            dependencies: [
                .target(name: "Bluesky Client"),
                .product(name: "Bluesky Atproto", package: "bluesky-atproto"),
                .product(name: "Bluesky App", package: "bluesky-app"),
                .product(name: "HTTP", package: "http-router"),
                .product(name: "HTTP Client", package: "http-client"),
                .product(name: "Byte", package: "byte"),
                .product(name: "IETF RFC 9110", package: "ietf-rfc-9110"),
                .product(name: "ISO 8601", package: "iso-8601"),
            ]
        ),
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
