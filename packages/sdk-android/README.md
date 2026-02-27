# @cubeage/sdk-android

Android Kotlin wrapper for the Cubeage Platform SDK.

> **Status:** Placeholder — implementation in progress.

## Overview

This package provides a native Android SDK for the Cubeage Platform, wrapping the core HTTP API with idiomatic Kotlin coroutines and lifecycle management.

## Planned Features

- Kotlin Coroutine-based async API
- Automatic session lifecycle management (Activity/Fragment)
- Google Play Billing integration for IAP validation
- Singular SDK bridge for attribution
- ProGuard/R8 rules included

## Integration

```kotlin
// build.gradle.kts
dependencies {
    implementation("com.cubeage:sdk-android:0.1.0")
}
```

```kotlin
// Application.kt
val sdk = CubeageSDK.init(
    context = applicationContext,
    config = CubeageConfig(
        gameId = "my-game",
        environment = Environment.PRODUCTION,
        backendUrl = "https://api.cubeage.com"
    )
)
```

## Building

```bash
./gradlew :sdk-android:build
```

See `build.gradle.kts` for full configuration.
