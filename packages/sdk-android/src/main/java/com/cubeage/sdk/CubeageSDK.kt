package com.cubeage.sdk

import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.util.Log
import com.cubeage.sdk.models.IAPResult
import com.cubeage.sdk.models.PlayerInfo
import kotlinx.coroutines.*
import kotlinx.serialization.json.*

/**
 * Cubeage SDK — Kotlin Android SDK
 *
 * Server-heavy architecture: all game logic runs on the Cubeage Platform backend.
 * This client handles HTTP communication, offline event queuing, GAID collection,
 * and Google Play IAP validation forwarding.
 *
 * ## Quick start
 * ```kotlin
 * // In Application.onCreate():
 * CubeageSDK.initialize(this, CubeageConfig(gameId = 1))
 *
 * // After init:
 * lifecycleScope.launch {
 *     val player = CubeageSDK.getInstance().init()
 * }
 *
 * // Track events anywhere:
 * CubeageSDK.getInstance().track("level_start", mapOf("level" to 1))
 * ```
 */
class CubeageSDK private constructor(private val config: CubeageConfig) {

    companion object {
        private const val TAG = "CubeageSDK"
        private const val PREF_NAME = "cubeage_sdk"
        private const val KEY_DEVICE_ID = "cubeage_device_id"
        private const val PLATFORM = "android"
        private const val FLUSH_INTERVAL_MS = 5_000L
        private const val CONFIG_CACHE_TTL_MS = 5 * 60 * 1_000L // 5 minutes

        @Volatile
        private var instance: CubeageSDK? = null

        /**
         * Initialize the SDK. Call once in Application.onCreate().
         * Subsequent calls with a different config are ignored — call destroy() first to reset.
         */
        fun initialize(context: Context, config: CubeageConfig): CubeageSDK {
            return instance ?: synchronized(this) {
                instance ?: CubeageSDK(
                    config.copy(context = context.applicationContext)
                ).also { instance = it }
            }
        }

        /**
         * Get the current SDK instance.
         * @throws IllegalStateException if initialize() has not been called
         */
        fun getInstance(): CubeageSDK =
            instance ?: throw IllegalStateException("CubeageSDK.initialize() must be called first")
    }

    // ---- Internal state ----

