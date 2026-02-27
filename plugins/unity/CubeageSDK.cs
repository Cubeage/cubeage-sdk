// CubeageSDK.cs — Cubeage Platform SDK Unity Plugin (placeholder)
// Full implementation coming soon.
// See README.md for integration instructions.

using System;
using System.Text;
using System.Threading.Tasks;
using UnityEngine;
using UnityEngine.Networking;

namespace Cubeage
{
    public enum Platform { IOS, Android, Web, Steam, Xbox, PlayStation }
    public enum CubeageEnvironment { Development, Production }

    [Serializable]
    public class CubeageConfig
    {
        public string GameId;
        public Platform Platform;
        public CubeageEnvironment Environment;
        public string BackendUrl = "https://api.cubeage.com";
    }

    [Serializable]
    public class PlayerInfo
    {
        public string PlayerId;
        public string DeviceId;
        public string SessionId;
    }

    [Serializable]
    public class CubeageEvent
    {
        public string Name;
        public string PropertiesJson; // serialised key-value pairs
        public long Timestamp;
    }

    [Serializable]
    public class IAPReceipt
    {
        public string ProductId;
        public string TransactionId;
        public string Receipt;
        public string Platform;
    }

    /// <summary>
    /// Main entry point for the Cubeage Platform SDK in Unity.
    /// </summary>
    public class CubeageSDK
    {
        private readonly CubeageConfig _config;
        private PlayerInfo _player;

        public CubeageSDK(CubeageConfig config)
        {
            _config = config ?? throw new ArgumentNullException(nameof(config));
        }

        public async Task Init(PlayerInfo player)
        {
            _player = player;
            await Track(new CubeageEvent { Name = "session_start", Timestamp = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds() });
        }

        public async Task Track(CubeageEvent evt)
        {
            await Post("/sdk/events", JsonUtility.ToJson(evt));
        }

        public async Task ReportAttribution(string singularDeviceId = null, string installReferrer = null, string campaign = null)
        {
            var payload = $"{{\"singularDeviceId\":\"{singularDeviceId}\",\"installReferrer\":\"{installReferrer}\",\"campaign\":\"{campaign}\"}}";
            await Post("/sdk/attribution", payload);
        }

        private async Task Post(string path, string json)
        {
            var url = _config.BackendUrl.TrimEnd('/') + path;
            var bytes = Encoding.UTF8.GetBytes(json);
            using var req = new UnityWebRequest(url, "POST")
            {
                uploadHandler = new UploadHandlerRaw(bytes),
                downloadHandler = new DownloadHandlerBuffer()
            };
            req.SetRequestHeader("Content-Type", "application/json");
            var op = req.SendWebRequest();
            while (!op.isDone) await Task.Yield();
            if (req.result != UnityWebRequest.Result.Success)
                throw new Exception($"Cubeage SDK error: {req.responseCode}");
        }
    }
}
