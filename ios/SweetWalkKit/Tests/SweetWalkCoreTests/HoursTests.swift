import Foundation
import Testing
@testable import SweetWalkCore

/// A card the way the helper sends one, read the way the app reads it.
func card(_ some: [String: Any], from day: String = "2026-05-12") -> PlaceCard {
    let ask = CardAsk([spot()], day: PlaceCard.Day(day)!)!
    return try! RunnerJSON.decoder.decode(CardNews.self, from: CardTests.bytes(["cards": [["read": day].merging(some) { $1 }]])).cards(for: ask)[0]!
}
/// The same hours on each of the eight days, or on some of them, counted from the first: "7-18", or "17-2" for a place that shuts after midnight.
func open(_ spans: String..., on days: any Sequence<Int> = 0..<8, by: String = "site", from day: String = "2026-05-12") -> [String: Any] {
    func time(_ clock: Substring, _ ahead: Int) -> String { let n = clock.split(separator: ":").map { Int($0)! }; return PlaceCard.Day(day)!.ahead(ahead).text + String(format: "T%02d:%02d", n[0], n.count > 1 ? n[1] : 0) }
    let all = days.flatMap { n in spans.map { span in let ends = span.split(separator: "-"), from = time(ends[0], n), to = time(ends[1], n); return [from, to > from ? to : time(ends[1], n + 1)] } }
    return ["hours": ["by": by, "open": all] as [String: Any]]
}
extension Outing {
    /// The same walk to a place that has said when it's open, and that's at the usual hours. No other door is ever suggested, so whatever a test puts up by itself is one of these.
    var toAnOpenDoor: Outing { var o = self; o.card = SweetWalkCoreTests.card(usualHours(kind, from: PlaceCard.Day(of: leave, cal.timeZone)), from: PlaceCard.Day(of: leave, cal.timeZone).text); return o }
}
func on(_ shows: [String: Any]..., whole: Bool = true, by: String = "site") -> [String: Any] { ["on": (whole ? ["whole": true] : [:]).merging(["by": by, "all": shows] as [String: Any]) { $1 }] }
func deck(_ cards: [(Spot, PlaceCard)], _ calendar: Calendar = cal) -> Deck { Deck(Dictionary(cards.map { ($0.key, $1) }) { $1 }, calendar.timeZone) }

/// What a place says about when it's open and what's on, and what that does to the walks there are.
struct HoursTests {
    private static func rules(_ change: (inout Rules) -> Void = { _ in }) -> Rules { var r = Rules(); r.afterDark = true; r.latestHour = 23; change(&r); return r }
    /// Every walk there is to one place, on the day it is or some days later.
    private static func walks(_ words: String, _ kind: Want.Kind = .food, _ there: Spot = spot(), says: [String: Any]? = nil, now: Date = at(9), _ slots: [Planner.Slot] = [(0, .all)], busy: [DateInterval] = [], rules: Rules = rules(), mayGuess: Bool = false) -> [Outing] {
        let want = want(words, kind), around = Planner.Around(sky: nil, busy: busy, at: there.at, rules: rules, now: now, calendar: cal, cards: deck(says.map { [(there, card($0))] } ?? []), mayGuess: mayGuess)
        return Planner.chances(slots, [want], [want.id: [there]], around).joined().map(\.outing)
    }
    private static func times(_ all: [Outing]) -> ClosedRange<Date>? { all.map(\.arrive).min().map { $0...all.map(\.arrive).max()! } }

    // MARK: Open and shut

