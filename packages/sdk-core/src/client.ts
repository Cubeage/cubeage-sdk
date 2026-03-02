/**
 * client.ts — CubeageSDK main class.
 *
 * Thin HTTP client over the Cubeage Platform backend with:
 * - Offline event queue (persisted via SDKStorage)
 * - Event batching (flush every flushInterval ms or when queue reaches maxQueueSize)
 * - Retry with exponential backoff (3 attempts: 1s → 2s → 4s)
 * - Session management (UUID deviceId, sessionId from server)
 */

import type {
  CubeageSDKOptions,
  PlayerInfo,
  QueuedEvent,
  IAPValidateParams,
  IAPResult,
  AttributionParams,
  AdEventType,
} from './types';
import { type SDKStorage, createStorage } from './storage';
import { SDK_VERSION } from './constants';

const STORAGE_DEVICE_ID = 'cubeage_device_id';
const STORAGE_SESSION_ID = 'cubeage_session_id';
const STORAGE_EVENT_QUEUE = 'cubeage_event_queue';
const CONFIG_CACHE_TTL_MS = 5 * 60 * 1000; // 5 minutes
const MAX_BATCH_SIZE = 50;
const RETRY_ATTEMPTS = 3;
const RETRY_BASE_MS = 1000;

interface InitResponse {
  sessionId: string;
  createdAt: string;
}

interface EventsResponse {
  received: number;
}

interface ConfigResponse {
  config: Record<string, unknown>;
}

type RequiredOptions = Required<CubeageSDKOptions>;

export class CubeageSDK {
  private readonly options: RequiredOptions;
  private readonly storage: SDKStorage;
  private sessionId: string | null = null;
  private readonly deviceId: string;
  private eventQueue: QueuedEvent[] = [];
  private flushTimer: ReturnType<typeof setInterval> | null = null;
  private isOnline = true;
  private configCache: { data: Record<string, unknown>; ts: number } | null = null;
  private onlineListener: (() => void) | null = null;
  private offlineListener: (() => void) | null = null;

  constructor(options: CubeageSDKOptions) {
    this.options = {
      appVersion: '',
      sdkVersion: SDK_VERSION,
      deviceId: '',
      flushInterval: 5000,
      maxQueueSize: 20,
      debug: false,
      ...options,
    } as RequiredOptions;

    this.storage = this.options.storage ?? createStorage();

    // Resolve deviceId: option override → persisted → generate new
    const persistedDevice = this.storage.get(STORAGE_DEVICE_ID);
    this.deviceId =
      this.options.deviceId || persistedDevice || this.generateDeviceId();

    // Persist resolved deviceId
    this.storage.set(STORAGE_DEVICE_ID, this.deviceId);

    // Restore any persisted queue
    this.loadQueueFromStorage();
  }

  // ─── Public API ────────────────────────────────────────────────────────────

  /**
   * Initialise the SDK: authenticate with the backend, obtain sessionId,
   * start the flush timer, and register online/offline listeners.
   */
  async init(): Promise<PlayerInfo> {
    this.log('[CubeageSDK] init()', {
      gameId: this.options.gameId,
      platform: this.options.platform,
      deviceId: this.deviceId,
    });

    const body: Record<string, unknown> = {
      gameId: this.options.gameId,
      platform: this.options.platform,
      deviceId: this.deviceId,
    };
    if (this.options.appVersion) body['appVersion'] = this.options.appVersion;
    if (this.options.sdkVersion) body['sdkVersion'] = this.options.sdkVersion;

    const resp = await this.postRaw<InitResponse>('/sdk/auth/init', body);
    this.sessionId = resp.sessionId;
    this.storage.set(STORAGE_SESSION_ID, this.sessionId);

    this.log('[CubeageSDK] session initialised', this.sessionId);

    // Start periodic flush
    this.startFlushTimer();

    // Online / offline listeners (browser only)
    if (typeof window !== 'undefined') {
      this.onlineListener = () => {
        this.log('[CubeageSDK] online — flushing queue');
        this.isOnline = true;
        void this.flush();
      };
      this.offlineListener = () => {
        this.log('[CubeageSDK] offline — pausing flush');
        this.isOnline = false;
      };
      window.addEventListener('online', this.onlineListener);
      window.addEventListener('offline', this.offlineListener);
      this.isOnline = navigator.onLine;
    }

    return {
      playerId: this.deviceId, // server uses deviceId as playerId
      sessionId: this.sessionId,
      deviceId: this.deviceId,
    };
  }

