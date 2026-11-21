// swift-tools-version:6.4

import PackageDescription

let package = Package(
    name: "DataParser",
    platforms: [
        .macOS(.v12),
        .iOS(.v15),
        .tvOS(.v15),
        .watchOS(.v9),
        .macCatalyst(.v15)
    ],
    products: [
        .library(
            name: "DataParser",
            targets: ["DataParser"]
        ),
    ],
    traits: [
        "Foundation",
    ],
    dependencies: [],
    targets: [
        .target(
            name: "DataParser",
            dependencies: []
        ),
        .testTarget(
            name: "DataParserTests",
            dependencies: ["DataParser"]
        ),
    ]
)
