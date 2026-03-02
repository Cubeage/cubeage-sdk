# Console Integration Guide (Xbox / PlayStation / Switch)

> **Recommendation:** For console platforms, use the **Unity SDK** — `sdk-unity` (C#).  
> See [`docs/integration-unity.md`](./integration-unity.md) for the full guide.

---

## Why Unity?

Console platforms (Xbox GDK, PlayStation, Nintendo Switch) expose their store
and identity APIs through C++ / C# SDKs. The Cubeage Unity plugin wraps these
natively and bridges them to the Cubeage backend, giving you:

- Platform-native IAP validation (Xbox Commerce, PlayStation Store, Nintendo eShop)
- Signed purchase receipts forwarded server-side
- Consistent `IAPResult` return value across all platforms

---

## Architecture

```
Your Game (C#)
  └── CubeageUnitySDK
        ├── Platform IAP bridge (XBox / PS / Switch native bindings)
        └── CubeageSDK HTTP client → https://cubeage.com
```

---

## Temporary REST Workaround

Until you have the Unity SDK integrated, you can call the backend directly.

### Session Init

```
POST https://cubeage.com/sdk/auth/init
Content-Type: application/json

{
  "gameId": 1,
  "platform": "xbox",
  "deviceId": "<your-console-device-id>",
  "appVersion": "1.0.0"
}
```

Response: `{ "sessionId": "...", "createdAt": "..." }`

### Event Tracking

```
POST https://cubeage.com/sdk/events
Content-Type: application/json

{
  "sessionId": "<session-id-from-init>",
  "gameId": 1,
  "platform": "xbox",
  "events": [
    { "name": "session_start", "timestamp": 1700000000000 },
    { "name": "level_complete", "properties": { "level": 1 }, "timestamp": 1700000010000 }
  ]
}
```

### IAP Validation

```
POST https://cubeage.com/sdk/iap/validate
Content-Type: application/json

{
  "platform": "xbox",
  "productId": "gems_1000",
  "transactionId": "txn_abc",
  "receipt": "<base64-receipt>",
  "gameId": 1
}
```

---

See `docs/architecture.md` for the full API reference.
