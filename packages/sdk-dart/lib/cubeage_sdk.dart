/// Cubeage SDK for Flutter/Dart.
///
/// A thin HTTP client that connects your Flutter game to the Cubeage backend.
/// All game logic runs server-side; this package handles:
///
/// - Device identity persistence
/// - Offline event queuing with automatic retry
/// - In-app purchase validation
/// - Attribution tracking
/// - Remote configuration
///
/// ## Quick start
/// ```dart
/// import 'package:cubeage_sdk/cubeage_sdk.dart';
///
/// await CubeageSDK.initialize(
///   CubeageConfig(backendUrl: 'https://cubeage.com', gameId: 1),
/// );
///
/// final player = await CubeageSDK.instance.init();
/// CubeageSDK.instance.track('level_start', properties: {'level': 1});
/// ```
library cubeage_sdk;

export 'src/cubeage_config.dart';
export 'src/cubeage_sdk.dart';
export 'src/event_queue.dart';
export 'src/http_client.dart' show HttpException;
export 'src/models.dart';
