/**
 * CubeageSDK.ts — Cubeage Platform SDK plugin for Cocos Creator 3.x
 *
 * Uses cc.sys.localStorage as the storage backend so device IDs and
 * queued events survive app restarts on both native (iOS/Android) and
 * browser (WebGL) builds.
 *
 * Bug fix: CocosStorage is now properly injected via the `storage` option
 * so native builds don't fall back to MemoryStorage (which loses data on restart).
 */

import {
  CubeageSDK,
  type CubeageSDKOptions,
  type SDKStorage,
  type Platform,
} from '@cubeage/sdk-core';

// ─── Cocos Storage Adapter ────────────────────────────────────────────────────

/**
 * Wraps cc.sys.localStorage so the SDK can persist state via Cocos' cross-
 * platform key-value store (native + WebGL).
 *
 * Falls back gracefully if cc.sys is unavailable (e.g. in editor preview).
 */
export class CocosStorage implements SDKStorage {
  private get ls(): Storage | null {
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    return (globalThis as any)?.cc?.sys?.localStorage ?? null;
  }

  get(key: string): string | null {
    try {
      return this.ls?.getItem(key) ?? null;
    } catch {
      return null;
    }
  }

  set(key: string, value: string): void {
    try {
      this.ls?.setItem(key, value);
    } catch {
      // Ignore storage errors (e.g. quota exceeded)
    }
  }

  remove(key: string): void {
    try {
      this.ls?.removeItem(key);
    } catch {
      // Ignore
    }
  }
}

// ─── Platform Detection ───────────────────────────────────────────────────────

function detectCocosPlatform(): Platform {
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const sys = (globalThis as any)?.cc?.sys;
  if (sys) {
    if (sys.isNative) {
      if (sys.os === sys.OS?.IOS)     return 'ios';
      if (sys.os === sys.OS?.ANDROID) return 'android';
      if (sys.os === sys.OS?.WINDOWS) return 'windows';
      if (sys.os === sys.OS?.OSX)     return 'macos';
      if (sys.os === sys.OS?.LINUX)   return 'linux';
    }
  }
  return 'web';
}

// ─── Cocos SDK Factory ────────────────────────────────────────────────────────

/**
 * Create a CubeageSDK instance configured for Cocos Creator.
 *
 * Automatically:
 * - Detects the current platform (ios/android/web/windows/…)
 * - Injects CocosStorage so events persist across app restarts on native builds
 *
 * ```ts
 * import { createCocosSDK } from './CubeageSDK';
 *
 * const sdk = createCocosSDK({ backendUrl: 'https://cubeage.com', gameId: 1 });
 * const player = await sdk.init();
 * sdk.track('level_start', { level: 1 });
 * ```
 */
export function createCocosSDK(
  options: Omit<CubeageSDKOptions, 'platform' | 'storage'> & { platform?: Platform },
): CubeageSDK {
  return new CubeageSDK({
    ...options,
    platform: options.platform ?? detectCocosPlatform(),
    // Inject Cocos-specific storage so native builds persist data via cc.sys.localStorage
    // rather than falling back to in-memory storage (which loses data on restart).
    storage: new CocosStorage(),
  });
}

// Re-export core types for convenience
export { CubeageSDK };
export type { CubeageSDKOptions, Platform, SDKStorage };
