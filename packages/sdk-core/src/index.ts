export { CubeageSDK } from './client';
export * from './types';
export * from './storage';
export * from './constants';

import { CubeageSDK } from './client';
import type { CubeageSDKOptions } from './types';

/**
 * Convenience factory — creates and returns a CubeageSDK instance.
 *
 * ```ts
 * import { createSDK } from '@cubeage/sdk-core';
 * const sdk = createSDK({ backendUrl: 'https://cubeage.com', gameId: 1, platform: 'web' });
 * await sdk.init();
 * ```
 */
export function createSDK(options: CubeageSDKOptions): CubeageSDK {
  return new CubeageSDK(options);
}
