// CubeageSDK.cs
// Cubeage Unity SDK - Thin HTTP client for Cubeage Platform
// Architecture: Server-heavy. All game logic lives on the server.
// Client responsibilities: HTTP calls, IronSource ads, Unity IAP, Singular iOS SKAdNetwork.
//
// Optional integrations (define in Project Settings → Player → Scripting Define Symbols):
//   CUBEAGE_IRONSOURCE  - IronSource Unity SDK (install via UPM first)
//   CUBEAGE_SINGULAR    - Singular Unity SDK (iOS only, install manually first)

using System;
using System.Collections;
using System.Collections.Generic;
using System.Text;
using UnityEngine;
using UnityEngine.Networking;

public class CubeageSDK : MonoBehaviour
{
    // ─── Singleton ────────────────────────────────────────────────────────────
    public static CubeageSDK Instance { get; private set; }

    // ─── Inspector fields ─────────────────────────────────────────────────────
    [Header("Required")]
    public string backendUrl = "https://api.cubeage.com";
    public int gameId;

    [Header("Optional")]
    public string appVersion = "1.0.0";
    public float flushIntervalSeconds = 5f;
    public int maxQueueSize = 20;
    public bool debugMode = false;

    // ─── Private state ────────────────────────────────────────────────────────
    private string _deviceId;
    private string _sessionId;
    private string _platform;
    private readonly List<EventData> _eventQueue = new List<EventData>();
    private bool _initialized = false;
    private Coroutine _flushCoroutine;

    private const string SDKVersion = "1.0.0";
    private const string QueuePrefsKey = "cubeage_event_queue";

    // ─── Internal types ───────────────────────────────────────────────────────
    [Serializable]
    private class EventData
    {
        public string name;
        public string propertiesJson;
        public long timestamp;
    }

    [Serializable]
    private class EventDataList
    {
        public List<EventData> events = new List<EventData>();
    }

    // ─── Lifecycle ────────────────────────────────────────────────────────────

    void Awake()
    {
        if (Instance != null && Instance != this)
        {
            Destroy(gameObject);
            return;
        }
        Instance = this;
        DontDestroyOnLoad(gameObject);

        _platform = GetPlatform();
        _deviceId = GetOrCreateDeviceId();

        LoadQueueFromPrefs();
    }

    void OnApplicationPause(bool paused)
    {
        if (paused) SaveQueueToPrefs();
    }

    void OnApplicationQuit()
    {
        SaveQueueToPrefs();
    }

    // ─── Initialization ───────────────────────────────────────────────────────

    /// <summary>
    /// Initialize the SDK. Call once from your bootstrap scene.
    /// Calls POST /sdk/auth/init and starts the event flush coroutine.
    /// </summary>
    public IEnumerator InitAsync(Action<bool> callback = null)
    {
        if (_initialized)
        {
            Log("SDK already initialized.");
            callback?.Invoke(true);
            yield break;
        }

        var payload = new Dictionary<string, object>
        {
            { "gameId",       gameId },
            { "platform",     _platform },
            { "deviceId",     _deviceId },
            { "deviceModel",  SystemInfo.deviceModel },
            { "osVersion",    SystemInfo.operatingSystem },
            { "appVersion",   appVersion },
            { "sdkVersion",   SDKVersion }
        };

        var json = DictToJson(payload);
        bool success = false;

        yield return PostJson("/sdk/auth/init", json, (responseText, ok) =>
        {
            if (ok)
            {
                _sessionId = ExtractStringField(responseText, "sessionId");
                _initialized = true;
                success = true;
                Log("SDK initialized. sessionId=" + _sessionId);
            }
            else
            {
                LogError("SDK init failed: " + responseText);
            }
        });

        if (_initialized)
        {
            _flushCoroutine = StartCoroutine(FlushCoroutine());
        }

        callback?.Invoke(success);
    }

    // ─── Event Tracking ───────────────────────────────────────────────────────

