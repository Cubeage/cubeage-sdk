import Foundation

// MARK: - PlayerInfo

/// Returned after successful SDK initialization
public struct PlayerInfo: Codable, Sendable {
    public let sessionId: String
    public let deviceId: String
    public let createdAt: String
}

// MARK: - IAPResult

/// Returned after IAP validation
public struct IAPResult: Codable, Sendable {
    public let valid: Bool
    public let transactionId: String
    public let productId: String
}

// MARK: - AdEventType

/// Attribution/ad event types
public enum AdEventType: String, Codable, Sendable {
    case install = "install"
    case levelUp = "level_up"
    case purchase = "purchase"
    case adImpression = "ad_impression"
    case adClick = "ad_click"
    case custom = "custom"
}

// MARK: - QueuedEvent

/// An event that has been queued for batch delivery
public struct QueuedEvent: Codable, Sendable {
    public let name: String
    public let properties: [String: AnyCodable]?
    public let timestamp: String

    public init(name: String, properties: [String: Any]? = nil, timestamp: Date = Date()) {
        self.name = name
        self.properties = properties?.mapValues { AnyCodable($0) }
        self.timestamp = ISO8601DateFormatter().string(from: timestamp)
    }
}

// MARK: - AnyCodable

/// Type-erased Codable wrapper for arbitrary JSON values
public struct AnyCodable: Codable, Sendable {
    public let value: Any

    public init(_ value: Any) {
        self.value = value
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            value = NSNull()
        } else if let v = try? container.decode(Bool.self) {
            value = v
        } else if let v = try? container.decode(Int.self) {
            value = v
        } else if let v = try? container.decode(Double.self) {
            value = v
        } else if let v = try? container.decode(String.self) {
            value = v
        } else if let v = try? container.decode([AnyCodable].self) {
            value = v.map { $0.value }
        } else if let v = try? container.decode([String: AnyCodable].self) {
            value = v.mapValues { $0.value }
        } else {
            value = NSNull()
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case let v as Bool:          try container.encode(v)
        case let v as Int:           try container.encode(v)
        case let v as Double:        try container.encode(v)
        case let v as String:        try container.encode(v)
        case let v as [Any]:         try container.encode(v.map { AnyCodable($0) })
        case let v as [String: Any]: try container.encode(v.mapValues { AnyCodable($0) })
        default:                     try container.encodeNil()
        }
    }
}

// MARK: - Internal API Request/Response models

struct AuthInitRequest: Encodable {
    let gameId: Int
    let platform: String
    let deviceId: String
    let deviceModel: String?
    let osVersion: String?
    let appVersion: String?
    let sdkVersion: String
}

struct AuthInitResponse: Decodable {
    let sessionId: String
    let createdAt: String
}

struct EventsRequest: Encodable {
    let sessionId: String
    let gameId: Int
    let platform: String
    let events: [EventPayload]
}

struct EventPayload: Encodable {
    let name: String
    let properties: [String: AnyCodable]?
    let timestamp: String?
}

struct EventsResponse: Decodable {
    let received: Bool
}

struct IAPValidateRequest: Encodable {
    let platform: String
    let productId: String
    let transactionId: String
    let receipt: String
    let gameId: Int?
}

struct AttributionRequest: Encodable {
    let gameId: Int
    let platform: String
    let deviceId: String
    let singularDeviceId: String?
    let eventName: String
    let revenue: Double?
    let currency: String?
}

struct AttributionResponse: Decodable {
    let forwarded: Bool
}

struct ConfigResponse: Decodable {
    let config: [String: AnyCodable]
}
