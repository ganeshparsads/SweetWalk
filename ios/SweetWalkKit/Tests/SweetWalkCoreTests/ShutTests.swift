import Foundation
import Testing
@testable import SweetWalkCore

/// A plan is only as good as the door it leads to. The place is asked again before they leave, and whoever would find it shut hears that while there's still something else to do.
struct ShutTests {
    /// What a plan knows about its place: the dish, and until when they're open. The front never says the second, and everything here goes by it all the same.
    private func known(_ o: Outing, _ now: Date) -> String {
        let until: String? = if case .open(let end)? = o.opening(cal) { "Open until \(words.time(end))." } else { nil }
        return [words.sayings(o, now: now).first?.text, until].compactMap(\.self).joined(separator: " ")
    }
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private static let fine = clear(from: at(0), hours: 156), music = want("live music", .place)
    private static var pork: [String: Any] { ["menu": ["all": [["name": "Pork dumplings", "cents": 950]]]] }
    private static var jo: [String: Any] { ["name": "Jo & the Slow Dogs", "starts": "2026-05-12T20:00", "ends": "2026-05-12T22:00", "cents": 1500] }
    private static func both(_ some: [String: Any]...) -> [String: Any] { some.reduce([:]) { $0.merging($1) { $1 } } }
    private static func out(_ want: Want, _ name: String, _ leave: Date, _ says: [String: Any]?) -> Outing {
        let there = spot(name); var o = Outing(want: want, spot: there, leave: leave, hour: clear().hours[15]); o.outlook = .init(asked: at(9), mayOrder: true)
        guard let says else { return o }
        let deck = deck([(there, card(says))]); o.card = deck.card(there, for: want)
        if o.kind.hasShows { switch deck.bill(there, on: leave) { case .sometime(let show): o.showing = show; case .at(let all): o.showing = all.first; case .unsaid: break } }
        return o
    }
    /// A plan for half past three, with a bookshop at the same time beside it and a park at six.
    private static func plan(_ want: Want = dumplings, _ says: [String: Any]? = open("11-21:30"), _ leave: Date = at(15, 30)) -> Stall {
        var s = somebody([want]) { $0.rules.afterDark = true; $0.rules.latestHour = 23 }, r = SplitMix(2); s.look(for: .want(s.wants[0]), now: at(9), calendar: cal)
        let pick = s.pick(.up([out(s.wants[0], "Lucky Fold", leave, says)], beside: [[out(SweetWalkCoreTests.want("a bookshop", .place), "Second Chapter", leave, open("10-19"))], [out(SweetWalkCoreTests.want("a park", .place), "Heron Park", at(18), nil)]]), now: at(9), calendar: cal, using: &r)
        s.putUp(pick!, now: at(9)); s.yes(now: at(9), calendar: cal); return s
    }
    /// What they say by now, by their names.
    private static func check(_ s: inout Stall, _ says: [String: [String: Any]] = [:], _ sky: Sky? = fine, now: Date = at(11), leaving: Date? = nil) {
        var r = SplitMix(4); s.check(sky, asked: now, cards: Dictionary(uniqueKeysWithValues: says.map { (spot($0).key, card($1)) }), leaving: leaving, busy: [], at: home, now: now, calendar: cal, using: &r)
    }
    private func isPlanUp(_ s: Stall) -> Bool { if case .going = s.phase { true } else { false } }
    private func isOut(_ s: Stall) -> Bool { if case .walking = s.phase { true } else { false } }