    /// <summary>
    /// Queue an analytics event. Flushed automatically every flushIntervalSeconds
    /// or when the queue reaches maxQueueSize.
    /// </summary>
    public void Track(string eventName, Dictionary<string, object> properties = null)
    {
        if (string.IsNullOrEmpty(eventName))
        {
            LogError("Track: eventName cannot be empty.");
            return;
        }

        var ev = new EventData
        {
            name          = eventName,
            propertiesJson = properties != null ? DictToJson(properties) : null,
            timestamp     = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds()
        };

        lock (_eventQueue)
        {
            _eventQueue.Add(ev);
            Log("Queued event: " + eventName + " (queue size: " + _eventQueue.Count + ")");

            if (_eventQueue.Count >= maxQueueSize)
            {
                StartCoroutine(FlushEvents());
            }
        }
    }

    // ─── Flush Coroutines ─────────────────────────────────────────────────────

    /// <summary>
    /// Runs in the background and flushes the event queue periodically.
    /// </summary>
    public IEnumerator FlushCoroutine()
    {
        while (true)
        {
            yield return new WaitForSeconds(flushIntervalSeconds);
            if (_eventQueue.Count > 0)
                yield return FlushEvents();
        }
    }

    /// <summary>
    /// Sends all queued events to POST /sdk/events. Retries up to 3 times on failure.
    /// </summary>
    public IEnumerator FlushEvents()
    {
        if (!_initialized || _eventQueue.Count == 0) yield break;

        List<EventData> batch;
        lock (_eventQueue)
        {
            batch = new List<EventData>(_eventQueue);
            _eventQueue.Clear();
        }

        // Build events JSON array
        var eventsJson = new StringBuilder("[");
        for (int i = 0; i < batch.Count; i++)
        {
            var ev = batch[i];
            eventsJson.Append("{");
            eventsJson.Append("\"name\":" + JsonString(ev.name));
            if (!string.IsNullOrEmpty(ev.propertiesJson))
                eventsJson.Append(",\"properties\":" + ev.propertiesJson);
            eventsJson.Append(",\"timestamp\":" + ev.timestamp);
            eventsJson.Append("}");
            if (i < batch.Count - 1) eventsJson.Append(",");
        }
        eventsJson.Append("]");

        var payload = "{\"sessionId\":" + JsonString(_sessionId) +
                      ",\"gameId\":" + gameId +
                      ",\"platform\":" + JsonString(_platform) +
                      ",\"events\":" + eventsJson + "}";

        bool flushed = false;
        for (int attempt = 1; attempt <= 3 && !flushed; attempt++)
        {
            yield return PostJson("/sdk/events", payload, (responseText, ok) =>
            {
                if (ok)
                {
                    flushed = true;
                    Log("Flushed " + batch.Count + " event(s).");
                }
                else
                {
                    LogError("Flush attempt " + attempt + " failed: " + responseText);
                }
            });

            if (!flushed && attempt < 3)
                yield return new WaitForSeconds(1f * attempt); // exponential back-off
        }

        if (!flushed)
        {
            // Re-queue events that failed to send
            lock (_eventQueue)
            {
                batch.AddRange(_eventQueue);
                _eventQueue.Clear();
                _eventQueue.AddRange(batch);
            }
            LogError("Flush failed after 3 attempts. Events re-queued.");
        }
    }

    // ─── IAP Validation ───────────────────────────────────────────────────────

    /// <summary>
    /// Validate an in-app purchase receipt with the Cubeage server.
    /// </summary>
    public IEnumerator ValidateIAP(
        string productId,
        string transactionId,
        string receipt,
        Action<bool> callback)
    {
        var payload = "{\"gameId\":" + gameId +
                      ",\"platform\":" + JsonString(_platform) +
                      ",\"productId\":" + JsonString(productId) +
                      ",\"transactionId\":" + JsonString(transactionId) +
                      ",\"receipt\":" + JsonString(receipt) + "}";

        yield return PostJson("/sdk/iap/validate", payload, (responseText, ok) =>
        {
            if (ok)
            {
                bool valid = ExtractBoolField(responseText, "valid");
                Log("IAP validation result: valid=" + valid + ", productId=" + productId);
                callback?.Invoke(valid);
            }
            else
            {
                LogError("IAP validation failed: " + responseText);
                callback?.Invoke(false);
            }
        });
    }

    // ─── Attribution ──────────────────────────────────────────────────────────

