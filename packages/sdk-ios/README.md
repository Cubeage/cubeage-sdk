# CubeageSDK (iOS/Swift)

iOS Swift wrapper for the Cubeage Platform SDK.

> **Status:** Placeholder — implementation in progress.

## Overview

Native iOS SDK for the Cubeage Platform, wrapping the core HTTP API using Swift Concurrency (`async/await`) and SwiftUI-friendly publishers.

## Planned Features

- Swift Concurrency (`async/await`) API
- Combine publishers for reactive game state
- StoreKit 2 integration for IAP validation
- AppTrackingTransparency (ATT) helpers
- Singular SDK bridge for attribution
- CocoaPods + Swift Package Manager support

## Integration via Swift Package Manager

```swift
// Package.swift
.package(url: "https://github.com/Cubeage/cubeage-sdk-ios", from: "0.1.0")
```

```swift
// AppDelegate.swift
import CubeageSDK

let sdk = try await CubeageSDK.shared.initialize(
    config: .init(
        gameId: "my-game",
        environment: .production,
        backendUrl: "https://api.cubeage.com"
    )
)
```

## Building

Open `Package.swift` in Xcode or run:

```bash
swift build
```
