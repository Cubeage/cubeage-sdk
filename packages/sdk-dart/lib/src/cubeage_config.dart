/// Configuration for the Cubeage SDK.
library;

/// Holds all configuration needed to initialise [CubeageSDK].
class CubeageConfig {
  /// Base URL of the Cubeage backend (e.g. `https://cubeage.com`).
  final String backendUrl;

  /// Your game's numeric identifier.
  final int gameId;

  /// Optional app version string sent with every request.
  final String? appVersion;

  /// How often the event queue is automatically flushed (default: 30 s).
  final Duration flushInterval;

  /// How long remote config results are cached (default: 5 min).
  final Duration configCacheTtl;

  /// Maximum number of events held in memory before an immediate flush.
  final int maxQueueSize;

  const CubeageConfig({
    required this.backendUrl,
    required this.gameId,
    this.appVersion,
    this.flushInterval = const Duration(seconds: 30),
    this.configCacheTtl = const Duration(minutes: 5),
    this.maxQueueSize = 200,
  });
}
