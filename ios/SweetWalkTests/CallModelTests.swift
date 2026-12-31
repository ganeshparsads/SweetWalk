import SweetWalkCore
import Foundation
import Testing
@testable import SweetWalk

/// A call to the made-up shop from practice: who gets the button, that only a tap has anybody phoned, and that it's over when they say so. The shop at the other end is `PretendHelper`.
@MainActor struct CallModelTests {
    /// What iOS was asked to keep going.
    private final class Pocket: CallWatching {
        var begun = 0, said: [String] = [], isOver = false, stops: (@MainActor () -> Void)?
        func starts(_ note: Words.Note, stops: @escaping @MainActor () -> Void) { begun += 1; said.append(note.title); self.stops = stops }
        func says(_ note: Words.Note) { if said.last != note.title { said.append(note.title) } }
        func ends() { isOver = true }
    }
    /// What went out of the real week.
    private final class Spent { var all: [Phoning] = [] }
    private struct Ready {
        let day: StallModel, call: CallModel, pocket: Pocket, helper: PretendHelper, spent: Spent
        /// A yes has gone out.
        var isSent: Bool { helper.book.all.withLock { $0.call != nil } }
    }
    private func ready(_ how: String? = nil, pen: Bool = true, byItself: Bool = false) async throws -> Ready {
        let helper = PretendHelper(how: how) { _ in }, there = try #require(helper.there), now = Staged.opening, world = PracticeWorld(real: helper), day = StallModel(stall: try #require(Stall(practising: there, now: now, byItself: byItself)), clock: { now }) { _ in world }, pocket = Pocket(), spent = Spent(), own = try Staged.pens.new()
        day.moment = .milliseconds(10); let made = CallModel(for: day, world: world, caller: .init(pen: { pen ? own : nil }, name: { "Sam" }, week: { 2000 }, spent: { spent.all.append($0) }, tells: { _ in }), watch: pocket, clock: { now }), call = try #require(made); call.moment = .milliseconds(10); day.call = call
        await day.wake(); try await until { day.stall.deal != nil }; return Ready(day: day, call: call, pocket: pocket, helper: helper, spent: spent)
    }
    private func shown(_ it: Ready) throws -> Call { let offer = try #require(it.call.offer); return try #require(Call(trip: offer.deal.trip, shop: offer.deal.shop, number: offer.number.number, items: offer.deal.items, most: 500, starts: offer.arrive, name: "Sam", now: Staged.opening)) }

    @Test func aTapOnTheYesHasThemPhonedOnce() async throws {
        let it = try await ready(); #expect(!it.call.isOffered, "nobody has said yet that they can be phoned"); await it.call.look(); #expect(it.call.isOffered && it.call.phoning == nil && !it.isSent && it.pocket.begun == 0, "looking phones nobody")
        let call = try shown(it); it.call.call(call); it.call.call(call); try await until { it.pocket.isOver }
        #expect(it.call.phoning?.stage == .ordered(cents: 165, ready: call.starts) && it.pocket.begun == 1 && it.pocket.said == ["Practice. Calling Lucky Fold", "Practice. They picked up", "Practice. Ordered"], "\(it.pocket.said)")
        #expect(it.helper.book.all.withLock { $0.call?.call } == call, "what was on the board is what was signed"); #expect(it.call.offer == nil && it.day.arranged.contains { $0 == it.call.line }); it.call.call(call); #expect(it.pocket.begun == 1, "there's never a second one"); #expect(it.spent.all.count == 1 && it.helper.book.all.withLock { $0.asked } > 1, "and it goes out of their week once"); #expect(it.helper.book.all.withLock { $0.week } == 2000)
    }
    /// The button is for whoever can really have them phoned. Everybody else sees what they always saw.
    @Test func withoutAPenOrANumberTheresNoButton() async throws {
        let guest = try await ready(pen: false); await guest.call.look(); #expect(!guest.call.isOffered && guest.call.offer == nil && guest.call.number == nil); let old = try await ready("old"); await old.call.look(); #expect(!old.call.isOffered, "a server that knows nothing of calls")
        // A day that isn't practice is at a real place, and there's no call to those at all.
        let real = StallModel(clock: { Staged.opening }) { _ in FakeWorld() }; _ = real.add("dumplings", .food); await real.look(); await real.yes(); #expect(real.call == nil && CallModel(for: real, world: PracticeWorld(real: old.helper), caller: .init(pen: { nil }, name: { nil }, week: { 0 }, spent: { _ in }, tells: { _ in }), watch: nil, clock: { Staged.opening }) == nil)
    }
    @Test func hangingUpEndsItFromTheAppAndFromOutside() async throws {
        for isOutside in [false, true] {
            let it = try await ready("talking"); await it.call.look(); it.call.call(try shown(it)); try await until { it.call.phoning?.stage == .talking }; if isOutside { it.pocket.stops?() } else { it.call.hangUp() }
            try await until { it.pocket.isOver }; #expect(it.call.phoning?.stage == .off && it.helper.book.all.withLock { $0.isHungUp }, "from outside: \(isOutside)")
        }
    }
    /// A rule can say no, for instance because another device of theirs ordered in the meantime. Then nobody was called, nothing is gone from the week, and they can ask again.
    @Test func afterANoTheyCanAskAgain() async throws {
        let it = try await ready("notcalled"); await it.call.look(); it.call.call(try shown(it)); try await until { it.pocket.isOver }; #expect(it.call.phoning?.stage == .no(rule: "r5-while-open") && it.spent.all.isEmpty)
        await it.call.putBack(); #expect(it.call.phoning == nil); let other = try await ready("nobodyup"); await other.call.look(); other.call.call(try shown(other)); try await until { other.pocket.isOver }; await other.call.putBack(); #expect(other.call.phoning?.stage == .nobody && other.spent.all.isEmpty, "one that was made stays")
    }
    /// They've let it order by itself, and that's to orders. What stood on the card goes in as they set off, and the call goes on waiting for a tap. Once they've had them phoned, nothing goes in beside that either.
    @Test func lettingItOrderNeverHasAnybodyPhoned() async throws {
        let it = try await ready(byItself: true), isOn = await it.day.letItOrder(upTo: 1500), under = try #require(it.day.permit?.id); await it.call.look(); #expect(isOn && it.call.isOffered)
        it.day.setOff(); try await until { it.day.stall.run?.yes != nil }; for _ in 0..<5 { try await Task.sleep(for: .milliseconds(20)) }
        #expect(it.day.stall.run?.yes?.under == under && it.call.phoning == nil && !it.isSent && it.pocket.begun == 0)
        let other = try await ready(byItself: true), isOnToo = await other.day.letItOrder(upTo: 1500); await other.call.look(); other.call.call(try shown(other)); other.day.setOff(); try await until { other.pocket.isOver }
        #expect(isOnToo && other.call.phoning?.isOrdered == true && other.day.stall.run?.yes == nil, "one trip has a call or an order")
    }
    /// Whoever leaves practice in the middle isn't coming, so nobody goes on talking for them.
    @Test func leavingPracticeHangsUp() async throws {
        let it = try await ready("talking"); await it.call.look(); it.call.call(try shown(it)); try await until { it.call.phoning?.stage == .talking }; it.day.leavesPractice(); try await until { it.helper.book.all.withLock { $0.isHungUp } }
    }
}