    /// <summary>
    /// Forward an attribution event (e.g. install, first_open) to the Cubeage server.
    /// </summary>
    public IEnumerator TrackAttribution(
        string eventName,
        string singularDeviceId = null,
        float? revenue = null,
        string currency = null)
    {
        var sb = new StringBuilder("{");
        sb.Append("\"gameId\":" + gameId);
        sb.Append(",\"platform\":" + JsonString(_platform));
        sb.Append(",\"deviceId\":" + JsonString(_deviceId));
        sb.Append(",\"eventName\":" + JsonString(eventName));

        if (!string.IsNullOrEmpty(singularDeviceId))
            sb.Append(",\"singularDeviceId\":" + JsonString(singularDeviceId));
        if (revenue.HasValue)
            sb.Append(",\"revenue\":" + revenue.Value.ToString(System.Globalization.CultureInfo.InvariantCulture));
        if (!string.IsNullOrEmpty(currency))
            sb.Append(",\"currency\":" + JsonString(currency));

        sb.Append("}");

        yield return PostJson("/sdk/attribution", sb.ToString(), (responseText, ok) =>
        {
            if (ok)
                Log("Attribution forwarded: " + eventName);
            else
                LogError("Attribution failed: " + responseText);
        });
    }

    // ─── Remote Config ────────────────────────────────────────────────────────

    /// <summary>
    /// Fetch remote config from GET /sdk/config.
    /// Returns a flat Dictionary of config values, or null on failure.
    /// </summary>
    public IEnumerator GetConfig(Action<Dictionary<string, object>> callback)
    {
        var url = backendUrl.TrimEnd('/') + "/sdk/config?gameId=" + gameId + "&platform=" + _platform;
        var request = UnityWebRequest.Get(url);
        request.SetRequestHeader("Accept", "application/json");

        yield return request.SendWebRequest();

        if (request.result == UnityWebRequest.Result.Success)
        {
            var config = ParseFlatDict(request.downloadHandler.text, "config");
            Log("Config loaded: " + request.downloadHandler.text);
            callback?.Invoke(config);
        }
        else
        {
            LogError("GetConfig failed: " + request.error);
            callback?.Invoke(null);
        }
    }

    // ─── Platform Detection ───────────────────────────────────────────────────

    private string GetPlatform()
    {
#if UNITY_IOS
        return "ios";
#elif UNITY_ANDROID
        return "android";
#elif UNITY_PS5
        return "playstation";
#elif UNITY_SWITCH
        return "switch";
#elif UNITY_GAMECORE_XBOXONE || UNITY_GAMECORE_SCARLETT
        return "xbox";
#else
        return "windows"; // Steam/PC default
#endif
    }

    // ─── Device ID ────────────────────────────────────────────────────────────

    private string GetOrCreateDeviceId()
    {
        const string key = "cubeage_device_id";
        var id = PlayerPrefs.GetString(key, "");
        if (string.IsNullOrEmpty(id))
        {
            id = Guid.NewGuid().ToString();
            PlayerPrefs.SetString(key, id);
            PlayerPrefs.Save();
        }
        return id;
    }

    // ─── Queue Persistence ────────────────────────────────────────────────────

    private void SaveQueueToPrefs()
    {
        try
        {
            lock (_eventQueue)
            {
                if (_eventQueue.Count == 0)
                {
                    PlayerPrefs.DeleteKey(QueuePrefsKey);
                    PlayerPrefs.Save();
                    return;
                }

                var wrapper = new EventDataList();
                wrapper.events.AddRange(_eventQueue);
                var json = JsonUtility.ToJson(wrapper);
                PlayerPrefs.SetString(QueuePrefsKey, json);
                PlayerPrefs.Save();
                Log("Saved " + _eventQueue.Count + " queued event(s) to PlayerPrefs.");
            }
        }
        catch (Exception ex)
        {
            LogError("SaveQueueToPrefs failed: " + ex.Message);
        }
    }

    private void LoadQueueFromPrefs()
    {
        try
        {
            var json = PlayerPrefs.GetString(QueuePrefsKey, "");
            if (string.IsNullOrEmpty(json)) return;

            var wrapper = JsonUtility.FromJson<EventDataList>(json);
            if (wrapper?.events != null && wrapper.events.Count > 0)
            {
                lock (_eventQueue)
                {
                    _eventQueue.AddRange(wrapper.events);
                }
                Log("Restored " + wrapper.events.Count + " queued event(s) from PlayerPrefs.");
            }
            PlayerPrefs.DeleteKey(QueuePrefsKey);
        }
        catch (Exception ex)
        {
            LogError("LoadQueueFromPrefs failed: " + ex.Message);
        }
    }

