/** Default Cubeage Platform API base URL (production) */
export const DEFAULT_BACKEND_URL = 'https://api.cubeage.com';

/** SDK version — keep in sync with package.json */
export const SDK_VERSION = '0.1.0';

/** Default request timeout in milliseconds */
export const DEFAULT_TIMEOUT_MS = 10_000;

/** Event name constants */
export const EVENTS = {
  SESSION_START: 'session_start',
  SESSION_END: 'session_end',
  LEVEL_START: 'level_start',
  LEVEL_COMPLETE: 'level_complete',
  LEVEL_FAIL: 'level_fail',
  IAP_INITIATED: 'iap_initiated',
  IAP_COMPLETE: 'iap_complete',
  IAP_FAILED: 'iap_failed',
  AD_SHOWN: 'ad_shown',
  AD_CLICKED: 'ad_clicked',
} as const;
