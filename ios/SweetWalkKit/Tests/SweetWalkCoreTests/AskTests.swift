import Foundation
import Testing
@testable import SweetWalkCore

private let maya = want("Maya", .person), pond = want("a pond", .place), sunset = want("the view at sunset", .place)
private let near = Spot(name: "Kite Steps", latitude: 40.71, longitude: -74, minutes: 11), far = Spot(name: "Heron Hill", latitude: 40.72, longitude: -74, minutes: 24)

/// Asked at eleven, when it's time for all of these. Before that nobody's sent out for dumplings.
private func options(_ wants: [Want], _ spots: [Spot], ask: Ask, rules: Rules = Rules(), sky: Sky = clear(), now: Date = at(11)) -> [Outing] {
    let all = Dictionary(uniqueKeysWithValues: wants.map { ($0.id, spots) })
    return (try? Planner.options(wants: wants, spots: all, sky: sky, busy: [], latitude: 40.71, longitude: -74.01, rules: rules, ask: ask, now: now, calendar: cal).get()) ?? []
}
private func asked(_ ask: Ask, _ found: [Outing], goals: [Goal] = [], seed: UInt64 = 3) -> Stall {
    var s = Stall(now: at(11), secret: secret), r = SplitMix(seed)
    s.aim(for: goals, calendar: cal); s.look(for: ask, now: at(11), calendar: cal); s.found(.success(found), now: at(11), calendar: cal, using: &r)
    return s
}