    @Test func whatAPlaceSaysCountsForMoreThanAGuess() throws {
        // Nobody would guess that a bakery's still open at four, and this one says so.
        #expect(try #require(Self.times(Self.walks("bread", mayGuess: true))).upperBound < at(15)); let late = try #require(Self.times(Self.walks("bread", says: open("7-18"))))
        #expect(late.upperBound > at(17) && late.upperBound <= at(17, 40))
        // And it's no use to know when most places are open if this one isn't.
        #expect(try #require(Self.times(Self.walks("dumplings", says: open("17-21")))).lowerBound >= at(17)); #expect(Self.walks("dumplings", says: open("11-21", on: 1..<8)).isEmpty, "Tuesday's their day off")
        #expect(!Self.walks("dumplings", says: open("11-21", on: 1..<8), [(1, .all)]).isEmpty)
        #expect(Self.walks("dumplings", says: ["hours": ["by": "map", "open": []]], (0...6).map { ($0, .all) }).isEmpty, "shut for good, or for the week")
        // Between lunch and dinner there's nobody there.
        let two = Self.walks("dumplings", says: open("11:30-14:30", "17:30-21")).map(\.arrive); #expect(two.contains { $0 < at(14, 30) } && two.contains { $0 > at(17, 30) } && !two.contains { at(14, 10) < $0 && $0 < at(17, 30) })
    }
    /// A guess is no reason to send anybody anywhere. A park has no door, and whoever named a place knows when it's open.
    @Test func nobodyIsSentToADoorThatNobodySaysIsOpen() {
        let week = (0...6).map { ($0, Planner.Part.all) }
        for (words, kind) in [("bread", Want.Kind.food), ("dumplings", .food), ("a bookshop", .place), ("a community garden", .place), ("live music", .place), ("something weird", .place)] {
            #expect(Self.walks(words, kind, spot(), week).isEmpty && Self.walks(words, kind, says: [:], week).isEmpty, "\(words): nobody says anything"); #expect(!Self.walks(words, kind, spot(), week, mayGuess: true).isEmpty, "\(words): it would have been a guess")
            #expect(!Self.walks(words, kind, says: open("0-23:59"), week).isEmpty, "\(words)")
            // What they've said about tomorrow isn't about today.
            #expect(Self.walks(words, kind, says: ["today": ["day": "2026-05-13", "open": [["2026-05-13T00:00", "2026-05-13T23:59"]]]], week).allSatisfy { cal.isDate($0.leave, inSameDayAs: at(9, day: 13)) }, "\(words)")
        }
        #expect(!Self.walks("a park", .place, spot("Heron Park"), week).isEmpty && !Self.walks("the Grotto", .place, spot("The Grotto"), week).isEmpty)
        // What a website says about its weeks isn't about Christmas. Whoever plays that day is there, and so is the park.
        func christmas(_ words: String, _ kind: Want.Kind = .food, _ says: [String: Any]? = nil) -> [Outing] {
            let there = spot(), want = want(words, kind), around = Planner.Around(sky: nil, busy: [], at: there.at, rules: Self.rules(), now: at(9, day: 25, month: 12), calendar: cal, cards: deck(says.map { [(there, card($0, from: "2026-12-25"))] } ?? []))
            return Planner.chances([(0, .all), (1, .all)], [want], [want.id: [there]], around).joined().map(\.outing)
        }
        let after = christmas("dumplings", .food, open("8-22", from: "2026-12-25")); #expect(!after.isEmpty && after.allSatisfy { cal.isDate($0.leave, inSameDayAs: at(9, day: 26, month: 12)) }, "\(after.map(\.leave))")
        #expect(christmas("a park", .place).contains { cal.isDate($0.leave, inSameDayAs: at(9, day: 25, month: 12)) }); #expect(christmas("live music", .place, on(["name": "Jo & the Slow Dogs", "starts": "2026-12-25T17:00"])).count == 1)
    }
    /// Twenty minutes is what somebody stays, so that's how long it has to be open for.
    @Test func nobodyIsSentToADoorThatsAboutToShut() {
        for walk in [5, 14, 25] {
            let all = Self.walks("dumplings", .food, spot("Lucky Fold", walk), says: open("9:40-15:10"), [(0, .all), (0, .later), (0, .soon)])
            #expect(!all.isEmpty && all.allSatisfy { $0.arrive >= at(9, 40) && $0.arrive <= at(14, 50) }, "\(walk)")
        }
        // For right now it's the same.
        for (now, isOpen) in [(at(14, 35), true), (at(14, 36), true), (at(14, 37), false), (at(9, 25), false), (at(9, 26), true)] { #expect(Self.walks("dumplings", says: open("9:40-15:10"), now: now, [(0, .now)]).isEmpty != isOpen, "\(now)") }
    }
    /// Whoever names a place knows when it's open, unless the place says something else.
    @Test func aPlaceTheyNamedIsShutToo() {
        #expect(!Self.walks("the Grotto", .place, spot("The Grotto"), [(0, .tonight)]).isEmpty); #expect(Self.walks("the Grotto", .place, spot("The Grotto"), says: open("9-16"), [(0, .tonight)]).isEmpty)
        #expect(Self.walks("the view at sunset", .place, spot("Kite Hill"), says: open("8-18")).isEmpty, "the gate's shut before the sun goes down"); #expect(!Self.walks("the view at sunset", .place, spot("Kite Hill"), says: open("8-22")).isEmpty)
    }
    @Test func theDarkCountsWhateverTheySay() throws {
        let garden = Self.walks("a community garden", .place, spot("Heron Park"), says: open("0-23:59")); let latest = try #require(Self.times(garden)).upperBound
        #expect(latest > at(19) && latest <= at(20, 10), "nobody sees a garden after the sun's down: \(latest)")
    }
    /// That a bar is open at noon says nothing about a band. For that it's still the hours when there's usually one.
    @Test func anOpenBarIsntAConcert() throws {
        let all = try #require(Self.times(Self.walks("live music", .place, spot("The Cellar"), says: open("11-2")))); #expect(all.lowerBound >= at(16))
        #expect(try #require(Self.times(Self.walks("live music", .place, spot("The Cellar"), says: open("19-2")))).lowerBound >= at(19))
    }

    /// Thousands of weeks nobody has seen, in towns whose clocks change in different ways. Whether a door is open is worked out a second time, by what a clock beside it shows every minute somebody's there.
    @Test(arguments: 0..<8) func nobodyIsEverSentToAShutDoor(_ part: Int) {
        var ends: [String: Int] = [:], wrong: [String] = []
        for seed in part * 1000..<part * 1000 + 300 { var week = Week(UInt64(seed)); wrong += week.check().map { "\(seed), \($0)" }; for (end, n) in week.ends { ends[end, default: 0] += n } }
        #expect(wrong.isEmpty, "\(wrong.count) wrong, such as\n\(wrong.prefix(12).joined(separator: "\n"))")
        for end in ["open", "shut", "past midnight", "the clock changes", "at an odd hour", "nobody says", "named"] { #expect(ends[end, default: 0] > 20, "\(end): \(ends[end, default: 0])") }
    }

    // MARK: What's on

    private static var slowDogs: [String: Any] { ["name": "Jo & the Slow Dogs", "starts": "2026-05-12T20:00", "cents": 1200] }
    private static func music(_ says: [String: Any]?, now: Date = at(9), _ slots: [Planner.Slot] = [(0, .all)], walk: Int = 12, busy: [DateInterval] = [], rules: Rules = rules()) -> [Outing] { walks("live music", .place, spot("The Cellar", walk), says: says, now: now, slots, busy: busy, rules: rules) }

    @Test func theWayToAShowIsTimedByIt() throws {
        for walk in [3, 12, 25] {
            let all = Self.music(on(Self.slowDogs), walk: walk), o = try #require(all.first); #expect(all.count == 1)
            #expect(o.arrive == at(19, 50) && o.leave == at(19, 50) - Double(walk) * 60); #expect(o.showing?.name == "Jo & the Slow Dogs" && o.showing?.starts == at(20) && o.showing?.cents == 1200)
        }
        // Two that evening are two to choose from, and the days without any aren't.
        let two = Self.music(on(["name": "Priya", "starts": "2026-05-12T18:00"], Self.slowDogs), (0...6).map { ($0, .all) }); #expect(two.map(\.showing?.name) == ["Priya", "Jo & the Slow Dogs"])
        // Sometimes the door opens with the first song, and nobody waits outside for ten minutes.
        #expect(Self.music(on(Self.slowDogs).merging(open("20-2")) { $1 }).map(\.arrive) == [at(20)]); #expect(Self.music(on(Self.slowDogs).merging(open("19:55-2")) { $1 }).map(\.arrive) == [at(19, 55)])
        // The hours on a stage's page are often its box office's, and a club that's shut on Tuesdays plays on some of them. A show with a time counts for more than either.
        for hours in [open("10-17"), open("18-23", on: 1..<8)] { #expect(Self.music(on(Self.slowDogs).merging(hours) { $1 }).map(\.arrive) == [at(19, 50)]) }
        // Without a time nobody knows when that door opens, so there it's the hours again.
        #expect(Self.music(on(["name": "Priya", "starts": "2026-05-12", "allDay": true]).merging(open("10-17")) { $1 }).allSatisfy { $0.arrive + Outing.stay <= at(17) }); #expect(Self.music(on(["name": "Priya", "starts": "2026-05-12", "allDay": true]).merging(open("18-23", on: 1..<8)) { $1 }).isEmpty)
        // As it's written down, such a day begins at midnight. That doesn't open a door then.
        let some = Showing(name: "Priya", starts: at(0), ends: nil, isAllDay: true, cents: nil, by: .site); #expect(!some.opensTheDoor(at(0, 20)))
        // Morning's no time for a band, unless there's one.
        #expect(Self.music(on(["name": "Sam's Sunday piano", "starts": "2026-05-12T11:00"])).map(\.arrive) == [at(10, 50)])
    }
    @Test func whatNobodyCanGetIntoIsntOn() {
        for state in ["sold", "off"] {
            let gone = Self.slowDogs.merging(["state": state]) { $1 }; #expect(Self.music(on(gone)).isEmpty && Self.music(on(gone, whole: false)).isEmpty, "\(state)")
            #expect(Self.music(on(gone, ["name": "Priya", "starts": "2026-05-12T18:00"])).map(\.showing?.name) == ["Priya"])
        }
    }
    @Test func aCalendarWithNothingOnItSaysSo() {
        #expect(Self.music(on()).isEmpty); #expect(Self.music(on(), (0...6).map { ($0, .all) }).isEmpty)
        // If only some of it was read, nobody knows, and then it's the usual hours without a show.
        let some = Self.music(on(whole: false).merging(open("11-2")) { $1 }); #expect(!some.isEmpty && some.allSatisfy { $0.showing == nil && $0.arrive >= at(16) })
        let other = Self.music(on(["name": "Priya", "starts": "2026-05-14T20:00"]), (0...6).map { ($0, .all) }); #expect(other.map(\.arrive) == [at(19, 50, day: 14)])
        // It's about bands and films. That a bakery has no concerts is no reason to stay away.
        #expect(!Self.walks("bread", says: on().merging(open("7-18")) { $1 }).isEmpty)
    }
    /// Somebody plays that day, and nobody says when.
    @Test func aDayWithoutATimeGetsNone() {
        let all = Self.music(on(["name": "Priya", "starts": "2026-05-12", "allDay": true]).merging(open("11-2")) { $1 }); #expect(!all.isEmpty && all.allSatisfy { $0.showing?.isAllDay == true && $0.arrive >= at(16) && $0.hasOpenEnd })
        #expect(Self.music(on(["name": "Priya", "starts": "2026-05-12", "allDay": true], Self.slowDogs)).map(\.showing?.name) == ["Jo & the Slow Dogs"], "one that says when comes before one that doesn't")
    }
    @Test func theyreHomeWhenItsOver() throws {
        let late = on(Self.slowDogs.merging(["ends": "2026-05-12T21:30"]) { $1 }), o = try #require(Self.music(late).first); #expect(o.home == at(21, 42) && !o.hasOpenEnd)
        #expect(Self.music(late, rules: Self.rules { $0.latestHour = 21 }).isEmpty, "they'd be back later than they like"); #expect(Self.music(late, busy: [DateInterval(start: at(21), duration: 3600)]).isEmpty, "they have to be somewhere at nine")
        let open = try #require(Self.music(on(Self.slowDogs)).first); #expect(open.hasOpenEnd && open.home == at(20, 32))
    }
    @Test func rightNowItStartsWhileTheyreThere() {
        for (now, isOn) in [(at(19, 27), false), (at(19, 28), true), (at(19, 38), true), (at(19, 48), true), (at(19, 49), false), (at(20, 30), false)] { #expect(Self.music(on(Self.slowDogs), now: now, [(0, .now)]).count == (isOn ? 1 : 0), "\(now)") }
        // Within two hours it's worth waiting for.
        #expect(Self.music(on(Self.slowDogs), now: at(18), [(0, .soon)]).map(\.leave) == [at(19, 38)]); #expect(Self.music(on(Self.slowDogs), now: at(17), [(0, .soon)]).isEmpty); #expect(Self.music(on(Self.slowDogs), now: at(17), [(0, .tonight)]).count == 1)
    }
}

/// Some places in some town in some week, each with hours nobody has thought of before.
private struct Week {
    private static let zones = ["America/New_York", "America/Los_Angeles", "Europe/Berlin", "America/Phoenix", "Australia/Lord_Howe", "Asia/Kolkata"]
    private static let things: [(String, Want.Kind)] = [("bread", .food), ("dumplings", .food), ("coffee", .food), ("a bookshop", .place), ("a museum", .place), ("a community garden", .place), ("the Grotto", .place), ("live music", .place)]
    private let calendar: Calendar, now: Date, rules: Rules, slots: [Planner.Slot], places: [(want: Want, spot: Spot, open: [[String]]?)], day: String
    var ends: [String: Int] = [:]

    init(_ seed: UInt64) {
        var r = SplitMix(seed &* 6271 &+ 5)
        func any<T>(_ all: [T]) -> T { all.randomElement(using: &r)! }
        func odds(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &r) < p }
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(identifier: any(Self.zones))!
        // Every other week is one in which the clocks change, where they do.
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1))!, change = calendar.timeZone.nextDaylightSavingTimeTransition(after: odds(0.5) ? start : start + 150 * 86400)
        let isTurning = change != nil && odds(0.5)
        now = isTurning ? change! - Double(Int.random(in: 0..<4 * 1440, using: &r)) * 60 : start + Double(Int.random(in: 0..<360 * 1440, using: &r)) * 60
        let day = PlaceCard.Day(of: now, calendar.timeZone); self.day = day.text; self.calendar = calendar
        var rules = Rules(); rules.afterDark = isTurning || odds(0.8); rules.earliestHour = any([0, 0, 6, 8]); rules.latestHour = any([20, 23, 23]); rules.anyHour = odds(0.3); self.rules = rules
        slots = isTurning ? [(PlaceCard.Day(of: change!, calendar.timeZone).number - day.number, .all)] : any([[(0, .now)], [(0, .soon), (0, .later)], [(0, .tonight), (1, .all)], [(Int.random(in: 0...6, using: &r), .all)]])
        places = Self.things.shuffled(using: &r).prefix(4).enumerated().map { i, thing in
            var open: [[String]] = [], n = -1
            // Some days off, some with a break, some till after midnight, and now and then a door that never shuts.
            func time(_ minutes: Int) -> String { day.ahead(n + minutes / 1440).text + String(format: "T%02d:%02d", minutes % 1440 / 60, minutes % 60) }
            if odds(0.05) { open = [[day.ahead(-1).text + "T00:00", day.ahead(8).text + "T00:00"]] } else {
                while n < 8 {
                    var from = odds(0.2) ? 1440 : any([0, 60, 90, 120, 150, 180, 420, 600, 660, 690, 1020, 1200])
                    while from < 1440 {
                        let to = min(from + any([15, 20, 21, 60, 150, 480, 600]), n == 7 ? 1440 : 1440 + 180)
                        if let last = open.last?[1], time(from) <= last { from = 1440; break }
                        if n >= 0 || to > 1440 { open.append([time(from), time(to)]) }
                        from = to >= 1440 ? 1440 : to + any([1, 45, 180, 1440])
                    }
                    n += 1
                }
            }
            return (Want(thing.0, thing.1)!, Spot(name: "Place \(i)", latitude: 40.71 + Double(i) / 100, longitude: -74, minutes: Int.random(in: 1...25, using: &r)), odds(0.15) ? nil : Array(open.prefix(32)))
        }
    }

    /// Whether it's open for twenty minutes from then on, by a clock on the wall.
    private func isOpen(_ open: [[String]], _ arrive: Date) -> Bool {
        func shown(_ minute: Int) -> String {
            let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: arrive + Double(minute) * 60)
            return String(format: "%04d-%02d-%02dT%02d:%02d", c.year!, c.month!, c.day!, c.hour!, c.minute!)
        }
        // On most days a look at that clock when they come and one when they leave says it all.
        guard isTurning(arrive) else { let first = shown(0), last = shown(19); return open.contains { $0[0] <= first && last < $0[1] } }
        return (0..<20).allSatisfy { let now = shown($0); return open.contains { $0[0] <= now && now < $0[1] } }
    }
    private func isTurning(_ then: Date) -> Bool { calendar.timeZone.secondsFromGMT(for: then - 7200) != calendar.timeZone.secondsFromGMT(for: then + 7200) }

