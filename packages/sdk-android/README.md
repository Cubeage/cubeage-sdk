# Cubeage SDK — Android (Kotlin)

A lightweight Kotlin Android SDK for the [Cubeage Platform](https://cubeage.com). Server-heavy architecture: all game logic runs on the Cubeage backend. The SDK handles:

- **Session management** — device ID generation, server session init
- **Event tracking** — offline queue with automatic flush every 5s or 20 events
- **IAP validation** — forward Google Play purchase receipts to server
- **Attribution** — collect GAID and forward to Cubeage server for Singular S2S
- **Remote config** — cached 5 minutes per fetch

---

## Requirements

- Android 6.0+ (minSdk 23)
- Kotlin 1.9+
- Coroutines (included as dependency)

---

## Installation

### Option A: Local Module (monorepo / source)

In your root `settings.gradle.kts`:

```kotlin
include(":sdk-android")
project(":sdk-android").projectDir = file("../cubeage-sdk/packages/sdk-android")
```

In your app's `build.gradle.kts`:

```kotlin
dependencies {
    implementation(project(":sdk-android"))
}
```

### Option B: Maven / GitHub Packages

```kotlin
// settings.gradle.kts
dependencyResolutionManagement {
    repositories {
        maven {
            url = uri("https://maven.pkg.github.com/Cubeage/cubeage-sdk")
            credentials {
                username = providers.gradleProperty("gpr.user").orNull
                password = providers.gradleProperty("gpr.key").orNull
            }
        }
    }
}
```

```kotlin
// app/build.gradle.kts
dependencies {
    implementation("com.cubeage:sdk-android:1.0.0")
}
```

---

## Quick Start

### 1. Initialize in `Application.onCreate()`

Create a custom `Application` class if you don't have one:

```kotlin
class MyApp : Application() {
    override fun onCreate() {
        super.onCreate()

        CubeageSDK.initialize(
            context = this,
            config = CubeageConfig(
                backendUrl = "https://cubeage.com",
                gameId = 1,                   // Your game ID
                appVersion = BuildConfig.VERSION_NAME,
                debug = BuildConfig.DEBUG
            )
        )
    }
}
```

Register in `AndroidManifest.xml`:

```xml
<application
    android:name=".MyApp"
    ...>
```

### 2. Initialize a Session

Call `init()` early in your game lifecycle (after the user is ready to play):

```kotlin
class MainActivity : AppCompatActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        lifecycleScope.launch {
            try {
                val player = CubeageSDK.getInstance().init()
                Log.d("Game", "Session started: ${player.sessionId}")
            } catch (e: CubeageException) {
                Log.e("Game", "Init failed: ${e.message}")
            }
        }
    }
}
```

### 3. Track Events

Track events from anywhere. They are queued offline and flushed automatically:

```kotlin
val sdk = CubeageSDK.getInstance()

// Simple event
sdk.track("level_start")

// Event with properties
sdk.track("item_purchased", mapOf(
    "itemId" to "sword_01",
    "price" to 9.99,
    "currency" to "USD"
))

// Manual flush (optional — SDK flushes every 5s automatically)
lifecycleScope.launch { sdk.flush() }
```

### 4. In-App Purchases (IAP)

#### Setup Google Play Billing

Add to your app's `build.gradle.kts`:

```kotlin
dependencies {
    implementation("com.android.billingclient:billing-ktx:7.0.0")
}
```

#### Validate with Cubeage Server

After a successful Google Play purchase, forward it for server-side validation:

```kotlin
val billingClient = BillingClient.newBuilder(context)
    .setListener { billingResult, purchases ->
        if (billingResult.responseCode == BillingClient.BillingResponseCode.OK && purchases != null) {
            for (purchase in purchases) {
                if (purchase.purchaseState == Purchase.PurchaseState.PURCHASED) {
                    lifecycleScope.launch {
                        try {
                            val result = CubeageSDK.getInstance().validateIAP(
                                productId = purchase.products.first(),
                                purchaseToken = purchase.purchaseToken,
                                transactionId = purchase.orderId ?: ""
                            )
                            if (result.valid) {
                                Log.d("IAP", "Purchase validated: ${result.productId}")
                                // Grant entitlement to the player
                            } else {
                                Log.w("IAP", "Purchase invalid!")
                            }
                        } catch (e: CubeageException) {
                            Log.e("IAP", "Validation failed: ${e.message}")
                        }
                    }
                }
            }
        }
    }
    .enablePendingPurchases(
        PendingPurchasesParams.newBuilder().enableOneTimeProducts().build()
    )
    .build()
```

### 5. Attribution Tracking

Track installs, re-engagements, and revenue events. The SDK automatically collects GAID (Google Advertising ID) and forwards it to the Cubeage server for Singular S2S attribution.

#### Add GAID dependency (optional but recommended):

```kotlin
// app/build.gradle.kts
dependencies {
    implementation("com.google.android.gms:play-services-ads-identifier:18.1.0")
}
```

#### Track attribution events:

```kotlin
// Track app install
lifecycleScope.launch {
    CubeageSDK.getInstance().trackAttribution("install")
}

// Track revenue event
lifecycleScope.launch {
    CubeageSDK.getInstance().trackAttribution(
        eventName = "purchase",
        revenue = 4.99,
        currency = "USD"
    )
}
```

### 6. Remote Config

Fetch server-defined configuration (A/B test values, feature flags, etc.):

```kotlin
lifecycleScope.launch {
    val config = CubeageSDK.getInstance().getConfig()
    val difficultyMultiplier = config["difficulty_multiplier"]?.toString()?.toDoubleOrNull() ?: 1.0
    val featureEnabled = config["new_feature_enabled"]?.toString()?.toBooleanStrictOrNull() ?: false
}
```

Config is cached for 5 minutes automatically.

---

## API Reference

### `CubeageConfig`

| Parameter    | Type    | Required | Default                 | Description                       |
|-------------|---------|----------|-------------------------|-----------------------------------|
| `gameId`    | Int     | ✅        | —                       | Your game's unique ID             |
| `backendUrl`| String  | —        | `https://cubeage.com`   | Cubeage backend URL               |
| `appVersion`| String? | —        | null                    | Your app version (sent on init)   |
| `sdkVersion`| String  | —        | `1.0.0`                 | SDK version (auto-set)            |
| `debug`     | Boolean | —        | false                   | Enable verbose logcat output       |

### `CubeageSDK` Methods

| Method | Description |
|--------|-------------|
| `initialize(context, config)` | Initialize SDK (call once in Application.onCreate) |
| `getInstance()` | Get singleton instance |
| `init(): PlayerInfo` | Start session with server |
| `track(name, properties?)` | Queue a tracking event |
| `flush()` | Flush event queue immediately |
| `validateIAP(productId, purchaseToken, transactionId): IAPResult` | Validate Google Play purchase |
| `trackAttribution(eventName, revenue?, currency?)` | Track attribution with GAID |
| `getConfig(): Map<String, Any>` | Fetch remote config (cached 5min) |
| `getDeviceId(): String` | Get persistent device UUID |
| `getSessionId(): String?` | Get current session ID |
| `destroy()` | Clean up coroutines and reset singleton |

---

## ProGuard

The SDK ships with `consumer-rules.pro` which is applied automatically when your app is minified. No manual ProGuard configuration required.

If you add optional dependencies (Play Billing, Play Services Ads), no additional rules are needed — they're already included in `consumer-rules.pro`.

---

## Permissions

Add to your `AndroidManifest.xml` (automatically merged from the SDK's manifest):

```xml
<!-- Required: network access -->
<uses-permission android:name="android.permission.INTERNET" />

<!-- Required for GAID collection (Singular attribution) -->
<uses-permission android:name="com.google.android.gms.permission.AD_ID" />
```

---

## Architecture Notes

The SDK is **server-heavy by design**:

- ✅ Device ID generation (UUID, persisted in SharedPreferences)
- ✅ Offline event queue (persisted in SharedPreferences as JSON)
- ✅ HTTP retry with exponential backoff (3 attempts: 1s, 2s, 4s)
- ✅ GAID collection (optional, reflective — no hard dependency)
- ✅ Remote config caching (5 minutes)
- ❌ No local game logic, scoring, or state

All decisions about game behavior, content, pricing, and player progression are made server-side.

---

## License

Copyright © Cubeage. All rights reserved.