    private val ctx: Context = requireNotNull(config.context) { "Context must not be null" }
    private val prefs: SharedPreferences = ctx.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE)
    private val http = HttpClient(config.backendUrl, config.debug)
    private val eventQueue = EventQueue(ctx)

    /** Coroutine scope tied to process lifecycle (not Activity/Fragment). */
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    @Volatile
    private var sessionId: String? = null

    private val deviceId: String by lazy { getOrCreateDeviceId() }

    // Remote config cache
    @Volatile
    private var cachedConfig: Map<String, Any>? = null

    @Volatile
    private var configCachedAt: Long = 0L

    init {
        startFlushTimer()
        if (config.debug) Log.d(TAG, "SDK initialized — gameId=${config.gameId}, deviceId=$deviceId")
    }

    // =============================
    // Public API
    // =============================

    /**
     * Initialize a session with the Cubeage server.
     * Call this early in your app lifecycle (e.g., after login or app start).
     *
     * @return [PlayerInfo] containing the server-assigned sessionId
     */
    suspend fun init(): PlayerInfo {
        val body = buildMap<String, Any?> {
            put("gameId", config.gameId)
            put("platform", PLATFORM)
            put("deviceId", deviceId)
            put("deviceModel", "${Build.MANUFACTURER} ${Build.MODEL}")
            put("osVersion", Build.VERSION.RELEASE)
            config.appVersion?.let { put("appVersion", it) }
            put("sdkVersion", config.sdkVersion)
        }

        val response = http.post("/sdk/auth/init", body)
        val jsonObj = Json.parseToJsonElement(response).jsonObject

        val sId = jsonObj["sessionId"]?.jsonPrimitive?.content
            ?: throw CubeageException("Missing sessionId in init response")
        val createdAt = jsonObj["createdAt"]?.jsonPrimitive?.content ?: ""

        sessionId = sId
        if (config.debug) Log.d(TAG, "Session started: $sId")

        return PlayerInfo(sessionId = sId, createdAt = createdAt)
    }

    /**
     * Track an event. Events are queued locally and flushed every 5 seconds
     * or immediately when the queue reaches 20 events.
     *
     * Thread-safe; can be called from any thread.
     */
    fun track(name: String, properties: Map<String, Any>? = null) {
        val shouldFlushNow = eventQueue.enqueue(name, properties)
        if (config.debug) Log.d(TAG, "Tracked: $name (queue=${eventQueue.size()})")
        if (shouldFlushNow) {
            scope.launch { flush() }
        }
    }

    /**
     * Flush all queued events to the server immediately.
     * Events that fail to send are re-queued at the front.
     */
    suspend fun flush() {
        val sid = sessionId
        if (sid == null) {
            if (config.debug) Log.d(TAG, "flush() skipped — no sessionId yet")
            return
        }

        val events = eventQueue.drain()
        if (events.isEmpty()) return

        if (config.debug) Log.d(TAG, "Flushing ${events.size} events")

        val eventList = events.map { e ->
            buildMap<String, Any?> {
                put("name", e.name)
                put("timestamp", e.timestamp)
                e.properties?.takeIf { it.isNotEmpty() }?.let { put("properties", it) }
            }
        }

        val body = mapOf<String, Any?>(
            "sessionId" to sid,
            "gameId" to config.gameId,
            "platform" to PLATFORM,
            "events" to eventList
        )

        try {
            http.post("/sdk/events", body)
            if (config.debug) Log.d(TAG, "Flushed ${events.size} events successfully")
        } catch (e: Exception) {
            Log.w(TAG, "Flush failed — re-queuing ${events.size} events: ${e.message}")
            eventQueue.prepend(events)
        }
    }

    /**
     * Validate an in-app purchase with the Cubeage server.
     * Call this after a successful Google Play purchase.
     *
     * @param productId     The product/SKU ID
     * @param purchaseToken The purchase token from Google Play
     * @param transactionId The order ID from Google Play
     * @return [IAPResult] with validation status
     */
    suspend fun validateIAP(
        productId: String,
        purchaseToken: String,
        transactionId: String
    ): IAPResult {
        val body = buildMap<String, Any?> {
            put("platform", PLATFORM)
            put("productId", productId)
            put("transactionId", transactionId)
            put("receipt", purchaseToken)
            put("gameId", config.gameId)
        }

        val response = http.post("/sdk/iap/validate", body)
        val json = Json { ignoreUnknownKeys = true }
        return json.decodeFromString(response)
    }

    /**
     * Track an attribution event. Automatically collects GAID (if available)
     * and forwards it to the Cubeage server for Singular S2S attribution.
     *
     * @param eventName  Attribution event name (e.g., "install", "purchase")
     * @param revenue    Optional revenue amount
     * @param currency   Optional currency code (e.g., "USD")
     */
    suspend fun trackAttribution(
        eventName: String,
        revenue: Double? = null,
        currency: String? = null
    ) {
        // Collect GAID for Singular attribution (gracefully skipped if unavailable)
        val gaid = SingularHelper.getAdvertisingId(ctx)

        val body = buildMap<String, Any?> {
            put("gameId", config.gameId)
            put("platform", PLATFORM)
            put("deviceId", deviceId)
            gaid?.let { put("singularDeviceId", it) }
            put("eventName", eventName)
            revenue?.let { put("revenue", it) }
            currency?.let { put("currency", it) }
        }

        http.post("/sdk/attribution", body)
        if (config.debug) Log.d(TAG, "Attribution tracked: $eventName (gaid=${gaid?.take(8)}...)")
    }

    /**
     * Fetch remote configuration from the server.
     * Results are cached for 5 minutes.
     *
     * @return Config map (keys and values are server-defined)
     */
    suspend fun getConfig(): Map<String, Any> {
        val now = System.currentTimeMillis()
        val cached = cachedConfig
        if (cached != null && (now - configCachedAt) < CONFIG_CACHE_TTL_MS) {
            if (config.debug) Log.d(TAG, "Returning cached config")
            return cached
        }

        val response = http.get(
            "/sdk/config",
            mapOf("gameId" to config.gameId.toString(), "platform" to PLATFORM)
        )

        val json = Json { ignoreUnknownKeys = true; isLenient = true }
        val jsonObj = json.parseToJsonElement(response).jsonObject
        val configObj = jsonObj["config"]?.jsonObject ?: jsonObj

        val result = configObj.toMap().mapValues { (_, v) ->
            when {
                v is JsonPrimitive && v.isString -> v.content
                v is JsonPrimitive -> v.content.toDoubleOrNull() ?: v.content.toBooleanStrictOrNull() ?: v.content
                else -> v.toString()
            }
        }

        cachedConfig = result
        configCachedAt = now
        if (config.debug) Log.d(TAG, "Config loaded: ${result.keys}")
        return result
    }

    /**
     * Get the device ID (UUID, persisted in SharedPreferences).
     */
    fun getDeviceId(): String = deviceId

    /**
     * Get the current session ID (null if init() has not been called).
     */
    fun getSessionId(): String? = sessionId

    /**
     * Clean up: cancel the flush timer and any pending coroutines.
     * After destroy(), you must call initialize() again before using the SDK.
     */
    fun destroy() {
        scope.cancel()
        instance = null
        if (config.debug) Log.d(TAG, "SDK destroyed")
    }

    // =============================
    // Private helpers
    // =============================

    private fun getOrCreateDeviceId(): String {
        val existing = prefs.getString(KEY_DEVICE_ID, null)
        if (existing != null) return existing

        val newId = java.util.UUID.randomUUID().toString()
        prefs.edit().putString(KEY_DEVICE_ID, newId).apply()
        return newId
    }

    private fun startFlushTimer() {
        scope.launch {
            while (isActive) {
                delay(FLUSH_INTERVAL_MS)
                try {
                    flush()
                } catch (e: Exception) {
                    Log.w(TAG, "Periodic flush error: ${e.message}")
                }
            }
        }
    }
}
