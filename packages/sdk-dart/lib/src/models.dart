/// Data models for the Cubeage SDK.
library;

/// Information returned after initializing a player session.
class PlayerInfo {
  /// The session ID assigned by the server.
  final String sessionId;

  /// When the session was created (UTC).
  final DateTime createdAt;

  const PlayerInfo({required this.sessionId, required this.createdAt});

  factory PlayerInfo.fromJson(Map<String, dynamic> json) {
    return PlayerInfo(
      sessionId: json['sessionId'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  @override
  String toString() => 'PlayerInfo(sessionId: $sessionId, createdAt: $createdAt)';
}

/// Result of an in-app purchase validation.
class IAPResult {
  /// Whether the purchase is valid.
  final bool valid;

  /// The transaction ID that was validated.
  final String transactionId;

  /// The product ID that was validated.
  final String productId;

  const IAPResult({
    required this.valid,
    required this.transactionId,
    required this.productId,
  });

  factory IAPResult.fromJson(Map<String, dynamic> json) {
    return IAPResult(
      valid: json['valid'] as bool,
      transactionId: json['transactionId'] as String,
      productId: json['productId'] as String,
    );
  }

  @override
  String toString() =>
      'IAPResult(valid: $valid, transactionId: $transactionId, productId: $productId)';
}

/// Types of ad events that can be tracked.
enum AdEventType {
  /// Ad impression recorded.
  impression,

  /// Ad clicked by the user.
  click,

  /// Ad reward granted to the user.
  reward,

  /// Ad was closed by the user.
  close,
}

/// A single tracked event with optional properties.
class SdkEvent {
  /// Event name (e.g. "level_complete", "purchase").
  final String name;

  /// Arbitrary key-value properties attached to the event.
  final Map<String, dynamic>? properties;

  /// When the event occurred (defaults to now if null).
  final DateTime? timestamp;

  const SdkEvent({required this.name, this.properties, this.timestamp});

  Map<String, dynamic> toJson() => {
        'name': name,
        if (properties != null) 'properties': properties,
        'timestamp': (timestamp ?? DateTime.now()).toUtc().toIso8601String(),
      };

  factory SdkEvent.fromJson(Map<String, dynamic> json) {
    return SdkEvent(
      name: json['name'] as String,
      properties: json['properties'] as Map<String, dynamic>?,
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : null,
    );
  }
}
