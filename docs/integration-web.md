# Web Integration Guide

## Installation

```bash
npm install @cubeage/sdk-web
# or
bun add @cubeage/sdk-web
```

> The web package re-exports everything from `@cubeage/sdk-core`.  
> You can also install `@cubeage/sdk-core` directly for framework-agnostic usage.

---

## Quick Start

```typescript
import { createSDK } from '@cubeage/sdk-web';

const sdk = createSDK({
  backendUrl: 'https://cubeage.com',
  gameId: 1,           // your numeric game ID
  platform: 'web',
  appVersion: '1.0.0',
  debug: true,         // logs to console — disable in production
});

// 1. Initialise — authenticates with the backend, returns PlayerInfo
const player = await sdk.init();
console.log('sessionId:', player.sessionId);
console.log('deviceId:', player.deviceId);

// 2. Track events (queued, batched, and flushed every 5 s)
sdk.track('level_start', { level: 1 });
sdk.track('level_complete', { level: 1, duration_ms: 12_000 });

// 3. Manually flush if needed (e.g. before the user leaves)
await sdk.flush();
```

---

## Event Tracking

Events are buffered locally and flushed:
- **Automatically** every `flushInterval` ms (default: 5 000 ms)
- **Immediately** when the queue reaches `maxQueueSize` events (default: 20)
- **On reconnect** when the browser comes back online after an offline period

```typescript
// Simple event
sdk.track('button_tap', { buttonId: 'play' });

// With numeric/boolean properties
sdk.track('purchase_initiated', {
  productId: 'coins_500',
  price: 0.99,
  currency: 'USD',
});
```

---

## In-App Purchase Validation

```typescript
const result = await sdk.validateIAP({
  productId: 'gems_pack_100',
  transactionId: 'txn_abc123',
  receipt: '<base64-encoded-receipt>',
  // platform defaults to the one set in options
});

if (result.valid) {
  console.log('Purchase verified at', result.purchaseTime);
} else {
  console.warn('Invalid purchase:', result.error);
}
```

---

## Attribution

```typescript
await sdk.trackAttribution({
  eventName: 'install',
  singularDeviceId: 'singular-uuid',
  revenue: 0,
  currency: 'USD',
  appBundle: 'com.cubeage.mygame',
});
```

---

## Remote Config

```typescript
const config = await sdk.getConfig();
// Results cached for 5 minutes; returns {} on error

const enableNewFeature = config['enable_new_feature'] ?? false;
```

---

## Ad Events

```typescript
sdk.trackAdEvent('rewarded_shown', 'placement_main_menu');
sdk.trackAdEvent('rewarded_completed', 'placement_main_menu');
sdk.trackAdEvent('rewarded_failed', 'placement_main_menu');
```

---

## SDK Options

| Option | Type | Default | Description |
|---|---|---|---|
| `backendUrl` | `string` | required | Cubeage Platform base URL |
| `gameId` | `number` | required | Your numeric game ID |
| `platform` | `Platform` | required | `'web'`, `'ios'`, `'android'`, … |
| `appVersion` | `string` | `''` | Your app version string |
| `sdkVersion` | `string` | current | Override SDK version header |
| `deviceId` | `string` | auto | Override auto-generated UUID |
| `flushInterval` | `number` | `5000` | Flush timer in ms |
| `maxQueueSize` | `number` | `20` | Queue depth before immediate flush |
| `debug` | `boolean` | `false` | Enable console logging |

---

## Lifecycle

```typescript
// Call destroy() when tearing down your app / SPA route
sdk.destroy();
// This clears the flush timer, removes event listeners, and does a final flush.
```

---

## TypeScript

All types are exported from the package:

```typescript
import type {
  CubeageSDKOptions,
  PlayerInfo,
  IAPValidateParams,
  IAPResult,
  AttributionParams,
  AdEventType,
  Platform,
} from '@cubeage/sdk-web';
```