  /**
   * Queue a custom analytics event.
   * Triggers an immediate flush when the queue reaches maxQueueSize.
   */
  track(name: string, properties?: Record<string, unknown>): void {
    const event: QueuedEvent = {
      name,
      timestamp: Date.now(),
      ...(properties !== undefined ? { properties } : {}),
    };
    this.eventQueue.push(event);
    this.persistQueue();
    this.log('[CubeageSDK] track()', name, 'queue size:', this.eventQueue.length);

    if (this.eventQueue.length >= this.options.maxQueueSize) {
      void this.flush();
    }
  }

  /**
   * Flush queued events to the backend.
   * Events are sent in batches of up to 50.  On failure, events are
   * re-queued and retried on the next flush cycle.
   */
  async flush(): Promise<void> {
    if (this.eventQueue.length === 0 || !this.isOnline) return;
    if (!this.sessionId) {
      this.log('[CubeageSDK] flush() called before init — skipping');
      return;
    }

    const batch = this.eventQueue.splice(0, MAX_BATCH_SIZE);
    this.persistQueue();

    this.log('[CubeageSDK] flush() — sending', batch.length, 'events');

    try {
      await this.postWithRetry<EventsResponse>('/sdk/events', {
        sessionId: this.sessionId,
        gameId: this.options.gameId,
        platform: this.options.platform,
        events: batch,
      });
      this.log('[CubeageSDK] flush() — success');
    } catch (err) {
      this.log('[CubeageSDK] flush() — failed, re-queuing', err);
      // Prepend failed events back to the front of the queue
      this.eventQueue.unshift(...batch);
      this.persistQueue();
    }
  }

  /** Validate an in-app purchase receipt server-side. */
  async validateIAP(params: IAPValidateParams): Promise<IAPResult> {
    return this.postWithRetry<IAPResult>('/sdk/iap/validate', {
      platform: params.platform ?? this.options.platform,
      productId: params.productId,
      transactionId: params.transactionId,
      receipt: params.receipt,
      gameId: this.options.gameId,
      ...(params.userId != null ? { userId: params.userId } : {}),
    });
  }

  /** Forward attribution data (e.g. from Singular) to the backend. */
  async trackAttribution(params: AttributionParams): Promise<void> {
    await this.postWithRetry('/sdk/attribution', {
      gameId: this.options.gameId,
      platform: this.options.platform,
      deviceId: this.deviceId,
      eventName: params.eventName,
      ...(params.singularDeviceId != null ? { singularDeviceId: params.singularDeviceId } : {}),
      ...(params.revenue != null ? { revenue: params.revenue } : {}),
      ...(params.currency != null ? { currency: params.currency } : {}),
      ...(params.productId != null ? { productId: params.productId } : {}),
      ...(params.customUserId != null ? { customUserId: params.customUserId } : {}),
      ...(params.appBundle != null ? { appBundle: params.appBundle } : {}),
      ...(this.options.appVersion ? { appVersion: this.options.appVersion } : {}),
    });
  }

  /**
   * Fetch remote config for this game/platform.
   * Results are cached for 5 minutes.  Returns {} gracefully on error.
   */
  async getConfig(): Promise<Record<string, unknown>> {
    const now = Date.now();
    if (this.configCache && now - this.configCache.ts < CONFIG_CACHE_TTL_MS) {
      return this.configCache.data;
    }

    try {
      const resp = await this.getRequest<ConfigResponse>('/sdk/config', {
        gameId: String(this.options.gameId),
        platform: this.options.platform,
      });
      const data = resp.config ?? {};
      this.configCache = { data, ts: now };
      return data;
    } catch (err) {
      this.log('[CubeageSDK] getConfig() error — returning {}', err);
      return {};
    }
  }

  /**
   * Convenience wrapper: track a standard ad lifecycle event.
   * @param type  One of the AdEventType values
   * @param placementId  Optional ad placement identifier
   */
  trackAdEvent(type: AdEventType, placementId?: string): void {
    this.track(`ad_${type}`, placementId ? { placementId } : undefined);
  }

