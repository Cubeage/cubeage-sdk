package com.cubeage.sdk

import android.util.Log
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.util.concurrent.TimeUnit

/**
 * OkHttp-based HTTP client with retry and exponential backoff.
 */
internal class HttpClient(
    private val baseUrl: String,
    private val debug: Boolean = false
) {
    private val TAG = "CubeageSDK"
    private val JSON_MEDIA_TYPE = "application/json; charset=utf-8".toMediaType()
    private val MAX_RETRIES = 3

    private val client = OkHttpClient.Builder()
        .connectTimeout(10, TimeUnit.SECONDS)
        .readTimeout(10, TimeUnit.SECONDS)
        .writeTimeout(10, TimeUnit.SECONDS)
        .build()

    val json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = false
        isLenient = true
    }

    /**
     * POST a JSON-serializable body to the given path, with retry.
     * @return Response body string
     * @throws CubeageException on all retries exhausted
     */
    suspend fun post(path: String, body: Map<String, Any?>): String = withContext(Dispatchers.IO) {
        val url = "${baseUrl.trimEnd('/')}$path"
        val jsonBody = serializeMap(body)

        if (debug) Log.d(TAG, "POST $url → $jsonBody")

        var lastException: Exception? = null
        repeat(MAX_RETRIES) { attempt ->
            if (attempt > 0) {
                val backoffMs = (1000L * (1 shl (attempt - 1))) // 1s, 2s, 4s
                delay(backoffMs)
            }
            try {
                val request = Request.Builder()
                    .url(url)
                    .post(jsonBody.toRequestBody(JSON_MEDIA_TYPE))
                    .addHeader("Content-Type", "application/json")
                    .addHeader("X-SDK-Platform", "android")
                    .build()

                val response = client.newCall(request).execute()
                val responseBody = response.body?.string() ?: ""

                if (debug) Log.d(TAG, "POST $url ← ${response.code}: $responseBody")

                if (!response.isSuccessful) {
                    throw CubeageException("HTTP ${response.code}: $responseBody")
                }
                return@withContext responseBody
            } catch (e: CubeageException) {
                lastException = e
                if (debug) Log.w(TAG, "POST $url attempt ${attempt + 1} failed: ${e.message}")
            } catch (e: Exception) {
                lastException = e
                if (debug) Log.w(TAG, "POST $url attempt ${attempt + 1} failed: ${e.message}")
            }
        }
        throw CubeageException("Request failed after $MAX_RETRIES attempts", lastException)
    }

    /**
     * GET with query params, returns response body string.
     */
    suspend fun get(path: String, params: Map<String, String> = emptyMap()): String = withContext(Dispatchers.IO) {
        val queryString = params.entries.joinToString("&") { (k, v) ->
            "${k.urlEncode()}=${v.urlEncode()}"
        }
        val url = "${baseUrl.trimEnd('/')}$path${if (queryString.isNotEmpty()) "?$queryString" else ""}"

        if (debug) Log.d(TAG, "GET $url")

        var lastException: Exception? = null
        repeat(MAX_RETRIES) { attempt ->
            if (attempt > 0) {
                val backoffMs = (1000L * (1 shl (attempt - 1)))
                delay(backoffMs)
            }
            try {
                val request = Request.Builder()
                    .url(url)
                    .get()
                    .addHeader("X-SDK-Platform", "android")
                    .build()

                val response = client.newCall(request).execute()
                val responseBody = response.body?.string() ?: ""

                if (debug) Log.d(TAG, "GET $url ← ${response.code}: $responseBody")

                if (!response.isSuccessful) {
                    throw CubeageException("HTTP ${response.code}: $responseBody")
                }
                return@withContext responseBody
            } catch (e: CubeageException) {
                lastException = e
            } catch (e: Exception) {
                lastException = e
            }
        }
        throw CubeageException("Request failed after $MAX_RETRIES attempts", lastException)
    }

    /**
     * Serialize a Map<String, Any?> to JSON string.
     * Handles nested maps, lists, primitives, and nulls.
     */
    fun serializeMap(map: Map<String, Any?>): String {
        val sb = StringBuilder("{")
        map.entries.forEachIndexed { index, (key, value) ->
            if (index > 0) sb.append(",")
            sb.append("\"${key.jsonEscape()}\":")
            sb.append(serializeValue(value))
        }
        sb.append("}")
        return sb.toString()
    }

    private fun serializeValue(value: Any?): String = when (value) {
        null -> "null"
        is String -> "\"${value.jsonEscape()}\""
        is Number -> value.toString()
        is Boolean -> value.toString()
        is Map<*, *> -> {
            @Suppress("UNCHECKED_CAST")
            serializeMap(value as Map<String, Any?>)
        }
        is List<*> -> {
            val items = value.joinToString(",") { serializeValue(it) }
            "[$items]"
        }
        else -> "\"${value.toString().jsonEscape()}\""
    }

    private fun String.jsonEscape(): String = this
        .replace("\\", "\\\\")
        .replace("\"", "\\\"")
        .replace("\n", "\\n")
        .replace("\r", "\\r")
        .replace("\t", "\\t")

    private fun String.urlEncode(): String = java.net.URLEncoder.encode(this, "UTF-8")
}

class CubeageException(message: String, cause: Throwable? = null) : Exception(message, cause)
