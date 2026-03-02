package com.cubeage.sdk

import android.content.Context

/**
 * Configuration for the Cubeage SDK.
 *
 * @param backendUrl  Base URL of the Cubeage backend (default: https://cubeage.com)
 * @param gameId      Your game's unique ID (required)
 * @param context     Application context — injected automatically by CubeageSDK.initialize()
 * @param appVersion  Your app version string (optional, sent during init)
 * @param sdkVersion  SDK version string (set automatically)
 * @param debug       Enable verbose logging (default: false)
 */
data class CubeageConfig(
    val backendUrl: String = "https://cubeage.com",
    val gameId: Int,
    val context: Context? = null,
    val appVersion: String? = null,
    val sdkVersion: String = "1.0.0",
    val debug: Boolean = false
)