    mutating func check() -> [String] {
        var wrong: [String] = []
        func chances(_ cards: [String: PlaceCard], atAnyHour: Bool = false, mayGuess: Bool = false) -> [Outing] {
            let around = Planner.Around(sky: nil, busy: [], at: places[0].spot.at, rules: rules, now: now, calendar: calendar, cards: Deck(cards, calendar.timeZone), mayGuess: mayGuess)
            return Planner.chances(slots, places.map(\.want), Dictionary(uniqueKeysWithValues: places.map { ($0.want.id, [$0.spot]) }), around, atAnyHour: atAnyHour).joined().map(\.outing)
        }
        let cards = Dictionary(uniqueKeysWithValues: places.compactMap { place in place.open.map { (place.spot.key, card(["hours": ["by": "map", "open": $0]], from: day)) } })
        let up = chances(cards), free = chances([:], atAnyHour: true, mayGuess: true)
        for place in places {
            let its = up.filter { $0.want.id == place.want.id }
            guard let open = place.open else {
                // Nobody goes where nobody says anything, unless it's the one place they've named.
                if place.want.words == "the Grotto" { ends["named", default: 0] += its.count; continue }
                if let o = its.first { wrong.append("\(place.want.words) at \(o.arrive), and nobody says it's open") }
                ends["nobody says", default: 0] += free.filter { $0.want.id == place.want.id }.count; continue
            }
            if cards[place.spot.key]?.hours == nil { wrong.append("\(place.want.words) has hours that don't add up: \(open)") }
            for o in its where !isOpen(open, o.arrive) || o.want.words != "the Grotto" && Holiday.on(o.arrive, calendar) != nil { wrong.append("\(place.want.words) at \(o.arrive), and it's open \(open)") }
            // And whatever's open is there to choose, at any hour that's light enough.
            guard !place.want.words.contains("music"), !place.want.words.contains("garden") else { continue }
            let there = free.filter { $0.want.id == place.want.id }, leaves = Set(its.map(\.leave))
            for o in there {
                let isThere = isOpen(open, o.arrive), isHoliday = o.want.words != "the Grotto" && Holiday.on(o.arrive, calendar) != nil
                ends[isThere ? "open" : "shut", default: 0] += 1
                if isThere, isTurning(o.arrive) { ends["the clock changes", default: 0] += 1 }
                if isThere, calendar.component(.hour, from: o.arrive) < 5 { ends["past midnight", default: 0] += 1 }
                if isThere, !o.kind.makesSense(o.arrive, calendar, light: nil) { ends["at an odd hour", default: 0] += 1 }
                // Of an hour that comes twice nobody knows which one a door means.
                if isThere, !isHoliday, !leaves.contains(o.leave), !isTurning(o.arrive) { wrong.append("\(place.want.words) at \(o.arrive) isn't there, and it's open \(open)") }
            }
        }
        return wrong
    }
}
