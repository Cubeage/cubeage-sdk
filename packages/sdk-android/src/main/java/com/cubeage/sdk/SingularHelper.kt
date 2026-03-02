package com.cubeage.sdk

import android.content.Context
import android.util.Log
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Helper for collecting Google Advertising ID (GAID) for Singular attribution.
 *
 * Requires optional dependency:
 *   implementation("com.google.android.gms:play-services-ads-identifier:18.1.0")
 *
 * If the dependency is absent at runtime, getAdvertisingId() returns null gracefully.
 */
internal object SingularHelper {
    private const val TAG = "CubeageSDK"

    /**
     * Retrieve the Google Advertising ID (GAID).
     * Returns null if:
     *  - play-services-ads-identifier is not on the classpath
     *  - User has opted out of ad tracking
     *  - Any other error
     */
    suspend fun getAdvertisingId(context: Context): String? = withContext(Dispatchers.IO) {
        try {
            // Reflective access so the dependency is truly optional at compile/runtime
            val clientClass = Class.forName("com.google.android.gms.ads.identifier.AdvertisingIdClient")
            val infoMethod = clientClass.getMethod("getAdvertisingIdInfo", Context::class.java)
            val info = infoMethod.invoke(null, context.applicationContext)

            val isLimitedMethod = info.javaClass.getMethod("isLimitAdTrackingEnabled")
            val limited = isLimitedMethod.invoke(info) as Boolean
            if (limited) {
                Log.d(TAG, "User has opted out of ad tracking — GAID unavailable")
                return@withContext null
            }

            val idMethod = info.javaClass.getMethod("getId")
            idMethod.invoke(info) as? String
        } catch (e: ClassNotFoundException) {
            Log.d(TAG, "play-services-ads-identifier not available — skipping GAID")
            null
        } catch (e: Exception) {
            Log.w(TAG, "Failed to retrieve GAID: ${e.message}")
            null
        }
    }
}
