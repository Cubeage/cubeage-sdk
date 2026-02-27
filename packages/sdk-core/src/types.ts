// Platform
export type Platform = 'ios' | 'android' | 'web' | 'steam' | 'xbox' | 'playstation';
export type Environment = 'development' | 'production';

// SDK Config
export interface CubeageConfig {
  gameId: string;
  platform: Platform;
  environment: Environment;
  backendUrl: string; // Cubeage Platform API base URL
}

// Player
export interface PlayerInfo {
  playerId: string;
  deviceId: string;
  sessionId: string;
}

// Events
export interface CubeageEvent {
  name: string;
  properties?: Record<string, unknown>;
  timestamp?: number;
}

// IAP
export interface IAPReceipt {
  productId: string;
  transactionId: string;
  receipt: string; // platform-specific receipt data
  platform: Platform;
}

export interface IAPResult {
  success: boolean;
  transactionId: string;
  credits?: number;
}

// Attribution
export interface AttributionData {
  singularDeviceId?: string;
  installReferrer?: string;
  campaign?: string;
}
