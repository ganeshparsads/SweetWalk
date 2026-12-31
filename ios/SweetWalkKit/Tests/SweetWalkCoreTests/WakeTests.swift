#if os(macOS)
import Foundation
import Testing
@testable import SweetWalkCore

/// Being woken for the coach: when the phone hangs itself on a bell for that, what our server gets to know, how it ends, and what a wake may change. The server is the real one, in a Node beside these.
struct WakeTests {
    private let phone = PhoneName(Data(repeating: 7, count: 32), isTest: false), other = PhoneName(Data(repeating: 8, count: 32), isTest: false)
    /// Busy until noon, and again from two, on each day. Half past nine.
    private static let day = (0..<7).flatMap { [DateInterval(start: at(9, day: 12 + $0), end: at(12, day: 12 + $0)), DateInterval(start: at(14, day: 12 + $0), end: at(15, day: 12 + $0))] }
    private static let plan = CoachPlan(aim: .init(days: 3, minutes: 14, turn: .up), week: .init(days: 1, minutes: 24), next: .init(kind: .park, part: .midday, minutes: 12), because: .further)
    /// Somebody with a coach, who wants to hear about the next walk.
    private func coached(_ change: (inout Stall) -> Void = { _ in }) -> Stall { var s = somebody([dumplings, want("a park", .place)]) { $0.tellsMe = true; $0.getHelp(true) }; s.getCoached(true, now: at(9), calendar: cal); change(&s); return s }
    /// The coach says what it has in mind today.
    private func talk(_ s: inout Stall, _ plan: CoachPlan = plan, now: Date) { if let ask = s.toCoach(pens: FakePens(), now: now, calendar: cal) { s.hear(ask.want == .forget ? .init(.gone) : .init(.set, plan: plan), to: ask, now: now) } }
    private func due(_ s: inout Stall, _ phone: PhoneName?? = .none, may: Bool? = true, isHere: Bool = true, isBack: Bool = false, now: Date = at(9, 30)) -> BellDeed? { s.aboutCoachBell(as: phone ?? self.phone, may: may, isHere: isHere, isBack: isBack, busy: Self.day, now: now, calendar: cal) }
    /// What the app does with it: it goes, and what came of it is kept.
    @discardableResult private func does(_ s: inout Stall, _ wire: Wire, may: Bool? = true, isHere: Bool = true, isBack: Bool = false, now: Date) async -> BellDeed? {
        wire.world.now = now; guard let deed = due(&s, may: may, isHere: isHere, isBack: isBack, now: now) else { return nil }
        s.hear(await CoachBells(carrier: wire).does(deed, Words(calendar: cal).line(for: deed, now: now)), about: deed, now: now, calendar: cal); return deed
    }

    // MARK: When

    @Test func itHangsOnlyWhileAllOfItIsOn() {
        var s = coached(); #expect(due(&s, .some(nil)) == .asksApple && s.coachBell == nil, "first Apple says what it calls the phone")
        guard case .hang(let bell) = due(&s) else { Issue.record("nothing"); return }; #expect(bell.phone == phone && bell.at.count == 16 && bell.word.count == 32 && bell.at != bell.word.prefix(16))
        for (why, may, isHere, change) in [("nobody knows yet what they let it do", nil, true, { _ in }), ("iOS doesn't let it say anything", false, true, { _ in }), ("nobody has it open", true, false, { _ in }),
                                           ("no reminder", true, true, { $0.tellsMe = false }), ("no coach", true, true, { $0.getCoached(false, now: at(9), calendar: cal) }), ("a guest", true, true, { $0.holdBack() }), ("no yes to better picks", true, true, { $0.getHelp(false) }),
                                           ("practice", true, true, { $0.isPractice = true }), ("their walks are planned, and those have reminders of their own", true, true, { $0.setRhythm(Rhythm(times: 3), now: at(9), calendar: cal) })] as [(String, Bool?, Bool, (inout Stall) -> Void)] {
            var s = coached(change); #expect(due(&s, may: may, isHere: isHere) == nil && s.coachBell == nil, "\(why)")
        }
    }
    /// Two hours before the reminder that comes after today, because the first wake is tomorrow at the earliest. What it finds then is still fresh when that comes.
    @Test func itsTwoHoursBeforeTheNextReminder() async throws {
        var s = coached(); let next = try #require(s.headsUps(busy: Self.day, now: at(9, 30), calendar: cal).first { !cal.isDate($0.at, inSameDayAs: at(9)) }); #expect(next.at == at(12, day: 13))
        guard case .hang(let bell) = due(&s) else { Issue.record("nothing"); return }; #expect(bell.half == 28 && bell.time(at(9, 30)) == at(10), "two in the afternoon in Greenwich is ten in New York")
        #expect(Stall.wakesAhead + 3600 <= Stall.fresh, "the server may be an hour late"); #expect(Words(calendar: cal, locale: Locale(identifier: "en_US")).line(for: .hang(bell), now: at(9, 30)) == "Let our server wake the app for your coach, once a day at 10:00")
        // Nothing to say in their days, so it's an hour before those begin.
        #expect(coached { $0.rules.earliestHour = 8 }.halfToWake(busy: [DateInterval(start: at(0), end: at(0, day: 30))], now: at(9, 30), calendar: cal) == 22)
        #expect(CoachBell.half(of: at(20) - 1) == 47 && CoachBell.half(of: at(20)) == 0 && CoachBell.half(of: at(20, 29)) == 0 && CoachBell.half(of: at(20, 30)) == 1)
    }