  /**
   * Gracefully tear down the SDK:
   * - Clears the flush timer
   * - Removes online/offline listeners
   * - Attempts a final flush
   */
  destroy(): void {
    this.log('[CubeageSDK] destroy()');
    this.stopFlushTimer();

    if (typeof window !== 'undefined') {
      if (this.onlineListener) window.removeEventListener('online', this.onlineListener);
      if (this.offlineListener) window.removeEventListener('offline', this.offlineListener);
      this.onlineListener = null;
      this.offlineListener = null;
    }

    // Best-effort final flush (fire and forget)
    void this.flush();
  }

  // ─── Private Helpers ───────────────────────────────────────────────────────

  /** Generate a RFC4122 version 4 UUID. */
  private generateDeviceId(): string {
    // Use crypto.randomUUID when available (browsers, Node 14.17+)
    if (
      typeof crypto !== 'undefined' &&
      typeof (crypto as Crypto & { randomUUID?: () => string }).randomUUID === 'function'
    ) {
      return (crypto as Crypto & { randomUUID: () => string }).randomUUID();
    }
    // Fallback: manual UUID v4
    return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (c) => {
      const r = (Math.random() * 16) | 0;
      const v = c === 'x' ? r : (r & 0x3) | 0x8;
      return v.toString(16);
    });
  }

  /** POST with exponential-backoff retry (up to RETRY_ATTEMPTS). */
  private async postWithRetry<T>(path: string, body: unknown): Promise<T> {
    let lastError: unknown;
    for (let attempt = 0; attempt < RETRY_ATTEMPTS; attempt++) {
      try {
        return await this.postRaw<T>(path, body);
      } catch (err) {
        lastError = err;
        if (attempt < RETRY_ATTEMPTS - 1) {
          const delay = RETRY_BASE_MS * Math.pow(2, attempt);
          this.log(`[CubeageSDK] retry ${attempt + 1}/${RETRY_ATTEMPTS - 1} in ${delay}ms`);
          await sleep(delay);
        }
      }
    }
    throw lastError;
  }

  /** Raw POST without retry. */
  private async postRaw<T>(path: string, body: unknown): Promise<T> {
    const url = `${this.options.backendUrl.replace(/\/$/, '')}${path}`;
    this.log('[CubeageSDK] POST', url);
    const res = await fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    });
    if (!res.ok) {
      const text = await res.text().catch(() => '');
      throw new Error(`Cubeage SDK: POST ${path} failed ${res.status} — ${text}`);
    }
    return res.json() as Promise<T>;
  }

  /** GET request with optional query params. */
  private async getRequest<T>(
    path: string,
    params?: Record<string, string>,
  ): Promise<T> {
    const base = `${this.options.backendUrl.replace(/\/$/, '')}${path}`;
    const url = params
      ? `${base}?${new URLSearchParams(params).toString()}`
      : base;
    this.log('[CubeageSDK] GET', url);
    const res = await fetch(url, { method: 'GET' });
    if (res.status === 404) {
      throw new Error(`Cubeage SDK: GET ${path} returned 404`);
    }
    if (!res.ok) {
      throw new Error(`Cubeage SDK: GET ${path} failed ${res.status}`);
    }
    return res.json() as Promise<T>;
  }

  /** Conditional debug logger. */
  private log(...args: unknown[]): void {
    if (this.options.debug) {
      console.log(...args);
    }
  }

  private startFlushTimer(): void {
    if (this.flushTimer !== null) return;
    this.flushTimer = setInterval(() => {
      void this.flush();
    }, this.options.flushInterval);
  }

  private stopFlushTimer(): void {
    if (this.flushTimer !== null) {
      clearInterval(this.flushTimer);
      this.flushTimer = null;
    }
  }

  private persistQueue(): void {
    try {
      this.storage.set(STORAGE_EVENT_QUEUE, JSON.stringify(this.eventQueue));
    } catch {
      // Non-critical
    }
  }

  private loadQueueFromStorage(): void {
    try {
      const raw = this.storage.get(STORAGE_EVENT_QUEUE);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (Array.isArray(parsed)) {
          this.eventQueue = parsed as QueuedEvent[];
        }
      }
    } catch {
      // Corrupt storage — start fresh
      this.eventQueue = [];
    }
  }
}

// ─── Utilities ───────────────────────────────────────────────────────────────

function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}
