/// Main CubeageSDK singleton.
library;

import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'cubeage_config.dart';
import 'event_queue.dart';
import 'http_client.dart';
import 'models.dart';

// Conditional import: on web, dart:io is unavailable, so we fall back to the stub.
import 'platform_stub.dart'
    if (dart.library.io) 'platform_native.dart' as platform_detector;

/// The Cubeage SDK — a thin HTTP client that delegates all game logic to the
/// Cubeage backend.
///
/// ## Usage
/// ```dart
/// await CubeageSDK.initialize(
///   CubeageConfig(backendUrl: 'https://cubeage.com', gameId: 1),
/// );
///
/// final player = await CubeageSDK.instance.init();
/// CubeageSDK.instance.track('level_start', properties: {'level': 1});
/// ```
class CubeageSDK {
  // -------------------------------------------------------------------------
  // Singleton
  // -------------------------------------------------------------------------

  static CubeageSDK? _instance;

  /// Returns the initialised SDK instance.
  ///
  /// Throws [StateError] if [initialize] has not been called yet.
  static CubeageSDK get instance =>
      _instance ??
      (throw StateError(
          'CubeageSDK is not initialised. Call CubeageSDK.initialize() first.'));

  // -------------------------------------------------------------------------
  // Fields
  // -------------------------------------------------------------------------

  /// SDK version reported to the server.
  static const String sdkVersion = '0.1.0';

  final CubeageConfig config;
  final CubeageHttpClient _http;

  String? _sessionId;
  late String _deviceId;
  late String _platform;
  late EventQueue _queue;

  Timer? _flushTimer;

  Map<String, dynamic>? _configCache;
  DateTime? _configCachedAt;

  bool _flushing = false;

  // -------------------------------------------------------------------------
  // Constructor (private)
  // -------------------------------------------------------------------------

  CubeageSDK._(this.config)
      : _http = CubeageHttpClient(baseUrl: config.backendUrl);

  // -------------------------------------------------------------------------
  // Initialisation
  // -------------------------------------------------------------------------

  /// Creates and initialises the SDK singleton.
  ///
  /// Loads the persisted device ID and event queue, then returns the ready
  /// instance. Safe to call multiple times — subsequent calls reset the
  /// singleton.
  static Future<CubeageSDK> initialize(CubeageConfig config) async {
    final sdk = CubeageSDK._(config);
    _instance = sdk;
    await sdk._loadDeviceId();
    await sdk._loadQueue();
    sdk._platform = platform_detector.detectPlatform();
    sdk._startFlushTimer();
    return sdk;
  }

  // -------------------------------------------------------------------------
  // Public API
  // -------------------------------------------------------------------------

  /// Authenticates the device/player with the Cubeage backend.
  ///
  /// Returns a [PlayerInfo] containing the session ID. Must be called before
  /// using [track], [validateIAP], or [trackAttribution].
  Future<PlayerInfo> init({
    String? deviceModel,
    String? osVersion,
  }) async {
    final body = <String, dynamic>{
      'gameId': config.gameId,
      'platform': _platform,
      'deviceId': _deviceId,
      if (deviceModel != null) 'deviceModel': deviceModel,
      if (osVersion != null) 'osVersion': osVersion,
      if (config.appVersion != null) 'appVersion': config.appVersion,
      'sdkVersion': sdkVersion,
    };

    final response = await _http.post('/sdk/auth/init', body);
    final player = PlayerInfo.fromJson(response);
    _sessionId = player.sessionId;
    return player;
  }

  /// Enqueues an event to be sent to the server.
  ///
  /// Events are batched and flushed on a [CubeageConfig.flushInterval] timer,
  /// or immediately when the queue reaches [CubeageConfig.maxQueueSize].
  void track(String name, {Map<String, dynamic>? properties}) {
    _queue.add(SdkEvent(name: name, properties: properties));
    if (_queue.length >= config.maxQueueSize) {
      flush();
    }
  }

  /// Sends all queued events to the server.
  ///
  /// Automatically retried up to 3 times with exponential back-off.  On
  /// final failure, events are returned to the front of the queue so they
  /// are not lost.
  Future<void> flush() async {
    if (_flushing || _queue.isEmpty || _sessionId == null) return;
    _flushing = true;

    try {
      const batchSize = 50;
      while (!_queue.isEmpty) {
        final batch = _queue.take(batchSize);
        try {
          await _http.post('/sdk/events', {
            'sessionId': _sessionId,
            'gameId': config.gameId,
            'platform': _platform,
            'events': batch.map((e) => e.toJson()).toList(),
          });
          // Success — persist the trimmed queue.
          await _queue.persist();
        } catch (_) {
          // Put events back and abort — will retry on next flush cycle.
          await _queue.prepend(batch);
          break;
        }
      }
    } finally {
      _flushing = false;
    }
  }

  /// Validates an in-app purchase receipt with the Cubeage server.
  Future<IAPResult> validateIAP({
    required String productId,
    required String transactionId,
    required String receipt,
  }) async {
    final response = await _http.post('/sdk/iap/validate', {
      'platform': _platform,
      'productId': productId,
      'transactionId': transactionId,
      'receipt': receipt,
      'gameId': config.gameId,
    });
    return IAPResult.fromJson(response);
  }

  /// Tracks an attribution event (e.g. install, revenue) via the Cubeage
  /// attribution relay.
  Future<void> trackAttribution({
    required String eventName,
    String? singularDeviceId,
    double? revenue,
    String? currency,
  }) async {
    await _http.post('/sdk/attribution', {
      'gameId': config.gameId,
      'platform': _platform,
      'deviceId': _deviceId,
      'eventName': eventName,
      if (singularDeviceId != null) 'singularDeviceId': singularDeviceId,
      if (revenue != null) 'revenue': revenue,
      if (currency != null) 'currency': currency,
    });
  }

  /// Fetches remote configuration for this game / platform combination.
  ///
  /// Results are cached for [CubeageConfig.configCacheTtl].
  Future<Map<String, dynamic>> getConfig() async {
    final now = DateTime.now();
    if (_configCache != null &&
        _configCachedAt != null &&
        now.difference(_configCachedAt!) < config.configCacheTtl) {
      return _configCache!;
    }

    final response = await _http.get('/sdk/config', queryParams: {
      'gameId': '${config.gameId}',
      'platform': _platform,
    });

    _configCache = response['config'] as Map<String, dynamic>? ?? response;
    _configCachedAt = now;
    return _configCache!;
  }

  /// Flushes any remaining events and releases resources.
  ///
  /// After calling [destroy] the singleton is cleared and [initialize] must
  /// be called again before using the SDK.
  Future<void> destroy() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    await flush();
    _http.close();
    _instance = null;
  }

  // -------------------------------------------------------------------------
  // Internal helpers
  // -------------------------------------------------------------------------

  void _startFlushTimer() {
    _flushTimer?.cancel();
    _flushTimer = Timer.periodic(config.flushInterval, (_) => flush());
  }

  Future<void> _loadDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    _deviceId = prefs.getString('cubeage_device_id') ?? const Uuid().v4();
    await prefs.setString('cubeage_device_id', _deviceId);
  }

  Future<void> _loadQueue() async {
    _queue = await EventQueue.load();
  }
}
