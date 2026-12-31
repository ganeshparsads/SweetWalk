@testable import SweetWalkCore
import Foundation
import HealthKit
import Synchronization
import Testing
@testable import SweetWalk

/// Finished walks and Apple Health, in the app: when somebody is asked, what goes in after that, and that nothing about it is written down or leaves the phone. The rules are in the kit, and `HealthTests` is about those. Health is one in memory here, so nobody is ever asked anything.
@MainActor struct HealthModelTests {
    /// A clock that only moves when it's told to.
    private final class Watch: Sendable { private let time = Mutex(Staged.opening); var now: Date { get { time.withLock { $0 } } set { time.withLock { $0 = newValue } } } }
    private let watch = Watch()
    private func open(_ stall: Stall? = nil, _ book: Logbook?, vault: Vault? = nil) -> StallModel {
        let watch = watch, m = StallModel(stall: stall, vault: vault, health: book, clock: { watch.now }) { _ in FakeWorld() }; m.moment = .milliseconds(20); m.breath = .milliseconds(20); return m
    }
    /// Dumplings at half past twelve, a walk of eighteen minutes at most, and then they're there. There have been others in the weeks before, also this week unless it's a Monday, and none of them if this is the first one.
    private func walked(_ book: Logbook?, vault: Vault? = nil, isUp: Bool = true, isFirst: Bool = false) async throws -> StallModel {
        var stall = try #require(Staged.model(["-staged", "going", "-want", "dumplings"])).stall; if isFirst { stall.crate = [] }
        let m = open(stall, book, vault: vault); if isUp { await m.wake() }
        try await walk(m); return m
    }
    private func walk(_ m: StallModel) async throws {
        if m.stall.plan == nil { await m.look(for: .minutes(25, .soon)); await m.yes() }
        let plan = try #require(m.stall.plan); watch.now = plan.leave; m.setOff(); guard case .walking = m.stall.phase else { throw Missing() }; watch.now += Double(plan.minutes) * 60; m.arrive()
    }
    private struct Missing: Error {}

