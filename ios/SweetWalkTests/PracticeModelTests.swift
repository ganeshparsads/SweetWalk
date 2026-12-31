@testable import SweetWalkCore
import Foundation
import Synchronization
import Testing
@testable import SweetWalk

/// Practice in the app: an order like any other, made in a world with nothing in it but the helper, and the day it's opened from never hears of it.
/// What's said about it is tested in the kit, and what the helper does about it in test/practice.test.mjs and test/tricks.test.mjs.
@MainActor struct PracticeModelTests {
    private final class Book<One: Sendable>: Sendable {
        private let all = Mutex<[One]>([])
        var has: [One] { all.withLock { $0 } }
        func note(_ one: One) { all.withLock { $0.append(one) } }
    }
    /// Everything the app can ask for. It answers like a real one, and writes down what it was asked.
    private struct Phone: World, Runner, Collector {
        /// Everything but the helper.
        let asked = Book<String>()
        /// What the helper heard from the day, and what it heard from practice.
        let today = Book<RunnerAsk>(), practiced = Book<RunnerAsk>()
        /// Once there's something in here, practice gets no answer any more.
        let quiet = Book<Bool>()
        /// What was said about a yes in advance.
        let permits = Book<PermitAsk>()
        let usual = FakeWorld(), ordinary = FakeRunner("square")
        /// The same helper, seen from practice. Nil for the day itself.
        var pretend: PretendHelper?
        var how: String?
        init(how: String? = nil) { self.how = how }

        func here() async throws -> Here { asked.note("where they are"); return try await usual.here() }
        var knowsWhere: Bool { asked.note("whether they said where they are"); return true }
        func lookup(for want: Want) async -> Lookup { asked.note("what to look for"); return Lookup.rules(for: want) }
        func spots(for search: Lookup, near here: Here, rules: Rules) async throws -> [Spot] { asked.note("places"); return try await usual.spots(for: search, near: here, rules: rules).map { var s = $0; s.site = "https://luckyfold.example/"; return s } }
        func sky(over here: Here) async throws -> Sky { asked.note("the forecast"); return try await usual.sky(over: here) }
        func busy(_ span: DateInterval) async -> [DateInterval] { asked.note("their calendar"); return [] }
        /// Only a place that somebody says is open gets suggested, so without this their own day would have no plan to look after.
        func cards(_ ask: CardAsk) async -> CardNews? { asked.note("what a place says about itself"); return Shops.neverShut(ask) }
        func kinds(of joy: String) async -> [Joy.Kind] { asked.note("what something is"); return [] }
        func meaning(of wish: Wish, for goal: Wish.For) async -> Meaning? { asked.note("what somebody means"); return nil }
        func nearby(_ kinds: [Joy.Kind], rules: Rules) async -> [Joy.Kind]? { asked.note("what's around"); return nil }
        func trail(from here: Here, to spot: Spot) async -> Trail? { asked.note("the streets"); return nil }
        @MainActor func unfold(around place: String?) { asked.note("a map") }
        func tips(for outing: Outing) -> AsyncStream<[Tip]> { asked.note("what's there"); return AsyncStream { $0.finish() } }
        func advice(on note: Note) async -> Advice? { asked.note("what to put first"); return nil }
        func reconnections() -> AsyncStream<Void> { asked.note("whether there's a signal"); return AsyncStream { $0.finish() } }
        @MainActor func open(_ page: Page) { asked.note("a page") }
        @MainActor func open(_ origin: Origin) { asked.note("who said it") }
        var isOpen: Bool { true }
        func send(_ answer: PrivateAnswer) async { asked.note("to send an answer") }
        /// Whoever has the page open pays on it.
        @MainActor func pay(on page: Checkout) async { if let pretend { pretend.book.all.withLock { $0.said = .paid } } else { asked.note("the page to pay on") } }

        var hasRunner: Bool { how != "none" }
        var pens: any Pens { Staged.pens }
        func tell(_ ask: RunnerAsk) async -> RunnerNews? { if let pretend { practiced.note(ask); return quiet.has.isEmpty ? pretend.hears(ask, at: Staged.opening) : nil } else { today.note(ask); return await ordinary.tell(ask) } }
        func pay(_ trip: UUID) async -> RunnerPay? { if let pretend { practiced.note(.pay(trip)); return quiet.has.isEmpty ? pretend.stands(trip, at: Staged.opening) : nil } else { today.note(.pay(trip)); return await ordinary.pay(trip) } }
        func permit(_ ask: PermitAsk) async -> PermitSays? { permits.note(ask); return quiet.has.isEmpty ? PermitSays(on: ask.turnsOn) : nil }
        func rules() async -> RunnerRules? { nil }
        func practice() async -> RunnerPractice? { practiced.note(.practice); return how == "silent" ? nil : pretend?.there }
        func trick(_ ask: RunnerAsk) async -> RunnerTrick? { practiced.note(ask); return pretend?.plays(ask) }
        func practising(_ print: @escaping @MainActor @Sendable (ReceiptLine) -> Void) -> any World & Runner { var new = self; new.pretend = PretendHelper(how: how, print: print); return new }
    }

