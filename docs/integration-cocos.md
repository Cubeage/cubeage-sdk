# Cocos Creator Integration Guide

> See `plugins/cocos/README.md` for the latest status.

## Installation

Copy `plugins/cocos/CubeageSDK.ts` into your Cocos Creator project under `assets/scripts/cubeage/`.

## Quick Start

```typescript
import { CubeageSDK } from './cubeage/CubeageSDK';
import { Component, _decorator, sys } from 'cc';

const { ccclass, property } = _decorator;

@ccclass('GameManager')
export class GameManager extends Component {
  private sdk!: CubeageSDK;

  async onLoad() {
    this.sdk = new CubeageSDK({
      gameId: 'my-game',
      backendUrl: 'https://api.cubeage.com',
      environment: 'production',
    });

    await this.sdk.init({
      playerId: AuthService.userId,
      deviceId: sys.deviceInfo ?? 'unknown',
      sessionId: Math.random().toString(36).slice(2),
    });
  }

  async onLevelComplete(level: number) {
    await this.sdk.track({
      name: 'level_complete',
      properties: { level, timestamp: Date.now() },
    });
  }
}
```

## Platform Detection

The SDK auto-detects iOS/Android via `cc.sys`. You can override:

```typescript
const sdk = new CubeageSDK({
  gameId: 'my-game',
  platform: 'android', // explicit override
  backendUrl: '...',
  environment: 'production',
});
```
