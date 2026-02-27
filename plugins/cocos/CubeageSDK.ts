/**
 * CubeageSDK.ts — Cubeage Platform SDK plugin for Cocos Creator 3.x
 *
 * Placeholder implementation. Full version coming soon.
 * See README.md for integration instructions.
 */

export type Platform = 'ios' | 'android' | 'web' | 'steam' | 'xbox' | 'playstation';
export type Environment = 'development' | 'production';

export interface CubeageConfig {
  gameId: string;
  environment: Environment;
  backendUrl: string;
  platform?: Platform;
}

export interface PlayerInfo {
  playerId: string;
  deviceId: string;
  sessionId: string;
}

export interface CubeageEvent {
  name: string;
  properties?: Record<string, unknown>;
  timestamp?: number;
}

export interface IAPReceipt {
  productId: string;
  transactionId: string;
  receipt: string;
  platform: Platform;
}

export interface IAPResult {
  success: boolean;
  transactionId: string;
  credits?: number;
}

export interface AttributionData {
  singularDeviceId?: string;
  installReferrer?: string;
  campaign?: string;
}

/**
 * CubeageSDK — Cocos Creator entry point.
 *
 * Works in browser (WebGL build) and on native platforms via JSB.
 */
export class CubeageSDK {
  private config: Required<CubeageConfig>;
  private player: PlayerInfo | null = null;

  constructor(config: CubeageConfig) {
    this.config = {
      ...config,
      platform: config.platform ?? this.detectPlatform(),
    };
  }

  async init(player: PlayerInfo): Promise<void> {
    this.player = player;
    await this.track({ name: 'session_start' });
  }

  async track(event: CubeageEvent): Promise<void> {
    await this.post('/sdk/events', { ...event, player: this.player });
  }

  async validateIAP(receipt: IAPReceipt): Promise<IAPResult> {
    return this.post<IAPResult>('/sdk/iap/validate', receipt);
  }

  async reportAttribution(data: AttributionData): Promise<void> {
    await this.post('/sdk/attribution', { ...data, player: this.player });
  }

  private detectPlatform(): Platform {
    // Attempt to read from Cocos sys if available
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    const sys = (globalThis as any).cc?.sys;
    if (sys) {
      if (sys.isNative && sys.os === sys.OS.IOS) return 'ios';
      if (sys.isNative && sys.os === sys.OS.ANDROID) return 'android';
    }
    return 'web';
  }

  private async post<T = void>(path: string, body: unknown): Promise<T> {
    const url = this.config.backendUrl.replace(/\/$/, '') + path;
    const res = await fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    });
    if (!res.ok) throw new Error(`Cubeage SDK error: ${res.status}`);
    return res.json() as Promise<T>;
  }
}