struct AskTests {
    @Test func minutesAreTheWalkThereAndTheLimit() {
        let found = options([dumplings, pond], [near, far], ask: .minutes(15, .soon)); #expect(!found.isEmpty && found.allSatisfy { $0.minutes <= 15 })
        #expect(options([dumplings], [far], ask: .minutes(25, .soon), rules: { var r = Rules(); r.longestWalk = 10; return r }()).count > 0, "their number wins over the usual limit, this once")
    }
    @Test func whenMeansWhen() {
        let soon = options([dumplings], [near], ask: .minutes(25, .soon)), later = options([dumplings], [near], ask: .minutes(25, .laterToday)), next = options([dumplings], [near], ask: .minutes(25, .tomorrow))
        #expect(!soon.isEmpty && soon.allSatisfy { $0.leave >= at(11, 15) && $0.leave < at(13) })
        #expect(!later.isEmpty && later.allSatisfy { $0.leave >= at(11, 45) && cal.component(.day, from: $0.leave) == 12 })
        #expect(options([dumplings], [near], ask: .minutes(25, .soon), now: at(8)).isEmpty && !options([dumplings, pond], [near], ask: .minutes(25, .soon), now: at(8)).isEmpty, "soon at eight is no time for dumplings, and a fine one for a pond")
        let tonight = options([dumplings], [near], ask: .minutes(25, .tonight)); #expect(!tonight.isEmpty && tonight.allSatisfy { $0.leave >= at(17) && cal.component(.day, from: $0.leave) == 12 })
        #expect(!next.isEmpty && next.allSatisfy { cal.component(.day, from: $0.leave) == 13 })
        var evenings = Rules(); evenings.parts = [.evening]
        #expect(!options([dumplings], [near], ask: .minutes(25, .soon), rules: evenings).isEmpty, "soon means now"); #expect(options([dumplings], [near], ask: .want(dumplings), rules: evenings).allSatisfy { $0.leave >= at(17) })
    }
    @Test func aSunsetIsTimedByTheSun() {
        #expect(options([sunset], [far], ask: .want(sunset)).isEmpty, "home would be after dark, and nobody said that's fine")
        var night = Rules(); night.afterDark = true
        let found = options([sunset], [far], ask: .want(sunset), rules: night), down = Daylight.on(at(12), latitude: 40.71, longitude: -74.01, calendar: cal)!.end
        #expect(found.count == 1 && found.allSatisfy { $0.arrive < down && $0.arrive > down - 16 * 60 && $0.dark == true }, "there just before it goes down")
        #expect(Words(calendar: cal, locale: Locale(identifier: "en_US")).facts(found[0], now: at(9))[0].hasSuffix(", after dark.")); #expect(Lookup.rules(for: sunset).query == "park" && Purpose.of(sunset) == .outdoors)
        #expect(options([dumplings], [near], ask: .want(dumplings)).allSatisfy { $0.dark == false })
    }
    @Test(arguments: 0..<20 as Range<UInt64>) func threeToChooseFromAreReallyDifferent(_ seed: UInt64) {
        let treats = asked(.minutes(25, .soon), options([dumplings, pond, bread, maya], [near, far], ask: .minutes(25, .soon)), seed: seed)
        guard case .offer(let lead) = treats.phase else { Issue.record("no offer"); return }
        #expect(Set(([lead] + treats.others).map(\.want.id)).count == 3, "three different things")
        let ways = asked(.want(pond), options([pond, maya], [near, far], ask: .want(pond)), seed: seed)
        guard case .offer(let way) = ways.phase else { Issue.record("no offer"); return }
        let all = [way] + ways.others; #expect(Set(all.map { "\($0.minutes) \($0.company ?? "")" }).count == 3, "a long way, a quick way and one with Maya")
    }
    private static func tip(_ source: Tip.Source, _ line: String = "A sculpture.", menu: Bool? = nil) -> Tip { Tip(.art, line, line, from: source, asOf: at(8), until: at(20), menu: menu) }
    /// A drink had the name of a singer, and whoever only heard that couldn't know. What's off a menu says so, wherever it's read out, and what they wrote on another page doesn't.
    @Test func whatsOffAMenuSaysSo() {
        let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), spanish = Words(calendar: cal, locale: Locale(identifier: "es_US")), drink = Tip(.taste, "jo's special", "Jo's Special, $5.", from: .theirs, asOf: at(8), until: at(20), menu: true), page = Self.tip(.theirs, "Our own garden."), near = Self.tip(.encyclopedia)
        #expect(words.line(drink) == "Jo's Special, $5, from their menu." && words.found(drink) == "Jo's special, from their menu"); #expect(words.line(page) == "Our own garden." && words.found(near) == "A sculpture.")
        Tongue.$pretend.withValue(.spanish) { #expect(spanish.line(drink) == "Jo's Special, $5, de su men\u{00FA}.") }
    }
    /// The words at the top are what was asked for. Another time for dumplings is still for dumplings, and so is what comes up.
    @Test func anotherTimeKeepsTheWords() {
        let words = Words(calendar: cal, locale: Locale(identifier: "en_US")); var s = asked(.want(pond), options([pond, dumplings], [near, far], ask: .want(pond))), r = SplitMix(4)
        #expect(words.title(of: s) == "A pond"); s.better(.badTime, now: at(9), calendar: cal); #expect(s.toLookFor(atMost: 6, using: &r).map(\.words) == ["a pond"] && words.title(of: s) == "A pond")
        var closer = asked(.want(pond), options([pond], [near, far], ask: .want(pond))); closer.better(.tooFar, now: at(9), calendar: cal); #expect(words.title(of: closer) == "Closer")
        var moving = asked(.minutes(25, .soon), options([dumplings, pond], [near], ask: .minutes(25, .soon))); #expect(words.title(of: moving) == "Up to 25 minutes"); moving.better(.badTime, now: at(9), calendar: cal); #expect(words.title(of: moving) == "Up to 25 minutes, later today")
        // Nobody said a time for the one that goes up by itself.
        var daily = offered(); daily.better(.badTime, now: at(9), calendar: cal); #expect(words.title(of: daily) == "Another time")
    }
    @Test(arguments: 0..<20 as Range<UInt64>) func aGoalNudgesButNeverBreaksALimit(_ seed: UInt64) {
        let found = options([dumplings, pond, bread, maya], [near, far], ask: .minutes(15, .soon)), s = asked(.minutes(15, .soon), found, goals: [.withAFriend], seed: seed)
        guard case .offer(let lead) = s.phase else { Issue.record("no offer"); return }
        let all = [lead] + s.others
        #expect(all.contains { $0.friend == "Maya" && s.goal(metBy: $0, now: at(9), calendar: cal) == .withAFriend } && all.allSatisfy { $0.minutes <= 15 } && all.count == 3)
        #expect(asked(.minutes(15, .soon), found.filter { $0.company == nil }, goals: [.withAFriend], seed: seed).others.count == 2, "no friend around, and nothing is made of it")
    }
    @Test func tappingAnotherSwapsItIn() {
        var s = asked(.want(pond), options([pond], [near, far], ask: .want(pond))); guard case .offer(let first) = s.phase, let second = s.others.first else { Issue.record("no offer"); return }
        s.prefer(second); #expect(s.phase == .offer(second) && s.others == [first]); s.prefer(second); #expect(s.phase == .offer(second))
        s.no(.badTime, now: at(9), calendar: cal); #expect(s.others.isEmpty); s.back(now: at(9)); #expect(s.phase == .offer(second) && s.others == [first], "Back brings all of them")
        s.leave(now: at(9)); #expect(s.phase == .empty && s.ask == nil)
    }
    @Test func showMeOthersShowsOthers() {
        let found = options([dumplings, pond, bread, want("pho"), want("tea")], [near], ask: .minutes(25, .soon)); var s = asked(.minutes(25, .soon), found), r = SplitMix(5)
        func up() -> [UUID] { if case .offer(let o) = s.phase { ([o] + s.others).map(\.want.id) } else { [] } }
        let first = up(); s.look(for: s.ask, now: at(11), calendar: cal); s.found(.success(found), now: at(11), calendar: cal, using: &r)
        let second = up(); #expect(second.count == 2 && Set(first).isDisjoint(with: second))
        s.look(for: s.ask, now: at(11), calendar: cal); s.found(.success(found), now: at(11), calendar: cal, using: &r); #expect(up().count == 3, "then round again")
    }
    @Test func anAskNeedsNoListAndIsNotRepeated() {
        var s = Stall(now: at(9), secret: 1); s.look(for: .minutes(25, .soon), now: at(9), calendar: cal); #expect(s.phase == .looking)
        s.wake(now: at(9, 1), calendar: cal); #expect(s.phase == .looking && s.ask == .minutes(25, .soon), "the phone asked where it is, and came back")
        s.couldNotLook(.nearby, now: at(9)); s.wake(now: at(9, 10), calendar: cal); #expect(s.phase == .closed(.nearby), "a glance at a message leaves the answer up"); s.wake(now: at(10), calendar: cal); #expect(s.phase == .empty)
        #expect(Want.typed("The view", .place)?.words == "the view" && Want.typed("Central Park", .place)?.words == "Central Park" && Want.typed("Maya", .person)?.words == "Maya" && Want.typed("BBQ", .food)?.words == "BBQ")
        #expect(Want.starters.count == 3 && Set(Want.starters.map(\.id)).count == 3 && Want.starters == Want.starters)
    }
    /// One suggestion comes up by itself on the first opening of a day, and after that it's the start screen.
    @Test func theFirstOpeningOfADayStartsWithASuggestion() throws {
        func open(_ s: inout Stall, _ now: Date, _ may: Bool = true) throws -> Bool { s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); s.wake(now: now, calendar: cal); return s.greet(mayLook: may, now: now, calendar: cal) }
        var s = offered(); s.leave(now: at(9)); #expect(try !open(&s, at(9)) && s.phase == .empty, "the day of setup"); #expect(try !open(&s, at(20)) && s.phase == .empty)
        let night = s; #expect(try open(&s, at(8, 0, day: 14)) && s.phase == .looking && s.ask == nil); s.leave(now: at(8, 1, day: 14)); #expect(try !open(&s, at(12, 0, day: 14)) && s.phase == .empty, "once a day")
        s = night; #expect(try !open(&s, at(8, 0, day: 14), false) && !open(&s, at(9, 0, day: 14)), "they came for something else, and it doesn't follow later"); #expect(try open(&s, at(8, 0, day: 15)))
        // Whoever has a walk planned finds that, and whoever is still in setup goes on there.
        var out = offered(); _ = out.greet(mayLook: true, now: at(9), calendar: cal); out.yes(now: at(9), calendar: cal); let planned = out.greet(mayLook: true, now: at(9, 0, day: 14), calendar: cal); #expect(!planned)
        var new = Stall(now: at(9), secret: 1); new.meet(); _ = new.greet(mayLook: true, now: at(9), calendar: cal); let halfway = new.greet(mayLook: true, now: at(9, 0, day: 14), calendar: cal); #expect(!halfway && new.phase == .empty)
        // Nor on a day of practice, or over a walk that isn't over yet.
        var practice = night; practice.isPractice = true; let tries = practice.greet(mayLook: true, now: at(8, 0, day: 14), calendar: cal); #expect(!tries && practice.phase == .empty)
        var late = offered(at(22)); _ = late.greet(mayLook: true, now: at(22), calendar: cal); late.yes(now: at(22), calendar: cal); late.setOff(now: at(23, 50)); let walking = late.greet(mayLook: true, now: at(0, 5, day: 14), calendar: cal); #expect(!walking && late.phase != .looking)
    }
    @Test func theStartScreenStaysUntilAPromisedSignIsDue() {
        var s = offered(), r = SplitMix(1); s.leave(now: at(9)); s.wake(now: at(9, 0, day: 14), calendar: cal); #expect(s.phase == .empty)
        _ = s.tease(now: at(9, 0, day: 14), calendar: cal, using: &r); s.wake(now: at(18, 0, day: 14), calendar: cal); #expect(s.phase == .empty)
        s.wake(now: at(9, 0, day: 15), calendar: cal); #expect(s.phase == .looking && s.ask == nil)
        var out = offered(); out.yes(now: at(9), calendar: cal); out.leave(now: at(9)); guard case .going = out.phase else { Issue.record("a plan was lost"); return }
    }
}

