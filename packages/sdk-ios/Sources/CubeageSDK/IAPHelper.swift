#if canImport(StoreKit)
import StoreKit
import Foundation

// MARK: - IAPError

public enum IAPError: Error, LocalizedError {
    case productNotFound(String)
    case purchaseFailed(String)
    case userCancelled
    case pending
    case unknown

    public var errorDescription: String? {
        switch self {
        case .productNotFound(let id): return "Product not found: \(id)"
        case .purchaseFailed(let reason): return "Purchase failed: \(reason)"
        case .userCancelled: return "User cancelled the purchase"
        case .pending: return "Purchase is pending"
        case .unknown: return "Unknown IAP error"
        }
    }
}

// MARK: - IAPHelper

/// StoreKit 2 helper for purchasing products and extracting JWS receipts.
/// After a successful purchase, call `CubeageSDK.shared.validateIAP(...)` with the receipt.
@available(iOS 15.0, macOS 12.0, tvOS 15.0, watchOS 8.0, *)
public final class IAPHelper {

    /// Shared instance (convenience)
    public static let shared = IAPHelper()

    private init() {}

    // MARK: - Purchase

    /// Initiates a purchase for the given product ID.
    /// - Returns: The verified `Transaction`, or `nil` if already purchased / deferred.
    /// - Throws: `IAPError` on failure or cancellation.
    @MainActor
    public func purchaseProduct(_ productId: String) async throws -> Transaction? {
        // 1. Fetch product
        let products = try await Product.products(for: [productId])
        guard let product = products.first else {
            throw IAPError.productNotFound(productId)
        }

        // 2. Purchase
        let result = try await product.purchase()

        switch result {
        case .success(let verification):
            switch verification {
            case .verified(let transaction):
                // Caller should call validateIAP then transaction.finish()
                return transaction
            case .unverified(_, let error):
                throw IAPError.purchaseFailed(error.localizedDescription)
            }
        case .userCancelled:
            throw IAPError.userCancelled
        case .pending:
            throw IAPError.pending
        @unknown default:
            throw IAPError.unknown
        }
    }

    // MARK: - Current Entitlements

    /// Returns all currently-verified entitlement transactions.
    @MainActor
    public func currentEntitlements() async -> [Transaction] {
        var txns: [Transaction] = []
        for await result in Transaction.currentEntitlements {
            if case .verified(let txn) = result {
                txns.append(txn)
            }
        }
        return txns
    }

    // MARK: - Receipt (JWS)

    /// Extracts the base64-encoded JWS token from a `Transaction` (StoreKit 2 receipt).
    /// Pass this as `receiptData` to `CubeageSDK.shared.validateIAP(...)`.
    public func receiptData(from transaction: Transaction) -> Data {
        // The jwsRepresentation is the JWS receipt string; encode to UTF8 bytes → base64
        return Data(transaction.jwsRepresentation.utf8)
    }
}

#endif // canImport(StoreKit)
