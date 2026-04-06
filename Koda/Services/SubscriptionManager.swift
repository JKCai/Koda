import Foundation
import StoreKit

/// Manages StoreKit 2 subscriptions and in-app purchases.
/// Scaffolded for Phase 1 — full implementation in Phase 7.
@Observable
final class SubscriptionManager {

    // MARK: - Product IDs (configure in App Store Connect)
    enum ProductID {
        static let proMonthly  = "com.au.koda.pro.monthly"
        static let proYearly   = "com.au.koda.pro.yearly"
        static let energyPack  = "com.au.koda.energy.5pack"
        static let streakRepair = "com.au.koda.streak.repair"
    }

    private(set) var products: [Product] = []
    private(set) var isPurchasing = false
    private(set) var purchaseError: String?
    private var transactionListener: Task<Void, Error>?

    init() {
        transactionListener = listenForTransactions()
    }

    deinit {
        transactionListener?.cancel()
    }

    // MARK: - Load products

    func loadProducts() async {
        do {
            products = try await Product.products(for: [
                ProductID.proMonthly,
                ProductID.proYearly,
                ProductID.energyPack,
                ProductID.streakRepair,
            ])
        } catch {
            purchaseError = "Could not load products: \(error.localizedDescription)"
            KodaLogger.logEvent(category: "Subscription", event: "purchase_failed", severity: .error, metadata: [
                "stage": "load_products",
                "error": error.localizedDescription
            ])
        }
    }

    // MARK: - Purchase

    func purchase(_ product: Product, profile: UserProfile) async -> Bool {
        isPurchasing = true
        defer { isPurchasing = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await applyPurchase(product: product, profile: profile)
                await transaction.finish()
                KodaLogger.logEvent(category: "Subscription", event: "pro_purchased", severity: .info, metadata: [
                    "productId": product.id
                ])
                return true
            case .userCancelled:
                KodaLogger.logEvent(category: "Subscription", event: "pro_cancelled", severity: .warning, metadata: [
                    "productId": product.id
                ])
                return false
            case .pending:
                purchaseError = "Purchase is pending approval."
                return false
            @unknown default:
                return false
            }
        } catch {
            purchaseError = error.localizedDescription
            KodaLogger.logEvent(category: "Subscription", event: "purchase_failed", severity: .error, metadata: [
                "productId": product.id,
                "error": error.localizedDescription
            ])
            return false
        }
    }

    // MARK: - Restore

    func restorePurchases(profile: UserProfile) async {
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result {
                await applyTransaction(transaction, profile: profile)
            }
        }
    }

    // MARK: - Check entitlement

    func checkProStatus(profile: UserProfile) async {
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result {
                if [ProductID.proMonthly, ProductID.proYearly].contains(transaction.productID) {
                    if let expiry = transaction.expirationDate, expiry > Date() {
                        profile.subscriptionTier = .pro
                        profile.subscriptionExpirationDate = expiry
                    }
                }
            }
        }
    }

    // MARK: - Private helpers

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error):
            throw error
        case .verified(let value):
            return value
        }
    }

    private func applyPurchase(product: Product, profile: UserProfile) async {
        switch product.id {
        case ProductID.proMonthly, ProductID.proYearly:
            profile.subscriptionTier = .pro
        case ProductID.energyPack:
            profile.energy = min(profile.energy + 5, profile.maxEnergy)
        case ProductID.streakRepair:
            profile.currentStreak = max(profile.currentStreak, 1)
        default:
            break
        }
    }

    private func applyTransaction(_ transaction: Transaction, profile: UserProfile) async {
        switch transaction.productID {
        case ProductID.proMonthly, ProductID.proYearly:
            if let expiry = transaction.expirationDate, expiry > Date() {
                profile.subscriptionTier = .pro
                profile.subscriptionExpirationDate = expiry
            }
        default:
            break
        }
    }

    private func listenForTransactions() -> Task<Void, Error> {
        Task.detached { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    KodaLogger.logEvent(category: "Subscription", event: "pro_renewed", severity: .info, metadata: [
                        "productId": transaction.productID
                    ])
                    _ = self  // capture to avoid dealloc
                }
            }
        }
    }
}
