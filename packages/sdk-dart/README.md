# cubeage_sdk

[![pub.dev](https://img.shields.io/pub/v/cubeage_sdk)](https://pub.dev/packages/cubeage_sdk)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

Official Dart/Flutter SDK for the [Cubeage](https://cubeage.com) platform.

A **server-heavy** thin client: all game logic runs on the Cubeage backend. The SDK handles:

- 🔐 Device identity & session management
- 📦 Offline event queue with automatic retry (persisted across restarts)
- 💳 In-app purchase validation
- 📊 Attribution event forwarding
- ⚙️ Remote configuration with caching
- 🌍 Cross-platform: iOS, Android, Web, macOS, Windows, Linux

---

## Installation

Add to your `pubspec.yaml`:

```yaml
dependencies:
  cubeage_sdk: ^0.1.0
```

Then run:

```sh
flutter pub get
```

### Permissions

**Android** – add to `AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<!-- Optional: for advertising ID (GAID) -->
<uses-permission android:name="com.google.android.gms.permission.AD_ID"/>
```

**iOS** – no extra permissions required for basic usage.  
For IDFA collection, add `app_tracking_transparency` and include `NSUserTrackingUsageDescription` in `Info.plist`.

---

## Initialisation

Call `CubeageSDK.initialize()` **before** `runApp()`:

```dart
import 'package:flutter/material.dart';
import 'package:cubeage_sdk/cubeage_sdk.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await CubeageSDK.initialize(
    CubeageConfig(
      backendUrl: 'https://cubeage.com',
      gameId: 1,                           // your game ID
      appVersion: '1.0.0',                 // optional
      flushInterval: Duration(seconds: 30),
    ),
  );

  // Authenticate the player
  final player = await CubeageSDK.instance.init(
    deviceModel: 'iPhone 15',   // optional
    osVersion: '17.0',          // optional
  );
  print('Session: ${player.sessionId}');

  runApp(const MyApp());
}
```

---

## Tracking Events

Events are queued in memory (and on disk) and flushed automatically:

```dart
// Simple event
CubeageSDK.instance.track('level_start');

// Event with properties
CubeageSDK.instance.track('level_complete', properties: {
  'level': 5,
  'score': 12340,
  'duration_seconds': 87,
});

// Force an immediate flush (e.g. before the app goes to background)
await CubeageSDK.instance.flush();
```

---

## In-App Purchase Validation

```dart
final result = await CubeageSDK.instance.validateIAP(
  productId: 'com.example.gems_100',
  transactionId: 'GPA.1234-5678-9012-34567',
  receipt: '<base64-encoded-receipt>',
);

if (result.valid) {
  // Grant the purchase
}
```

---

## Attribution

```dart
await CubeageSDK.instance.trackAttribution(
  eventName: 'install',
  singularDeviceId: 'sdid_xxxx', // optional, from Singular SDK
  revenue: 4.99,
  currency: 'USD',
);
```

---

## Remote Configuration

```dart
final config = await CubeageSDK.instance.getConfig();
final maxLevel = config['max_level'] as int? ?? 100;
```

Results are cached for `CubeageConfig.configCacheTtl` (default 5 minutes).

---

## Cleanup

Call `destroy()` when shutting down:

```dart
@override
void dispose() {
  CubeageSDK.instance.destroy();
  super.dispose();
}
```

---

## Configuration Options

| Parameter | Type | Default | Description |
|---|---|---|---|
| `backendUrl` | `String` | — | Cubeage backend URL |
| `gameId` | `int` | — | Your game's ID |
| `appVersion` | `String?` | `null` | Reported app version |
| `flushInterval` | `Duration` | `30s` | Auto-flush period |
| `configCacheTtl` | `Duration` | `5min` | Remote config cache TTL |
| `maxQueueSize` | `int` | `200` | Triggers immediate flush |

---

## Architecture

```
Flutter App
    │
    ▼
CubeageSDK (singleton)
    ├── EventQueue (shared_preferences)
    ├── CubeageHttpClient (http + retry)
    └── Platform Detection (conditional import)
            │
            ▼
    https://cubeage.com
        /sdk/auth/init
        /sdk/events
        /sdk/iap/validate
        /sdk/attribution
        /sdk/config
```

---

## License

MIT © Cubeage
