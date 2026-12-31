@testable import SweetWalkCore
import Foundation
import Synchronization
import Testing
@testable import SweetWalk

/// The app by itself: what it asks, what it looks at while nobody has it open, what's set to ring, and what comes of an answer. What it says and when is worked out in the kit. The phone here is one in memory, so nobody is ever asked anything.
@MainActor struct ByItselfTests {
    /// A clock that only moves when it's told to.
    private final class Hands: Sendable { private let time = Mutex(Date.distantPast); var now: Date { get { time.withLock { $0 } } set { time.withLock { $0 = newValue } } } }
    private let hands = Hands(), all = Lets(calendar: .yes, notices: .yes)
    private func at(_ hour: Double, day: Int = 0) -> Date { let c = Calendar.current; return c.date(byAdding: .day, value: day, to: c.startOfDay(for: .now))! + hour * 3600 }
    private func event(_ from: Double, _ to: Double, day: Int = 0) -> Entry { Entry(title: "Dentist", place: "12 Hill Street", at: Dot(40.7, -74), from: at(from, day: day), to: at(to, day: day), note: "Bring the letter") }
    /// Half past nine, somebody who's busy until noon and again from two, and who'd go to a park. A park has no door, so none of this depends on what day it is. Where the places say when they're open, it's dumplings.
    private func day(_ lets: Lets? = nil, agrees: Bool = true, busy: [(Double, Double)] = [(9, 12), (14, 15)], _ world: FakeWorld = FakeWorld(), vault: Vault? = nil, _ stall: Stall? = nil) -> (m: StallModel, phone: StandInPhone, diary: Jotter) {
        let diary = Jotter(Dictionary(uniqueKeysWithValues: busy.enumerated().map { ("theirs \($0)", event($1.0, $1.1)) })), phone = StandInPhone(lets ?? all, agrees: agrees, diary: diary)
        hands.now = at(9.5)
        // They've asked to hear about the next walk, but for whoever hasn't been asked for anything yet.
        var theirs = stall ?? Stall(now: at(9.5), secret: .random(in: .min ... .max)); if (lets ?? all).notices != .unasked { theirs.tellsMe = true }
        let m = open(phone, diary, world, vault, theirs); guard stall == nil else { return (m, phone, diary) }
        _ = world.shops == nil ? m.add("a park", .place) : m.add("dumplings", .food); m.change { $0.afterDark = true; $0.latestHour = 23 }; return (m, phone, diary)
    }
    /// The app as iOS starts it, on that phone.
    private func open(_ phone: StandInPhone, _ diary: Jotter, _ world: FakeWorld = FakeWorld(), _ vault: Vault? = nil, _ stall: Stall? = nil) -> StallModel {
        var world = world; world.diary = diary; let hands = hands, m = StallModel(stall: stall, vault: vault, clock: { hands.now }) { [world] _ in world }; m.moment = .milliseconds(20)
        (m.agenda, m.bell, m.alarm, m.diary) = (phone, phone, phone, diary); return m
    }
    private func vault() -> Vault { Vault(url: .temporaryDirectory.appending(path: "\(UUID().uuidString)/stall.json")) }
    private func own(_ diary: Jotter) -> [Entry] { diary.all.filter { !$0.key.hasPrefix("theirs") }.map(\.value) }
    private func isTheirs(_ diary: Jotter) -> Bool { diary.all.filter { $0.key.hasPrefix("theirs") }.values.allSatisfy { $0.title == "Dentist" } }
    /// It's been opened in the morning, and has found something for noon.
    private func found(_ world: FakeWorld = FakeWorld(), vault: Vault? = nil) async throws -> (m: StallModel, phone: StandInPhone, diary: Jotter, about: Outing.ID) {
        let (m, phone, diary) = day(nil, world, vault: vault); await m.wake(); try await until { phone.rings[.teaser]?.note.about != nil }; m.rest(); return (m, phone, diary, phone.rings[.teaser]!.note.about!)
    }

    // MARK: Asking

