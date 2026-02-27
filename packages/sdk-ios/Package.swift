// swift-tools-version: 5.9
// Cubeage iOS SDK — placeholder Package.swift
// Full implementation coming soon.

import PackageDescription

let package = Package(
    name: "CubeageSDK",
    platforms: [
        .iOS(.v15),
        .macOS(.v12),
        .tvOS(.v15),
        .watchOS(.v8),
    ],
    products: [
        .library(
            name: "CubeageSDK",
            targets: ["CubeageSDK"]
        ),
    ],
    targets: [
        .target(
            name: "CubeageSDK",
            path: "Sources/CubeageSDK"
        ),
        .testTarget(
            name: "CubeageSDKTests",
            dependencies: ["CubeageSDK"],
            path: "Tests/CubeageSDKTests"
        ),
    ]
)
