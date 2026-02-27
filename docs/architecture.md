# Cubeage Platform SDK — Architecture

## Overview

The Cubeage Platform SDK is a cross-platform game SDK that bridges game clients (Web, Android, iOS, Unity, Cocos Creator) with the Cubeage backend platform.

```
┌─────────────────────────────────────────────────────────┐
│                     Game Clients                        │
│  Web  │  Android  │  iOS  │  Unity  │  Cocos Creator  │
└──────────────┬──────────────────────────────────────────┘
               │  SDK API (typed, async)
               ▼
┌─────────────────────────────────────────────────────────┐
│                  Platform Wrappers                      │
│  sdk-web  │  sdk-android  │  sdk-ios  │  unity/cocos  │
└──────────────┬──────────────────────────────────────────┘
               │  CubeageClient (HTTP)
               ▼
┌─────────────────────────────────────────────────────────┐
│                    sdk-core                             │
│  types  │  constants  │  CubeageClient                 │
└──────────────┬──────────────────────────────────────────┘
               │  REST API
               ▼
┌─────────────────────────────────────────────────────────┐
│              Cubeage Platform Backend                    │
│  /sdk/events  │  /sdk/iap/validate  │  /sdk/attribution │
└─────────────────────────────────────────────────────────┘
```

## Core Concepts

### CubeageConfig

Every SDK instance requires a `CubeageConfig`:

| Field | Type | Description |
|-------|------|-------------|
| `gameId` | `string` | Your game's unique ID in the Cubeage Platform |
| `platform` | `Platform` | `ios`, `android`, `web`, `steam`, `xbox`, `playstation` |
| `environment` | `Environment` | `development` or `production` |
| `backendUrl` | `string` | Cubeage Platform API base URL |

### PlayerInfo

Identifies the current player session:

| Field | Type | Description |
|-------|------|-------------|
| `playerId` | `string` | Unique player/user ID from your auth system |
| `deviceId` | `string` | Platform device identifier |
| `sessionId` | `string` | Unique per-session UUID |

### Events

All analytics events use `CubeageEvent`:

```ts
{
  name: string;              // Event name (see EVENTS constants)
  properties?: Record<string, unknown>; // Custom key-value pairs
  timestamp?: number;        // Unix ms — defaults to server time
}
```

### IAP Validation

The SDK validates IAP receipts server-side:

1. Game client initiates purchase via platform store (StoreKit, Google Play, etc.)
2. On success, call `sdk.validateIAP(receipt)` with the platform receipt
3. Backend verifies with the store and returns `IAPResult` with credits awarded

## Package Structure

```
packages/
  sdk-core/     — shared types, constants, HTTP client
  sdk-web/      — browser wrapper (fetch-based)
  sdk-android/  — Android Kotlin coroutines wrapper
  sdk-ios/      — iOS Swift async/await wrapper

plugins/
  unity/        — Unity C# MonoBehaviour wrapper
  cocos/        — Cocos Creator TypeScript plugin
```

## Backend API Endpoints

All endpoints accept `POST` with `Content-Type: application/json`.

| Endpoint | Description |
|----------|-------------|
| `POST /sdk/events` | Track analytics events |
| `POST /sdk/iap/validate` | Validate IAP receipts |
| `POST /sdk/attribution` | Report install attribution |