    // ─── HTTP Helpers ─────────────────────────────────────────────────────────

    private IEnumerator PostJson(string endpoint, string jsonBody, Action<string, bool> callback)
    {
        var url = backendUrl.TrimEnd('/') + endpoint;
        var request = new UnityWebRequest(url, "POST");
        var bodyRaw = Encoding.UTF8.GetBytes(jsonBody);
        request.uploadHandler   = new UploadHandlerRaw(bodyRaw);
        request.downloadHandler = new DownloadHandlerBuffer();
        request.SetRequestHeader("Content-Type", "application/json");
        request.SetRequestHeader("Accept",       "application/json");

        yield return request.SendWebRequest();

        bool success = request.result == UnityWebRequest.Result.Success;
        callback?.Invoke(success ? request.downloadHandler.text : request.error, success);
    }

    // ─── JSON Utilities (zero external dependencies) ──────────────────────────

    private static string DictToJson(Dictionary<string, object> dict)
    {
        if (dict == null) return "{}";
        var sb = new StringBuilder("{");
        bool first = true;
        foreach (var kv in dict)
        {
            if (!first) sb.Append(",");
            first = false;
            sb.Append(JsonString(kv.Key));
            sb.Append(":");
            sb.Append(JsonValue(kv.Value));
        }
        sb.Append("}");
        return sb.ToString();
    }

    private static string JsonValue(object value)
    {
        if (value == null)    return "null";
        if (value is bool b)  return b ? "true" : "false";
        if (value is int i)   return i.ToString();
        if (value is long l)  return l.ToString();
        if (value is float f) return f.ToString(System.Globalization.CultureInfo.InvariantCulture);
        if (value is double d) return d.ToString(System.Globalization.CultureInfo.InvariantCulture);
        return JsonString(value.ToString());
    }

    private static string JsonString(string s)
    {
        if (s == null) return "null";
        return "\"" + s
            .Replace("\\", "\\\\")
            .Replace("\"", "\\\"")
            .Replace("\n",  "\\n")
            .Replace("\r",  "\\r")
            .Replace("\t",  "\\t")
            + "\"";
    }

    private static string ExtractStringField(string json, string field)
    {
        var marker = "\"" + field + "\":\"";
        var idx = json.IndexOf(marker, StringComparison.Ordinal);
        if (idx < 0) return null;
        var start = idx + marker.Length;
        var end   = json.IndexOf('"', start);
        if (end < 0) return null;
        return json.Substring(start, end - start);
    }

    private static bool ExtractBoolField(string json, string field)
    {
        var marker = "\"" + field + "\":";
        var idx  = json.IndexOf(marker, StringComparison.Ordinal);
        if (idx < 0) return false;
        var rest = json.Substring(idx + marker.Length).TrimStart();
        return rest.StartsWith("true", StringComparison.OrdinalIgnoreCase);
    }

