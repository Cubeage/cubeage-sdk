# Console Integration Guide (Xbox / PlayStation)

> **Status:** Planned — platform wrappers not yet implemented.

## Overview

Console platforms (Xbox, PlayStation) have proprietary store and identity APIs. The Cubeage SDK will provide thin wrappers around `@cubeage/sdk-core` that bridge to these platform SDKs.

## Planned SDK Packages

| Platform | Package | Language |
|----------|---------|----------|
| Xbox (GDK) | `@cubeage/sdk-xbox` | C++ / C# |
| PlayStation | `@cubeage/sdk-ps` | C++ |

## Architecture

Console SDKs will follow the same pattern as mobile:

1. Detect platform at init time
2. Use platform-native IAP APIs for purchase flow
3. Pass receipt to `CubeageClient.validateIAP()` for server-side validation
4. Return `IAPResult` with credited amount

## Temporary Workaround

Until native console SDKs are available, you can call the backend REST API directly:

```
POST https://api.cubeage.com/sdk/events
Content-Type: application/json

{
  "name": "session_start",
  "player": {
    "playerId": "u123",
    "deviceId": "console-device-id",
    "sessionId": "session-uuid"
  }
}
```

See `docs/architecture.md` for the full API reference.