struct LimitTests {
    @Test func comfortCanOnlyBeStricterExceptAboutRain() {
        func says(_ f: Double, wind: Double = 5, rain: Double = 0, alerts: [Sky.Alert] = [], _ change: (inout Comfort) -> Void) -> [String] { var c = Comfort(); change(&c); return Sky.objections(alerts: alerts, tempF: f, windMph: wind, rainPct: rain, comfort: c) }
        #expect(says(40) { $0.coldest = 45 } == ["It's colder than you like"]); #expect(says(90) { $0.hottest = 85 } == ["It's hotter than you like"])
        #expect(says(10) { $0.coldest = 0 } == ["It's too cold"] && says(100) { $0.hottest = 120 } == ["It's too hot"], "the fixed lines hold")
        #expect(says(60, rain: 90) { $0.rainIsFine = true }.isEmpty); #expect(says(60, rain: 90) { _ in } == ["Rain is likely"])
        let warning = [Sky.Alert(event: "Flood Watch", severity: "Severe")]; #expect(says(60, rain: 90, alerts: warning) { $0.rainIsFine = true } == ["Flood Watch in effect"]); #expect(!says(60, wind: 40) { $0.rainIsFine = true }.isEmpty)
        #expect(Comfort.scale(.fahrenheit).all == Int(Sky.limits.minF)...Int(Sky.limits.maxF), "nobody can ask for worse than the lines that hold for everybody")
    }
    @Test func olderRulesStillOpen() throws {
        let old = try JSONDecoder().decode(Rules.self, from: Data(#"{"longestWalk":15,"afterDark":true,"earliestHour":8,"latestHour":20}"#.utf8))
        #expect(old.longestWalk == 15 && old.afterDark && old.parts.count == 3 && old.comfort == Comfort()); #expect(try JSONDecoder().decode(Rules.self, from: JSONEncoder().encode(old)) == old)
    }
    @Test func aDayInIsOnlyFreeWhenTheWeatherSaysSo() {
        func stays(_ sky: Sky, _ rules: Rules = Rules(), now: Date = at(9)) -> Bool { Planner.staysIn(sky: sky, latitude: 40.71, longitude: -74.01, rules: rules, now: now, calendar: cal) }
        #expect(!stays(clear())); #expect(stays(clear { $0.rainPct = 90 })); #expect(!stays(clear { $0.rainPct = $0.start < at(15) ? 90 : 0 }), "it clears up later")
        var fussy = Rules(); fussy.comfort.coldest = 45; #expect(stays(clear { $0.tempF = 40 }, fussy) && !stays(clear { $0.tempF = 40 }), "their own limits count too")
        #expect(!stays(clear { $0.rainPct = nil }), "not knowing isn't bad weather"); #expect(!stays(clear { $0.rainPct = 90 }, now: at(23)), "the day was already over")
    }
}

struct StreakTests {
    /// Days in May 2026. The 11th is a Monday.
    func streak(_ outs: [Int], stayedIn: [Int] = [], today: Int) -> Streak {
        Streak(outs: Set(outs.map { Stall.key(at(12, 0, day: $0), cal) }), stayedIn: Set(stayedIn.map { Stall.key(at(12, 0, day: $0), cal) }), first: outs.min().map { at(12, 0, day: $0) }, now: at(20, 0, day: today), calendar: cal)
    }
    @Test func aDayOutAddsOneAndTodayIsNotMissedYet() {
        #expect(streak([], today: 5).count == 0); #expect(streak([4, 5, 6], today: 6).count == 3); #expect(streak([4, 5, 6], today: 7).count == 3, "there's still time")
        #expect(streak([4, 4, 4], today: 4).count == 1)
    }
    @Test func aPassCoversAMissedDayByItself() {
        let s = streak([4, 5, 7], today: 7); #expect(s.count == 3 && s.passes == 0 && s.days[Stall.key(at(9, 0, day: 6), cal)] == .pass && s.covered == (1, 0))
        let over = streak([4, 5], today: 8); #expect(over.count == 0 && over.since == nil, "one pass, two missed days")
        #expect(streak([4, 5, 8], today: 8).count == 1)
    }
    @Test func sevenDaysOutEarnAPassAndTwoIsTheMost() {
        #expect(streak(Array(1...6), today: 6).passes == 1); #expect(streak(Array(1...7), today: 7).passes == 2); #expect(streak(Array(1...21), today: 21).passes == 2)
        #expect(streak(Array(1...7) + [9, 10], today: 10).passes == 1 && streak(Array(1...7) + [9, 10], today: 10).count == 9)
    }
    @Test func aDayTheWeatherTookIsFree() {
        let s = streak([4, 5, 7], stayedIn: [6], today: 7); #expect(s.count == 3 && s.passes == 1 && s.covered == (0, 1)); #expect(streak([4, 5], stayedIn: [5], today: 5).count == 2, "going out anyway counts")
    }
    /// The numbers on the design: 12 days since the 10th, with one pass and one rain day.
    @Test func theDesignAddsUp() {
        let s = streak([10, 11, 12, 13, 14, 16, 18, 19, 20, 21, 22, 23], stayedIn: [15], today: 23)
        #expect(s.count == 12 && s.covered == (1, 1) && s.passes == 1 && s.since == at(0, 0, day: 10))
        #expect(s.days[Stall.key(at(9, 0, day: 15), cal)] == .weather && s.days[Stall.key(at(9, 0, day: 17), cal)] == .pass)
    }
    /// Every goal has a number they can set, and it's counted up to theirs. Until they do it's on its usual one, which is what each goal always was, so a file from before the numbers opens with those.
    @Test func everyNumberIsTheirsToSay() throws {
        var aims = Aims(); aims.tap(.outFiveDays); #expect(aims.goals == [.outFiveDays] && aims.number(for: .outFiveDays) == 5); #expect(Goal.allCases.map(\.usual) == [5, 90, 2, 2, 1, 1])
        var s = offered()
        for goal in Goal.allCases { for n in [goal.scale.all.lowerBound, goal.scale.all.upperBound] {
            var one = Aims(); one.set(goal, to: n); #expect(one.goals == [goal], "setting the number picks it"); s.aim(for: one.goals, numbers: one.numbers, calendar: cal); #expect(s.goals == [goal] && s.target(for: goal) == n && s.aims == one)
        } }
        aims.set(.outFiveDays, to: 9); #expect(aims.number(for: .outFiveDays) == 7, "a week has seven"); aims.set(.minutesOut, to: 3); #expect(aims.number(for: .minutesOut) == 10)
        aims.set(.outFiveDays, to: 2); aims.set(.orderLess, to: 4); #expect(aims.isFull); aims.set(.withAFriend, to: 3); #expect(!aims.has(.withAFriend) && aims.number(for: .withAFriend) == 1, "three are enough")
        s.aim(for: aims.goals, numbers: aims.numbers, calendar: cal); s.trade([Swap("TV"), Swap("ordering in")], calendar: cal); let again = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s))
        #expect(again.goals == [.outFiveDays, .minutesOut, .orderLess] && [2, 10, 4] == again.goals.map(again.target))
        for day in 14...16 { s.look(now: at(12, 0, day: day), calendar: cal); s.putUp(outing(leave: at(12, 30, day: day)), now: at(12, 0, day: day)); s.yes(now: at(12, 0, day: day), calendar: cal); s.setOff(now: at(12, 30, day: day)); s.arrive(now: at(12, 45, day: day), calendar: cal); s.rate(true, now: at(12, 46, day: day), calendar: cal) }
        #expect(s.progress(on: .outFiveDays, now: at(20, 0, day: 16), calendar: cal) == 2, "two of two, and never three of two")
        aims.tap(.outFiveDays); #expect(!aims.has(.outFiveDays) && aims.number(for: .outFiveDays) == 5 && !aims.isFull)
        var tree = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]; tree["outDays"] = nil; tree["aimsAt"] = nil
        let old = try JSONDecoder().decode(Stall.self, from: JSONSerialization.data(withJSONObject: tree)); #expect(old.goals == s.goals && old.goals.map(old.target) == [5, 90, 2])
        s.aim(for: [.outFiveDays, .somewhereNew], calendar: cal); #expect(s.target(for: .outFiveDays) == 2 && s.target(for: .orderLess) == 2, "another goal beside it doesn't change that, and one that's gone starts over")
    }
    /// The way there and back both count, and so does every walk since Monday.
    @Test func minutesAddUp() {
        var s = offered(); s.aim(for: [.minutesOut], calendar: cal); #expect(s.progress(on: .minutesOut, now: at(9), calendar: cal) == 0); let far = s.current!.minutes
        s.yes(now: at(9), calendar: cal); s.setOff(now: at(12, 30)); s.arrive(now: at(12, 45), calendar: cal)
        #expect(s.crate[0].minutes == far && s.progress(on: .minutesOut, now: at(20), calendar: cal) == far * 2 && s.progress(on: .minutesOut, now: at(9, 0, day: 18), calendar: cal) == 0)
        s.aim(for: [.minutesOut], numbers: [.minutesOut: 10], calendar: cal); #expect(s.progress(on: .minutesOut, now: at(20), calendar: cal) == 10)
        #expect(Goal.minutesOut.number(in: "1:30") == 90 && Goal.withAFriend.number(in: "3 walks") == 3 && Goal.withAFriend.number(in: "") == nil && Goal.outFiveDays.number(in: "99999999999999999999") == 7)
    }
    /// The TV and the desk are screens as well.
    @Test func everyScreenCounts() {
        for (habit, counts) in [("scrolling", 1), ("TV", 1), ("staying at my desk", 1), ("ordering in", 0), ("driving", 0), ("biting my nails", 0)] {
            let walk = Stall.Slice(id: UUID(), words: "a park", place: "Heron Pond", minutes: 14, when: at(12), insteadOf: habit, tookItsPlace: true)
            #expect(Goal.scrollLess.done(in: [walk], calendar: cal) == counts, "\(habit)"); #expect(Goal.scrollLess.counts(habit) == (counts == 1))
        }
        #expect(Goal.orderLess.counts("ordering in") && !Goal.orderLess.counts("TV") && !Goal.somewhereNew.counts("TV"))
    }
    @Test func goalsAreCalledWhatTheyAre() {
        // "LESS TAKEOUT, 2 times" is how often somebody orders in. What counts are walks.
        #expect(Goal.orderLess.often(2) == "2 walks" && Goal.scrollLess.often(1) == "1 walk" && Goal.withAFriend.often(3) == "3 walks" && Goal.somewhereNew.often(1) == "1 place" && Goal.orderLess.asks == "How many walks a week?")
        #expect(Goal.scrollLess.name == "Less screen time" && Goal.scrollLess.sign == ["LESS", "SCREEN TIME"] && Goal.outFiveDays.title(1) == "1 day a week" && Goal.minutesOut.title(90) == "90 minutes a week" && Goal.withAFriend.title(3) == "More friend time" && Goal.outFiveDays.sign == ["DAYS", "OUT"])
        Tongue.$pretend.withValue(.spanish) { #expect(Goal.scrollLess.name == "Menos tiempo de pantalla" && Goal.scrollLess.sign == ["MENOS", "TIEMPO DE PANTALLA"] && Goal.outFiveDays.title(3) == "3 días por semana") }
    }
    @Test func aWalkGoesOnTheStreakTheGoalsAndThePoster() {
        var s = offered(); s.aim(for: [.outFiveDays, .withAFriend, .somewhereNew, .orderLess], numbers: [.outFiveDays: 5], calendar: cal); #expect(s.goals.count == 3, "up to three")
        s.aim(for: [.outFiveDays, .somewhereNew, .orderLess], numbers: [.outFiveDays: 5], calendar: cal); #expect(s.habits.map(\.habit) == ["ordering in"])
        s.yes(now: at(9), calendar: cal); s.setOff(now: at(12, 30)); s.arrive(now: at(12, 45), calendar: cal); #expect(s.crate[0].insteadOf == "ordering in" && s.crate[0].wasNew == true)
        s.say(.neededThat, now: at(12, 46), calendar: cal); #expect(s.crate[0].shout == .neededThat && s.crate[0].worthIt == true); s.tookItsPlace(true, now: at(12, 47))
        #expect(s.streak(now: at(20), calendar: cal).count == 1); #expect([Goal.outFiveDays, .somewhereNew, .orderLess].map { s.progress(on: $0, now: at(20), calendar: cal) } == [1, 1, 1])
        #expect(s.progress(on: .outFiveDays, now: at(9, 0, day: 18), calendar: cal) == 0, "Monday starts over")
        s.stayIn(on: at(9, 0, day: 13), calendar: cal); #expect(s.streak(now: at(9, 0, day: 14), calendar: cal).count == 1 && s.streak(now: at(9, 0, day: 14), calendar: cal).passes == 1)
        s.forgetEverything(); #expect(s.streak(now: at(20), calendar: cal).count == 0 && s.goals.count == 3)
        var meh = offered(); meh.yes(now: at(9), calendar: cal); meh.setOff(now: at(12, 30)); meh.arrive(now: at(12, 45), calendar: cal); meh.say(.soggy, now: at(12, 46), calendar: cal); #expect(meh.crate[0].worthIt == false && meh.phase == .closed(.finished))
    }
    @Test func weeksStartOnMonday() {
        #expect(Week.days(of: at(9), calendar: cal).map { cal.component(.day, from: $0) } == Array(11...17)); #expect(Week.days(of: at(9, 0, day: 17), calendar: cal).first == at(0, 0, day: 11))
        let may = Week.month(of: at(9), calendar: cal); #expect(may.prefix(4).allSatisfy { $0 == nil } && may.count == 35 && may[4] == at(0, 0, day: 1), "1 May 2026 is a Friday")
    }
    @Test func filesFromBeforeAllThisStillOpen() throws {
        var s = offered(); s.yes(now: at(9), calendar: cal); s.setOff(now: at(12, 30)); s.arrive(now: at(12, 45), calendar: cal)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]
        for key in ["picked", "stayedIn", "isWelcomed", "ask", "alternatives", "shown", "before"] { json[key] = nil }
        json["crate"] = (json["crate"] as! [[String: Any]]).map { $0.filter { !["with", "wasNew", "shout"].contains($0.key) } }
        json["rules"] = ["longestWalk": 25, "afterDark": false, "earliestHour": 8, "latestHour": 20]
        let old = try JSONDecoder().decode(Stall.self, from: JSONSerialization.data(withJSONObject: json)); #expect(old.phase == s.phase && old.crate.count == 1 && old.goals.isEmpty && !old.welcomed)
    }
}

