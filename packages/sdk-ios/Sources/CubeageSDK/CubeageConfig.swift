import Foundation

/// Configuration for the Cubeage SDK.
/// Pass this to `CubeageSDK.shared.configure(_:)` before calling `initialize()`.
public struct CubeageConfig: Sendable {
    /// Base URL of the Cubeage backend (e.g. "https://cubeage.com")
    public let backendUrl: String

    /// Your game's numeric ID (assigned by Cubeage Platform)
    public let gameId: Int

    /// Platform identifier sent to the server. Defaults to "ios".
    public let platform: String

    /// SDK version reported to the server.
    public let sdkVersion: String

    /// Max events held in the queue before an immediate flush is triggered.
    public let maxQueueSize: Int

    /// Interval between automatic queue flushes, in seconds.
    public let flushIntervalSeconds: UInt64

    /// Number of retry attempts for failed network requests.
    public let maxRetries: Int

    /// Remote config cache TTL in seconds (default 300 = 5 min).
    public let configCacheTTL: TimeInterval

    public init(
        backendUrl: String = "https://cubeage.com",
        gameId: Int,
        platform: String = "ios",
        sdkVersion: String = "1.0.0",
        maxQueueSize: Int = 20,
        flushIntervalSeconds: UInt64 = 5,
        maxRetries: Int = 3,
        configCacheTTL: TimeInterval = 300
    ) {
        self.backendUrl = backendUrl
        self.gameId = gameId
        self.platform = platform
        self.sdkVersion = sdkVersion
        self.maxQueueSize = maxQueueSize
        self.flushIntervalSeconds = flushIntervalSeconds
        self.maxRetries = maxRetries
        self.configCacheTTL = configCacheTTL
    }
}
