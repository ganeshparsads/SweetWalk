@testable import SweetWalkCore
import SweetWalkDesign
import Foundation
import StoreKit
import StoreKitTest
import Testing
@testable import SweetWalk

/// The paid plan in the app: what a tap does, what stays when it ends, and that a copy that sells nothing says nothing about it. The shop is one in memory. The rules are in the kit, see `PlusTests` and `RhythmTests`.
@MainActor struct ShopModelTests {
    private func open(_ arguments: String...) throws -> (m: StallModel, shop: Kiosk) { let m = try #require(Staged.model(["-staged", "start"] + arguments)); return (m, try #require(m.shop as? Kiosk)) }

    /// They say how often, and nothing is planned before it's paid for or free. Then it is, without another tap.
    @Test func theFreeDaysStartTheWalks() async throws {
        let (m, shop) = try open("-shop", "new"); await m.readTheShop(); m.plan(Rhythm(times: 3)); #expect(!m.hasPlus && !m.isPlanning && m.stall.lined.isEmpty && m.offer == Kiosk.month)
        await m.startPlus(); #expect(shop.bought == 1 && m.hasPlus && m.atTheShop == nil && !m.isAtTheShop); try await until { m.stall.lined.count == 3 && !m.isPlanning }
        // Leaving the board is no no after that.
        m.leavesTheShop(); #expect(m.stall.passedPlus != true)
    }
    /// Closing Apple's sheet says nothing. A yes that somebody else has to give, and one that didn't work, are said, and nobody has the plan by either.
    @Test(arguments: [(Bought.passed, StallModel.AtTheShop?.none), (.waits, .waits), (.failed, .failed)]) func nothingStartsWithoutAYesFromApple(_ came: Bought, _ says: StallModel.AtTheShop?) async throws {
        let shop = Kiosk(does: came, after: Plus(.on, until: Staged.opening + 86400, heard: Staged.opening)), m = StallModel(shop: shop, clock: { Staged.opening }) { _ in FakeWorld() }
        await m.startPlus(); #expect(m.atTheShop == says && !m.hasPlus && !m.isAtTheShop); m.leavesTheShop(); #expect(m.atTheShop == nil && m.stall.passedPlus == true)
    }
    @Test func boughtBeforeComesBack() async throws {
        let (none, _) = try open("-shop", "new"); await none.restorePlus(); #expect(none.atTheShop == .nothingThere && !none.hasPlus)
        let (off, _) = try open("-shop", "silent"); await off.readTheShop(); #expect(off.offer == nil && !off.hasPlus)
        let has = Plus(.on, until: Staged.opening + 9 * 86400, heard: Staged.opening), m = StallModel(shop: Kiosk(after: has, restores: .plus(has)), clock: { Staged.opening }) { _ in FakeWorld() }
        await m.restorePlus(); #expect(m.hasPlus && m.atTheShop == nil)
    }
    /// It ends while the app is open, in the middle of a walk. The walk goes on to its end, what was planned stays, and nothing new is planned.
    @Test func itEndsInTheMiddleOfAWalk() async throws {
        let m = try #require(Staged.model(["-staged", "walking", "-shop", "paid", "-rhythm", "3"])), shop = try #require(m.shop as? Kiosk); await m.readTheShop(); #expect(m.hasPlus); let were = m.stall.plans
        shop.says(.plus(Plus(.refunded, until: Staged.opening, heard: Staged.opening))); try await until { !m.hasPlus }
        guard case .walking = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
        m.arrive(); if case .walking = m.stall.phase { Issue.record("still on the way") }; #expect(m.stall.plans == were.filter { $0.id != were.first?.id } || m.stall.plans == were); m.planAhead(); #expect(!m.isPlanning)
    }
    /// A copy built from the repository as it is, and every one we make now. Nothing is sold, so no board is about money, and walks are planned for whoever has said yes to better picks. Whoever hasn't, and a guest, isn't offered it and gets none.
    @Test func aCopyThatSellsNothingSaysNothing() async throws {
        #expect(AppleShop.here(nil) == nil && AppleShop.here("") == nil && AppleShop.here("$(SWEETWALK_PLUS)") == nil && AppleShop.here("plus") == nil && AppleShop.here(AppleShopTests.name) != nil)
        let m = try #require(Staged.model(["-staged", "start", "-runner", "plain"])); await m.readTheShop(); #expect(m.shop == nil && m.offer == nil && m.stands == nil && m.hasPlus && m.stall.maySeePlus); m.plan(Rhythm(times: 2)); try await until { m.stall.lined.count == 2 && !m.isPlanning }
        m.getHelp(false); #expect(!m.stall.maySeePlus && m.stall.lined.count == 2, "what's planned stays"); m.plan(Rhythm(times: 5)); #expect(!m.isPlanning)
        for more in [["-account", "out"], ["-account", "out", "-runner", "plain"], []] {
            let other = try #require(Staged.model(["-staged", "start"] + more)); #expect(!other.stall.maySeePlus && other.asksAfterAWalk != .plus, "\(more)"); other.plan(Rhythm(times: 2)); #expect(!other.isPlanning && other.stall.lined.isEmpty, "\(more)")
        }
    }
}

/// Apple's own answers, read the way the app reads them. The shop is a file on this Mac (`Shop.storekit`), so nobody is charged and nothing leaves it.
@Suite(.serialized) @MainActor struct AppleShopTests {
    nonisolated static let name = "app.sweetwalk.ios.plus.madeup"
    private final class Here {}
    private let session: SKTestSession, shop = AppleShop(name: AppleShopTests.name)
    init() throws {
        session = try SKTestSession(contentsOf: try #require(Bundle(for: Here.self).url(forResource: "Shop", withExtension: "storekit")))
        session.resetToDefaultState(); session.clearTransactions(); session.disableDialogs = true
    }
    /// Apple takes a moment to pass on what has changed.
    private func has(_ line: Int = #line, _ is: (Plus) -> Bool) async throws -> Plus {
        for _ in 0..<100 { if case .plus(let it)? = await shop.has(), `is`(it) { return it }; try await Task.sleep(for: .milliseconds(100)) }
        Issue.record("line \(line): \(String(describing: await shop.has()))"); throw CancellationError()
    }
    /// In a simulator Apple's sheet can stay away without a word. Then that's red, instead of a round that never comes to its end.
    private func buy(_ line: Int = #line) async throws -> Bought {
        guard let said = await within(.seconds(60), { [shop] in await shop.buy() }) else { Issue.record("line \(line): Apple hasn't answered for a minute"); throw CancellationError() }
        return said
    }
    private var last: UInt { get throws { try #require(session.allTransactions().last).identifier } }

    @Test func thePriceAndTheFreeDaysComeFromApple() async throws {
        let offer = try #require(await shop.offered()); #expect(offer.price.each == Term(1, .month) && offer.price.text.contains("4.99") && offer.free == Term(3, .day)); #expect(await shop.has() == .nothing); #expect(await shop.isPlay())
        #expect(await AppleShop(name: "app.sweetwalk.ios.plus.nobody").offered() == nil)
    }
    @Test func freeThenCanceledThenOver() async throws {
        #expect(try await buy() == .done); let it = try await has { $0.state == .on }; #expect(it.isTrial && it.renews && !it.isShared && it.isIn(now: .now)); #expect(abs(it.until.timeIntervalSinceNow - 3 * 86400) < 7200, "\(it.until)")
        try session.disableAutoRenewForTransaction(identifier: last); _ = try await has { !$0.renews && $0.isIn(now: .now) }
        try session.expireSubscription(productIdentifier: Self.name); _ = try await has { $0.state == .over && !$0.isIn(now: .now) }
        #expect(await shop.offered()?.free == nil, "nobody is promised free days twice")
    }
    @Test func theMoneyWasGivenBack() async throws { _ = try await buy(); _ = try await has { $0.state == .on }; try session.refundTransaction(identifier: last); _ = try await has { $0.state == .refunded && !$0.isIn(now: .now) } }
    @Test(arguments: [true, false]) func theCardIsDeclined(_ hasGrace: Bool) async throws {
        session.billingGracePeriodIsEnabled = hasGrace; session.shouldEnterBillingRetryOnRenewal = true; _ = try await buy(); _ = try await has { $0.state == .on }
        try session.forceRenewalOfSubscription(productIdentifier: Self.name); let it = try await has { $0.state == (hasGrace ? .grace : .declined) }; #expect(it.isIn(now: .now) == hasGrace)
    }
    @Test func aParentHasToSayYes() async throws { session.askToBuyEnabled = true; #expect(try await buy() == .waits); #expect(await shop.has() == .nothing); try session.approveAskToBuyTransaction(identifier: last); _ = try await has { $0.state == .on } }
    @Test func appleDoesntAnswer() async throws {
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts); #expect(await shop.offered() == nil); #expect(await shop.has() == nil, "that's no word about what they have"); #expect(try await buy() == .failed)
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .appStoreSync); #expect(await !shop.restore())
    }
}
