# Cubeage Unity SDK

Thin HTTP client for the Cubeage Platform. All game logic runs server-side; the SDK handles:

- **Session initialisation** (device fingerprinting, server-assigned session ID)
- **Analytics event tracking** with local queue + auto-flush
- **IAP receipt validation** (server-side)
- **Attribution forwarding** (Singular SKAdNetwork on iOS)
- **IronSource ad mediation** (rewarded video + interstitials)
- **Remote config** fetching

---

## Requirements

| Requirement | Version |
|---|---|
| Unity | 2021.3 LTS or newer |
| .NET target | Standard 2.1+ |

---

## Installation

### 1. Copy files

Copy both scripts into your project:

```
Assets/
  Plugins/
    Cubeage/
      CubeageSDK.cs
      CubeageSDKInitializer.cs
```

### 2. Create a persistent GameObject

1. In your **bootstrap / loading scene**, create an empty GameObject named `CubeageSDK`.
2. Add the **CubeageSDK** component to it.
3. Add the **CubeageSDKInitializer** component to the same GameObject.

The `DontDestroyOnLoad` flag is set automatically — the object persists across scenes.

### 3. Configure in the Inspector

| Field | Description | Default |
|---|---|---|
| `Backend Url` | Cubeage API base URL | `https://api.cubeage.com` |
| `Game Id` | Your game's numeric ID (required) | `0` |
| `App Version` | Semver string for your build | `1.0.0` |
| `Flush Interval Seconds` | How often to auto-flush events | `5` |
| `Max Queue Size` | Flush immediately when queue hits this | `20` |
| `Debug Mode` | Logs verbose output to Console | `false` |

---

## Usage

### Track events

```csharp
// Simple event
CubeageSDK.Instance.Track("level_complete");

// Event with properties
CubeageSDK.Instance.Track("item_purchased", new Dictionary<string, object>
{
    { "itemId",   "sword_001" },
    { "quantity", 1           },
    { "price",    4.99f       }
});
```

### Validate IAP (after Unity IAP purchase)

```csharp
using UnityEngine.Purchasing;

public void OnPurchaseComplete(Product product)
{
    StartCoroutine(CubeageSDK.Instance.ValidateIAP(
        product.definition.id,
        product.transactionID,
        product.receipt,
        valid =>
        {
            if (valid)
                Debug.Log("Purchase verified!");
            else
                Debug.LogWarning("Purchase invalid — withhold reward.");
        }
    ));
}
```

### Attribution tracking

```csharp
// Track install attribution (call once on first launch)
StartCoroutine(CubeageSDK.Instance.TrackAttribution(
    eventName:       "install",
    singularDeviceId: null,   // supply Singular device ID if available
    revenue:          null,
    currency:         null
));

// Track revenue event
StartCoroutine(CubeageSDK.Instance.TrackAttribution(
    eventName: "purchase",
    revenue:   4.99f,
    currency:  "USD"
));
```

### Remote config

```csharp
StartCoroutine(CubeageSDK.Instance.GetConfig(config =>
{
    if (config != null && config.TryGetValue("show_banner", out object val))
    {
        bool showBanner = (bool)val;
    }
}));
```

---

## Optional: IronSource Ads

### Prerequisites

1. Install the **IronSource Unity SDK** via UPM or the LevelPlay plugin.
2. In **Project Settings → Player → Other Settings → Scripting Define Symbols**, add:
   ```
   CUBEAGE_IRONSOURCE
   ```

### Initialise & show ads

```csharp
// Call after CubeageSDK is initialized
CubeageSDK.Instance.InitAds("your_ironsource_app_key");

// Rewarded video
CubeageSDK.Instance.LoadRewarded();
if (CubeageSDK.Instance.IsRewardedReady())
    CubeageSDK.Instance.ShowRewarded("MainMenu");  // or null for default placement

// Interstitial
CubeageSDK.Instance.LoadInterstitial();
if (CubeageSDK.Instance.IsInterstitialReady())
    CubeageSDK.Instance.ShowInterstitial();
```

> **Server-side rewards:** Rewards are granted via IronSource S2S callbacks to your
> backend. The SDK tracks the `ad_rewarded_completed` analytics event automatically.

---

## Optional: Singular iOS (SKAdNetwork)

### Prerequisites

1. Install the **Singular Unity SDK** (download from [singular.net](https://singular.net)).
2. In **Project Settings → Player → Other Settings → Scripting Define Symbols**, add:
   ```
   CUBEAGE_SINGULAR
   ```
   (The SDK also requires `UNITY_IOS` which is set automatically for iOS builds.)

### Initialise

```csharp
#if UNITY_IOS
CubeageSDK.Instance.InitSingular("YOUR_SINGULAR_API_KEY", "YOUR_SINGULAR_SECRET");
#endif
```

---

## Architecture notes

This SDK is intentionally **thin**. No game logic runs on the client:

```
Game ──────► CubeageSDK (HTTP) ──────► Cubeage Platform (all logic)
                   │
                   ├── IronSource (ad render)
                   ├── Unity IAP (purchase flow only)
                   └── Singular iOS (SKAdNetwork ping)
```

The server handles: reward validation, economy, leaderboards, A/B testing, fraud detection.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| `SDK init failed` | Check `backendUrl` and `gameId` in Inspector |
| Events not appearing | Enable `debugMode`; check network logs |
| IronSource symbols missing | Add `CUBEAGE_IRONSOURCE` to Scripting Define Symbols |
| Singular not compiling | Ensure Singular SDK is imported AND `CUBEAGE_SINGULAR` is defined |
| IAP always invalid | Ensure receipt is raw JSON from `Product.receipt`, not base-64 |
