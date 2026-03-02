import Foundation
#if canImport(UIKit)
import UIKit
#endif

// MARK: - CubeageSDK

/// Main entry point for the Cubeage iOS SDK.
///
/// ## Quick Start
/// ```swift
/// // 1. Configure (AppDelegate / App.init)
/// CubeageSDK.shared.configure(CubeageConfig(backendUrl: "https://cubeage.com", gameId: 1))
///
/// // 2. Initialize
/// let player = try await CubeageSDK.shared.initialize()
///
/// // 3. Track events
/// CubeageSDK.shared.track("level_complete", properties: ["level": 5])
///
/// // 4. IAP (after StoreKit purchase)
/// let result = try await CubeageSDK.shared.validateIAP(productId:transactionId:receiptData:)
/// ```
@MainActor
public final class CubeageSDK {

    // MARK: - Singleton

    public static let shared = CubeageSDK()

    // MARK: - Private state

    private var config: CubeageConfig?
    private var networkClient: NetworkClient?

    private var sessionId: String?
    private(set) var deviceId: String = ""

    private var persistedQueue: EventQueue = EventQueue()
    private var memoryQueue: [QueuedEvent] = []

    private var flushTask: Task<Void, Never>?
    private var configCache: (data: [String: Any], timestamp: Date)?

    private static let deviceIdKey = "cubeage_device_id"
    private static let sdkVersion = "1.0.0"

    // MARK: - Init

    private init() {}

    // MARK: - Public API

    /// Configure the SDK. Call this before `initialize()`.
    public func configure(_ config: CubeageConfig) {
        self.config = config
        self.networkClient = NetworkClient(baseURL: config.backendUrl, maxRetries: config.maxRetries)
        self.deviceId = resolveDeviceId()

        // Merge any previously-persisted events into memory queue
        memoryQueue = persistedQueue.load()
    }

    /// Initialise a session with the Cubeage backend.
    /// - Returns: `PlayerInfo` containing sessionId, deviceId, and createdAt.
    @discardableResult
    public func initialize() async throws -> PlayerInfo {
        guard let config = config, let client = networkClient else {
            throw SDKError.notConfigured
        }

        let body = AuthInitRequest(
            gameId: config.gameId,
            platform: config.platform,
            deviceId: deviceId,
            deviceModel: deviceModel(),
            osVersion: osVersion(),
            appVersion: appVersion(),
            sdkVersion: config.sdkVersion
        )

        let response: AuthInitResponse = try await client.post("/sdk/auth/init", body: body)
        sessionId = response.sessionId

        // Start the periodic flush loop
        startFlushLoop(intervalSeconds: config.flushIntervalSeconds)

        // Kick off attribution (non-blocking)
        Task { await fetchAndForwardAttribution() }

        return PlayerInfo(
            sessionId: response.sessionId,
            deviceId: deviceId,
            createdAt: response.createdAt
        )
    }

    /// Track a named event. Events are queued and sent in batches.
    /// - Parameters:
    ///   - name: Event name (e.g. "level_complete", "purchase")
    ///   - properties: Optional dictionary of event properties
    public func track(_ name: String, properties: [String: Any]? = nil) {
        let event = QueuedEvent(name: name, properties: properties)
        memoryQueue.append(event)
        persistedQueue.save(memoryQueue)

        // Immediate flush if we hit the max queue size
        if let config = config, memoryQueue.count >= config.maxQueueSize {
            Task { await flush() }
        }
    }

    /// Flush queued events to the server immediately.
    public func flush() async {
        guard let config = config, let client = networkClient, let sid = sessionId else {
            return
        }
        guard !memoryQueue.isEmpty else { return }

        // Drain the queue
        let batch = memoryQueue
        memoryQueue = []
        persistedQueue.clear()

        let payloads = batch.map { e in
            EventPayload(
                name: e.name,
                properties: e.properties,
                timestamp: e.timestamp
            )
        }
        let body = EventsRequest(
            sessionId: sid,
            gameId: config.gameId,
            platform: config.platform,
            events: payloads
        )

        do {
            let _: EventsResponse = try await client.post("/sdk/events", body: body)
        } catch {
            // On failure: prepend batch back to the queue
            print("[CubeageSDK] Flush failed, re-queuing \(batch.count) events: \(error)")
            memoryQueue.insert(contentsOf: batch, at: 0)
            persistedQueue.save(memoryQueue)
        }
    }

    /// Validate an IAP purchase receipt with the Cubeage backend.
    /// - Parameters:
    ///   - productId: The StoreKit product identifier
    ///   - transactionId: The StoreKit transaction identifier
    ///   - receiptData: The JWS receipt data (from `IAPHelper.receiptData(from:)`)
    /// - Returns: `IAPResult` indicating validity
    public func validateIAP(productId: String, transactionId: String, receiptData: Data) async throws -> IAPResult {
        guard let config = config, let client = networkClient else {
            throw SDKError.notConfigured
        }

        let receiptBase64 = receiptData.base64EncodedString()
        let body = IAPValidateRequest(
            platform: config.platform,
            productId: productId,
            transactionId: transactionId,
            receipt: receiptBase64,
            gameId: config.gameId
        )

        return try await client.post("/sdk/iap/validate", body: body)
    }

