// swift-tools-version: 5.9
// This Package.swift is provided as reference for dependencies.
// For the actual build, create an Xcode project (see README).

import PackageDescription

let package = Package(
    name: "LeafNode",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "LeafNode", targets: ["LeafNode"]),
    ],
    targets: [
        .target(
            name: "LeafNode",
            path: "LeafNode",
            resources: [
                .copy("Resources/plantcare.sqlite"),
            ]
        ),
    ]
)
