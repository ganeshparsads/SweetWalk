import Foundation
import Testing
@testable import SweetWalkCore

private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
private func from(_ start: Date, _ end: Date) -> DateInterval { DateInterval(start: start, end: end) }

/// Something lands on a plan. They hear it, and they answer it, on the board or right from the lock screen.
struct ClashTests {
    /// Dumplings at five, home by twelve to six.
    private static func plan(_ leave: Date = at(17), _ change: (inout Stall) -> Void = { _ in }) -> Stall {
        var s = somebody { $0.rules.latestHour = 21; change(&$0) }, r = SplitMix(2); s.look(for: .want(s.wants[0]), now: at(9), calendar: cal)
        func out(_ want: Want, _ name: String, _ leave: Date) -> Outing { var o = Outing(want: want, spot: spot(name), leave: leave, hour: clear().hours[17]); o.outlook = .init(asked: at(9), mayOrder: true); o.card = SweetWalkCoreTests.card(open("11-22")); return o }
        let pick = s.pick(.up([out(s.wants[0], "Lucky Fold", leave)], beside: [[out(want("a bookshop", .place), "Second Chapter", at(19))]]), now: at(9), calendar: cal, using: &r)
        s.putUp(pick!, now: at(9)); s.yes(now: at(9), calendar: cal); return s
    }
    private static func check(_ s: inout Stall, _ busy: [DateInterval], _ sky: Sky? = clear(from: at(0), hours: 156), now: Date = at(14), leaving: Date? = nil) {
        var r = SplitMix(4); s.check(sky, asked: now, leaving: leaving, busy: busy, at: home, now: now, calendar: cal, using: &r)
    }
    private static let call = from(at(17), at(18, 5))

    // MARK: They hear it

