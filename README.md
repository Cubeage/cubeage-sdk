# Cubeage Platform SDK

> Cross-platform game SDK for Web, Android, iOS, Unity, and Cocos Creator.

[![CI](https://github.com/Cubeage/cubeage-sdk/actions/workflows/ci.yml/badge.svg)](https://github.com/Cubeage/cubeage-sdk/actions/workflows/ci.yml)

## Packages

| Package | Description | Version |
|---------|-------------|---------|
| [`@cubeage/sdk-core`](packages/sdk-core) | Shared types, constants, HTTP client | ![npm](https://img.shields.io/npm/v/@cubeage/sdk-core) |
| [`@cubeage/sdk-web`](packages/sdk-web) | Web/browser implementation | ![npm](https://img.shields.io/npm/v/@cubeage/sdk-web) |

## Platform Plugins

| Plugin | Platform | Status |
|--------|----------|--------|
| [`plugins/unity`](plugins/unity) | Unity (C#) | 🚧 Placeholder |
| [`plugins/cocos`](plugins/cocos) | Cocos Creator (TS) | 🚧 Placeholder |
| [`packages/sdk-android`](packages/sdk-android) | Android (Kotlin) | 🚧 Placeholder |
| [`packages/sdk-ios`](packages/sdk-ios) | iOS (Swift) | 🚧 Placeholder |

## Getting Started

### Web

```bash
bun add @cubeage/sdk-web
```

```typescript
import { CubeageWebSDK } from '@cubeage/sdk-web';

const sdk = new CubeageWebSDK({
  gameId: 'my-game',
  backendUrl: 'https://api.cubeage.com',
  environment: 'production',
});

await sdk.init({ playerId: 'u123', deviceId: navigator.userAgent, sessionId: crypto.randomUUID() });
await sdk.track({ name: 'level_complete', properties: { level: 1 } });
```

See [`docs/`](docs/) for platform-specific integration guides.

## Development

This monorepo uses [Bun workspaces](https://bun.sh/docs/install/workspaces).

```bash
bun install
bun run typecheck   # type-check all packages
bun run build       # build all packages
```

## Documentation

- [Architecture](docs/architecture.md)
- [Web Integration](docs/integration-web.md)
- [Unity Integration](docs/integration-unity.md)
- [Cocos Creator Integration](docs/integration-cocos.md)
- [Console Integration](docs/integration-console.md)

## License

MIT © Cubeage
