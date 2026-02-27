import type { CubeageConfig, PlayerInfo, CubeageEvent, IAPReceipt, IAPResult, AttributionData } from './types';

export class CubeageClient {
  private config: CubeageConfig;
  private player: PlayerInfo | null = null;

  constructor(config: CubeageConfig) {
    this.config = config;
  }

  async init(player: PlayerInfo): Promise<void> {
    this.player = player;
    await this.track({ name: 'session_start' });
  }

  async track(event: CubeageEvent): Promise<void> {
    await this.post('/sdk/events', { ...event, player: this.player });
  }

  async validateIAP(receipt: IAPReceipt): Promise<IAPResult> {
    return this.post('/sdk/iap/validate', receipt);
  }

  async reportAttribution(data: AttributionData): Promise<void> {
    await this.post('/sdk/attribution', { ...data, player: this.player });
  }

  private async post(path: string, body: unknown): Promise<any> {
    const res = await fetch(`${this.config.backendUrl}${path}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    });
    if (!res.ok) throw new Error(`Cubeage SDK error: ${res.status}`);
    return res.json();
  }
}