    private static Dictionary<string, object> ParseFlatDict(string json, string key)
    {
        var result = new Dictionary<string, object>();
        if (string.IsNullOrEmpty(json)) return result;

        var marker   = "\"" + key + "\":{";
        var startIdx = json.IndexOf(marker, StringComparison.Ordinal);
        string target = startIdx >= 0
            ? json.Substring(startIdx + marker.Length - 1)
            : json;

        int pos   = target.IndexOf('{') + 1;
        int depth = 1;
        while (pos < target.Length && depth > 0)
        {
            while (pos < target.Length && char.IsWhiteSpace(target[pos])) pos++;
            if (pos >= target.Length) break;
            if (target[pos] == '}') { depth--; break; }
            if (target[pos] != '"') { pos++; continue; }

            int keyEnd = target.IndexOf('"', pos + 1);
            if (keyEnd < 0) break;
            string k = target.Substring(pos + 1, keyEnd - pos - 1);
            pos = keyEnd + 1;
            while (pos < target.Length && target[pos] != ':') pos++;
            pos++;
            while (pos < target.Length && char.IsWhiteSpace(target[pos])) pos++;
            if (pos >= target.Length) break;

            if (target[pos] == '"')
            {
                int valEnd = target.IndexOf('"', pos + 1);
                while (valEnd > 0 && target[valEnd - 1] == '\\')
                    valEnd = target.IndexOf('"', valEnd + 1);
                if (valEnd < 0) break;
                result[k] = target.Substring(pos + 1, valEnd - pos - 1);
                pos = valEnd + 1;
            }
            else
            {
                int valEnd = pos;
                while (valEnd < target.Length && target[valEnd] != ',' && target[valEnd] != '}') valEnd++;
                var raw = target.Substring(pos, valEnd - pos).Trim();
                if      (raw == "true")  result[k] = true;
                else if (raw == "false") result[k] = false;
                else if (raw == "null")  result[k] = null;
                else if (long.TryParse(raw, out long lv)) result[k] = lv;
                else if (double.TryParse(raw,
                             System.Globalization.NumberStyles.Float,
                             System.Globalization.CultureInfo.InvariantCulture,
                             out double dv)) result[k] = dv;
                else result[k] = raw;
                pos = valEnd;
            }
            while (pos < target.Length && (target[pos] == ',' || char.IsWhiteSpace(target[pos]))) pos++;
        }
        return result;
    }

    // ─── Logging ──────────────────────────────────────────────────────────────

    private void Log(string msg)
    {
        if (debugMode) Debug.Log("[CubeageSDK] " + msg);
    }

    private void LogError(string msg) => Debug.LogError("[CubeageSDK] " + msg);

    // ─── IronSource Integration ───────────────────────────────────────────────
    // Requires: CUBEAGE_IRONSOURCE scripting define + IronSource Unity SDK via UPM
    // Add CUBEAGE_IRONSOURCE in: Project Settings → Player → Other Settings →
    //   Scripting Define Symbols

#if CUBEAGE_IRONSOURCE

    /// <summary>Initialize IronSource mediation SDK.</summary>
    public void InitAds(string appKey)
    {
        IronSource.Agent.init(appKey);
        IronSource.Agent.validateIntegration();
        IronSourceRewardedVideoEvents.onAdRewardedByPlacementEvent += OnRewardedAdCompleted;
        Log("IronSource initialized with appKey=" + appKey);
    }

    private void OnRewardedAdCompleted(IronSourcePlacement placement, IronSourceAdInfo adInfo)
    {
        // Reward is granted SERVER-SIDE via IronSource S2S callback.
        // We only track the analytics event here.
        Track("ad_rewarded_completed", new Dictionary<string, object>
        {
            { "placement",    placement.getPlacementName() },
            { "rewardName",   placement.getRewardName()    },
            { "rewardAmount", placement.getRewardAmount()  }
        });
    }

    public void LoadRewarded() => IronSource.Agent.loadRewardedVideo();
    public bool IsRewardedReady() => IronSource.Agent.isRewardedVideoAvailable();

    public void ShowRewarded(string placementId = null)
    {
        if (placementId != null)
            IronSource.Agent.showRewardedVideo(placementId);
        else
            IronSource.Agent.showRewardedVideo();
    }

    public void LoadInterstitial() => IronSource.Agent.loadInterstitial();
    public bool IsInterstitialReady() => IronSource.Agent.isInterstitialReady();

    public void ShowInterstitial(string placementId = null)
    {
        if (placementId != null)
            IronSource.Agent.showInterstitial(placementId);
        else
            IronSource.Agent.showInterstitial();
    }

#endif // CUBEAGE_IRONSOURCE

    // ─── Singular iOS Integration ─────────────────────────────────────────────
    // Requires: UNITY_IOS + CUBEAGE_SINGULAR defines + Singular Unity SDK installed
    // Add CUBEAGE_SINGULAR in: Project Settings → Player → Other Settings →
    //   Scripting Define Symbols

#if UNITY_IOS && CUBEAGE_SINGULAR

    /// <summary>Initialize Singular SDK for iOS SKAdNetwork attribution.</summary>
    public void InitSingular(string apiKey, string secret)
    {
        SingularConfig config = new SingularConfig(apiKey, secret);
        SingularSDK.Init(config);
        Log("Singular SDK initialized.");
    }

#endif // UNITY_IOS && CUBEAGE_SINGULAR
}
