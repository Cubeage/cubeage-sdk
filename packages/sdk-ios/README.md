# CubeageSDK for iOS (Swift)

A lightweight, server-heavy iOS SDK for the [Cubeage Platform](https://cubeage.com).  
All game logic runs on the Cubeage backend. The SDK handles:

- 🔐 Session authentication
- 📊 Offline-first event tracking (persisted queue)
- 💰 StoreKit 2 IAP validation
- 📡 Attribution via Cubeage backend + optional Singular SDK
- ⚙️ Remote configuration with 5-minute cache

---

## Requirements

| | Minimum |
|---|---|
| iOS | 15.0 |
| macOS | 12.0 |
| tvOS | 15.0 |
| watchOS | 8.0 |
| Swift | 5.9 |
| Xcode | 15+ |

---

## Installation

### Swift Package Manager (recommended)

In Xcode: **File → Add Package Dependencies…**

```
https://github.com/Cubeage/cubeage-sdk
```

Select the `packages/sdk-ios` subdirectory or specify the package path.

Alternatively, add to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/Cubeage/cubeage-sdk", from: "1.0.0"),
],
targets: [
    .target(
        name: "YourApp",
        dependencies: [
            .product(name: "CubeageSDK", package: "cubeage-sdk"),
        ]
    ),
]
```

---

## Quick Start

### 1. Configure

Call `configure(_:)` as early as possible — before `initialize()`.

```swift
// AppDelegate.application(_:didFinishLaunchingWithOptions:)
// or SwiftUI App.init()

import CubeageSDK

CubeageSDK.shared.configure(
    CubeageConfig(
        backendUrl: "https://cubeage.com",
        gameId: 1                          // Your game ID from Cubeage Platform
    )
)
```

### 2. Initialize

```swift
Task {
    do {
        let player = try await CubeageSDK.shared.initialize()
        print("Session: \(player.sessionId), Device: \(player.deviceId)")
    } catch {
        print("SDK init failed: \(error)")
    }
}
```

### 3. Track Events

```swift
// Fire-and-forget — events are queued and batched automatically
CubeageSDK.shared.track("level_complete", properties: [
    "level": 5,
    "score": 9800,
    "duration_seconds": 120
])

CubeageSDK.shared.track("tutorial_finished")
```

### 4. In-App Purchases (StoreKit 2)

```swift
import StoreKit
import CubeageSDK

// Purchase using IAPHelper
let helper = IAPHelper.shared

do {
    guard let transaction = try await helper.purchaseProduct("com.example.coins_1000") else {
        return // Already owned / deferred
    }

    // Extract JWS receipt and validate with Cubeage
    let receiptData = helper.receiptData(from: transaction)
    let result = try await CubeageSDK.shared.validateIAP(
        productId: transaction.productID,
        transactionId: String(transaction.id),
        receiptData: receiptData
    )

    if result.valid {
        // Grant entitlement
        await transaction.finish()
    }
} catch IAPError.userCancelled {
    // Handle cancellation
} catch {
    print("Purchase error: \(error)")
}
```

### 5. Attribution

```swift
// After a purchase or install event
await CubeageSDK.shared.trackAttribution(
    eventName: "purchase",
    revenue: 4.99,
    currency: "USD"
)

// Plain event
await CubeageSDK.shared.trackAttribution(eventName: "install")
```

### 6. Remote Config

```swift
let config = await CubeageSDK.shared.getConfig()
let featureEnabled = config["feature_x"] as? Bool ?? false
```

### 7. Cleanup

```swift
// Call on app termination to persist any queued events
CubeageSDK.shared.destroy()
```

---

## Configuration Options

```swift
CubeageConfig(
    backendUrl: "https://cubeage.com",   // Cubeage backend URL
    gameId: 1,                            // Your game ID
    platform: "ios",                      // Platform identifier
    sdkVersion: "1.0.0",                 // SDK version reported to server
    maxQueueSize: 20,                     // Events before immediate flush
    flushIntervalSeconds: 5,              // Auto-flush interval (seconds)
    maxRetries: 3,                        // Network retry attempts
    configCacheTTL: 300                   // Remote config cache (seconds)
)
```

---

## Privacy & Permissions

### App Tracking Transparency (ATT)

If you use IDFA for attribution, add to `Info.plist`:

```xml
<key>NSUserTrackingUsageDescription</key>
<string>We use this to improve your experience and show relevant ads.</string>
```

Request permission before initializing the SDK:

```swift
import AppTrackingTransparency

ATTrackingManager.requestTrackingAuthorization { status in
    Task {
        try await CubeageSDK.shared.initialize()
    }
}
```

### AdServices (iOS 14.3+)

The SDK automatically fetches an AdServices attribution token on iOS 14.3+ and forwards it to the Cubeage backend. No additional setup required.

### SKAdNetwork

Add to your `Info.plist`:

```xml
<key>SKAdNetworkItems</key>
<array>
    <!-- Singular -->
    <dict>
        <key>SKAdNetworkIdentifier</key>
        <string>su67r6k2v3.skadnetwork</string>
    </dict>
    <!-- Add other ad network IDs as required -->
</array>
```

### StoreKit 2

Enable **In-App Purchase** capability in Xcode:  
**Target → Signing & Capabilities → + Capability → In-App Purchase**

---

## Singular SDK Integration (Optional)

For full Singular attribution:

1. Add Singular SDK via CocoaPods or SPM:
   - CocoaPods: `pod 'Singular-SDK'`
   - SPM: `https://github.com/singular-labs/Singular-SDK`

2. Enable the compilation flag in your target's **Build Settings → Other Swift Flags**:
   ```
   -DSINGULAR_ENABLED
   ```

3. Provide your Singular credentials to `SingularHelper`:
   ```swift
   // Called automatically by CubeageSDK.shared.initialize()
   // or call directly:
   SingularHelper.shared.initialize(
       apiKey: "YOUR_SINGULAR_API_KEY",
       secret: "YOUR_SINGULAR_SECRET",
       deviceId: CubeageSDK.shared.deviceId
   )
   ```

---

## Architecture

```
App
 └─ CubeageSDK.shared          (@MainActor singleton)
     ├─ CubeageConfig           (immutable config struct)
     ├─ NetworkClient           (URLSession + retry)
     ├─ EventQueue              (UserDefaults persistence)
     ├─ IAPHelper               (StoreKit 2 wrapper)
     └─ SingularHelper          (SKAdNetwork / Singular)
```

### Event Queue Flow

```
track() → memoryQueue → [max 20 or every 5s] → flush()
                                                    ↓ success → done
                                                    ↓ failure  → prepend back → retry
```

### Device ID Persistence

The device ID is stored in both **UserDefaults** and **Keychain** (`com.cubeage.sdk`).  
The Keychain backup ensures the same device ID is restored after app reinstall.

---

## Server API Reference

| Endpoint | Method | Description |
|---|---|---|
| `/sdk/auth/init` | POST | Create session |
| `/sdk/events` | POST | Batch event delivery |
| `/sdk/iap/validate` | POST | Validate IAP receipt |
| `/sdk/attribution` | POST | Track attribution event |
| `/sdk/config` | GET | Fetch remote config |

---

## License

MIT © Cubeage
