@testable import SweetWalkCore
import Foundation
import Synchronization
import Testing
import UIKit
@testable import SweetWalk

/// Our server, as far as the coach goes: it says what it has in mind, and a phone hangs its bell there. What's really in there is tested in the kit, against the real one.
final class CoachsDoor: Carrier {
    struct Ask: Decodable, Equatable, Sendable { var `do`: String, box: String, phone: String?, half: Int?, days: Int? }
    private struct Kept { var asks: [Ask] = [], heard = 0, next: CoachPlan.Next?, takes = Duration.zero, isAway = false, isOld = false }
    private let kept: Mutex<Kept>
    init(_ kind: Kind? = nil) { kept = Mutex(Kept(next: kind.map { .init(kind: $0, part: .midday, minutes: 14) })) }
    var asks: [Ask] { kept.withLock { $0.asks } }
    /// How often the coach was asked.
    var heard: Int { kept.withLock { $0.heard } }
    func has(_ kind: Kind, takes: Duration = .zero) { kept.withLock { $0.next = .init(kind: kind, part: .midday, minutes: 14); $0.takes = takes } }
    func go(away: Bool) { kept.withLock { $0.isAway = away } }
    /// A server from before there were such bells.
    func isFromBefore() { kept.withLock { $0.isOld = true } }
    func carry(_ ask: Data, line: String) async throws -> (status: Int, body: Data) {
        let said = try JSONDecoder().decode(Ask.self, from: ask), (isAway, isOld) = kept.withLock { $0.asks.append(said); return ($0.isAway, $0.isOld) }
        if isAway { throw URLError(.notConnectedToInternet) }; return isOld ? (404, Data("Not here".utf8)) : (200, Data(#"{"is":"\#(said.do == "bell" ? "hung" : "down")"}"#.utf8))
    }
    func says(_ ask: CoachAsk) async -> CoachSays? {
        let (next, takes, isAway) = kept.withLock { $0.heard += 1; return ($0.next, $0.takes, $0.isAway) }; if takes > .zero { try? await Task.sleep(for: takes) }; guard !isAway else { return nil }
        return ask.want == .forget ? CoachSays(.gone) : next.map { CoachSays(.set, plan: CoachPlan(aim: .init(days: 3, minutes: 14, turn: .same), week: .init(days: 1, minutes: 14), next: $0, because: nil)) }
    }
}

/// Our server wakes the app for the coach while nobody has it open. The phone and the clock are ones in memory, so nothing here ever reaches Apple.
@MainActor struct WokenTests {
    private final class Hands: Sendable { private let time = Mutex(Date.distantPast); var now: Date { get { time.withLock { $0 } } set { time.withLock { $0 = newValue } } } }
    private let hands = Hands(), name = PhoneName(Data(repeating: 7, count: 32), isTest: false)
    private func at(_ hour: Double, day: Int = 0) -> Date { let c = Calendar.current; return c.date(byAdding: .day, value: day, to: c.startOfDay(for: .now))! + hour * 3600 }
    /// Half past nine, and somebody who's busy until noon and again from two. They'd go to a park or a lake, and neither has a door, so none of this depends on what day it is. They have a coach, and hear about the next walk.
    private func somebody(_ change: (inout Stall) -> Void = { _ in }) -> Stall {
        var s = Stall(now: at(9.5), secret: 7); for words in ["a park", "a lake"] { s.add(Want(words, .place)!) }; s.rules.afterDark = true; s.rules.latestHour = 23; s.tellsMe = true; s.getHelp(true); s.getCoached(true, now: at(9.5), calendar: .current); change(&s); return s
    }
    private func open(_ door: CoachsDoor, _ phone: StandInPhone, _ diary: Jotter, _ world: FakeWorld = FakeWorld(), vault: Vault? = nil, _ stall: Stall? = nil) -> StallModel {
        var world = world; world.diary = diary; world.coach = door; if world.runner == nil { world.runner = FakeRunner() }; let hands = hands, m = StallModel(stall: stall, vault: vault, clock: { hands.now }) { [world] _ in world }; m.moment = .milliseconds(20)
        (m.agenda, m.bell, m.alarm, m.diary) = (phone, phone, phone, diary); return m
    }
    private func day(_ lets: Lets = Lets(calendar: .yes, notices: .yes), _ door: CoachsDoor = CoachsDoor(.park), _ world: FakeWorld = FakeWorld(), _ change: (inout Stall) -> Void = { _ in }) -> (m: StallModel, phone: StandInPhone, door: CoachsDoor, diary: Jotter) {
        hands.now = at(9.5); let c = Calendar.current, busy = (0..<8).flatMap { n in [(9.0, 12.0), (14, 15)].map { (from, to) in ("theirs \(n) \(from)", Entry(title: "Dentist", place: "", at: Dot(40.7, -74), from: c.date(byAdding: .day, value: n, to: at(from))!, to: c.date(byAdding: .day, value: n, to: at(to))!, note: "")) } }
        let diary = Jotter(Dictionary(uniqueKeysWithValues: busy)), phone = StandInPhone(lets, diary: diary); return (open(door, phone, diary, world, somebody(change)), phone, door, diary)
    }
    /// It's been opened in the morning, has a walk for noon, and Apple has said what it calls the phone. Then it's put away.
    private func hung(_ door: CoachsDoor = CoachsDoor(.park), _ world: FakeWorld = FakeWorld()) async throws -> (m: StallModel, phone: StandInPhone, door: CoachsDoor, diary: Jotter) {
        let all = day(Lets(calendar: .yes, notices: .yes), door, world); await all.m.wake(); try await until { all.phone.names == 1 }; all.m.isCalled(name); try await until { all.phone.rings[.teaser]?.note.about != nil && door.asks.map(\.do) == ["bell"] && all.m.stall.coachPlan(now: all.m.now, calendar: all.m.calendar) != nil }; all.m.rest(); return all
    }
    private func toward(_ m: StallModel) -> String? { m.stall.foundAhead(now: m.now)?.outing.want.words }

    // MARK: The bell

    @Test func itHangsOnceTheAppIsOpened() async throws {
        let (m, phone, door, _) = try await hung(), ask = try #require(door.asks.first), hour = Calendar.current.date(byAdding: .day, value: 1, to: at(10))!
        #expect(ask.phone == name.bytes.base64url && ask.days == 14 && ask.half == CoachBell.half(of: hour), "two hours before tomorrow's reminder"); #expect(phone.asked.isEmpty && phone.bells == 0, "nobody is asked anything, and no friend is let in by it")
        let lines = m.stall.receipt.filter { ["Apple", "Our server"].contains($0.to) }.map(\.sent); #expect(lines.contains { $0.hasPrefix("Asked what it calls this phone, so our server can wake the app") }, "\(lines)")
        for hour in [11.0, 16, 21] { hands.now = at(hour); await m.wake(); m.rest() }; #expect(door.asks.count == 1 && phone.names == 1, "once a day is enough")
        hands.now = at(9.5, day: 1); await m.lookByItself(); #expect(door.asks.count == 1, "that was iOS, and not somebody who opened it"); await m.wake(); try await until { door.asks.count == 2 }; #expect(door.asks[1].do == "bell" && door.asks[1].box == ask.box)
    }
    @Test func nobodyElseGetsOne() async throws {
        for (why, lets, change) in [("no coach", Lets(calendar: .yes, notices: .yes), { $0.getCoached(false, now: at(9.5), calendar: .current) }), ("no reminder", Lets(calendar: .yes, notices: .yes), { $0.tellsMe = false }), ("no notifications", Lets(calendar: .yes, notices: .no), { _ in }), ("their calendar is theirs", Lets(calendar: .no, notices: .yes), { _ in })] as [(String, Lets, (inout Stall) -> Void)] {
            let (m, phone, door, _) = day(lets, CoachsDoor(.park), FakeWorld(), change); await m.wake(); m.isCalled(name); try await Task.sleep(for: .milliseconds(80)); m.rest(); #expect(phone.names == 0 && door.asks.isEmpty, "\(why)")
            #expect(await !m.wakesForCoach() && phone.asked.isEmpty, "\(why)")
        }
    }
    /// One of the ways to turn it off.
    private struct Way { let goes: @MainActor (StallModel, StandInPhone) -> Void; init(_ goes: @escaping @MainActor (StallModel, StandInPhone) -> Void) { self.goes = goes } }
    @Test func itComesDownRightAway() async throws {
        let ways: [(why: String, does: Way)] = [("the coach is off", .init { m, _ in m.getCoached(false) }), ("the reminder is off", .init { m, _ in m.tellMe(false) }), ("no yes to better picks", .init { m, _ in m.getHelp(false) }), ("everything is erased", .init { m, _ in m.forgetEverything() }), ("signed out", .init { m, _ in m.changeAccount { $0.canSignIn = true; $0.guestRules = true } }), ("notifications are off", .init { m, phone in phone.lets.notices = .no; Task { await m.wake() } })]
        for (why, way) in ways {
            let (m, phone, door, _) = try await hung(); await m.wake(); way.goes(m, phone); try await until { door.asks.last?.do == "unbell" }; #expect(door.asks.last?.box == door.asks.first?.box, "\(why)")
        }
    }
    /// The day's first opening comes with a suggestion, and that can be there before iOS has said what the app may do. What iOS says then still counts.
    @Test func whatIOSSaysLateCountsToo() async throws {
        let (m, phone, door, _) = try await hung(); hands.now = at(9.5, day: 1); phone.lets.notices = .no; phone.holdOne(); let opens = Task { await m.wake() }
        try await until { phone.isHolding && m.stall.current != nil }; await opens.value; #expect(m.lets?.notices == .yes); phone.letGo(); try await until { door.asks.last?.do == "unbell" }
    }
    /// Without a signal it's still owed. iOS is asked to wake the app for it, and as soon as there's one it goes.
    @Test func withoutASignalItComesDownLater() async throws {
        let line = Line(); var world = FakeWorld(); world.line = line; let (m, phone, door, diary) = try await hung(CoachsDoor(.park), world); await m.wake(); door.go(away: true); m.tellMe(false); try await until { m.stall.coachBell?.missed != nil && phone.wakes == hands.now + 900 }
        // iOS has closed it meanwhile, and starts it for that.
        door.go(away: false); hands.now = at(9.5) + 960; let again = open(door, phone, diary, FakeWorld(), m.stall); await again.lookByItself(); #expect(door.asks.last?.do == "unbell" && phone.isThrough && again.stall.coachBell == nil)
        // The one that's still open does it once the phone is back, and doesn't wait for a quarter of an hour to go by.
        hands.now = at(9.5) + 60; let eye = Task { await m.keepAnEyeOnIt() }; defer { eye.cancel() }; try await until { line.isHeard }; let had = door.asks.count; line.mend(); try await until { door.asks.count > had && m.stall.coachBell == nil }
    }
    @Test func aServerFromBeforeChangesNothing() async throws {
        let (m, phone, door, _) = day(); door.isFromBefore(); await m.wake(); try await until { phone.names == 1 }; m.isCalled(name); try await until { door.asks.count == 1 && phone.rings[.teaser]?.note.about != nil }
        await m.wake(); m.rest(); #expect(door.asks.count == 1 && phone.rings.count == 4); m.tellMe(false); try await Task.sleep(for: .milliseconds(80)); #expect(door.asks.count == 1, "nothing hangs there")
    }

    // MARK: Woken

    /// The coach has something else in mind by ten. The reminder for today is written anew: the same one, at the same time, and it says whose idea it is.
    @Test func itAsksTheCoachAndWritesItsOneReminderAnew() async throws {
        let (m, phone, door, _) = try await hung(), before = phone.rings, first = try #require(before[.teaser]); #expect(toward(m) == "a park" && first.at == at(12) && first.note.subtitle == "Suggestion from coach")
        hands.now = at(11.5); door.has(.water); let heard = door.heard; #expect(await Listener.wakes(m) == .newData)
        let after = phone.rings, now = try #require(after[.teaser]); #expect(door.heard > heard && toward(m) == "a lake" && now.at == first.at && now.note.about != first.note.about && now.note.subtitle == "Suggestion from coach")
        #expect(Set(after.keys) == Set(before.keys) && OnPhone.Kind.teasers.dropFirst().allSatisfy { after[$0]?.at == before[$0]?.at }, "one a day, as before"); #expect(phone.isThrough && phone.asked.isEmpty && m.stall.plan == nil && door.asks.count == 1, "and a wake isn't somebody who opened it")
        // The same wake once more changes nothing.
        #expect(await Listener.wakes(m) == .newData); #expect(phone.rings == after)
        // It has said its word for today, and they could still say yes to that. So one that comes late adds nothing.
        hands.now = at(12) + 60; door.has(.park); _ = await Listener.wakes(m); #expect(toward(m) == "a lake" && phone.rings.values.allSatisfy { !Calendar.current.isDate($0.at, inSameDayAs: hands.now) }, "\(phone.rings.mapValues(\.at))"); #expect(phone.rings.count == 3, "after four without an answer it's quiet")
    }
    /// iOS may start the app for this, on a phone that nobody has unlocked since it was turned on. Then nothing can be read, and it's tried again in an hour.
    @Test func aLockedPhoneIsAnswerToo() async throws {
        let vault = Vault(url: .temporaryDirectory.appending(path: "\(UUID().uuidString)/stall.json")), (m, phone, door, diary) = day(); vault.save(m.stall); try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: vault.url.path); defer { try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: vault.url.path) }
        let locked = open(door, phone, diary, FakeWorld(), vault: vault); #expect(await Listener.wakes(locked) == .noData); #expect(phone.wakes == hands.now + 3600 && door.asks.isEmpty && door.heard == 0 && phone.rings.isEmpty)
    }
    /// Without a signal, and with a coach that takes its time, what was set stays, and iOS hears that it's done.
    @Test func whateverGoesWrongLeavesWhatWasSet() async throws {
        var world = FakeWorld(); let line = Line(); world.line = line; let (m, phone, door, _) = try await hung(CoachsDoor(.park), world), set = phone.rings; hands.now = at(11); line.cut(); door.go(away: true); #expect(await Listener.wakes(m) == .newData)
        #expect(phone.rings.mapValues(\.at) == set.mapValues(\.at) && phone.rings[.teaser]?.note == set[.teaser]?.note && toward(m) == "a park")
        // The coach doesn't answer in time. The look goes on with what it said last.
        line.mend(); door.go(away: false); door.has(.water, takes: .seconds(20)); hands.now = at(11.25); m.listens = .milliseconds(100); let start = ContinuousClock.now; #expect(await Listener.wakes(m) == .newData); #expect(ContinuousClock.now - start < .seconds(8)); #expect(phone.rings[.teaser]?.at == at(12) && toward(m) == "a park")
        // And when a part of iOS doesn't answer, it still hears from the app.
        phone.getStuck(); #expect(await Listener.wakes(m, within: .milliseconds(200)) == .noData)
        #expect(m.listens < m.awake && day().m.listens + day().m.settles < .seconds(27) && day().m.awake + day().m.settles < .seconds(27))
    }
    @Test func somebodyWhoHasItOpenIsLeftAlone() async throws {
        let (m, phone, door, _) = try await hung(); await m.wake(); let (set, heard) = (phone.rings, door.heard); door.has(.water); #expect(await Listener.wakes(m) == .noData); #expect(door.heard == heard && phone.rings == set)
    }
    /// They've turned it off without a signal, and the server doesn't know. So it wakes the app, and that takes the bell down and does nothing else.
    @Test func aWakeThatNobodyWantsAnyMoreIsTheLast() async throws {
        let (m, phone, door, _) = try await hung(); await m.wake(); door.go(away: true); m.getCoached(false); try await until { door.asks.last?.do == "unbell" && m.stall.coachBell?.missed != nil }; m.rest(); let set = phone.rings.mapValues(\.at), heard = door.heard
        door.go(away: false); hands.now = at(10.5); #expect(await Listener.wakes(m) == .noData); #expect(m.stall.coachBell == nil && door.asks.last?.do == "unbell" && phone.rings.mapValues(\.at) == set); #expect(door.heard <= heard + 1, "it only hears that it's over")
        #expect(phone.rings.values.allSatisfy { $0.note.subtitle == nil }, "and nothing is the coach's any more")
    }
    /// What wakes it has nothing in it. Whatever has words is for somebody to read, and does nothing here.
    @Test func onlyAnEmptyOneWakesIt() {
        #expect(Listener.isWake(["aps": ["content-available": 1]])); for other in [["aps": ["alert": ["loc-key": "A friend asked you along"]]], ["aps": ["content-available": 1, "alert": "Come on"]], ["aps": ["content-available": 1], "knock": "x", "about": "y"], ["aps": [:] as [String: Any]], [:]] as [[AnyHashable: Any]] { #expect(!Listener.isWake(other), "\(other)") }
    }
}