    /// The question comes after the walk, iOS's sheet after the yes, and then exactly that walk goes in, of all those there have been.
    @Test func aYesPutsThatWalkInAndTheNextOnesToo() async throws {
        let book = Logbook(), m = try await walked(book), since = watch.now, first = try #require(m.stall.crate.last); #expect(m.asksAfterAWalk == .health && m.stall.crate.count > 10); try await Task.sleep(for: .milliseconds(100)); #expect(book.asked == 0 && book.looks == 0, "nobody has said anything yet")
        await m.putInHealth(true); try await until { m.stall.crate.last?.isInHealth == true }; #expect(m.asksAfterAWalk == nil && book.asked == 1)
        #expect(book.walks == [Workout(id: first.id, way: first.spot?.way ?? .foot, from: since - Double(first.minutes) * 60, to: since)]); #expect(book.went(with: first.id)?.map(\.what) == Measure.allCases)
        try await walk(m); try await until { book.walks.count == 2 }; #expect(book.asked == 1 && m.asksAfterAWalk == nil)
        // Off, and nothing new goes in. What's in there stays.
        await m.putInHealth(false); try await walk(m); try await Task.sleep(for: .milliseconds(150)); #expect(book.walks.count == 2 && m.stall.hasWalksInHealth)
    }
    @Test func aNoIsANo() async throws {
        let book = Logbook(), m = try await walked(book); await m.putInHealth(false); #expect(m.asksAfterAWalk == nil && book.asked == 0); try await walk(m); try await Task.sleep(for: .milliseconds(100)); #expect(m.asksAfterAWalk == nil && book.asked == 0 && book.looks == 0 && book.walks.isEmpty)
        // They've said yes here and no to iOS. The switch says what they want, and beside it stands why nothing comes of it.
        let firm = Logbook(agrees: false), n = try await walked(firm); await n.putInHealth(true); try await Task.sleep(for: .milliseconds(100)); #expect(firm.asked == 1 && firm.walks.isEmpty && firm.looks == 0 && n.healthLeave == .no && n.stall.putsInHealth && n.asksAfterAWalk == nil)
        #expect(n.words.health(n.stall, n.healthLeave).hasPrefix("Health isn't taking walks"))
        // It still says so after the app was started again, also when there's no walk to put in.
        var quiet = n.stall; quiet.crate = []; let back = open(quiet, Logbook(.no)); await back.wake(); try await until { back.healthLeave == .no }
    }
    /// The question has a board for itself, once they've said how it was. It's the only one after that walk: nobody's asked what else gets them out, and the next walk isn't offered on top of it.
    @Test func theQuestionHasABoardAfterTheWalk() async throws {
        // The second walk begins with a look, so it's known where they set out from, and with that what's next.
        let book = Logbook(), m = try await walked(book); try await walk(m); try await until { m.worked != nil }; #expect(!m.asksAboutHealth, "they haven't said how it was"); m.say(.sweet); #expect(m.asksAboutHealth && m.stall.phase == .closed(.finished) && m.next == nil && book.asked == 0)
        await m.putInHealth(true); #expect(!m.asksAboutHealth && book.asked == 1); #expect(m.stall.shows.isEmpty && book.reads.isEmpty, "steps and calories are another question")
        try await walk(m); m.say(.sweet); #expect(!m.asksAboutHealth, "answered is answered")
        // iOS says no. The app goes on, and nothing says that walks are saved.
        let firm = Logbook(agrees: false), n = try await walked(firm); n.say(.sweet); await n.putInHealth(true); #expect(!n.asksAboutHealth && firm.walks.isEmpty && n.words.appleHealth(n.stall, n.healthLeave) == "Off")
    }
    /// iOS's sheet doesn't always come up. A yes that iOS never heard would look like walks being saved, and nobody would be asked again.
    @Test func aYesThatIOSNeverHeardIsNone() async throws {
        let book = Logbook(), m = try await walked(book); book.isBusy = true; m.say(.sweet); #expect(await !m.putInHealth(true)); #expect(m.asksAboutHealth && m.asksAfterAWalk == .health && !m.stall.putsInHealth && book.asked == 0)
        book.isBusy = false; #expect(await m.putInHealth(true)); #expect(!m.asksAboutHealth && m.stall.putsInHealth && book.asked == 1); try await until { book.walks.count == 1 }
    }
    /// The phone goes into a pocket right there, and iOS closes the app. The next time it's opened the question is up again, once, unless they've come for something else.
    @Test func closedBeforeAnAnswerItComesOnceMore() async throws {
        let vault = Vault(url: .temporaryDirectory.appending(path: "\(UUID().uuidString)/stall.json")), m = try await walked(Logbook(), vault: vault); m.say(.sweet); m.healthCameUp(); m.healthCameUp(); m.rest(); await m.wake(); m.rest()
        func again(_ opened: (StallModel) -> Void = { _ in }) async throws -> StallModel { try await Task.sleep(for: .milliseconds(300)); let n = open(nil, Logbook(), vault: vault); opened(n); await n.wake(); return n }
        let told = try await again { $0.wants = .minutes(25) }; #expect(!told.asksAboutHealth, "a word about a walk has opened it"); told.rest()
        let second = try await again(); #expect(second.asksAboutHealth); second.healthCameUp(); second.rest()
        let third = try await again(); #expect(!third.asksAboutHealth && third.asksAfterAWalk == .health, "it's on Profile now")
        // Nobody said how it was, and an hour later nobody's asked that any more.
        let n = try await walked(Logbook()); n.rest(); watch.now += 3601; await n.wake(); #expect(n.stall.phase == .closed(.finished) && n.asksAboutHealth)
    }
    /// What was measured is saved in batches. With the app open it looks again by itself, and with the app put away the next time it's opened.
    @Test func whatComesInLateGoesInAsWell() async throws {
        let book = Logbook(.yes) { _ in [] }, m = try await walked(book); await m.putInHealth(true); try await until { book.looks > 2 }; #expect(book.walks.isEmpty)
        book.measures(Logbook.everything); try await until { book.walks.count == 1 }
        let other = Logbook(.yes) { _ in [] }, n = try await walked(other); await n.putInHealth(true); try await until { other.looks > 0 }; n.rest(); try await Task.sleep(for: .milliseconds(100)); let looks = other.looks; other.measures(Logbook.everything); try await Task.sleep(for: .milliseconds(150)); #expect(other.looks == looks && other.walks.isEmpty)
        await n.wake(); try await until { other.walks.count == 1 }
    }
    /// Closed right after the walk, it goes in when the app is started again, and the time after that not a second time.
    @Test func itGoesInAfterTheAppWasClosed() async throws {
        let vault = Vault(url: .temporaryDirectory.appending(path: "\(UUID().uuidString)/stall.json")), locked = Logbook(.yes); locked.isLocked = true
        let m = try await walked(locked, vault: vault); await m.putInHealth(true); m.rest(); try await Task.sleep(for: .milliseconds(300)); #expect(locked.walks.isEmpty)
        let book = Logbook(.yes), again = open(nil, book, vault: vault); await again.wake(); try await until { again.stall.crate.last?.isInHealth == true }; #expect(book.walks.count == 1); again.rest(); try await Task.sleep(for: .milliseconds(300))
        let looks = book.looks, once = open(nil, book, vault: vault); await once.wake(); try await Task.sleep(for: .milliseconds(200)); #expect(book.looks == looks && book.walks.count == 1)
    }
    /// Only this phone knows of it. It isn't on the list of what went out, because nothing did, and in what's saved there's no more of it than the answer and that the walk went in.
    @Test func nothingAboutItLeavesOrIsKept() async throws {
        let book = Logbook(.yes), m = try await walked(book), before = m.stall; await m.putInHealth(true); try await until { m.stall.crate.last?.isInHealth == true }; #expect(m.stall.receipt == before.receipt)
        var after = m.stall; after.crate[after.crate.count - 1].isInHealth = nil; #expect(after.intoHealth?.isOn == true); after.intoHealth = before.intoHealth; #expect(after == before)
    }
    /// Nothing is read until a switch is on, iOS asks once for each, and what comes back is only in memory.
    @Test func stepsAndCaloriesAreForWhoeverTurnsThemOn() async throws {
        let book = Logbook(.yes), m = try await walked(book), id = try #require(m.stall.crate.last?.id); await m.count(); #expect(book.looks == 0 && book.reads.isEmpty && book.asked == 0 && m.walked(on: id) == nil && m.walkedThisWeek == nil && !m.hasNoNumbers)
        await m.show(.steps, true); #expect(book.reads == [[.steps]] && m.walked(on: id)?.figures.keys.map(\.self) == [.steps]); await m.show(.calories, true); #expect(book.reads == [[.steps], [.energy]] && m.walked(on: id)?.figures.count == 2)
        #expect((m.walkedThisWeek?.figures[.steps] ?? 0) >= (m.walked(on: id)?.figures[.steps] ?? 1)); await m.show(.steps, false); #expect(book.reads.count == 2 && m.walked(on: id)?.figures.keys.map(\.self) == [.calories]); await m.show(.calories, false); #expect(m.walkedThisWeek == nil)
        #expect(!m.stall.putsInHealth, "seeing them and putting walks in there are two things")
        // Erasing everything takes them away at once, also from the board that's still up.
        await m.show(.steps, true); #expect(m.walked(on: id) != nil && m.walkedThisWeek != nil); m.forgetEverything(); #expect(m.walked(on: id) == nil && m.walkedThisWeek == nil && !m.hasNoNumbers)
    }
    /// They come in a moment after the walk, and the board that's up then finds out by itself.
    @Test func theBoardAfterAWalkWaitsForThem() async throws {
        let book = Logbook(.yes) { _ in [] }, m = try await walked(book, isFirst: true), id = try #require(m.stall.crate.last?.id); m.glance = .milliseconds(20); await m.show(.steps, true); let waiting = Task { await m.waitForCount(of: id) }
        try await until { book.looks > 3 }; #expect(m.walked(on: id) == nil && !m.hasNoNumbers); book.measures(Logbook.everything); await waiting.value; #expect(m.walked(on: id) != nil)
        // Whoever has said no to iOS hears that there's nothing, once there should have been something.
        let no = Logbook(agrees: false), n = try await walked(no, isFirst: true); await n.show(.steps, true); #expect(!n.hasNoNumbers); watch.now += Workout.patience; await n.count(); #expect(n.hasNoNumbers && n.walkedThisWeek == nil)
    }
    /// Without the right to it, without Health on the device, and in practice, there's nothing to ask and nothing to switch.
    @Test func whereThereIsNoHealthNothingSaysSo() async throws {
        #expect(AppleHealth.mine == nil, "this copy has no right to it"); #expect(AppleHealth.here(isSigned: true, hasHealth: true) != nil); for (isSigned, hasHealth) in [(true, false), (false, true), (false, false)] { #expect(AppleHealth.here(isSigned: isSigned, hasHealth: hasHealth) == nil) }
        let m = try await walked(nil); #expect(m.health == nil && m.asksAfterAWalk == nil); m.say(.sweet); #expect(!m.asksAboutHealth); await m.putInHealth(true); #expect(!m.stall.putsInHealth)
        #expect(m.practise().day?.health == nil)
    }
    /// iOS's sheet lists these and no others. Putting them with a walk takes the right to save them.
    @Test func whatIOSIsAskedFor() {
        let measured: Set<String> = Set([HKQuantityTypeIdentifier.stepCount, .distanceWalkingRunning, .activeEnergyBurned].map(\.rawValue))
        let reads = Set(AppleHealth.reads.map(\.identifier)), shares = Set(AppleHealth.shares.map(\.identifier))
        #expect(reads == measured); #expect(shares == measured.union([HKObjectType.workoutType().identifier]))
    }
}