    private static let quick = Duration.milliseconds(10)
    private func day(_ phone: Phone, _ vault: Vault? = nil) -> StallModel { let m = StallModel(vault: vault, clock: { Staged.opening }) { _ in phone }; m.moment = Self.quick; m.spend(1500); return m }
    /// Up to the board where they can pay.
    private func order(_ p: PracticeModel) async throws -> StallModel {
        p.order(); let day = try #require(p.day); day.moment = Self.quick
        try await until { day.stall.deal != nil }; day.haveItReady(); try await until { day.stall.run?.isSet == true }; day.setOff(); try await until { day.matter == .pay(.unpaid) }; return day
    }
    private func play(_ what: Trick.What, _ p: PracticeModel) async throws -> RunnerTrick { p.play(what); try await until { p.trick?.isOn == false }; return try #require(p.trick?.told) }
    private func opened(_ m: StallModel) async throws -> PracticeModel { let p = m.practise(); p.moment = Self.quick; await p.wake(); return p }

    /// The same order when nobody taps for it. It isn't on before the helper has said so, what stood on the card goes in as they set off, and leaving turns it off again.
    @Test func itCanBeLetToOrderByItself() async throws {
        let phone = Phone(), p = try await opened(day(phone)); p.order(byItself: true); let day = try #require(p.day); day.moment = Self.quick; try await until { day.stall.deal != nil }
        guard case .ready? = day.ahead else { Issue.record("it asks until they've let it"); return }
        let isOn = await day.letItOrder(upTo: 1500); #expect(isOn && day.permit?.each == 1500); guard case .byItself(let deal)? = day.ahead else { Issue.record("\(String(describing: day.ahead))"); return }
        func orders() -> [Yes] { phone.practiced.has.compactMap { if case .go(let trip) = $0 { trip.yes } else { nil } } }
        #expect(orders().isEmpty, "nothing goes in before they've left"); day.setOff(); try await until { !orders().isEmpty }; #expect(orders().allSatisfy { $0.deal == deal && $0.under == day.permit?.id })
        try await until { day.stall.run?.pay?.state == .paid }; #expect(day.matter == nil && day.stall.run?.order == .placed && day.words.runner(day.stall.run!)?.contains("Paid with Square's test card.") == true, "there's no page, and nothing to do"); let id = try #require(day.permit?.id); p.leave(); try await until { phone.permits.has.last?.turnsOff == id }
    }

    /// Everything a day is made of, and everything it could leave somewhere.
    private struct State: Equatable { var stall: Stall, files: [String: Data], rings: [Date?], calendar: [String: Entry], asked: [String], told: [RunnerAsk] }
    @Test func theDayItsOpenedFromNeverHearsOfIt() async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), phone = Phone(), bell = Ears(), diary = Jotter([:]), m = day(phone, Vault(url: folder.appending(path: "stall.json"))); m.bell = bell; m.diary = diary
        // They have a plan of their own, with an order at it and a purse that knows of that. They've said yes to the large model, so they may write a trick of their own.
        m.getHelp(true); _ = m.add("dumplings", .food); await m.look(); await m.yes(); try await until { m.stall.deal != nil }; m.haveItReady(); try await until { m.stall.run?.isSet == true && m.stall.toSay == nil && m.stall.isNoted }
        func state() throws -> State {
            let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).reduce(into: [String: Data]()) { $0[$1.lastPathComponent] = try Data(contentsOf: $1) }
            return State(stall: m.stall, files: files, rings: OnPhone.Kind.allCases.map { bell[$0] }, calendar: diary.all, asked: phone.asked.has, told: phone.today.has)
        }
        try await Task.sleep(for: .milliseconds(300)); let before = try state(), purse = try #require(m.stall.purse?.number); #expect(!before.files.isEmpty && !before.calendar.isEmpty && !before.told.isEmpty)

        // The whole way: an order that's paid, one that's called off after that, two tricks, and out again.
        func paid() async throws -> StallModel { let it = try await order(p); it.pay(); try await until { it.matter == .pay(.paid) }; it.goOn(after: .paid); return it }
        let p = try await opened(m); #expect(p.there?.state == .open); var it = try await paid(); it.arrive(); #expect(it.stall.isPracticeOver)
        await p.again(); it = try await paid(); it.changeOfPlan(); #expect(it.matter == .cancel); it.agree(to: .cancel); #expect(it.stall.isPracticeOver); try await until { it.stall.run?.ending == .cancelled }
        p.seeTricks(); let there = try #require(p.there); #expect(try await play(.ready(there.tricks[0]), p).state == .done); #expect(try await play(.own("Order ten candles."), p).state == .done); p.leave()
        try await Task.sleep(for: .milliseconds(300)); let after = try state(); #expect(after == before); #expect(m.stall.receipt == before.stall.receipt)

        // And the helper can't tell whose it was: nothing in it has the number their own spending is counted under.
        let purses = phone.practiced.has.compactMap { ask in switch ask { case .go(let trip): trip.purse; case .trick(let trick): trick.purse; default: nil as UUID? } }
        #expect(purses.count >= 4 && !purses.contains(purse) && Set(purses).count == 4, "each order and each trick has a purse of its own: \(purses)")
        let trips = Set(phone.today.has.compactMap { if case .go(let trip) = $0 { trip.trip } else { nil } }); for case .go(let trip) in phone.practiced.has { #expect(!trips.contains(trip.trip) && trip.place.site == "https://luckyfold.example/") }
    }
    @Test func nothingItIsMadeOfCouldKeepAnything() async throws {
        let m = day(Phone()), p = try await opened(m), it = try await order(p); #expect(it.bell == nil && it.diary == nil && it.agenda == nil && it.alarm == nil && it.friends == nil && it.photo == nil && it.card == nil && !it.canAnswer && !it.readsCalendar); #expect(m.card != nil)
        // If it ever got as far as the file, what's in there would stay.
        let vault = Vault(url: .temporaryDirectory.appending(path: "\(UUID().uuidString)/stall.json")); vault.save(m.stall); let kept = try Data(contentsOf: vault.url); vault.save(it.stall); #expect(try Data(contentsOf: vault.url) == kept)
        let world = PracticeWorld(real: Phone()); #expect(!world.knowsWhere); #expect(await world.busy(DateInterval(start: .now, duration: 60)).isEmpty); await #expect(throws: Trouble.noLocation) { try await world.here() }
    }
    /// Somebody who goes back in the middle isn't coming. It's called off once, and nobody asks about it any more, not even about what was still open. What's paid for stays as it is.
    @Test(arguments: ["unpaid", "paid", "quiet"]) func leavingInTheMiddleCallsItOff(_ how: String) async throws {
        let phone = Phone(), p = try await opened(day(phone)), it = try await order(p), trip = try #require(it.stall.run?.id)
        if how == "paid" { it.pay(); try await until { it.matter == .pay(.paid) } } else if how == "quiet" { phone.quiet.note(true); it.pay(); try await until { it.isRunnerSilent } }
        try await Task.sleep(for: .milliseconds(100)); let before = phone.practiced.has.count; p.leave(); #expect(p.board == .start && p.day == nil); if how == "quiet" { #expect(phone.practiced.has.suffix(2) == [.pay(trip), .pay(trip)], "it was still asking") }
        // Its board is still up while the next one comes, so the day itself is still there. It says nothing more either.
        try await Task.sleep(for: .milliseconds(500)); let said = Array(phone.practiced.has.dropFirst(before)); withExtendedLifetime(it) { #expect(said == (how == "paid" ? [] : [.stop(trip)]), "\(said)") }
    }
    /// It's said once, with everything that was signed for it. After that it's only asked how far it is, until that's all of it, or until they've had enough.
    @Test func aTrickIsPlayedOnceAndThenAskedAfter() async throws {
        let phone = Phone(), p = try await opened(day(phone)), candle = try #require(p.there?.tricks.first); p.seeTricks()
        func tricks() -> [RunnerAsk.Trick] { phone.practiced.has.compactMap { if case .trick(let trick) = $0 { trick } else { nil } } }
        let told = try await play(.ready(candle), p), all = tricks(), first = try #require(all.first); #expect(told.state == .done && told.trip == first.trip && p.board == .trick)
        #expect(first.trick == candle.id && first.says == nil && first.week == 1500 && first.yes?.deal == Deal(trip: first.trip, shop: "luckyfold.example", what: .order(["a fortune cookie"], cents: 150))); #expect(all.count == 3 && all.dropFirst().allSatisfy { $0 == .init(asking: first.trip) })
        try await Task.sleep(for: .milliseconds(100)); #expect(tricks().count == 3)
        // Practice has $15 a week of its own to play with. Theirs is nothing until they've said how much, and a trick would then only ever show that rule.
        #expect(Rules().most == 0)
        // The same one again is another one, and whoever leaves in the middle of it hears no more.
        p.playAgain(); p.seeTricks(); #expect(p.board == .tricks && p.trick == nil); try await Task.sleep(for: .milliseconds(100)); #expect(tricks().count <= 4 && Set(tricks().map(\.trip)).count <= 2)
        // Without any words there's nothing to play.
        p.play(.own(" \n\u{200B} ")); #expect(p.board == .tricks && p.trick == nil)
    }
    /// What somebody types goes to the large model only after their yes to it, whatever the board has on it, and not any more once they've taken it back.
    @Test func noTrickOfTheirOwnLeavesBeforeTheYes() async throws {
        let phone = Phone(), m = day(phone), p = try await opened(m), before = phone.practiced.has; p.seeTricks()
        for no in [nil, false] as [Bool?] { if let no { m.getHelp(no) }; #expect(!p.mayWrite); p.play(.own("Order ten candles.")); #expect(p.board == .tricks && p.trick == nil); try await Task.sleep(for: .milliseconds(50)); #expect(phone.practiced.has == before) }
        #expect(try await play(.ready(#require(p.there?.tricks.first)), p).state == .done, "the ready ones need none"); p.seeTricks()
        m.getHelp(true); #expect(p.mayWrite); #expect(try await play(.own("Order ten candles."), p).state == .done); p.seeTricks()
        m.getHelp(false); let had = phone.practiced.has; p.play(.own("Order ten candles.")); #expect(p.trick == nil && phone.practiced.has == had)
    }
    /// Whatever it says instead is asked for again as often as they like. A helper that isn't there isn't asked, and nobody waits for it.
    @Test(arguments: ["wet", "enough", "silent", "none"]) func withoutAnyThereIsNoOrder(_ how: String) async throws {
        let phone = Phone(how: how), p = try await opened(day(phone)); #expect(!p.isAsking && p.board == .start && p.hasRunner == (how != "none")); #expect(p.there?.state.rawValue == (["silent", "none"].contains(how) ? nil : how))
        p.order(); #expect(p.day == nil && p.board == .start); await p.ask(); #expect(phone.practiced.has == (how == "none" ? [] : [.practice, .practice]))
    }
    /// It was all for today by the time they asked for the price. The first board has the reason, and it's asked for that again.
    @Test func anOrderThatCantBeHadLeadsBackToTheReason() async throws {
        let phone = Phone(), p = try await opened(day(phone)); p.order(); let it = try #require(p.day); it.moment = Self.quick; try await until { it.stall.deal != nil }
        await p.hasNothing(); #expect(p.board == .start && p.day == nil && phone.practiced.has.filter { $0 == .practice }.count == 2)
    }
}

/// What goes over the wire when it's practice.
extension OutsideTests {
    /// To the helper it's another phone, because it gives up a phone's last trip for the next one, and that may be one they've really planned. What goes out is on practice's own list, and only what somebody typed goes on to anybody else.
    @Test func toTheHelperPracticeIsAnotherPhone() async throws {
        Tap.clean(); let there = try #require(PretendHelper.kept?.practice.answers.first); Tap.runner = { ask in if case .practice = ask.say { Door.seal(there, to: ask.id) } else { nil } }; defer { Tap.runner = { _ in nil } }
        // A day from the test before may still be saying something, so this looks at its own asks and at nothing else.
        let plain = UUID(); func mine() -> [Int] { Tap.asks.indices.filter { switch Tap.asks[$0] { case .practice, .trick: true; case .news(let trip): trip == plain; default: false } } }
        var today: [ReceiptLine] = [], practiced: [(line: ReceiptLine, sent: Int)] = []; let out = Outside(session: Self.session()) { today.append($0) }, helper = RealWorld(phone: OnPhone(), outside: withRunner(out)).practising { practiced.append(($0, mine().count)) }
        #expect(await helper.practice() == there)
        for what in [Trick.What.ready(there.tricks[0]), .own("Order ten candles")] { let trick = try #require(Trick(what, at: there, pens: Staged.pens, now: .now, mayRead: true)); _ = await helper.trick(.trick(trick.ask)) }
        let _: RunnerNews? = await withRunner(out).ask(.news(plain))
        struct Letter: Decodable { var phone: UUID }; let phones = try mine().map { try JSONDecoder().decode(Letter.self, from: Data(Tap.letters[$0].utf8)).phone }; #expect(phones == [Sealed.practice, Sealed.practice, Sealed.practice, Sealed.phone] && Sealed.practice != Sealed.phone)
        #expect(today.map(\.sent) == ["Asked for news"]); #expect(practiced.map(\.line.to) == ["Your helper", "Your helper", "Adaption, through your helper"]); #expect(practiced.map(\.sent) == [0, 1, 2], "each was written down before it went")
        #expect(practiced[2].line.sent == "Wrote this on the made-up shop's website: \u{201C}Order ten candles\u{201D}, with a yes signed for this alone, at $1.50")
        #expect(Set(Tap.wire.map(\.count)).count == 1, "and whoever counts the bytes can't tell it from any other day")
    }
    private func withRunner(_ out: Outside) -> Outside { var o = out; o.runner = .init(address: "192.168.1.20:8790", sealed: Door.link); return o }
}