    /// Nobody is asked anything by opening the app. The calendar comes first, and telling them only after that. The gaps in their day are theirs right away.
    @Test func oneQuestionAfterTheOther() async throws {
        let (m, phone, _) = day(Lets()); await m.wake(); #expect(phone.asked.isEmpty && m.needs == nil && m.taken.isEmpty && m.look(of: m.now).open.count == 1)
        func later() -> Choice? { m.stall.restOfToday(busy: m.taken, now: m.now, calendar: m.calendar) }
        #expect(later()?.gaps.isEmpty == true); await m.letItSee(); #expect(phone.asked == ["calendar"] && m.needs?.button == .tellMe && m.taken.count == 2 && later()?.gaps.count == 2 && m.look(of: m.now).open.count > 1)
        #expect(!m.tellsMe && phone.rings.isEmpty, "a yes to one isn't a yes to the other"); m.tellMe(true); try await until { phone.asked == ["calendar", "notices"] && m.needs?.button == nil && !phone.rings.isEmpty }
        // A plan that's been still for a while asks about reminders too, and by then they've said.
        await m.look(); await m.yes(); await m.askToRemind(); #expect(phone.asked.count == 2)
    }
    @Test func aNoIsTheEndOfIt() async throws {
        let (m, phone, _) = day(Lets(), agrees: false); await m.wake(); await m.letItSee(); #expect(m.needs == nil && m.sees?.button == .settings && m.taken.isEmpty && !m.look(of: m.now).open.isEmpty)
        for _ in 0..<2 { await m.wake(); await m.letItSee() }; #expect(phone.asked == ["calendar"])
    }
    /// On both devices the board went on asking after a no, until the app was opened again: iOS had their answer, and its record didn't yet.
    @Test(arguments: [false, true]) func whatTheyHaveJustSaidCounts(agrees: Bool) async throws {
        let (m, phone, _) = day(Lets(), agrees: agrees); await m.wake(); #expect(m.lets?.calendar == .unasked); phone.fallBehind(); await m.letItSee()
        #expect(phone.asked == ["calendar"] && m.lets?.calendar == (agrees ? .yes : .no) && m.readsCalendar == agrees && m.taken.isEmpty == !agrees && m.sees?.button == (agrees ? nil : .settings))
        for _ in 0..<2 { await m.wake(); await m.letItSee() }; #expect(phone.asked == ["calendar"], "and nobody is asked twice")
    }
    /// The app looks at what it may as soon as it's back in front, and that's when iOS's question goes away. Whoever began to look before the answer doesn't put the old one back.
    @Test func anAnswerIsNotUndoneByAnOlderLook() async throws {
        let (m, phone, _) = day(Lets(), agrees: false); await m.wake(); phone.holdOne(); let early = Task { await m.wake() }; try await until { phone.isHolding }
        await m.letItSee(); #expect(m.lets?.calendar == .no); phone.letGo(); await early.value; #expect(m.lets?.calendar == .no && m.sees?.button == .settings)
    }
    /// A gap in their day is an answer to when. What goes up leaves in the one they've tapped, and so does another time for it. Nothing's planned by that.
    @Test func aGapTheyTapIsWhen() async throws {
        let (m, _, _) = day(busy: [(9, 12), (14, 15), (18, 23)]); await m.wake(); let gaps = m.look(of: m.now).open; try #require(gaps.count == 2); #expect(m.taken.count == 3)
        for gap in gaps { let ask = try #require(gap.ask(for: .usual(m.stall.rules))); await m.look(for: ask, in: gap); let up = try #require(m.stall.current); #expect(gap.leave.contains(up.leave) && up.miss == nil && m.stall.ask == ask, "\(up.leave)") }
        let gap = gaps[0]; await m.better(.badTime); await m.better(in: gap); let up = try #require(m.stall.current); #expect(gap.leave.contains(up.leave) && m.stall.wish == .badTime && m.stall.plan == nil, "\(up.leave)")
    }

    // MARK: By itself

    /// It was opened once in the morning. The word for today is set with the place in it, the ones for the days after say less, and it would like to be woken. None of that waits for iOS.
    @Test func everythingIsSetAhead() async throws {
        let (m, phone, _, about) = try await found(), rings = phone.rings, first = try #require(rings[.teaser]), walk = try #require(m.stall.foundAhead(now: m.now)?.outing)
        #expect(about == walk.id && first.at == at(12) && walk.leave == at(12) + 600 && first.note.answers.map(\.reply) == [.yes, .anotherTime, .notToday] && first.note.body.contains("Lucky Fold"))
        #expect(rings.count == 4 && Set(rings.values.map { Calendar.current.startOfDay(for: $0.at) }).count == 4, "one a day, and no more of them than it says without an answer")
        #expect(rings.filter { $0.key != .teaser }.allSatisfy { $0.value.note.about == nil && !$0.value.note.body.contains("Lucky Fold") } && phone.wakes == at(7, day: 1) && m.stall.plan == nil)
    }
    /// Woken by iOS on a phone nobody's looking at, it comes to the same walk as somebody who opens it: the same place at the same time for the same thing, and the same words about it.
    @Test func aLookByItselfIsALookLikeAnyOther() async throws {
        let some = ["a park", "a bookshop", "a museum", "a lake", "a view"]
        for _ in 0..<6 {
            var s = Stall(now: at(9), secret: .random(in: .min ... .max)); for words in some { s.add(Want(words, .place)!) }; s.rules.afterDark = true; s.rules.latestHour = 23; s.looked(from: Dot(40.71, -74), now: at(9))
            let (front, bell, _) = day(nil, FakeWorld(), s); await front.wake(); try await until { front.stall.foundAhead(now: front.now) != nil }; let it = try #require(front.stall.foundAhead(now: front.now)?.outing)
            let world = FakeWorld(knowsWhere: false), (behind, phone, _) = day(nil, world, s); await behind.lookByItself(); let same = try #require(behind.stall.foundAhead(now: behind.now)?.outing)
            #expect(it.want.id == same.want.id && it.spot.key == same.spot.key && it.leave == same.leave && it.minutes == same.minutes, "\(it.want.words), \(same.want.words)")
            #expect(phone.rings[.teaser]?.at == bell.rings[.teaser]?.at && phone.rings[.teaser]?.note.title == bell.rings[.teaser]?.note.title && behind.stall.lastLook?.isCut == false && behind.stall.plan == nil && phone.isThrough)
            #expect(await world.asked.forecasts == 1); #expect(phone.asked.isEmpty)
        }
    }
    /// It only looks when there's somebody to tell, somewhere to start from and nothing planned, and it doesn't look twice for the same word.
    @Test func itLooksOnlyWhenThatsOfUse() async throws {
        func looks(_ lets: Lets, _ change: (StallModel) -> Void = { _ in }, from: Dot? = Dot(40.71, -74)) async -> Bool {
            var s = Stall(now: at(9), secret: 7); s.add(Want("a park", .place)!); s.rules.afterDark = true; if let from { s.looked(from: from, now: at(9)) }
            let world = FakeWorld(), (m, _, _) = day(lets, world, s); change(m); await m.lookByItself(); return await !world.asked.searches.isEmpty
        }
        #expect(await looks(all)); #expect(await !looks(Lets(calendar: .no, notices: .yes))); #expect(await !looks(Lets(calendar: .yes, notices: .no))); #expect(await !looks(all, { $0.tellMe(false) })); #expect(await !looks(all, from: nil), "nobody says where they are, and it doesn't ask")
        let world = FakeWorld(), (m, _, _, _) = try await found(world), before = await world.asked.searches.count; hands.now = at(10); await m.lookByItself(); #expect(await world.asked.searches.count == before, "the word for noon stands")
        hands.now = at(12); await m.lookByItself(); #expect(await world.asked.searches.count == before, "it has just come, and they could still say yes to it")
    }
    /// iOS gives it half a minute. What was set before stays, and My kind of walk says that it had to stop.
    @Test func itStopsInTime() async throws {
        let usual = day().m; #expect(usual.awake + usual.settles < .seconds(25))
        var s = Stall(now: at(9), secret: 7); s.add(Want("a park", .place)!); s.rules.afterDark = true; s.looked(from: Dot(40.71, -74), now: at(9)); var slow = FakeWorld(); slow.streets = SlowStreets(search: .seconds(30), time: .zero)
        let (m, phone, _) = day(nil, slow, s); m.awake = .milliseconds(300); let start = ContinuousClock.now; await m.lookByItself(); #expect(ContinuousClock.now - start < .seconds(3))
        #expect(m.stall.lastLook?.isCut == true && m.needs?.text.contains("ran out of time") == true); let first = try #require(phone.rings[.teaser]); #expect(first.at == at(12) && first.note.about == nil && !first.note.body.contains("Lucky Fold") && phone.wakes != nil, "it says less, and tries again")
        // The look was quick, and then a part of iOS doesn't answer. This one knows about where they are as well, because without that there'd be no look.
        let (quick, stuck, _) = day(nil, FakeWorld(), s); stuck.getStuck(); quick.settles = .milliseconds(300); let then = ContinuousClock.now; await quick.lookByItself(); #expect(ContinuousClock.now - then < .seconds(5) && !stuck.isThrough && stuck.rings[.teaser]?.note.about != nil)
    }

    // MARK: Answers

    /// "I'm in", on a phone where the app isn't running. iOS starts it for this without a window, and that's enough: it's the plan, it's in their calendar, there's a word ten minutes before, and the helper has read the place's page. Nobody has ordered anything.
    @Test func imInWithoutOpeningIt() async throws {
        let vault = vault(), shops = Shops(["Lucky Fold": 8...22]), (_, phone, diary, about) = try await found(FakeWorld(shops: shops), vault: vault), runner = FakeRunner(); hands.now = at(12) + 120
        let m = open(phone, diary, FakeWorld(runner: runner, shops: shops), vault); await m.answer(.yes, about: about)
        let plan = try #require(m.stall.plan); #expect(plan.id == about && plan.leave == at(12) + 600 && own(diary).map(\.from) == [plan.leave] && isTheirs(diary) && phone.asked.isEmpty && phone.isThrough)
        #expect((phone.rings[.nudge]?.at ?? .distantPast) < hands.now, "ten minutes before it is over by now, and iOS lets a word for then go")
        #expect(phone.rings.filter { $0.key != .nudge }.values.allSatisfy { !Calendar.current.isDate($0.at, inSameDayAs: plan.leave) }, "nothing more is said about that day")
        try await until { m.stall.run?.news?.order.cents != nil }; #expect(await runner.asks.allSatisfy { switch $0 { case .go(let t): t.items.isEmpty && t.purse == nil; case .news, .cards: true; default: false } }); #expect(m.stall.purse == nil && m.stall.run?.isSet != true)
        // It's there when they open it, and in the app that iOS starts the next time.
        let next = open(phone, diary, FakeWorld(), vault); #expect(next.stall.plan?.id == about && next.stall.isNoted)
        // The same tap a second time changes nothing.
        await m.answer(.yes, about: about); #expect(m.stall.plan?.id == about && own(diary).count == 1)
    }
    /// With half an hour to go, the word to leave is set as well.
    @Test func theWordBeforeLeavingIsSet() async throws {
        let (m, phone, _) = day(busy: [(9, 10), (14, 15)]); await m.wake(); try await until { phone.rings[.teaser]?.note.about != nil }; m.rest(); let ring = try #require(phone.rings[.teaser]); hands.now = ring.at + 5
        await m.answer(.yes, about: ring.note.about); let plan = try #require(m.stall.plan); #expect(plan.leave > hands.now + 600 && phone.rings[.nudge]?.at == plan.leave - 600)
    }
    @Test func anotherTimeOpensTheBoard() async throws {
        let (m, phone, diary, about) = try await found(); hands.now = at(12) + 60; await m.answer(.anotherTime, about: about)
        guard let want = m.wants?.want else { Issue.record("\(String(describing: m.wants))"); return }; #expect(want.words == "a park" && m.stall.plan == nil && own(diary).isEmpty && phone.rings[.nudge] == nil)
    }
    /// "Not today" is the end of it for that day, also after the app was closed, and nobody asks why.
    @Test func notToday() async throws {
        let vault = vault(), (m, phone, diary, about) = try await found(vault: vault), phase = m.stall.phase; hands.now = at(12) + 60; await m.answer(.notToday, about: about)
        func isQuiet() -> Bool { phone.rings.values.allSatisfy { !Calendar.current.isDate($0.at, inSameDayAs: hands.now) } && !phone.rings.isEmpty }
        #expect(isQuiet() && m.stall.phase == phase && m.stall.plan == nil && own(diary).isEmpty && m.wants == nil && phone.asked.isEmpty)
        let again = open(phone, diary, FakeWorld(), vault); hands.now = at(15); await again.lookByItself(); #expect(isQuiet()); await again.wake(); again.rest(); #expect(isQuiet())
    }
    /// A yes that comes when it's past the time says so, and makes nothing of it.
    @Test func tooLate() async throws {
        let (m, phone, diary, about) = try await found(); hands.now = at(12.5); await m.answer(.yes, about: about)
        let ring = try #require(phone.rings[.nudge]); #expect(ring.note == m.words.tooLate(at(12) + 600) && ring.at < hands.now + 5 && ring.note.answers.isEmpty && m.stall.plan == nil && own(diary).isEmpty)
        // One about something nobody knows of any more.
        await m.answer(.yes, about: UUID()); #expect(phone.rings[.nudge]?.note == m.words.tooLate(nil) && m.stall.plan == nil)
    }
    /// A tap on the word itself puts up what it was about. It's a suggestion like any other, and no yes.
    @Test func aTapOnItPutsItUp() async throws {
        let (m, _, diary, about) = try await found(); hands.now = at(12) + 30; await m.opened(by: .teaser); #expect(m.stall.phase == .offer(m.stall.current!) && m.stall.current?.id == about && m.stall.plan == nil && own(diary).isEmpty)
        // Nothing was found, and it said it would find something.
        var s = Stall(now: at(9), secret: 7); s.add(Want("a park", .place)!); s.rules.afterDark = true; s.rules.latestHour = 23; let (other, _, _) = day(nil, FakeWorld(), s); await other.opened(by: .teaser2); #expect(other.stall.current?.spot.name == "Lucky Fold")
        // One about something else opens the app and no more.
        let (still, _, _) = day(); let was = still.stall; await still.opened(by: .nudge); #expect(still.stall == was)
    }

    // MARK: When their day changes

    /// Dumplings at noon, said yes to in the morning, with the app closed.
    private func planned(_ world: FakeWorld = FakeWorld(), vault: Vault? = nil) async throws -> (m: StallModel, phone: StandInPhone, diary: Jotter, plan: Outing) {
        let (m, phone, diary, about) = try await found(world, vault: vault); await m.answer(.yes, about: about); let plan = try #require(m.stall.plan); #expect(phone.rings[.nudge]?.at == plan.leave - 600); return (m, phone, diary, plan)
    }
    @Test(arguments: [Reply.later, .keep, .drop]) func somethingLandsOnIt(_ reply: Reply) async throws {
        let vault = vault(), (_, phone, diary, plan) = try await planned(vault: vault); #expect(phone.wakes != nil, "it looks again before then"); hands.now = at(10); diary.all["theirs new"] = event(12, 13)
        let m = open(phone, diary, FakeWorld(), vault); await m.lookByItself(); let ring = try #require(phone.rings[.clash]), later = try #require(m.stall.later)
        #expect(ring.note.about == plan.id && ring.note.answers.map(\.reply) == [.later, .keep, .drop] && ring.note.answers.allSatisfy { !$0.opens } && ring.note == m.words.clashed(m.stall, now: m.now)! && ring.at < hands.now + 60, "\(ring)")
        // Looked at again, it isn't said again.
        phone.cancel(.clash); hands.now += 7200 / 4; await m.lookByItself(); #expect(phone.rings[.clash] == nil)
        let again = open(phone, diary, FakeWorld(), vault); await again.answer(reply, about: plan.id)
        switch reply {
        case .later: try await until { own(diary).map(\.from) == [later.leave] }; #expect(again.stall.plan?.leave == later.leave && later.leave >= at(13) && phone.rings[.nudge]?.at == later.leave - 600)
        case .keep: #expect(again.stall.phase == .going(again.stall.plan!) && again.stall.plan?.leave == plan.leave && own(diary).map(\.from) == [plan.leave] && phone.rings[.nudge]?.at == plan.leave - 600); hands.now += 600; await again.lookByItself(); #expect(phone.rings[.clash] == nil && again.stall.plan?.leave == plan.leave, "they've said")
        default: try await until { own(diary).isEmpty }; #expect(again.stall.plan == nil && phone.rings[.nudge] == nil && phone.rings.values.allSatisfy { !Calendar.current.isDate($0.at, inSameDayAs: plan.leave) })
        }
        #expect(isTheirs(diary) && phone.asked.isEmpty)
    }
    /// Walks are planned for them at four in the morning, and the word about that waits until eight. Whoever opens the app before then sees them there and takes one off, and nothing rings about that one any more: neither that word nor the one before leaving. The one that stays keeps its own.
    @Test func aWalkTheyTakeOffIsNeverRungAbout() async throws {
        var s = Stall(now: at(4), secret: 7); s.add(Want("a park", .place)!); s.add(Want("a bookshop", .place)!); s.rules.afterDark = true; s.rules.latestHour = 23; s.looked(from: Dot(40.71, -74), now: at(4)); s.getHelp(true); s.setRhythm(Rhythm(times: 2), now: at(4), calendar: .current)
        let (m, phone, _) = day(nil, FakeWorld(), s); hands.now = at(4); await m.lookByItself(); let word = try #require(phone.rings[.planned]); #expect(m.stall.lined.count == 2 && word.at == m.stall.rules.first(on: hands.now, m.calendar) && word.at > hands.now + 3600, "\(word)")
        hands.now = at(5); await m.wake(); #expect(phone.rings[.planned] == nil); let off = try #require(m.stall.lined.first); #expect(phone.rings.values.contains { $0.note.about == off.id }); #expect(m.skip(off.id))
        try await until { !phone.rings.values.contains { $0.note.about == off.id } && phone.rings[.nudge]?.note.about == m.stall.lined.first?.id }; #expect(m.stall.lined.count == 1 && phone.rings[.planned] == nil)
    }
    /// A look while it's closed can also find that it's going to rain. Then nobody is told to leave, so they have to hear why, and once is enough.
    @Test func whoeverIsntToldToLeaveHearsWhy() async throws {
        let sky = Weather(Weather.fine()), (m, phone, _, plan) = try await planned(FakeWorld(weather: sky)); sky.turn(Weather.fine(rain: 90)); hands.now = plan.leave - 3600; await m.lookByItself()
        let ring = try #require(phone.rings[.clash]); #expect(m.stall.reasonToStay?.isRain == true && phone.rings[.nudge] == nil && ring.note == m.words.clashed(m.stall, now: m.now)! && ring.note.about == plan.id && ring.note.answers.isEmpty && ring.at < hands.now + 60)
        // One sentence on a locked phone. When it starts and when it's dry again are on the board.
        #expect(ring.note.body.hasPrefix("Rain is likely before you're home.") && m.words.turned(m.stall, now: m.now) != nil, "\(ring.note)")
        phone.cancel(.clash); hands.now += 1200; await m.lookByItself(); #expect(m.stall.hasTurned && phone.rings[.clash] == nil && phone.rings[.nudge] == nil)
        // It has passed, so there's a word before leaving again.
        sky.turn(Weather.fine()); hands.now += 700; await m.lookByItself(); let still = try #require(m.stall.plan); #expect(m.stall.phase == .going(still) && still.id == plan.id && phone.rings[.nudge]?.at == plan.leave - 600 && phone.rings[.clash] == nil)
    }
    /// With the app open it's on the board at once, and nothing rings. The times on "When?" change as well, and what isn't in the way stays where it is.
    @Test func whileItsOpen() async throws {
        let (m, phone, diary, plan) = try await planned(); await m.wake(); let eye = Task { await m.keepAnEyeOnIt() }; defer { eye.cancel() }; try await until { phone.isHeard }
        diary.all["theirs new"] = event(16, 17); phone.change(); try await until { m.taken.count == 3 }; #expect(m.stall.phase == .going(m.stall.plan!))
        diary.all["theirs other"] = event(12, 13); phone.change(); try await until { m.stall.phase == .closed(.busy) }; #expect(m.stall.plan?.id == plan.id && phone.rings[.clash] == nil && m.stall.later != nil)
        // It's off again, and so is the board.
        diary.all["theirs other"] = nil; phone.change(); try await until { m.stall.phase == .going(m.stall.plan!) }; #expect(m.stall.plan?.leave == plan.leave)
    }
    /// The same for a walk it has only found. Something five minutes after they'd be home is too close, so it looks again right away, and the word is about one that fits.
    @Test func aGapThatsGone() async throws {
        let (m, phone, diary, _) = try await found(); await m.wake(); let eye = Task { await m.keepAnEyeOnIt() }; defer { eye.cancel() }; try await until { phone.isHeard }
        let was = try #require(m.stall.foundAhead(now: m.now)?.outing), new = DateInterval(start: was.home + 300, duration: 1800)
        diary.all["theirs new"] = Entry(title: "Dentist", place: "", at: Dot(0, 0), from: new.start, to: new.end, note: ""); phone.change()
        try await until { m.stall.foundAhead(now: m.now).map { $0.outing.id != was.id } ?? false }
        let now = try #require(m.stall.foundAhead(now: m.now)?.outing); #expect(now.home + 600 <= new.start || now.leave >= new.end); #expect(!phone.rings.values.contains { $0.note.about == was.id })
    }
    /// With an order at it, the answers that would let go of that are given on the board, where it says what happens to it. Nothing is called off from a notification.
    @Test func whatsOrderedIsAskedAboutOnTheBoard() async throws {
        let runner = FakeRunner(), (m, phone, diary, plan) = try await planned(FakeWorld(runner: runner, shops: Shops(["Lucky Fold": 8...22]))); m.spend(1500); try await until { m.stall.deal != nil }; m.haveItReady(); try await until { m.stall.run?.isSet == true && m.stall.toSay == nil }
        hands.now = at(10); diary.all["theirs new"] = event(12, 13); await m.lookByItself(); let ring = try #require(phone.rings[.clash]), before = await runner.asks.count
        #expect(ring.note.answers.filter(\.opens).map(\.reply).contains(.drop) && ring.note.answers.first { $0.reply == .keep }?.opens == false)
        for reply in [Reply.drop, .later] { await m.answer(reply, about: plan.id); #expect(m.stall.plan?.id == plan.id && m.stall.phase == .closed(.busy) && m.stall.run?.isSet == true) }
        #expect(await runner.asks.dropFirst(before).allSatisfy { if case .stop = $0 { false } else { true } }); #expect(own(diary).count == 1)
        // On the board it's the same tap as any change of plan. Before they've left the order is only set, so it goes with it, and the helper hears that.
        m.changeOfPlan(); #expect(m.stall.plan == nil && m.stall.run?.isOff == true); try await until { own(diary).isEmpty && m.stall.toSay == nil }; #expect(await runner.asks.contains { if case .stop = $0 { true } else { false } })
    }

    // MARK: Quiet

    /// Whoever has let it do everything, and never asked to hear about the next walk, doesn't. The words that belong to a plan come all the same.
    @Test func nothingIsSetBeforeTheyAskForIt() async throws {
        let (m, phone, _) = day(); m.tellMe(false); let kept = m.stall; var unsaid = kept; unsaid.saysNothing = nil; hands.now = at(9.5)
        let quiet = StandInPhone(all), n = open(quiet, Jotter(), FakeWorld(), nil, unsaid); await n.wake(); n.rest(); await n.lookByItself(); #expect(quiet.rings.isEmpty && quiet.wakes == nil && !n.tellsMe && n.needs?.button == .tellMe)
        await n.look(); n.no(nil); try await Task.sleep(for: .milliseconds(1300)); #expect(quiet.rings.isEmpty); await n.look(); await n.yes(); #expect(quiet.rings[.nudge] != nil && OnPhone.Kind.teasers.allSatisfy { quiet.rings[$0] == nil }); #expect(phone.rings.isEmpty)
    }
    /// One switch, and it says nothing by itself. What's asked for still comes: the word before a walk they've said yes to.
    @Test func oneSwitchTurnsItOff() async throws {
        let (m, phone, _, _) = try await found(); await m.wake(); m.tellMe(false); #expect(!m.tellsMe && phone.rings.isEmpty && phone.wakes == nil && m.needs?.button == nil); m.rest(); #expect(phone.rings.isEmpty)
        await m.look(); await m.yes(); await m.askToRemind(); #expect(Set(phone.rings.keys).isSubset(of: [.nudge, .weather])); m.changeOfPlan()
        m.tellMe(true); try await until { !phone.rings.isEmpty }; #expect(phone.wakes != nil)
    }
    /// The first opening of a day puts one suggestion up by itself. When nothing is found, it's the start screen and no message, and nobody is asked where they are for it.
    @Test func theFirstOpeningOfADayPutsOneUp() async throws {
        let (m, _, _) = day(); await m.wake(); #expect(m.stall.phase == .empty && m.greets == 0, "not on the first day"); hands.now += 86400
        await m.wake(); guard case .offer = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }; #expect(m.greets == 1 && m.stall.ask == nil); m.leave(); hands.now += 600; await m.wake(); #expect(m.stall.phase == .empty && m.greets == 1)
        hands.now += 86400; m.opens = "along"; await m.wake(); #expect(m.stall.phase == .empty && m.greets == 1, "they came for a friend")
    }
    /// A link or a notification has opened the app, and iOS says so before the app is up or a moment later. Then what they came for is all that's up, and the day after that it's as it was.
    @Test func itStaysAwayWhenTheyCameForSomething() async throws {
        // There's a forecast for all four of those days.
        let sky = Sky(hours: (0..<120).map { Sky.Hour(start: at(Double($0)), end: at(Double($0 + 1)), tempF: 61, windMph: 5, rainPct: 0) }, alerts: [])
        let (m, _, _) = day(nil, FakeWorld(weather: Weather(sky))); await m.wake(); m.rest(); hands.now += 86400; m.comesForThis(); await m.wake(); #expect(m.stall.phase == .empty && m.greets == 0)
        m.rest(); hands.now += 86400; let up = Task { await m.wake() }; try await until { m.stall.phase == .looking }; m.comesForThis(); #expect(m.stall.phase == .empty); await up.value; #expect(m.stall.phase == .empty && m.greets == 1)
        m.rest(); m.comesForThis(); m.rest(); hands.now += 86400; await m.wake(); #expect(m.greets == 2 && m.stall.current != nil, "it isn't about the day after that")
        // The word about a walk has said that it finds something, so that's what's looked for, and it stays up.
        let (n, _, _) = day(); await n.wake(); n.rest(); hands.now += 86400; let other = Task { await n.wake() }; try await until { n.stall.phase == .looking }; await n.opened(by: .teaser2); #expect(n.stall.current != nil); await other.value; #expect(n.stall.current != nil)
        // "Another time" under it asks when.
        let (l, _, _, about) = try await found(); l.rest(); await l.answer(.anotherTime, about: about); #expect(l.wants != nil); hands.now += 86400; l.wants = nil; await l.wake(); #expect(l.greets == 0)
    }
    /// Nobody asked for it, so when there's none it's the start screen without a word, and iOS asks them nothing for it. The place they've told it to keep is enough.
    @Test func theOneByItselfSaysAndAsksNothing() async throws {
        for world in [FakeWorld(trouble: .offline), FakeWorld(minutes: 90)] { let (m, _, _) = day(Lets(), world); await m.wake(); hands.now += 86400; await m.wake(); #expect(m.greets == 1 && m.stall.phase == .empty, "\(m.stall.phase)") }
        let asked = Mutex(0); var world = FakeWorld(); world.knowsWhere = false; world.isAskedWhere = { asked.withLock { $0 += 1 } }; func count() -> Int { asked.withLock { $0 } }
        let (m, phone, _) = day(Lets(), world); await m.wake(); hands.now += 86400; await m.wake(); #expect(m.greets == 0 && m.stall.phase == .empty && count() == 0 && phone.asked.isEmpty)
        var s = Stall(now: at(9), secret: 7); s.add(Want("a park", .place)!); s.rules.afterDark = true; s.rules.latestHour = 23; s.keep(around: try #require(Whereabouts("Elm Street", town: "Riverside", Dot(40.71, -74))))
        let (near, bell, _) = day(Lets(), world, s); await near.wake(); hands.now += 86400; await near.wake(); #expect(near.greets == 1 && near.stall.current != nil && count() == 0 && bell.asked.isEmpty)
        near.leave(); await near.look(); #expect(count() > 0, "whoever taps is asked, the way it always was")
    }
    /// The large model hears of it from whoever has said yes to that, and from nobody else.
    @Test(arguments: [nil, false, true]) func theOneByItselfGoesByTheirYes(_ yes: Bool?) async throws {
        let world = FakeWorld(runner: FakeRunner()), (m, _, _) = day(Lets(), world); for words in ["dumplings", "soup"] { _ = m.add(words, .food) }; if let yes { m.getHelp(yes) }; await m.wake(); #expect(await world.asked.notes.isEmpty)
        hands.now += 86400; await m.wake(); #expect(m.greets == 1 && m.stall.current != nil); #expect(await world.asked.notes.isEmpty == (yes != true)); if yes != true { #expect(await world.asked.wishes.isEmpty) }
    }
    /// The board about reminders fits whatever iOS has been told by then. A yes at setup says that something may ring, and not what, so it asks which, once. After a no to iOS there's nothing to pick, and nobody is asked again.
    @Test func theBoardFitsWhatIOSHasBeenTold() async throws {
        let both = Reminds(before: true, there: true)
        func plan(_ lets: Lets, agrees: Bool = true) async -> (m: StallModel, phone: StandInPhone) { let (m, phone, _) = day(lets, agrees: agrees); await m.wake(); await m.look(); await m.yes(); return (m, phone) }
        // iOS was told yes at setup, since the app was opened, and isn't asked again.
        let (m, phone) = await plan(all); await m.askToRemind(); await m.offerToRemind(); #expect(m.offersReminders && phone.rings[.nudge] != nil)
        await m.remindMe(Reminds(before: false, there: true)); #expect(!m.offersReminders && phone.asked.isEmpty && phone.rings[.nudge] == nil && m.reminds.hasPrefix("When you should be there"))
        await m.offerToRemind(); #expect(!m.offersReminders, "it comes once")
        // Nobody has been asked yet. iOS hears of a yes, and of nothing before that.
        let (n, new) = await plan(Lets(calendar: .yes)); await n.offerToRemind(); #expect(n.offersReminders && new.asked.isEmpty && new.rings[.nudge] == nil); await n.remindMe(both); #expect(new.asked == ["notices"] && new.rings[.nudge] != nil)
        // A no to iOS, now or before that. The plan says so, the settings say where that can be changed, and neither the board nor iOS comes back to it.
        for isAsked in [false, true] {
            let (no, bell) = await plan(Lets(calendar: .yes, notices: isAsked ? .no : .unasked), agrees: false); await no.offerToRemind(); #expect(no.offersReminders == !isAsked); if !isAsked { await no.remindMe(both) }
            let asked = bell.asked, out = try #require(no.stall.plan); #expect(asked == (isAsked ? [] : ["notices"]) && no.unreminded(out) != nil && no.remindersOff != nil && bell.rings[.nudge] == nil)
            for _ in 0..<2 { await no.wake(); await no.offerToRemind() }; #expect(!no.offersReminders && bell.asked == asked)
        }
        // They've said which on a phone they had before, and iOS on this one doesn't know that yet.
        var s = Stall(now: at(9), secret: 7); s.add(Want("a park", .place)!); s.rules.afterDark = true; s.rules.latestHour = 23; s.remind(Reminds(before: true, there: false)); let (moved, theirs, _) = day(Lets(calendar: .yes), FakeWorld(), s)
        await moved.wake(); await moved.look(); await moved.yes(); await moved.offerToRemind(); #expect(!moved.offersReminders && theirs.asked == ["notices"] && theirs.rings[.nudge] != nil)
        // With less than ten minutes to go it waits for the next plan.
        let (late, bell) = await plan(Lets(calendar: .yes)); hands.now = try #require(late.stall.plan).leave - 590; await late.offerToRemind(); #expect(!late.offersReminders && bell.asked.isEmpty)
    }
    /// In the settings a yes makes iOS ask as well. Switching one off asks nobody anything.
    @Test func theSettingsAskOnlyAfterAYes() async throws {
        let (m, phone, _) = day(Lets(calendar: .yes)); await m.wake(); #expect(m.reminds == "Asks the first time"); m.remind(before: false); try await Task.sleep(for: .milliseconds(100)); #expect(phone.asked.isEmpty && m.reminds == "When you should be there")
        m.remind(before: true); try await until { phone.asked == ["notices"] }; #expect(m.stall.reminds == Reminds(before: true, there: true) && !m.tellsMe, "the third is a yes of its own")
    }
    /// Each of the two about a walk comes only if it's picked, and nothing about a plan comes for whoever wants neither.
    @Test func onlyThePickedRemindersCome() async throws {
        let all = Lets(calendar: .yes, notices: .yes), (m, phone, _) = day(all); await m.wake(); await m.look(); await m.yes(); #expect(phone.rings[.nudge] != nil)
        await m.remindMe(Reminds(before: false, there: true)); #expect(phone.rings[.nudge] == nil); m.setOff(); try await until { phone.rings[.arrival] != nil }
        m.remind(there: false); #expect(phone.rings[.arrival] == nil && !m.stall.remindsBefore && !m.stall.remindsThere && m.reminds == "When there's time for a walk", "the third one stays: \(m.reminds)")
        let (n, bell, _) = day(all); await n.wake(); await n.look(); await n.remindMe(Reminds(before: false, there: false)); await n.yes(); n.setOff(); #expect(bell.rings[.nudge] == nil && bell.rings[.arrival] == nil)
    }
    /// Four in a row that nobody answered, and it's quiet until they open the app.
    @Test func quietAfterFour() async throws {
        // There's a forecast for all of those days, so there's always something to say.
        let sky = Sky(hours: (0..<300).map { Sky.Hour(start: at(Double($0)), end: at(Double($0 + 1)), tempF: 61, windMph: 5, rainPct: 0) }, alerts: []), (m, phone, _, _) = try await found(FakeWorld(weather: Weather(sky))); var came = Set<Date>()
        for hour in 0..<(24 * 9) { let now = at(9.5) + Double(hour) * 3600; for ring in phone.rings.values where ring.at <= now && ring.at > hands.now { came.insert(ring.at) }; hands.now = now; if let wakes = phone.wakes, wakes <= now { await m.lookByItself() } }
        #expect(came.count == 4 && phone.rings.isEmpty, "\(came.sorted())"); await m.wake(); m.rest(); #expect(!phone.rings.isEmpty)
    }

    // MARK: Without any of it

    /// Each of the eight ways to let it do some of it. A walk goes the way it always did, nobody's asked anything, and it says what it would need.
    @Test(arguments: 0..<8) func itWorksWithoutAnyOfIt(_ some: Int) async throws {
        func said(_ bit: Int) -> Lets.Leave { some & bit != 0 ? .yes : .no }; let lets = Lets(calendar: said(1), notices: said(2), background: some & 4 != 0), (m, phone, diary) = day(lets)
        await m.wake(); #expect(m.needs == m.words.needs(lets, m.stall, now: m.now)); await m.look(for: .minutes(25, .laterToday)); let walk = try #require(m.stall.current)
        #expect(lets.calendar == .no || !m.taken.contains { $0.start < walk.home && $0.end > walk.leave }); await m.yes(); await m.askToRemind(); #expect(m.stall.plan?.id == walk.id && (phone.rings[.nudge] != nil) == (lets.notices == .yes)); #expect((m.unreminded(walk) != nil) == (lets.notices == .no), "the plan stands, and says when nobody will remind them")
        if lets.calendar == .yes { try await until { own(diary).count == 1 } } else { #expect(own(diary).isEmpty && m.mayPutIn) }
        m.rest(); await m.lookByItself(); #expect(m.stall.plan?.id == walk.id); await m.wake(); m.setOff(); try await until { if case .walking = m.stall.phase { true } else { false } }; m.arrive(); m.say(.sweet); m.doneAsking(); m.rest()
        #expect(phone.asked.isEmpty && m.stall.phase == .closed(.finished) && phone.rings[.clash] == nil && (phone.wakes != nil) == (lets.calendar == .yes)); #expect(lets.calendar == .yes || phone.rings.count <= 1, "one word about the next sign, the way it always was")
    }
    /// A copy without a phone behind it, such as a staged board or practice, has none of it and misses none of it.
    @Test func nobodyToAsk() async throws {
        let m = StallModel(clock: { Staged.opening }) { _ in FakeWorld() }; _ = m.add("dumplings", .food); await m.wake(); #expect(m.lets == nil && m.why == nil && m.needs == nil && m.taken.isEmpty)
        let may = await m.askForCalendar(); #expect(!may); await m.lookByItself(); await m.answer(.yes, about: UUID()); m.rest(); #expect(m.stall.plan == nil && m.stall.unasked?.area == nil && m.stall.unasked?.rings.isEmpty != false, "and nothing's kept about where they are")
    }

    // MARK: Before the phone was ever unlocked

    /// iOS can wake the app after a restart, before anybody has unlocked the phone. Then the file can't be read yet. It's neither written over nor put aside, and everything's back once it can be.
    @Test func aFileNobodyCanReadYet() async throws {
        let vault = vault(), (_, phone, diary, about) = try await found(vault: vault), path = vault.url.path(percentEncoded: false), kept = try Data(contentsOf: vault.url)
        func lock(_ isLocked: Bool) throws { try FileManager.default.setAttributes([.posixPermissions: isLocked ? 0 : 0o600], ofItemAtPath: path) }
        let set = phone.rings; try lock(true); defer { try? lock(false) }; let m = open(phone, diary, FakeWorld(), vault); #expect(m.stall.wants.isEmpty && !set.isEmpty)
        hands.now = at(12) + 60; await m.lookByItself(); await m.answer(.yes, about: about); m.rest(); #expect(m.stall.plan == nil && phone.wakes == hands.now + 3600 && phone.rings == set, "it tries again in an hour, and what was set to ring still is: \(phone.rings.count) of \(set.count)"); try lock(false); #expect(try Data(contentsOf: vault.url) == kept)
        await m.answer(.yes, about: about); #expect(m.stall.plan?.id == about && m.stall.wants.map(\.words) == ["a park"])
        // Whoever holds it in their hand has unlocked it. A file that can't be read then never will be, so it's put aside and they can start.
        try lock(true); let hand = open(phone, diary, FakeWorld(), vault); await hand.wake(); _ = hand.add("dumplings", .food); #expect(vault.load()?.wants.map(\.words) == ["dumplings"])
        let aside = try #require(try FileManager.default.contentsOfDirectory(at: vault.url.deletingLastPathComponent(), includingPropertiesForKeys: nil).first { $0.lastPathComponent.contains("set-aside") })
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: aside.path(percentEncoded: false)); #expect(try JSONDecoder().decode(Stall.self, from: Data(contentsOf: aside)).plan?.id == about, "and nothing in it is lost")
    }
}

extension OutsideTests {
    /// Everything that leaves the phone when it looks by itself, and all of what it writes down about that. What they have on isn't in it, not even when it is.
    @Test func aLookByItselfTellsNobodyWhatTheyHaveOn() async throws {
        Tap.clean(); var lines: [ReceiptLine] = []; let start = Calendar.current.startOfDay(for: .now), now = start + 9.5 * 3600, odd = (start + 13 * 3600 + 7 * 60, start + 14 * 3600 + 23 * 60)
        let diary = Jotter(["theirs": Entry(title: "Dentist", place: "12 Hill Street", at: Dot(40.7, -74), from: odd.0, to: odd.1, note: "Bring the letter")]), phone = StandInPhone(diary: diary); var world = FakeWorld()
        var s = Stall(now: now, secret: 7); for words in ["dumplings", "good bread"] { s.add(Want(words, .food)!) }; s.rules.afterDark = true; s.rules.latestHour = 23; s.looked(from: Dot(40.7128, -74.0061), now: now - 3600)
        func looked(_ s: Stall) async -> StallModel { let m = StallModel(stall: s, clock: { now }) { print in world = FakeWorld(diary: diary, link: outside { lines.append($0); print($0) }, asksForTheSky: true); return world }; (m.agenda, m.bell, m.alarm, m.diary) = (phone, phone, phone, diary); await m.lookByItself(); return m }
        // Whoever hasn't asked to hear about the next walk isn't looked for, and then nothing goes anywhere.
        let unasked = await looked(s); #expect(unasked.taken.isEmpty && Tap.requests.isEmpty && Tap.letters.isEmpty && lines.isEmpty && unasked.stall.receipt.isEmpty && phone.rings.isEmpty)
        s.tellsMe = true; let m = await looked(s)
        #expect(m.taken == [DateInterval(start: odd.0, end: odd.1)] && m.stall.foundAhead(now: now) != nil, "it did go by it")
        let sent = Tap.requests.map { "\($0.httpMethod ?? "") \($0.url!) \($0.allHTTPHeaderFields ?? [:])" } + Tap.letters, asked = await world.asked.searches.map(\.query); #expect(sent.contains { $0.contains("api.weather.gov") } && !Tap.letters.isEmpty && !asked.isEmpty && !lines.isEmpty && !m.stall.receipt.isEmpty)
        let clock = [odd.0, odd.1].flatMap { then in ["HH:mm", "H:mm", "h:mm", "HH.mm"].map { form in let write = DateFormatter(); write.locale = Locale(identifier: "en_US_POSIX"); write.dateFormat = form; return write.string(from: then) } + ["\(Int(then.timeIntervalSince1970))", then.formatted(.iso8601)] }
        for words in sent + asked + (lines + m.stall.receipt).flatMap({ [$0.to, $0.sent] }) { for theirs in ["Dentist", "Hill Street", "letter", "alendar"] + clock { #expect(!words.contains(theirs), "\(theirs) got out in \(words)") } }
        // And where from is only about a kilometer.
        #expect(!(sent + asked).contains { $0.contains("40.7128") || $0.contains("74.0061") } && sent.contains { $0.contains("40.71,-74.01") })
    }
}
