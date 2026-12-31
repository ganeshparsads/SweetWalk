import SweetWalkCore
import StoreKit
import UIKit

/// Apple's real shop, and the only file that knows it. What's for sale comes from the build settings, and what it costs, for how long and whether the first days are free all come from Apple. Apple shows its own sheet and takes the money, so no card ever gets near this app.
/// What each answer means for somebody is decided in `SweetWalkCore.Plus`, and this only passes it on.
struct AppleShop: PlusShop {
    let name: String
    /// A copy that names nothing sells nothing, and that's every copy built from the repository as it is.
    static var mine: AppleShop? { here(Bundle.main.object(forInfoDictionaryKey: "SweetWalkPlus") as? String) }
    static func here(_ name: String?) -> AppleShop? { name.flatMap { $0.wholeMatch(of: /[A-Za-z0-9_]+(\.[A-Za-z0-9_]+)+/) == nil ? nil : AppleShop(name: $0) } }

    private func product() async -> Product? { try? await Product.products(for: [name]).first }

    /// Everywhere but in the App Store, Apple only plays it through.
    func isPlay() async -> Bool { await Self.isToTry() }
    /// Whether this copy is from TestFlight or Xcode, and not from the App Store.
    static func isToTry() async -> Bool { if case .verified(let app)? = try? await AppTransaction.shared { app.environment != .production } else { false } }

    func offered() async -> PlusOffer? {
        guard let it = await product(), let plan = it.subscription, let each = Term(plan.subscriptionPeriod) else { return nil }
        let free = plan.introductoryOffer.flatMap { $0.paymentMode == .freeTrial ? Term($0.period, times: $0.periodCount) : nil }
        // Somebody who has had their free days isn't promised any.
        return PlusOffer(Cost(it.displayPrice, each: each), free: free == nil ? nil : await plan.isEligibleForIntroOffer ? free : nil)
    }

    /// Without a connection there's still what the phone has on file, as long as that lasts. If that has nothing either nobody knows, and the last word counts.
    func has() async -> PlusNews? {
        guard let it = await product(), let plan = it.subscription, let all = try? await plan.status else { return await onFile() }
        let price = Term(plan.subscriptionPeriod).map { Cost(it.displayPrice, each: $0) }, some = all.compactMap { plus($0, price) }
        // One of their own and one of the family's: the one that lets them in, and then the one that lasts longest.
        guard let best = some.max(by: { ($0.isIn(now: .now) ? 1 : 0, $0.until) < ($1.isIn(now: .now) ? 1 : 0, $1.until) }) else { return .nothing }
        return .plus(best)
    }
    private func plus(_ one: Product.SubscriptionInfo.Status, _ price: Cost?) -> Plus? {
        guard case .verified(let paid) = one.transaction, case .verified(let next) = one.renewalInfo, paid.productID == name, let until = paid.expirationDate else { return nil }
        let state: Plus.State = switch one.state { case .subscribed: .on; case .inGracePeriod: .grace; case .inBillingRetryPeriod: .declined; case .revoked: .refunded; default: .over }
        return Plus(state, until: state == .grace ? next.gracePeriodExpirationDate ?? until : until, renews: next.willAutoRenew, isTrial: paid.offer?.paymentMode == .freeTrial, isShared: paid.ownershipType == .familyShared, heard: .now, price: price)
    }
    private func onFile() async -> PlusNews? {
        for await one in Transaction.currentEntitlements {
            if case .verified(let paid) = one, paid.productID == name, let until = paid.expirationDate { return .plus(Plus(.on, until: until, isTrial: paid.offer?.paymentMode == .freeTrial, isShared: paid.ownershipType == .familyShared, heard: .now)) }
        }
        return nil
    }

    func buy() async -> Bought {
        guard let it = await product(), let scene = await Self.scene else { return .failed }
        do {
            switch try await it.purchase(confirmIn: scene) {
            case .success(.verified(let paid)): await paid.finish(); return .done
            case .pending: return .waits
            case .userCancelled: return .passed
            default: return .failed
            }
        } catch StoreKitError.userCancelled { return .passed } catch { return .failed }
    }
    func restore() async -> Bool { (try? await AppStore.sync()) != nil }

    /// Something bought on another phone, a yes from a parent, the next month, a refund. Whatever Apple tells us is marked as heard, or it would say it again at every start.
    func news() -> AsyncStream<Void> {
        AsyncStream { say in
            let bought = Task { for await one in Transaction.updates { if case .verified(let paid) = one { await paid.finish() }; say.yield() } }
            let changed = Task { for await _ in Product.SubscriptionInfo.Status.updates { say.yield() } }
            say.onTermination = { _ in bought.cancel(); changed.cancel() }
        }
    }
    @MainActor func manage() async { if let scene = Self.scene { try? await AppStore.showManageSubscriptions(in: scene) } }
    @MainActor private static var scene: UIWindowScene? { let all = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }; return all.first { $0.activationState == .foregroundActive } ?? all.first }
}
private extension Term {
    /// Three days, or a week twice over.
    init?(_ period: Product.SubscriptionPeriod, times: Int = 1) {
        let unit: Unit; switch period.unit { case .day: unit = .day; case .week: unit = .week; case .month: unit = .month; case .year: unit = .year; @unknown default: return nil }
        self.init(period.value * times, unit)
    }
}
