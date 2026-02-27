# Unity Integration Guide

> See `plugins/unity/README.md` for the latest status.

## Installation

### Via Unity Package Manager

1. Open **Window → Package Manager**
2. Click **+** → **Add package from git URL**
3. Enter:
   ```
   https://github.com/Cubeage/cubeage-sdk.git?path=plugins/unity
   ```

### Manual

Copy `plugins/unity/CubeageSDK.cs` into `Assets/Plugins/CubeageSDK/`.

## Quick Start

```csharp
using Cubeage;
using UnityEngine;

public class GameManager : MonoBehaviour
{
    private CubeageSDK _sdk;

    async void Start()
    {
        _sdk = new CubeageSDK(new CubeageConfig
        {
            GameId    = "my-game",
            Platform  = Platform.Android,
            Environment = CubeageEnvironment.Production,
            BackendUrl  = "https://api.cubeage.com"
        });

        await _sdk.Init(new PlayerInfo
        {
            PlayerId  = AuthManager.UserId,
            DeviceId  = SystemInfo.deviceUniqueIdentifier,
            SessionId = System.Guid.NewGuid().ToString()
        });
    }

    public async void OnLevelComplete(int level)
    {
        await _sdk.Track(new CubeageEvent
        {
            Name = "level_complete",
            PropertiesJson = $"{{\"level\":{level}}}",
            Timestamp = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds()
        });
    }
}
```

## Platform Detection

Set `Platform` in `CubeageConfig` to match your build target:

| Unity Platform | CubeageConfig Platform |
|----------------|----------------------|
| Android        | `Platform.Android`   |
| iOS            | `Platform.IOS`       |
| WebGL          | `Platform.Web`       |
| Steam (PC/Mac) | `Platform.Steam`     |
