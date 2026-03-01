/**
 * storage.ts — Pluggable key-value storage for the Cubeage SDK.
 *
 * Provides a consistent interface over localStorage (browser) and an
 * in-memory fallback (Node.js / environments without localStorage).
 */

export interface SDKStorage {
  get(key: string): string | null;
  set(key: string, value: string): void;
  remove(key: string): void;
}

/** Uses window.localStorage — suitable for browsers and WebGL builds. */
export class BrowserStorage implements SDKStorage {
  get(key: string): string | null {
    try {
      return localStorage.getItem(key);
    } catch {
      return null;
    }
  }

  set(key: string, value: string): void {
    try {
      localStorage.setItem(key, value);
    } catch {
      // Ignore quota / private-mode errors
    }
  }

  remove(key: string): void {
    try {
      localStorage.removeItem(key);
    } catch {
      // Ignore
    }
  }
}

/** In-memory fallback for Node.js, unit tests, or environments without localStorage. */
export class MemoryStorage implements SDKStorage {
  private store: Map<string, string> = new Map();

  get(key: string): string | null {
    return this.store.get(key) ?? null;
  }

  set(key: string, value: string): void {
    this.store.set(key, value);
  }

  remove(key: string): void {
    this.store.delete(key);
  }
}

/**
 * Auto-detect the best available storage for the current environment.
 * Prefers localStorage when available, falls back to MemoryStorage.
 */
export function createStorage(): SDKStorage {
  try {
    if (
      typeof globalThis !== 'undefined' &&
      typeof (globalThis as unknown as Record<string, unknown>)['localStorage'] !== 'undefined' &&
      (globalThis as unknown as Record<string, unknown>)['localStorage'] !== null
    ) {
      // Quick smoke-test to verify it actually works (some envs throw)
      const testKey = '__cubeage_storage_test__';
      localStorage.setItem(testKey, '1');
      localStorage.removeItem(testKey);
      return new BrowserStorage();
    }
  } catch {
    // Fall through to MemoryStorage
  }
  return new MemoryStorage();
}
