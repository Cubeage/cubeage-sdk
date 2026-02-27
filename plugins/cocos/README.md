# Cubeage SDK — Cocos Creator Plugin

TypeScript plugin for Cocos Creator (v3.x).

> **Status:** Placeholder — implementation in progress.

## Overview

Cubeage Platform SDK plugin for Cocos Creator 3.x. Built in TypeScript, it wraps the core HTTP API with Cocos-friendly lifecycle hooks and the `cc.sys` platform abstraction.

## Planned Features

- TypeScript API matching `@cubeage/sdk-web` interface
- `cc.sys.platform` auto-detection
- Cocos IAP (`jsb.billing`) passthrough for IAP validation
- Compatible with Cocos Creator 3.6+

## Installation

1. Copy `CubeageSDK.ts` into `assets/scripts/cubeage/`
2. Import and use as shown below

## Usage

```typescript
import { CubeageSDK } from './cubeage/CubeageSDK';

const sdk = new CubeageSDK({
    gameId: 'my-game',
    backendUrl: 'https://api.cubeage.com',
    environment: 'production',
});

await sdk.init({
    playerId: 'u123',
    deviceId: sys.deviceInfo ?? 'unknown',
    sessionId: Math.random().toString(36).slice(2),
});

await sdk.track({ name: 'level_complete', properties: { level: 1 } });
```
