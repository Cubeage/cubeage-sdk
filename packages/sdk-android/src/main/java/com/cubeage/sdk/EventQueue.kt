package com.cubeage.sdk

import android.content.Context
import android.content.SharedPreferences
import android.util.Log
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

/**
 * Offline-capable event queue backed by SharedPreferences.
 * Events are persisted across app restarts and flushed in batches.
 */
internal class EventQueue(context: Context) {
    private val TAG = "CubeageSDK"
    private val PREF_NAME = "cubeage_sdk"
    private val KEY_QUEUE = "cubeage_event_queue"
    private val MAX_QUEUE_SIZE = 20

    private val prefs: SharedPreferences =
        context.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE)

    private val json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = false
    }

    @Serializable
    data class QueuedEvent(
        val name: String,
        val properties: Map<String, String>? = null,
        val timestamp: Long = System.currentTimeMillis()
    )

    /**
     * Add an event to the queue. Returns true if the queue hit MAX_QUEUE_SIZE (should flush now).
     */
    @Synchronized
    fun enqueue(name: String, properties: Map<String, Any>? = null): Boolean {
        val event = QueuedEvent(
            name = name,
            properties = properties?.mapValues { it.value.toString() },
            timestamp = System.currentTimeMillis()
        )
        val current = load().toMutableList()
        current.add(event)
        save(current)
        return current.size >= MAX_QUEUE_SIZE
    }

    /**
     * Drain all events from the queue (atomically).
     */
    @Synchronized
    fun drain(): List<QueuedEvent> {
        val events = load()
        save(emptyList())
        return events
    }

    /**
     * Re-add events to the front of the queue (on flush failure).
     */
    @Synchronized
    fun prepend(events: List<QueuedEvent>) {
        val current = load().toMutableList()
        val merged = events + current
        // Cap at 2 * MAX to avoid unbounded growth during extended outages
        save(merged.take(MAX_QUEUE_SIZE * 2))
    }

    /**
     * Current queue size.
     */
    @Synchronized
    fun size(): Int = load().size

    // ---- private helpers ----

    private fun load(): List<QueuedEvent> {
        val raw = prefs.getString(KEY_QUEUE, null) ?: return emptyList()
        return try {
            json.decodeFromString<List<QueuedEvent>>(raw)
        } catch (e: Exception) {
            Log.w(TAG, "Failed to parse event queue: ${e.message}")
            emptyList()
        }
    }

    private fun save(events: List<QueuedEvent>) {
        prefs.edit().putString(KEY_QUEUE, json.encodeToString(events)).apply()
    }
}
