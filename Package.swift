// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "Chimp",
    products: [
        .library(
            name: "Chimp",
            targets: ["Chimp"]
        ),
    ],
    targets: [
        .target(
            name: "Chimp",
            path: "chimp-swift/Sources/Chimp"
        ),
        .testTarget(
            name: "ChimpTests",
            dependencies: ["Chimp"],
            path: "chimp-swift/Tests/ChimpTests"
        ),
    ]
)
