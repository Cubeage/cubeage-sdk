# Web Integration Guide

## Installation

```bash
bun add @cubeage/sdk-web
# or
npm install @cubeage/sdk-web
```

## Quick Start

```typescript
import { CubeageWebSDK } from '@cubeage/sdk-web';

const sdk = new CubeageWebSDK({
  gameId: 'my-game',
  backendUrl: 'https://api.cubeage.com',
  environment: 'production',
});

// Initialise (sends session_start event)
await sdk.init({
  playerId: userId,               // from your auth system
  deviceId: navigator.userAgent,
  sessionId: crypto.randomUUID(),
});

// Track a custom event
await sdk.track({
  name: 'level_complete',
  properties: { level: 5, duration_ms: 12345 },
});

// Validate an IAP receipt
const result = await sdk.validateIAP({
  productId: 'gems_pack_100',
  transactionId: 'txn_abc123',
  receipt: '<base64-encoded-receipt>',
  platform: 'web',
});
console.log('Credits awarded:', result.credits);
```

## TypeScript

`@cubeage/sdk-web` ships with full TypeScript types — no `@types` package needed.

## Environment Detection

The SDK defaults to `platform: 'web'`. You can override it:

```typescript
const sdk = new CubeageWebSDK({
  gameId: 'my-game',
  platform: 'steam', // override for Steam web builds
  backendUrl: '...',
  environment: 'production',
});
```
