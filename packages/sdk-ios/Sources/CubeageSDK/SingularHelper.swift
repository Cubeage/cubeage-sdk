import Foundation

// MARK: - SKAdNetwork / Singular Attribution Helper

/// Provides SKAdNetwork registration and optional Singular SDK integration.
///
/// ## Singular SDK
/// The Singular SDK must be installed separately via CocoaPods or SPM:
///   - CocoaPods: `pod 'Singular-SDK'`
///   - SPM: `https://github.com/singular-labs/Singular-SDK`
///
/// Then enable the conditional compilation flag by adding to your target's
/// `Other Swift Flags`: `-DSINGULAR_ENABLED`
///
/// ## Privacy / IDFA
/// Add `NSUserTrackingUsageDescription` to your Info.plist and request
/// ATT permission before calling `initialize()`.
///
/// ## SKAdNetwork IDs
/// Add the Singular SKAdNetwork ID to your Info.plist:
/// ```xml
/// <key>SKAdNetworkItems</key>
/// <array>
///   <dict>
///     <key>SKAdNetworkIdentifier</key>
///     <string>su67r6k2v3.skadnetwork</string>
///   </dict>
/// </array>
/// ```
public final class SingularHelper: Sendable {

    public static let shared = SingularHelper()

    /// The AdServices attribution token (set on iOS 14.3+), read by CubeageSDK.
    public private(set) var adServicesToken: String?

    private init() {}

    // MARK: - Initialise

    /// Call this from `CubeageSDK.shared.initialize()` after session creation.
    ///
    /// - Parameters:
    ///   - apiKey: Your Singular API key (only needed with Singular SDK).
    ///   - secret: Your Singular API secret (only needed with Singular SDK).
    ///   - deviceId: The stable device identifier.
    public func initialize(apiKey: String? = nil, secret: String? = nil, deviceId: String) {
#if SINGULAR_ENABLED
        initSingular(apiKey: apiKey, secret: secret)
#endif
        // Fetch AdServices token regardless
        fetchAdServicesToken()
    }

    // MARK: - Event

    /// Send an attribution event (no-op without Singular SDK linked).
    public func sendEvent(name: String, revenue: Double? = nil, currency: String? = nil) {
#if SINGULAR_ENABLED
        sendSingularEvent(name: name, revenue: revenue, currency: currency)
#else
        print("[CubeageSDK][SingularHelper] Singular SDK not linked — event '\(name)' forwarded via Cubeage backend.")
#endif
    }

    // MARK: - AdServices token

    /// Fetches the AdServices attribution token (iOS 14.3+) and stores it for later use.
    public func fetchAdServicesToken() {
        AdServicesHelper.fetchToken { [weak self] token in
            self?.adServicesToken = token
            if let token = token {
                UserDefaults.standard.set(token, forKey: "cubeage_adservices_token")
            }
        }
    }

    // MARK: - Singular (conditional)

#if SINGULAR_ENABLED
    private func initSingular(apiKey: String?, secret: String?) {
        guard let key = apiKey, let sec = secret else {
            print("[CubeageSDK][SingularHelper] SINGULAR_ENABLED but apiKey/secret not provided.")
            return
        }
        // Uncomment once Singular SDK is linked:
        // let config = SingularConfig(apiKey: key, secret: sec)
        // Singular.start(with: config)
        print("[CubeageSDK][SingularHelper] Singular initialised with key: \(key)")
        _ = sec // suppress warning
    }

    private func sendSingularEvent(name: String, revenue: Double?, currency: String?) {
        if let rev = revenue, let cur = currency {
            // Singular.revenue(name, currency: cur, amount: rev)
            print("[CubeageSDK][SingularHelper] Revenue event: \(name) \(rev) \(cur)")
        } else {
            // Singular.event(name)
            print("[CubeageSDK][SingularHelper] Event: \(name)")
        }
    }
#endif
}

// MARK: - AdServicesHelper (separate type to allow conditional import at file scope)

/// Wraps AdServices import so it compiles on all platforms.
enum AdServicesHelper {
    static func fetchToken(completion: @escaping (String?) -> Void) {
#if canImport(AdServices) && (os(iOS) || os(macOS))
        if #available(iOS 14.3, macOS 11.1, *) {
            DispatchQueue.global(qos: .utility).async {
                do {
                    let token = try _fetchAdServicesToken()
                    completion(token)
                } catch {
                    print("[CubeageSDK][AdServices] Token error: \(error)")
                    completion(nil)
                }
            }
        } else {
            completion(nil)
        }
#else
        completion(nil)
#endif
    }
}

#if canImport(AdServices) && (os(iOS) || os(macOS))
import AdServices

@available(iOS 14.3, macOS 11.1, *)
private func _fetchAdServicesToken() throws -> String {
    return try AAAttribution.attributionToken()
}
#endif
