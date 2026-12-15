import Foundation
import Observation
import StoreKit

/// Whether the extras are available, and the one-time unlock that opens them when
/// `Features.extrasNeedUnlock` is on. With the switch off this is always available.
@MainActor
@Observable
final class ExtrasStore {
    static let productID = "io.github.beovulfo.lectern.extras"

    /// True once the unlock was bought on this Apple account.
    private(set) var isUnlocked = false
    /// The product from the App Store, once loaded.
    private(set) var product: Product?
    private(set) var isWorking = false
    var errorMessage: String?

    @ObservationIgnored private var updates: Task<Void, Never>?

    /// Extras are open when the switch is off, or after the unlock.
    var hasExtras: Bool { !Features.extrasNeedUnlock || isUnlocked }

    /// Loads the product and the current entitlement, then follows purchases made elsewhere
    /// (another device, Ask to Buy, refunds).
    func start() async {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                await self?.handle(update)
            }
        }
        await refreshEntitlement()
        guard Features.extrasNeedUnlock else { return }
        product = try? await Product.products(for: [Self.productID]).first
    }

    func unlock() async {
        guard let product else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                await handle(verification)
            case .pending, .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Asks the App Store for this account's purchases again.
    func restore() async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await AppStore.sync()
            await refreshEntitlement()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func refreshEntitlement() async {
        var unlocked = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.productID,
               transaction.revocationDate == nil {
                unlocked = true
            }
        }
        isUnlocked = unlocked
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = result else { return }
        if transaction.productID == Self.productID {
            isUnlocked = transaction.revocationDate == nil
        }
        await transaction.finish()
    }
}
