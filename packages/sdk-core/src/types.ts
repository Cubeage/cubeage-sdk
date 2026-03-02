export type Platform =
  | 'ios'
  | 'android'
  | 'web'
  | 'steam'
  | 'playstation'
  | 'switch'
  | 'xbox'
  | 'windows'
  | 'macos'
  | 'linux';

export type Environment = 'development' | 'production';

export interface CubeageSDKOptions {
  backendUrl: string;
  gameId: number;
  platform: Platform;
  appVersion?: string;
  sdkVersion?: string;
  /** Override auto-generated deviceId */
  deviceId?: string;
  /** Flush interval in ms (default: 5000) */
  flushInterval?: number;
  /** Max events before immediate flush (default: 20) */
  maxQueueSize?: number;
  debug?: boolean;
  /**
   * Custom storage adapter. If not provided, auto-detected (localStorage → MemoryStorage).
   * Inject platform-specific storage here (e.g. CocosStorage for Cocos native builds).
   */
  storage?: import('./storage').SDKStorage;
}

export interface PlayerInfo {
  playerId: string;
  sessionId: string;
  deviceId: string;
}

export interface TrackOptions {
  name: string;
  properties?: Record<string, unknown>;
  timestamp?: number;
}

export interface IAPValidateParams {
  productId: string;
  transactionId: string;
  /** Platform-specific receipt payload */
  receipt: string;
  /** Defaults to SDK platform */
  platform?: Platform;
  userId?: number;
}

export interface IAPResult {
  valid: boolean;
  transactionId: string;
  productId: string;
  purchaseTime?: string | null;
  error?: string;
}

export interface AttributionParams {
  eventName: string;
  singularDeviceId?: string;
  revenue?: number;
  currency?: string;
  productId?: string;
  customUserId?: string;
  appBundle?: string;
}

export type AdEventType =
  | 'rewarded_shown'
  | 'rewarded_completed'
  | 'rewarded_failed'
  | 'interstitial_shown'
  | 'interstitial_closed'
  | 'banner_shown';

export interface QueuedEvent {
  name: string;
  properties?: Record<string, unknown>;
  timestamp: number;
}