struct BurstTests {
    /// Somebody can count the minutes, so there are as many rays as minutes, all of them on the board and with room between them.
    @Test(arguments: [2, 3, 11, 24, 40]) func oneRayForEveryMinute(_ minutes: Int) {
        let ring = Burst.round(minutes, size: 100), line = Burst.line(minutes, width: 342, height: 110), shout = Burst.shout(minutes, width: 390, height: 478, word: 124)
        for rays in [ring, line, shout] { #expect(rays.count == minutes) }
        for p in ring.flatMap(\.corners) { #expect((0...100).contains(p.x) && (0...100).contains(p.y)) }
        for p in line.flatMap(\.corners) { #expect((-0.01...342.01).contains(p.x) && (-0.01...110.01).contains(p.y)) }
        for (a, b) in zip(line, line.dropFirst()) { #expect(b.corners.map(\.x).min()! - a.corners.map(\.x).max()! > 2) }
    }
    @Test func theRaysStayClearOfTheWordAndOnTheBoard() {
        for (w, h, word) in [(390.0, 478.0, 124.0), (1080, 1450, 343), (345, 420, 200)] {
            let rays = Burst.shout(24, width: w, height: h, word: word); #expect(rays.count == 24)
            for p in rays.flatMap(\.corners) { #expect(abs(p.y - h / 2) > word / 2 + 8 && p.y > -1 && p.y < h + 1 && p.x > -6 && p.x < w + 6, "\(p) on \(w) by \(h)") }
            #expect(rays.indices.allSatisfy { ($0 % 2 == 0) == (rays[$0].y < h / 2) }, "above and below in turn")
            let above = rays.indices.filter { $0 % 2 == 0 }.map { rays[$0].x }, below = rays.indices.filter { $0 % 2 == 1 }.map { rays[$0].x }
            #expect(above == above.sorted() && below == below.sorted(), "left to right, like the walk they came from")
        }
        #expect(Burst.shout(24, width: 390, height: 130, word: 124).isEmpty, "no room, no rays")
    }
}