    /// Track an attribution event (e.g. install, purchase) via Cubeage backend.
    public func trackAttribution(eventName: String, revenue: Double? = nil, currency: String? = nil) async {
        guard let config = config, let client = networkClient else { return }

        let singular = SingularHelper.shared
        let body = AttributionRequest(
            gameId: config.gameId,
            platform: config.platform,
            deviceId: deviceId,
            singularDeviceId: singular.adServicesToken,
            eventName: eventName,
            revenue: revenue,
            currency: currency
        )

        do {
            let _: AttributionResponse = try await client.post("/sdk/attribution", body: body)
        } catch {
            print("[CubeageSDK] Attribution failed: \(error)")
        }

        // Also forward to Singular SDK if enabled
        singular.sendEvent(name: eventName, revenue: revenue, currency: currency)
    }

    /// Fetch remote config from the Cubeage backend, with 5-minute caching.
    public func getConfig() async -> [String: Any] {
        let cacheTTL = config?.configCacheTTL ?? 300

        // Return cached if still fresh
        if let cache = configCache, Date().timeIntervalSince(cache.timestamp) < cacheTTL {
            return cache.data
        }

        guard let config = config, let client = networkClient else {
            return [:]
        }

        do {
            let response: ConfigResponse = try await client.get(
                "/sdk/config",
                params: ["gameId": String(config.gameId), "platform": config.platform]
            )
            let dict = response.config.mapValues { $0.value }
            configCache = (data: dict, timestamp: Date())
            return dict
        } catch {
            print("[CubeageSDK] getConfig failed: \(error)")
            return configCache?.data ?? [:]
        }
    }

    /// Stop background tasks and persist any queued events.
    public func destroy() {
        flushTask?.cancel()
        flushTask = nil
        persistedQueue.save(memoryQueue)
    }

    // MARK: - Private helpers

    private func startFlushLoop(intervalSeconds: UInt64) {
        flushTask?.cancel()
        flushTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: intervalSeconds * 1_000_000_000)
                guard !Task.isCancelled else { break }
                await self?.flush()
            }
        }
    }

    private func fetchAndForwardAttribution() async {
        // Wait briefly for AdServices token to be fetched
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await trackAttribution(eventName: "install")
    }

    // MARK: - Device ID (UserDefaults + Keychain)

    private func resolveDeviceId() -> String {
        // 1. Try Keychain first (survives reinstall)
        if let keychain = KeychainHelper.read(key: Self.deviceIdKey) {
            UserDefaults.standard.set(keychain, forKey: Self.deviceIdKey)
            return keychain
        }

        // 2. Try UserDefaults
        if let stored = UserDefaults.standard.string(forKey: Self.deviceIdKey) {
            KeychainHelper.write(key: Self.deviceIdKey, value: stored)
            return stored
        }

        // 3. Generate new UUID
        let newId = UUID().uuidString
        UserDefaults.standard.set(newId, forKey: Self.deviceIdKey)
        KeychainHelper.write(key: Self.deviceIdKey, value: newId)
        return newId
    }

    // MARK: - Device info

    private func deviceModel() -> String? {
#if canImport(UIKit)
        return UIDevice.current.model
#else
        return "Mac"
#endif
    }

    private func osVersion() -> String? {
#if canImport(UIKit)
        return UIDevice.current.systemVersion
#else
        return ProcessInfo.processInfo.operatingSystemVersionString
#endif
    }

    private func appVersion() -> String? {
        return Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
    }
}

// MARK: - SDKError

public enum SDKError: Error, LocalizedError {
    case notConfigured
    case sessionNotInitialized

    public var errorDescription: String? {
        switch self {
        case .notConfigured: return "CubeageSDK is not configured. Call configure(_:) first."
        case .sessionNotInitialized: return "CubeageSDK session not initialized. Call initialize() first."
        }
    }
}

// MARK: - KeychainHelper

private enum KeychainHelper {
    static func read(key: String) -> String? {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrAccount: key,
            kSecAttrService: "com.cubeage.sdk",
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func write(key: String, value: String) {
        guard let data = value.data(using: .utf8) else { return }
        // Delete existing entry first
        let deleteQuery: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrAccount: key,
            kSecAttrService: "com.cubeage.sdk"
        ]
        SecItemDelete(deleteQuery as CFDictionary)

        let addQuery: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrAccount: key,
            kSecAttrService: "com.cubeage.sdk",
            kSecValueData: data,
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        SecItemAdd(addQuery as CFDictionary, nil)
    }
}
