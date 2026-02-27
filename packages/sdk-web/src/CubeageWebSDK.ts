import { CubeageClient, type CubeageConfig, type PlayerInfo, type CubeageEvent, type IAPReceipt, type IAPResult, type AttributionData, DEFAULT_BACKEND_URL } from '@cubeage/sdk-core';

export interface CubeageWebConfig extends Omit<CubeageConfig, 'platform'> {
  /** Override the platform; defaults to 'web' */
  platform?: CubeageConfig['platform'];
}

/**
 * CubeageWebSDK — browser-side entry point for the Cubeage Platform SDK.
 *
 * Usage:
 * ```ts
 * const sdk = new CubeageWebSDK({ gameId: 'my-game', backendUrl: 'https://api.cubeage.com', environment: 'production' });
 * await sdk.init({ playerId: 'u123', deviceId: navigator.userAgent, sessionId: crypto.randomUUID() });
 * await sdk.track({ name: 'level_complete', properties: { level: 1 } });
 * ```
 */
export class CubeageWebSDK {
  private client: CubeageClient;

  constructor(config: CubeageWebConfig) {
    this.client = new CubeageClient({
      ...config,
      platform: config.platform ?? 'web',
      backendUrl: config.backendUrl ?? DEFAULT_BACKEND_URL,
    });
  }

  /** Initialise the SDK and send a session_start event. */
  async init(player: PlayerInfo): Promise<void> {
    return this.client.init(player);
  }

  /** Track a custom analytics event. */
  async track(event: CubeageEvent): Promise<void> {
    return this.client.track(event);
  }

  /** Validate an in-app purchase receipt with the Cubeage backend. */
  async validateIAP(receipt: IAPReceipt): Promise<IAPResult> {
    return this.client.validateIAP(receipt);
  }

  /** Report attribution/install data. */
  async reportAttribution(data: AttributionData): Promise<void> {
    return this.client.reportAttribution(data);
  }
}
