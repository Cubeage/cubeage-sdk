# Cubeage SDK — Unity Plugin

Unity C# plugin for the Cubeage Platform SDK.

> **Status:** Placeholder — implementation in progress.

## Overview

Native Unity plugin wrapping the Cubeage Platform HTTP API. Works on all Unity-supported platforms: Android, iOS, WebGL, PC, Mac, and consoles.

## Planned Features

- Unity-native C# async/await API
- `CubeageManager` MonoBehaviour for easy scene integration
- Platform-specific IAP bridges (Unity IAP passthrough)
- WebGL-compatible HTTP transport
- Editor tooling for SDK configuration

## Installation

### Via Unity Package Manager (UPM)

1. Open **Window → Package Manager**
2. Click **+** → **Add package from git URL**
3. Enter: `https://github.com/Cubeage/cubeage-sdk.git?path=plugins/unity`

### Manual

Copy `CubeageSDK.cs` into your project's `Assets/Plugins/CubeageSDK/` folder.

## Usage

```csharp
using Cubeage;

public class GameManager : MonoBehaviour
{
    private CubeageSDK _sdk;

    async void Start()
    {
        _sdk = new CubeageSDK(new CubeageConfig
        {
            GameId = "my-game",
            Platform = Platform.Android,
            Environment = CubeageEnvironment.Production,
            BackendUrl = "https://api.cubeage.com"
        });

        await _sdk.Init(new PlayerInfo
        {
            PlayerId = "u123",
            DeviceId = SystemInfo.deviceUniqueIdentifier,
            SessionId = System.Guid.NewGuid().ToString()
        });
    }
}
```
