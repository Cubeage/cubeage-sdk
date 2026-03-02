/// Persistent offline event queue backed by shared_preferences.
library;

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

/// A FIFO queue of [SdkEvent]s that survives app restarts.
///
/// Events are serialised as JSON and stored in [SharedPreferences] under the
/// key `cubeage_event_queue`.
class EventQueue {
  static const String _prefKey = 'cubeage_event_queue';

  final List<SdkEvent> _events = [];

  /// Current number of queued events.
  int get length => _events.length;

  /// Returns `true` when the queue has no events.
  bool get isEmpty => _events.isEmpty;

  /// Adds [event] to the end of the queue and immediately persists it.
  Future<void> add(SdkEvent event) async {
    _events.add(event);
    await _persist();
  }

  /// Returns (and removes) up to [count] events from the front.
  List<SdkEvent> take(int count) {
    final batch = _events.take(count).toList();
    _events.removeRange(0, batch.length);
    return batch;
  }

  /// Puts [events] back at the **front** of the queue (used after a failed
  /// flush attempt).
  Future<void> prepend(List<SdkEvent> events) async {
    _events.insertAll(0, events);
    await _persist();
  }

  /// Persists the current queue state to [SharedPreferences].
  Future<void> persist() => _persist();

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_events.map((e) => e.toJson()).toList());
    await prefs.setString(_prefKey, encoded);
  }

  /// Loads persisted events from [SharedPreferences].
  static Future<EventQueue> load() async {
    final queue = EventQueue();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        for (final item in list) {
          queue._events.add(SdkEvent.fromJson(item as Map<String, dynamic>));
        }
      } catch (_) {
        // Corrupt data — start fresh.
        await prefs.remove(_prefKey);
      }
    }
    return queue;
  }
}