    // MARK: At our server

    @Test func ourServerWakesItOnceADayAndKnowsNothingElse() async throws {
        let world = World(at(9, 30)), wire = Wire(world); try await world.apple(has: phone); var s = coached(); await does(&s, wire, now: at(9, 30))
        let there = try await world.wakes(), row = try #require(there.first), bell = try #require(s.coachBell); #expect(there.count == 1 && row.phone == phone.bytes.base64url && row.apple == "live" && row.at == bell.at.base64url && row.word != bell.word.base64url && row.next.map { $0 % 48 } == 28)
        let said = try #require(JSONSerialization.jsonObject(with: Data(wire.asked[0].body.utf8)) as? [String: Any]); #expect(Set(said.keys) == ["v", "do", "box", "word", "phone", "apple", "half", "days"] && said["half"] as? Int == 28 && said["days"] as? Int == Agreed.file.days.coach && CoachBell.days == Agreed.file.days.coach)
        // Its own half hour, a day later, and nothing in it.
        world.now = at(9, 59, day: 13); try await world.ring(); #expect(try await world.rang().isEmpty); world.now = at(10, day: 13); try await world.ring(); try await world.ring()
        let rang = try await world.rang(); #expect(rang.count == 1 && rang[0].phone == phone.bytes.base64url && rang[0].payload == #"{"aps":{"content-available":1}}"# && rang[0].about == nil)
    }
    /// Only somebody who opens the app says that they still want this. A wake doesn't, so it ends two weeks after the last time.
    @Test func itsSaidAgainOnceADayAndOnlyByWhoeverOpensIt() async throws {
        let world = World(at(9, 30)), wire = Wire(world); try await world.apple(has: phone); var s = coached(); await does(&s, wire, now: at(9, 30)); let bell = try #require(s.coachBell)
        for now in [at(9, 31), at(15), at(23, 59)] { #expect(await does(&s, wire, now: now) == nil) }; #expect(await does(&s, wire, isHere: false, now: at(10, day: 13)) == nil)
        guard case .hang(let again) = await does(&s, wire, now: at(8, day: 14)) else { Issue.record("not said again"); return }; #expect(again.at == bell.at && again.word == bell.word, "it's the same one"); #expect(try await world.wakes().count == 1)
        // Apple calls the phone something else now.
        let new = due(&s, .some(other), now: at(8, 1, day: 14)); guard case .hang(let renamed)? = new else { Issue.record("\(String(describing: new)), \(String(describing: s.coachBell))"); return }; #expect(renamed.phone == other)
        world.now = at(8, day: 29); try await world.ring(); #expect(try await world.wakes().isEmpty)
    }

    // MARK: How it ends

    @Test func itComesDownWithWhateverItNeeds() async throws {
        for (why, may, change) in [("the coach is off", true, { $0.getCoached(false, now: at(10), calendar: cal) }), ("the reminder is off", true, { $0.tellsMe = false }), ("iOS doesn't let it say anything any more", false, { _ in }), ("signed out", true, { $0.holdBack() }), ("no yes to better picks", true, { $0.getHelp(false) }),
                                   ("the account is gone", true, { $0.coachIsGone() }), ("everything is erased", true, { $0.forgetEverything() })] as [(String, Bool, (inout Stall) -> Void)] {
            let world = World(at(9, 30)), wire = Wire(world); var s = coached(); await does(&s, wire, now: at(9, 30)); #expect(try await world.wakes().count == 1); let was = s.coachBell
            change(&s); #expect(s.owesBell(now: at(9, 31)) || !may, "\(why)")
            // Nobody has to have the app open for that, and what they let it do may not even be known.
            await does(&s, wire, may: may ? nil : false, isHere: false, now: at(9, 31)); #expect(try await world.wakes().isEmpty, "\(why)"); #expect(s.coachBell == nil && !s.owesBell(now: at(9, 31)), "\(why)")
            #expect(wire.asked.last?.does == "unbell" && wire.lines.last == "Our server doesn't wake the app for your coach any more")
            if why.hasPrefix("everything") { guard case .hang(let new)? = due(&s, now: at(9, 40)) else { Issue.record("it stays on, and begins again"); return }; #expect(new.at != was?.at && new.word != was?.word, "with nothing that leads back to the old one") } else { #expect(due(&s, may: may, now: at(9, 40)) == nil, "\(why)") }
        }
    }
    /// Without a signal it's tried again, and as soon as there's one. After two weeks the server has let go by itself.
    @Test func withoutASignalItsStillOwed() async throws {
        let world = World(at(9, 30)), wire = Wire(world); var s = coached(); await does(&s, wire, now: at(9, 30)); s.getCoached(false, now: at(10), calendar: cal); wire.fail { _ in .lost }
        await does(&s, wire, now: at(10)); #expect(s.owesBell(now: at(10))); let tries = wire.asked.count; #expect(await does(&s, wire, now: at(10, 5)) == nil && wire.asked.count == tries, "not at every turn")
        let kept = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(kept.owesBell(now: at(10)), "also when the app is closed")
        var later = kept; #expect(due(&later, may: nil, isHere: false, now: at(10, 15)) != nil); var gone = kept; #expect(due(&gone, may: nil, isHere: false, now: at(10, day: 28)) == nil && gone.coachBell == nil)
        wire.fail(nil); await does(&s, wire, isHere: false, isBack: true, now: at(10, 6)); #expect(try await world.wakes().isEmpty && s.coachBell == nil)
        // The answer to hanging it got lost, so it may hang there. That's taken down as well.
        let second = Wire(World(at(9, 30))); var t = coached(); second.fail { _ in .mute }; await does(&t, second, now: at(9, 30)); #expect(try await second.world.wakes().count == 1); t.tellsMe = false; second.fail(nil); await does(&t, second, now: at(9, 31)); #expect(try await second.world.wakes().isEmpty)
    }
    /// The server from before this says no to it, and that's all right: the next day it may be a newer one.
    @Test func aServerFromBeforeSaysNo() async throws {
        let wire = Wire(World(at(9, 30))); wire.fail { _ in .refuses(404) }; var s = coached(); #expect(await does(&s, wire, now: at(9, 30)) != nil && wire.asked.count == 1); #expect(await does(&s, wire, now: at(20)) == nil)
        var off = s; off.tellsMe = false; #expect(!off.owesBell(now: at(10))); #expect(await does(&off, wire, now: at(10)) == nil && off.coachBell == nil && wire.asked.count == 1, "nothing hangs there, so there's nothing to take down")
        wire.fail(nil); await does(&s, wire, now: at(9, day: 13)); #expect(try await wire.world.wakes().count == 1)
        // What an app from before this has saved knows nothing about it.
        var old = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(coached())) as? [String: Any]); old["coachBell"] = nil; #expect(try JSONDecoder().decode(Stall.self, from: JSONSerialization.data(withJSONObject: old)).coachBell == nil)
    }