    /// They hear it before they go, and there's another time for the same thing, and what else was up.
    @Test func theyHearItBeforeTheyGo() throws {
        var s = Self.plan(dumplings, Self.both(open("11-21:30"), Self.pork)); let o = try #require(s.plan), taste = s.taste; #expect(!s.hasTurned && words.turned(s, now: at(11)) == nil)
        Self.check(&s, ["Lucky Fold": Self.both(open("11-15"), Self.pork)])
        #expect(s.phase == .closed(.shut) && s.hasTurned && s.plan?.id == o.id && s.reasonToStay == nil)
        #expect(words.turned(s, now: at(11)) == .init(sign: ["THEY'RE", "SHUT"], spoken: "They're shut", text: "Lucky Fold shuts at 3:00, and you'd get there at 3:44.", source: "Their website, today", means: nil))
        // It's still good before that, and says what they'd get there.
        let later = try #require(s.later); #expect(later.spot.key == o.spot.key && later.want.id == o.want.id && later.leave > at(11) && later.arrive <= at(14, 40) && known(later, at(11)) == "Pork dumplings, $9.50, from their menu. Open until 3:00.")
        #expect(s.otherPlans(now: at(11)).map(\.spot.name) == ["Second Chapter", "Heron Park"])
        // Only the weather is theirs to judge.
        #expect(!s.mayGoAnyway); let was = s; s.goAnyway(now: at(11), calendar: cal); #expect(s == was && words.warning(s, now: at(11)) == nil)
        // It's there after the app was closed, and nothing has been learned from it.
        s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); s.wake(now: at(12), calendar: cal); #expect(s == was && s.taste == taste)
        var next = s; next.take(later, now: at(11)); #expect(next.plan?.id == o.id && next.plan?.leave == later.leave && !next.hasTurned, "one tap moves the plan"); s.seeOthers(now: at(11)); #expect(s.current?.spot.name == "Second Chapter" && s.others.map(\.spot.name) == ["Heron Park"])
    }
    @Test func itSaysWhenTheyreThere() {
        func said(_ says: [String: Any], _ leave: Date = at(15, 30), from day: String = "2026-05-12") -> String? { var s = Self.plan(dumplings, nil, leave); Self.check(&s, ["Lucky Fold": says]); return words.turned(s, now: at(11))?.text }
        for (says, leave, text) in [
            (open("11-16"), at(15, 30), "Lucky Fold shuts at 4:00, and you'd get there at 3:44."), (open("17-21"), at(15, 30), "Lucky Fold opens at 5:00, and you'd get there at 3:44."), (open("11-14:30", "17:30-21"), at(15, 30), "Lucky Fold opens at 5:30, and you'd get there at 3:44."),
            (open("11-21", on: 1..<8), at(15, 30), "Lucky Fold is shut today."), (open("11-21", on: [0, 2, 3]), at(15, 30, day: 13), "Lucky Fold is shut tomorrow."), (open("11-21", on: 0..<4), at(15, 30, day: 16), "Lucky Fold is shut on Saturday."),
            (open("11-15"), at(15, 30, day: 16), "Lucky Fold shuts Saturday at 3:00, and you'd get there at 3:44."), (["hours": ["by": "map", "open": []]], at(15, 30), "Lucky Fold is shut today."),
        ] as [([String: Any], Date, String)] { #expect(said(says, leave) == text) }
        // Twenty minutes are left, so there's nothing to say.
        #expect(said(open("11-16:04")) == nil && said(open("15:44-21")) == nil && said([:]) == nil)
        Tongue.$pretend.withValue(.spanish) {
            var s = Self.plan(dumplings, nil); Self.check(&s, ["Lucky Fold": open("11-15", by: "map")]); let words = Words(calendar: cal, locale: Locale(identifier: "es_US"))
            #expect(words.turned(s, now: at(11)) == .init(sign: ["ESTÁ", "CERRADO"], spoken: "Está cerrado", text: "Lucky Fold cierra a las 3:00, y llegarías a las 3:44.", source: "\u{00A9} colaboradores de OpenStreetMap", means: nil))
        }
    }
    /// What they say now takes the place of what they said this morning. What nobody knows changes nothing.
    @Test func thePlanSaysWhatsKnownNow() {
        var s = Self.plan(dumplings, nil); let was = s; #expect(words.says(s.plan!, now: at(11)) == nil)
        Self.check(&s, [:], nil); #expect(s == was, "no answer, and no forecast")
        Self.check(&s, ["Lucky Fold": Self.both(open("11-20"), Self.pork)]); #expect(isPlanUp(s) && s.plan?.leave == was.plan?.leave && known(s.plan!, at(11)) == "Pork dumplings, $9.50, from their menu. Open until 8:00.")
        Self.check(&s, ["Lucky Fold": open("11-19")], nil); #expect(isPlanUp(s) && known(s.plan!, at(11)) == "Pork dumplings, $9.50, from their menu. Open until 7:00." && s.plan?.hour != nil, "without a forecast too")
        Self.check(&s, ["Somebody Else": open("11-12")]); #expect(isPlanUp(s) && known(s.plan!, at(11)) == "Pork dumplings, $9.50, from their menu. Open until 7:00.")
    }
    /// Their website is down today, so nobody says anything any more. It was still said yesterday.
    @Test func aPageThatsGoneTakesNothingBack() {
        var s = Self.plan(dumplings, Self.both(["read": "2026-05-11"], open("11-20"), Self.pork)); let line = "Pork dumplings, $9.50, from their menu. Open until 8:00."; #expect(known(s.plan!, at(11)) == line)
        Self.check(&s, ["Lucky Fold": [:]]); #expect(isPlanUp(s) && known(s.plan!, at(11)) == line && words.sayings(s.plan!, now: at(11)).map(\.source) == ["Their website, yesterday"])
        // What is there is newer, and counts.
        Self.check(&s, ["Lucky Fold": ["menu": ["whole": true, "all": [["name": "Chili crisp wontons", "in": "Dumplings", "cents": 1100]]]]]); #expect(known(s.plan!, at(11)) == "Chili crisp wontons, $11, from their menu. Open until 8:00.")
        Self.check(&s, ["Lucky Fold": open("11-15")]); #expect(s.phase == .closed(.shut)); Self.check(&s, ["Lucky Fold": [:]]); #expect(s.phase == .closed(.shut), "they were shut a moment ago, and nobody says anything else")
        // The days it's about stay as they were. The day after them isn't one when it's shut.
        let old = card(open("11-20", from: "2026-05-11"), from: "2026-05-11"), new = old.renewed(by: card([:])); #expect(new == old && new.doors(cal.timeZone)?.at(at(15, day: 18)) != .shut && new.doors(cal.timeZone)?.at(at(15, day: 19)) == nil)
        #expect(old.renewed(by: card(open("9-10"))) == card(open("9-10")))
    }
    /// They hear it whether or not there's a forecast. The other plans were fine when they were found, and nobody knows any better.
    @Test func itNeedsNoForecast() {
        var s = Self.plan(); Self.check(&s, ["Lucky Fold": open("11-15")], nil); #expect(s.phase == .closed(.shut) && s.later == nil && s.otherPlans(now: at(11)).count == 2)
        // Once they say something else, it's the plan again, and as long as nobody answers it stays.
        Self.check(&s, [:], nil, now: at(12)); #expect(s.phase == .closed(.shut)); Self.check(&s, [:], now: at(12)); #expect(s.phase == .closed(.shut) && s.later != nil)
        Self.check(&s, ["Lucky Fold": open("11-21")], nil, now: at(12)); #expect(isPlanUp(s) && s.others.count == 2 && !s.hasTurned)
    }
    /// It rains and they're shut. Going anyway wouldn't help, so that's what they hear.
    @Test func aShutDoorComesBeforeTheWeather() {
        let wet = clear(from: at(0), hours: 156) { $0.rainPct = $0.start < at(17) ? 90 : 0 }; var s = Self.plan(); Self.check(&s, ["Lucky Fold": open("11-15")], wet); #expect(s.phase == .closed(.shut) && !s.mayGoAnyway)
        #expect(s.otherPlans(now: at(11)).map(\.spot.name) == ["Heron Park"], "the bookshop's open, and nobody would get there dry")
        Self.check(&s, ["Lucky Fold": open("11-21")], wet, now: at(12)); #expect(s.phase == .closed(.weather("Rain is likely")) && s.mayGoAnyway && words.turned(s)?.sign == ["RAIN'S", "COMING"])
        // Under the weather, what they say is still heard. Without a forecast nobody says it has turned back.
        Self.check(&s, ["Lucky Fold": open("11-20")], nil, now: at(12)); #expect(s.phase == .closed(.weather("Rain is likely"))); Self.check(&s, now: at(13)); #expect(isPlanUp(s) && known(s.plan!, at(13)) == "Open until 8:00.")
        Self.check(&s, [:], wet, now: at(13)); Self.check(&s, ["Lucky Fold": open("11-15")], nil, now: at(13)); #expect(s.phase == .closed(.shut))
    }
    /// The other plans are held against it too, so none of them leads to a shut door.
    @Test func theOthersAreAskedAsWell() {
        var s = Self.plan(); Self.check(&s, ["Lucky Fold": open("11-15"), "Second Chapter": open("10-15:30")]); #expect(s.otherPlans(now: at(11)).map(\.spot.name) == ["Heron Park"])
        s = Self.plan(); Self.check(&s, ["Lucky Fold": ["hours": ["by": "map", "open": []]], "Second Chapter": open("10-15:30")]); #expect(s.later == nil && s.goodDays.isEmpty)
    }
    /// Whoever holds a table for them, or has their order, will be there. A page can be wrong about that.
    @Test func aTableCountsForMoreThanAPage() {
        func shut(_ s: Stall) -> Stall { var s = s, r = SplitMix(4); s.check(Self.fine, asked: at(11), cards: [s.plan!.spot.key: card(open("6-7"))], busy: [], at: home, now: at(11), calendar: cal, using: &r); return s }
        var s = AheadTests.plan(times: [at(13)]); let times = s.openings(now: at(9))!; #expect(shut(s).phase == .closed(.shut), "nobody holds anything yet")
        s.hold(times.deal(at: at(13), for: 2), pens: FakePens(), now: at(9)); AheadTests.hear(&s, booking: .init(state: .booked, starts: at(13), party: 2)); #expect(isPlanUp(shut(s)))
        for (link, to) in [(AheadTests.order, RunnerNews.Link.To.order), (AheadTests.resy, .table)] { s = AheadTests.plan(links: [link]); let page = Page(link, for: s.plan!.spot)!; s.opens(page); #expect(shut(s).phase == .closed(.shut)); s.tells(to, true); #expect(isPlanUp(shut(s)), "\(to)") }
    }

    // MARK: On their way out

    /// Off at two for a place that opens at three, they'd stand there for an hour. The plan itself is still good.
    @Test func offEarlyTheDoorIsStillShut() throws {
        var s = Self.plan(dumplings, open("15-21")); let o = try #require(s.plan)
        for (now, isShut) in [(at(14), true), (at(14, 35), true), (at(14, 36), false), (at(15, 30), false), (at(20, 26), false), (at(20, 27), true)] { #expect(s.isShut(o, leaving: now, now: now, cal) == isShut, "\(now)") }
        Self.check(&s, now: at(14), leaving: at(14)); #expect(s.phase == .closed(.shut) && s.wasLeaving && words.turned(s, now: at(14))?.text == "Lucky Fold opens at 3:00, and you'd get there at 2:14.")
        #expect(s.later?.id == o.id); s.take(o, now: at(14)); #expect(s.phase == .going(o), "it's still the plan")
        // With a table for then it's the same, and nobody with one is held up at its time.
        var held = AheadTests.plan(links: [AheadTests.resy]); let table = Page(AheadTests.resy, for: held.plan!.spot)!; held.opens(table); held.tells(.table, true); let plan = held.plan!, opens = [plan.spot.key: card(open("12:30-21"))]
        func check(_ s: inout Stall, leaving: Date) { var r = SplitMix(4); s.check(Self.fine, asked: leaving, cards: opens, leaving: leaving, busy: [], at: home, now: leaving, calendar: cal, using: &r) }
        check(&held, leaving: at(10)); #expect(held.phase == .closed(.shut) && held.later?.id == plan.id); held.take(held.later!, now: at(10)); check(&held, leaving: plan.leave - 600); #expect(isPlanUp(held))
    }
    /// Late, and they'd get there when it shuts. Then it's another day, or something else.
    @Test func offLateTheDoorShuts() throws {
        var s = Self.plan(dumplings, open("11-16:30")); let o = try #require(s.plan); Self.check(&s, now: at(16, 5), leaving: at(16, 5))
        #expect(s.phase == .closed(.shut) && words.turned(s, now: at(16, 5))?.text == "Lucky Fold shuts at 4:30, and you'd get there at 4:19." && s.later.map { $0.id != o.id && $0.spot.key == o.spot.key && $0.leave > at(0, day: 13) } == true)
    }
    /// "Let's go", an hour after it went up. The door was open then.
    @Test func goingNowNeedsAnOpenDoor() async throws {
        let shops = [("dumplings", "Lucky Fold", 14), ("bakery", "Crumb & Sons", 9)], says = Helper(["Lucky Fold": open("9-12:30")]); var there = Around(town: Town(shops), now: at(11, 40), helper: says)
        var s = somebody([dumplings, bread], now: at(11, 40)); await s.ask(.want(dumplings, .now), there); #expect(s.current?.spot.name == "Lucky Fold" && s.current?.goesNow == true)
        var early = s; early.goNow(there.sky, busy: [], now: at(11, 56), calendar: cal); #expect(isOut(early) && known(early.current!, at(11, 56)) == "Open until 12:30.")
        var late = s; late.goNow(there.sky, busy: [], now: at(11, 57), calendar: cal); #expect(late.phase == .looking && late.ask == s.ask)
        there.now = at(11, 57); await late.finish(there); #expect(late.current?.spot.name == "Crumb & Sons" && line(late, now: at(11, 57)) == "For dumplings, everything near you is shut right now. This is close by. The first one opens tomorrow at 9:00.")
        // The same when they open the app again, and when the place has said something else since.
        late = s; late.wake(now: at(11, 56), calendar: cal); #expect(late == s); late.wake(now: at(11, 57), calendar: cal); #expect(late.phase == .looking && late.ask == s.ask)
        late = s; late.goNow(there.sky, busy: [], cards: [s.current!.spot.key: card(open("9-12"))], now: at(11, 41), calendar: cal); #expect(late.phase == .looking)
        #expect(words.says(s.current!, now: at(11, 57)) == "They're shut when you'd get there.", "and until then the board doesn't say anything else")
    }

    // MARK: What's on

    /// It was called off. Nobody goes to an empty stage, not even with a ticket.
    @Test func aShowThatsCalledOff() throws {
        var s = Self.plan(Self.music, on(Self.jo), at(19, 36)); let o = try #require(s.plan); #expect(o.showing?.starts == at(20))
        var off = Self.jo; off["state"] = "off"; Self.check(&s, ["Lucky Fold": on(off, ["name": "Open mic", "starts": "2026-05-13T19:00"], by: "Ticketmaster")])
        #expect(s.phase == .closed(.shut) && words.turned(s, now: at(11)) == .init(sign: ["IT'S", "OFF"], spoken: "It's off", text: "Jo & the Slow Dogs was called off.", source: "Ticketmaster, today", means: nil) && s.isShut(s.plan!, leaving: at(19, 36), now: at(11), cal))
        #expect(s.later?.showing?.name == "Open mic" && s.later?.leave == at(18, 36, day: 13))
        // Once it's on again it's the plan again.
        Self.check(&s, ["Lucky Fold": on(Self.jo)], now: at(12)); #expect(isPlanUp(s) && s.plan?.leave == o.leave)
    }
    /// The box office is only open till five, and that's what their page says. Nobody calls off an evening for that, and nobody says that it's shut.
    @Test func aShowOpensTheDoor() throws {
        let says = Self.both(on(Self.jo), open("10-17")); var s = Self.plan(Self.music, says, at(19, 36)); Self.check(&s, ["Lucky Fold": says]); let plan = try #require(s.plan)
        #expect(isPlanUp(s) && !s.isShut(plan, now: at(11), cal) && words.says(plan, now: at(11))?.plain == "Jo & the Slow Dogs, 8\u{2013}10 PM, $15." && !words.facts(plan, now: at(11)).map(\.plain).joined().contains("shut"))
        // On the other side of the board, with everything they say about themselves, nobody reads that they're shut either.
        let said = (words.sayings(plan, now: at(11)) + [words.hours(plan, now: at(11))].compactMap(\.self)).map(\.text.plain).joined(separator: " "); #expect(said.contains("Jo & the Slow Dogs, 8\u{2013}10 PM, $15.") && !said.contains("shut"), "\(said)")
        // A little late is still for the show, and there for it at six is a door that's shut. At four it's the box office that's open.
        for (leaving, isShut) in [(at(20, 40), false), (at(19, 20), false), (at(18), true), (at(22, 10), true), (at(16), false)] { #expect(s.isShut(plan, leaving: leaving, now: at(11), cal) == isShut, "\(leaving)") }
        // It's called off, and then that's what stands there.
        var off = Self.jo; off["state"] = "off"; Self.check(&s, ["Lucky Fold": Self.both(on(off), open("10-17"))]); #expect(s.phase == .closed(.shut) && words.turned(s, now: at(11))?.sign == ["IT'S", "OFF"])
    }
    /// They may have a ticket, so a show that's sold out is still the plan, and says so. One that isn't on their page any more may just be over there.
    @Test func aShowThatsSoldOut() throws {
        var s = Self.plan(Self.music, on(Self.jo), at(19, 36)), sold = Self.jo; sold["state"] = "sold"; Self.check(&s, ["Lucky Fold": on(sold)]); let plan = try #require(s.plan)
        #expect(isPlanUp(s) && words.says(plan, now: at(11))?.plain == "Jo & the Slow Dogs, 8\u{2013}10 PM, $15. It's sold out." && words.facts(plan, now: at(11)).map(\.plain).contains("Jo & the Slow Dogs, 8\u{2013}10 PM, $15. It's sold out."))
        Self.check(&s, ["Lucky Fold": on()]); #expect(isPlanUp(s) && s.plan?.showing?.name == "Jo & the Slow Dogs")
    }
    /// The plan goes by when it starts, the way it goes by a table.
    @Test func aShowWithAnotherTime() throws {
        var s = Self.plan(Self.music, on(Self.jo), at(19, 36)), later = Self.jo; later["starts"] = "2026-05-12T20:30"; Self.check(&s, ["Lucky Fold": on(later)]); var plan = try #require(s.plan)
        #expect(isPlanUp(s) && plan.leave == at(20, 6) && plan.hour?.start == at(20) && words.says(plan, now: at(11))?.plain == "Jo & the Slow Dogs, 8:30\u{2013}10 PM, $15." && !s.isStale(now: at(11, 30)))
        // Only the day was known, and now it's the time as well.
        var day = Self.jo; day["starts"] = "2026-05-12"; day["ends"] = nil; day["allDay"] = true; s = Self.plan(Self.music, on(day), at(18)); #expect(s.plan?.showing?.isAllDay == true); Self.check(&s, ["Lucky Fold": on(Self.jo)]); plan = try #require(s.plan); #expect(plan.leave == at(19, 36) && plan.showing?.isAllDay == false)
        // It has begun by now, so it's no use to move anything.
        var early = Self.jo; early["starts"] = "2026-05-12T11:00"; s = Self.plan(Self.music, on(Self.jo), at(19, 36)); Self.check(&s, ["Lucky Fold": on(early)]); #expect(s.plan?.leave == at(19, 36))
    }
    /// A table at half past seven is still for the show at eight. At one, it's for lunch.
    @Test func aTableForTheShow() {
        let o = Self.out(Self.music, "Lucky Fold", at(19, 36), on(Self.jo)); #expect(o.moved(to: at(19, 16), cal).showing?.name == "Jo & the Slow Dogs" && o.moved(to: at(12, 46), cal).showing == nil && o.moved(to: at(20, 1), cal).showing == nil)
    }
}