    @Test func theyHearIt() throws {
        var s = Self.plan(); let plan = try #require(s.plan), taste = s.taste; Self.check(&s, []); #expect(!s.hasTurned && words.clashed(s, now: at(14)) == nil && s.clash(in: [Self.call]) == Self.call)
        Self.check(&s, [Self.call]); #expect(s.phase == .closed(.busy) && s.hasTurned && s.plan?.id == plan.id && s.landed == Self.call && s.reasonToStay == nil && s.mayGoAnyway && s.taste == taste)
        let later = try #require(s.later); #expect(later.leave == at(18, 15) && later.spot == plan.spot && later.want == plan.want)
        // On the board, and on the lock screen.
        #expect(words.turned(s, now: at(14)) == .init(sign: ["SOMETHING", "CAME UP"], spoken: "Something came up", text: "Something's at 5 now. 6:15 works too.", source: "Your calendar", means: nil))
        let note = try #require(words.clashed(s, now: at(14))); #expect(note.title == "Dumplings at 5:00?" && note.body == "Something's at 5 now. 6:15 works too." && note.about == plan.id)
        #expect(note.answers == [.init(reply: .later, words: "6:15"), .init(reply: .keep, words: "Keep 5:00"), .init(reply: .drop, words: "Drop it")])
        Tongue.$pretend.withValue(.spanish) {
            let es = Words(calendar: cal, locale: Locale(identifier: "es_US")).clashed(s, now: at(14))!
            #expect(es.title == "¿Dumplings a las 5:00?" && es.body == "Ahora hay algo a las 5. A las 6:15 también se puede." && es.answers.map(\.words) == ["6:15", "Seguir a las 5:00", "Dejarlo"], "\(es)")
        }
        // It's still there after the app was closed.
        let was = s; s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); s.wake(now: at(14, 30), calendar: cal); #expect(s == was)
    }
    /// Another time is one when they're free, in the light and dry, and as close to the plan's as there is: later that day, or else earlier, or else on another one.
    @Test func whichOtherTime() {
        func later(_ busy: [DateInterval], _ sky: Sky? = clear(from: at(0), hours: 156), hours: Int = 21) -> Date? { var s = Self.plan { $0.rules.latestHour = hours }; Self.check(&s, busy, sky); return s.later?.leave }
        #expect(later([Self.call, from(at(18, 30), at(19))]) == at(19)); #expect(later([Self.call], hours: 18) == at(16), "it has to be over ten minutes before five")
        let next = later([from(at(14), at(23))]); #expect(next.map { cal.isDate($0, inSameDayAs: at(9, day: 13)) } == true, "\(String(describing: next))"); #expect(later([Self.call], clear(from: at(0), hours: 156) { $0.rainPct = $0.start >= at(18) && $0.start < at(0, day: 13) ? 90 : 0 }) == at(16))
        #expect(later([from(at(14), at(0, day: 20))]) == nil)
        var s = Self.plan(); Self.check(&s, [from(at(14), at(0, day: 20))]); let note = words.clashed(s, now: at(14)); #expect(note?.body == "You're busy all through it now." && note?.answers.map(\.reply) == [.keep, .drop], "\(String(describing: note))")
        // Nobody knows the weather, so nobody knows another good time either. The word comes all the same.
        s = Self.plan(); Self.check(&s, [Self.call], nil); #expect(s.phase == .closed(.busy) && s.later == nil && words.clashed(s, now: at(14))?.body == "Something's at 5 now.")
    }
    /// Its own event is no clash, wherever it stands, and neither is what they'd only be a little late back for.
    @Test func notEverythingIsOne() async {
        var s = Self.plan(); let diary = Jotter([:]); while let jot = s.toNote(words, isOpen: true, now: at(9)) { s.note(await diary.take(jot), for: jot) }
        #expect(s.isNoted); Self.check(&s, [from(at(17), at(17, 48))]); #expect(!s.hasTurned); Self.check(&s, [from(at(17), at(17, 48)), Self.call]); #expect(s.landed == Self.call)
        for busy in [from(at(16), at(17)), from(at(17, 48), at(19)), from(at(17, 55), at(19))] { var s = Self.plan(); Self.check(&s, [busy]); #expect(!s.hasTurned, "\(busy)") }
        // Half of it is on the way there.
        s = Self.plan(); Self.check(&s, [from(at(15), at(17, 20))]); #expect(words.turned(s, now: at(14))?.text == "You're busy until 5:20 now. 5:30 works too.")
        // Whoever is just leaving knows what they have on, and whoever is out can't be told.
        s = Self.plan(); Self.check(&s, [Self.call], now: at(16, 50), leaving: at(16, 50)); #expect(!s.hasTurned); s.setOff(now: at(17)); Self.check(&s, [Self.call], now: at(17, 5)); #expect(s.landed == nil && !s.hasTurned)
    }
    /// A door that's shut or the weather is the bigger news, and what they do about that looks at the calendar as well.
    @Test func whatComesFirst() {
        let wet = clear(from: at(0), hours: 156) { $0.rainPct = $0.start < at(19) ? 90 : 0 }; var s = Self.plan(); Self.check(&s, [Self.call], wet); #expect(s.reasonToStay?.isRain == true && s.landed == nil && s.later.map { $0.leave >= at(19) } == true)
        // Gone anyway: then the other thing is still news.
        s.goAnyway(now: at(14), calendar: cal); Self.check(&s, [Self.call], wet); #expect(s.landed == Self.call && s.phase == .closed(.busy))
        s.goAnyway(now: at(14), calendar: cal); Self.check(&s, [Self.call], wet); #expect(!s.hasTurned && s.plan?.outlook?.despite.isEmpty == false)
        // It was moved away again, so there's nothing in the way any more.
        s = Self.plan(); Self.check(&s, [Self.call]); Self.check(&s, []); #expect(!s.hasTurned && s.plan != nil && s.others.map(\.spot.name) == ["Second Chapter"])
    }
    /// Once, right away, unless they're in the middle of something or asleep. Never too late to do something about it.
    @Test func whenTheyHearIt() {
        func rings(_ busy: [DateInterval], now: Date, _ leave: Date = at(17)) -> Date? { var s = Self.plan(leave); Self.check(&s, busy, now: now); return s.newsRings(busy: busy, now: now, calendar: cal) }
        let there = at(14) + 5; #expect(rings([Self.call], now: at(14)) == there); #expect(rings([Self.call, from(at(13), at(15))], now: at(14)) == at(15), "after the meeting")
        #expect(rings([Self.call, from(at(13), at(16, 45))], now: at(14)) == there, "after that it would be too late"); #expect(rings([from(at(17, day: 13), at(18, day: 13))], now: at(23), at(17, day: 13)) == at(8, day: 13), "not at night")
        #expect(rings([], now: at(14)) == nil)
        // Whoever has heard about it isn't told again. Something else is news.
        var s = Self.plan(); Self.check(&s, [Self.call]); s.newsIsTold(at: at(14)); Self.check(&s, [Self.call], now: at(14, 30)); #expect(s.hasTurned && s.newsRings(busy: [Self.call], now: at(14, 30), calendar: cal) == nil)
        let more = [Self.call, from(at(17, 15), at(19))]; Self.check(&s, more, now: at(15)); #expect(s.newsRings(busy: more, now: at(15), calendar: cal) == at(15) + 5)
        // One that's set but hasn't come yet is set again, and only the last one counts.
        s = Self.plan(); let busy = [Self.call, from(at(13), at(15))]; Self.check(&s, busy); s.newsIsTold(at: at(15)); #expect(s.newsRings(busy: busy, now: at(14, 10), calendar: cal) == at(15))
    }
    /// A look with the app closed can find that nobody's there any more, or that it's going to rain. Then nobody is told to set off, so they have to hear why. What to do about it is on the board.
    @Test func aShutDoorAndTheWeatherToo() throws {
        func check(_ s: inout Stall, _ hours: String?, _ sky: Sky, now: Date) { var r = SplitMix(4); s.check(sky, asked: now, cards: hours.map { [spot("Lucky Fold").key: card(open($0))] } ?? [:], busy: [], at: home, now: now, calendar: cal, using: &r) }
        let dry = clear(from: at(0), hours: 156), wet = clear(from: at(0), hours: 156) { $0.rainPct = $0.start >= at(16) && $0.start < at(19) ? 90 : 0 }
        // Shut is shut, however long it is until then.
        var s = Self.plan(); let plan = try #require(s.plan); check(&s, "8-16", dry, now: at(10)); #expect(s.phase == .closed(.shut) && s.newsRings(busy: [], now: at(10), calendar: cal) == at(10) + 5)
        let note = try #require(words.clashed(s, now: at(10))); #expect(note.title == "Dumplings at 5:00?" && note.body.hasPrefix("Lucky Fold shuts at 4") && note.body.hasSuffix(" works too.") && note.about == plan.id && note.answers.isEmpty, "\(note)")
        s.newsIsTold(at: at(10)); check(&s, "8-16", dry, now: at(12)); #expect(s.hasTurned && s.newsRings(busy: [], now: at(12), calendar: cal) == nil, "once")
        // Rain that's hours away can pass, and there's a quiet word for that. Shortly before it's this one.
        s = Self.plan(); check(&s, nil, wet, now: at(10)); #expect(s.reasonToStay?.isRain == true && s.newsRings(busy: [], now: at(10), calendar: cal) == nil && words.warning(s, now: at(10))?.at == at(16))
        check(&s, nil, wet, now: at(16)); #expect(words.warning(s, now: at(16)) == nil && s.newsRings(busy: [], now: at(16), calendar: cal) == at(16) + 5 && words.clashed(s, now: at(16))?.body.hasPrefix("Rain is likely before you're home.") == true)
        s.newsIsTold(at: at(16)); check(&s, nil, wet, now: at(16, 20)); #expect(s.newsRings(busy: [], now: at(16, 20), calendar: cal) == nil, "once")
        // Something else than what they've heard is news again.
        check(&s, "8-16", wet, now: at(16, 30)); #expect(s.phase == .closed(.shut) && s.newsRings(busy: [], now: at(16, 30), calendar: cal) == at(16, 30) + 5)
        // None of the answers to a clash means anything here.
        for reply in [Reply.later, .keep, .drop] { let was = s.storm; #expect(s.answer(reply, about: plan.id, now: at(16, 30), calendar: cal) == .opens && s.storm == was) }
    }

    // MARK: They answer it

    @Test func sixFifteen() async throws {
        var s = Self.plan(); let plan = try #require(s.plan), diary = Jotter([:]); while let jot = s.toNote(words, isOpen: true, now: at(9)) { s.note(await diary.take(jot), for: jot) }
        let busy = [Self.call] + diary.all.values.map { from($0.from, $0.to) }; Self.check(&s, busy); #expect(s.answer(.later, about: plan.id, now: at(14), calendar: cal) == .done)
        #expect(s.plan?.id == plan.id && s.plan?.leave == at(18, 15) && s.phase.outing != nil && s.others.map(\.spot.name) == ["Second Chapter"], "the same plan, an hour and a quarter later")
        // Their calendar moves with it, and there's still one event.
        while let jot = s.toNote(words, isOpen: true, now: at(14)) { s.note(await diary.take(jot), for: jot) }; #expect(diary.all.values.map(\.from) == [at(18, 15)])
        Self.check(&s, [Self.call] + diary.all.values.map { from($0.from, $0.to) }, now: at(15)); #expect(!s.hasTurned)
    }
    @Test func keepItOrDropIt() throws {
        var s = Self.plan(); let plan = try #require(s.plan), taste = s.taste; Self.check(&s, [Self.call]); let was = s
        #expect(s.answer(.keep, about: plan.id, now: at(14), calendar: cal) == .done && s.plan?.id == plan.id && s.plan?.leave == at(17) && !s.hasTurned)
        Self.check(&s, [Self.call], now: at(16)); #expect(!s.hasTurned, "they've said so already"); Self.check(&s, [Self.call, from(at(17, 15), at(19))], now: at(16)); #expect(s.hasTurned, "but not about that one")
        s = was; #expect(s.answer(.drop, about: plan.id, now: at(14), calendar: cal) == .done && s.plan == nil && s.phase == .closed(.declined(nil)) && s.taste == taste && s.canGoBack, "nobody asks why")
        s.back(now: at(14)); let again = try #require(s.plan); #expect(again.id == plan.id && s.phase == .going(again))
        // An answer to an old word changes nothing new.
        s = was; for reply in [Reply.later, .keep, .drop] { #expect(s.answer(reply, about: UUID(), now: at(14), calendar: cal) == .opens && s.plan == was.plan && s.storm == was.storm) }
        var fine = Self.plan(); for reply in [Reply.later, .keep, .drop] { let had = fine.phase; #expect(fine.answer(reply, about: fine.plan?.id, now: at(14), calendar: cal) == .opens && fine.phase == had) }
    }
    /// What's ordered or held isn't let go of from the lock screen, and it says so before anything is.
    @Test func nothingArrangedGoesSilently() throws {
        let busy = [from(at(12, 30), at(13, 30))]; for (cents, times) in [(950, []), (0, AheadTests.times), (950, AheadTests.times)] as [(Int, [Date])] {
            var s = AheadTests.plan(cents: cents, times: times)
            let table = News.Booking(state: .booked, what: News.Booking.aTable, times: times, starts: at(12, 45), party: 2, number: "T7"), order = News.Order(state: .none, items: cents > 0 ? ["dumplings"] : [], cents: cents)
            if !times.isEmpty { s.hold(try #require(s.openings(now: at(9))?.deal(at: at(12, 45), for: 2)), pens: FakePens(), now: at(9)); for _ in 0..<2 { AheadTests.hear(&s, order: order, booking: table) } }
            if cents > 0 { s.haveItReady(now: at(9)); AheadTests.hear(&s, order: .init(state: .waiting, items: ["dumplings"], cents: cents), booking: times.isEmpty ? nil : table) }
            let plan = try #require(s.plan); #expect(s.isArranged(plan)); var r = SplitMix(4); s.check(clear(from: at(0), hours: 156), asked: at(10), busy: busy, at: home, now: at(10), calendar: cal, using: &r); #expect(s.landed == busy[0]); let was = s
            for up in words.clashed(s, now: at(10))!.answers { #expect(up.opens == (up.reply != .keep), "\(up)") }
            for reply in [Reply.later, .drop] { #expect(s.answer(reply, about: plan.id, now: at(10), calendar: cal) == .opens && s.run == was.run && s.plan == was.plan && s.storm == was.storm) }
            if !times.isEmpty { #expect(s.later == nil, "a table isn't there later"); #expect(words.turned(s, now: at(10))?.means == "Your table at Lucky Fold is still held.") }
            // On the board they say it themselves, and then it's called off the way a change of plan does it.
            var gone = s; gone.changeOfPlan(now: at(10)); #expect(gone.plan == nil && gone.run?.isOff != false); if let later = s.later { var moved = s; moved.take(later, now: at(10)); #expect(moved.plan == nil && moved.current?.id == later.id && moved.run?.isOff != false, "it goes up once more, for a new yes") }
            #expect(s.answer(.keep, about: plan.id, now: at(10), calendar: cal) == .done && s.run == was.run && s.plan?.leave == plan.leave, "and keeping it keeps all of it")
        }
    }
}

/// What can be answered without opening the app, and what that can never do.
struct ReplyTests {
    private static func around(_ now: Date = at(9, 30)) -> Around {
        Around(town: Town([("dumplings", "Lucky Fold", 14)]), busy: [from(at(9), at(12)), from(at(14), at(15))], now: now, helper: Helper(["Lucky Fold": open("11-21").merging(["ways": [["to": "order", "url": "https://luckyfold.example/order"]]]) { $1 }]))
    }
    @Test func imIn() async throws {
        var s = somebody { $0.tellsMe = true }; let up = try #require(await s.lookByItself(Self.around()).first?.walk), before = s; #expect(s.answer(.yes, about: up.id, now: at(12, 1), calendar: cal) == .done)
        #expect(s.plan?.id == up.id && s.plan?.leave == at(12, 10) && s.clash(in: Self.around().busy) == nil && s.taste != before.taste, "it's a yes like any other")
        #expect(s.answer(.yes, about: up.id, now: at(12, 2), calendar: cal) == .done && s.plan?.id == up.id, "twice is once")
        // Whatever was up when the app was closed makes room, but never a walk they're on.
        for change in [{ $0.look(for: .want(dumplings, .now), now: at(9), calendar: cal) }, { $0.phase = .offer(outing("bread")) }, { $0.phase = .paid(outing("bread")) }, { $0.phase = .closed(.offline) }, { $0.phase = .going(outing("bread", leave: at(17, day: 11))) }, { $0.phase = .walking(outing("bread"), since: at(12, day: 11)) }] as [(inout Stall) -> Void] {
            var s = before; change(&s); #expect(s.answer(.yes, about: up.id, now: at(12, 1), calendar: cal) == .done && s.plan?.id == up.id, "\(s.phase)")
        }
        var out = before; out.phase = .walking(outing("bread"), since: at(11, 50)); let phase = out.phase; #expect(out.answer(.yes, about: up.id, now: at(12, 1), calendar: cal) == .opens && out.phase == phase)
        // A plan for another time stays beside it. With one at the same time nobody can say which it is from out there, so it opens the app and asks, and both are what they were.
        let evening = outing("bread", leave: at(17)); var both = before; both.phase = .going(evening); #expect(both.answer(.yes, about: up.id, now: at(12, 1), calendar: cal) == .done && both.plans.map(\.id) == [up.id, evening.id])
        let same = outing("bread", leave: at(12, 20)); var torn = before; torn.phase = .going(same); #expect(torn.answer(.yes, about: up.id, now: at(12, 1), calendar: cal) == .opens && torn.plans.map(\.id) == [same.id] && torn.current?.id == up.id)
    }
    /// Ten minutes after it would have left is still fine, because that's what there is before the next thing. After that, or about something that's long gone, nothing changes, and it says so.
    @Test func tooLate() async throws {
        var s = somebody { $0.tellsMe = true }; let up = try #require(await s.lookByItself(Self.around()).first?.walk), was = s.phase
        var late = s; #expect(late.answer(.yes, about: up.id, now: at(12, 19), calendar: cal) == .done && late.plan?.id == up.id)
        #expect(s.answer(.yes, about: up.id, now: at(12, 20), calendar: cal) == .tooLate(at(12, 10)) && s.phase == was && s.answer(.yes, about: UUID(), now: at(12, 1), calendar: cal) == .tooLate(nil) && s.phase == was)
        #expect(words.tooLate(at(12, 10)) == .init(title: "It's past 12:10 now", body: "Open me and I'll find something.") && words.tooLate(nil).title == "That one's gone by now")
        // "Another time" is about the same thing.
        #expect(s.answer(.anotherTime, about: up.id, now: at(12, 1), calendar: cal) == .asksWhen(dumplings) && s.phase == was && s.answer(.anotherTime, about: nil, now: at(12, 1), calendar: cal) == .asksWhen(dumplings), "the sign is for that as well")
    }
    /// No answer orders, holds or pays for anything, whatever there is to order and whatever it answers. It isn't even handed a pen, so this can only change with `answer` itself.
    @Test func noAnswerIsAYesToAnOrder() async throws {
        var found = somebody { $0.tellsMe = true }; let up = try #require(await found.lookByItself(Self.around()).first?.walk); var plans = [found]
        plans.append(AheadTests.plan(cents: 950, times: AheadTests.times, links: [AheadTests.order, AheadTests.resy]))
        var clash = plans[1], r = SplitMix(4); clash.check(clear(from: at(0), hours: 156), asked: at(10), busy: [from(at(12, 30), at(13, 30))], at: home, now: at(10), calendar: cal, using: &r); #expect(clash.landed != nil); plans.append(clash)
        for s in plans { for reply in Reply.allCases { for id in [up.id, s.plan?.id, nil] {
            var after = s; _ = after.answer(reply, about: id, now: at(12), calendar: cal)
            #expect(after.run?.yes == s.run?.yes && after.run?.seat == s.run?.seat && after.run?.isWanted != true && after.purse == s.purse && after.errands == s.errands && after.current?.done.isEmpty != false, "\(reply)")
        } } }
    }
}