    // MARK: What a wake changes

    private static func around(_ now: Date) -> Around { Around(town: Town([("dumplings", "Lucky Fold", 14), (query(for: "a park"), "Heron Park", 9)]), sky: clear(from: at(0), hours: 156), busy: day, now: now, helper: Helper(["Lucky Fold": SweetWalkCoreTests.open("11-21", from: "2026-05-12")], theRestIsOpen: false)) }
    /// It takes the place of what was set for that day, at that time, and says whose idea it is. Everything else stays the way it was.
    @Test func theCoachsPickTakesThePlaceOfWhatWasSet() async throws {
        let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
        var s = coached(); s.looked(from: home, now: at(9, 30)); let food = CoachPlan(aim: Self.plan.aim, week: Self.plan.week, next: .init(kind: .dumplings, part: .midday, minutes: 14), because: nil); talk(&s, food, now: at(9, 30))
        let before = await s.lookByItself(Self.around(at(9, 30))), first = try #require(before.first); #expect(first.walk?.want.words == "dumplings" && first.walk?.isCoached == true && words.note(first).subtitle == "Suggestion from coach")
        #expect(!s.mayLookAhead(now: at(10), calendar: cal) && s.mayLookAhead(isWoken: true, now: at(10), calendar: cal), "the coach may have something else in mind by now, however young the last look is")
        s.coaching!.plan = Self.plan; let after = await s.lookByItself(Self.around(at(10)), isRough: true), now = try #require(after.first)
        #expect(now.walk?.want.words == "a park" && now.walk?.isCoached == true, "\(now)"); #expect(now.at == first.at && after.map(\.at) == before.map(\.at), "one a day, at the same times"); #expect(Tongue.$pretend.withValue(.spanish) { words.note(now).subtitle } == "Sugerencia del entrenador")
        #expect(after.dropFirst().allSatisfy { words.note($0).subtitle == nil }, "nobody has looked at those days yet")
        // Turned off, it isn't the coach's any more. And without one nothing says so.
        for off in [{ $0.getCoached(false, now: at(10), calendar: cal) }, { $0.holdBack() }] as [(inout Stall) -> Void] { var t = s; off(&t); #expect(t.headsUps(busy: Self.day, now: at(10), calendar: cal).allSatisfy { words.note($0).subtitle == nil }) }
        var plain = somebody([dumplings]) { $0.tellsMe = true }; #expect(words.note(try #require(await plain.lookByItself(Self.around(at(9, 30))).first)).subtitle == nil)
    }
    /// What's found before the coach speaks and would do for it stays, with its name, so a yes to it is a yes to this.
    @Test func whatWouldDoForTheCoachStays() async throws {
        var s = coached(), food = Self.plan; food.next.kind = .dumplings; food.next.minutes = 14; let was = try #require(await s.lookByItself(Self.around(at(9, 30))).first?.walk); #expect(was.isCoached == nil)
        var same = Self.plan; same.next.kind = Kind.of(was.want); same.next.minutes = 14; talk(&s, same, now: at(10)); let now = try #require(await s.lookByItself(Self.around(at(10))).first?.walk); #expect(now.id == was.id && now.isCoached == true)
    }
    /// Being woken is no reason to say more than once a day, on a day off, after four that nobody answered, or with a walk on.
    @Test func theLimitsStayWhatTheyAre() async throws {
        func may(_ s: Stall, _ now: Date) -> Bool { s.mayLookAhead(isWoken: true, now: now, calendar: cal) }
        var s = coached(); s.looked(from: home, now: at(9, 30)); await s.lookByItself(Self.around(at(9, 30))); #expect(may(s, at(10)) && !may(s, at(12, 1)), "they've been told, and could still say yes to that")
        #expect(s.unanswered(at(20, day: 16)) == Stall.mostUnanswered && !may(s, at(10, day: 17)), "nobody answers");
        var planned = s; _ = planned.putUpFound(now: at(9, 30), calendar: cal); planned.yes(now: at(9, 30), calendar: cal); #expect(!planned.plans.isEmpty && !may(planned, at(10)))
        var off = s; off.tellsMe = false; #expect(!may(off, at(10)))
        var today = s; today.rest(on: at(10), calendar: cal); #expect(today.headsUps(busy: Self.day, now: at(10), calendar: cal).allSatisfy { !cal.isDate($0.at, inSameDayAs: at(10)) })
    }
}
#endif
