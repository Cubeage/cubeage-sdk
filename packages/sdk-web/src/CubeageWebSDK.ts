/**
 * CubeageWebSDK.ts — Browser entry point for the Cubeage Platform SDK.
 *
 * Re-exports sdk-core with no modifications; the core already handles
 * browser-specific behaviour (localStorage, online/offline events).
 */
export { CubeageSDK, createSDK } from '@cubeage/sdk-core';
export type * from '@cubeage/sdk-core';
