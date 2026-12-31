import Foundation
import Synchronization
import Testing
@testable import SweetWalkCore

/// Thousands of made-up streets, skies, lists and limits, in ten real towns from Honolulu to Bangor and at eight times of the year, and somebody who looks for something in each. What has to hold for every look is worked out here a second time, in the plainest way there is.
struct EveryLookTests {
    /// How often each end came up: all together, and in each town and at each time of the year.
    private struct Seen {
        var ends: [String: Int] = [:], by: [String: [String: Int]] = [:]
        mutating func add(_ day: Day) {
            for (end, n) in day.ends { ends[end, default: 0] += n; for one in [day.week.region.name, day.week.season.name] { by[one, default: [:]][end, default: 0] += n } }
        }
        /// None of this may hold somewhere only because nobody was ever there.
        func isEverywhere(_ some: [String]) {
            for one in Region.all.map(\.name) + Week.seasons.map(\.name) { let here = by[one] ?? [:]; #expect(some.contains { here[$0, default: 0] > 0 }, "never in \(one): \(some), only \(here)") }
        }
    }
    @Test(arguments: 0..<8) func everyLookEndsSomewhere(_ part: Int) async {
        var seen = Seen(), wrong: [String] = []
        // The last hundred and fifty days are those of somebody who wants to go now.
        for seed in part * 1000..<part * 1000 + 550 {
            // Every other day some places say nothing about when they're open, and the rest is open when nobody would think so. On the days between, all of them are open as usual.
            // Half of those have places that have closed for good, and somebody who has stood in front of one.
            var day = Day(UInt64(seed), in: .of(seed), goesNow: seed % 1000 >= 400, saysHours: seed % 2 == 1, closes: seed % 4 == 3)
            wrong += await day.live().map { "\(day.week), seed \(seed), \($0)" }; seen.add(day)
        }
        let ends = seen.ends
        #expect(wrong.isEmpty, "\(wrong.count) wrong, such as\n\(wrong.prefix(12).joined(separator: "\n"))")
        // And all of it came up, so none of this holds only because it never happens. "Before 4 is early for live music" is too rare for that, now that every other door says itself when it's open: `WhenTests` has it.
        for end in ["as asked", "close by", "no other place for it", "the closest", "the next one", "once more", "news", "stay in", "went anyway", "extreme", "nothing near", "nothing fits", "ordered", "after dark", "after hours", "lifted", "right now", "not now", "named, right now", "something on", "open", "open at an odd hour", "shut, and something else", "shut, and later", "shut, and that's all", "closed for good", "closed somewhere else", "stood in front of it", "moved by a warning", "dark and wet"] { #expect(ends[end, default: 0] > 0, "never: \(end), only \(ends)") }
        // That goes for each town and each time of the year, too. Only where the clocks change does somebody walk on that day, and there somebody has to.
        for end in ["as asked", "open", "home in the light"] { seen.isEverywhere([end]) }
        for region in Region.all { let n = seen.by[region.name]?["the clocks changed"] ?? 0; #expect((n > 0) == region.changes, "\(region.name): \(n)") }
        for season in Week.seasons { let n = seen.by[season.name]?["the clocks changed"] ?? 0; #expect((n > 0) == season.changes, "\(season.name): \(n)") }
    }
    /// The same for somebody who has moved the sliders to wherever they like: any number of minutes, any quarter of an hour, any degree (S14, S15). Nothing that comes up goes past one of them, unless they've just said yes to that.
    @Test(arguments: 0..<6) func noSliderIsEverPassed(_ part: Int) async {
        var seen = Seen(), wrong: [String] = []
        for seed in part * 1000 + 100_000..<part * 1000 + 100_300 {
            var day = Day(UInt64(seed), in: .of(seed), goesNow: seed % 1000 >= 220, slides: true)
            wrong += await day.live().map { "\(day.week), seed \(seed), \($0)" }; seen.add(day)
        }
        let ends = seen.ends; seen.isEverywhere(["as asked"])
        #expect(wrong.isEmpty, "\(wrong.count) wrong, such as\n\(wrong.prefix(12).joined(separator: "\n"))"); #expect(ends["as asked", default: 0] > 100 && ends["farther than forty", default: 0] > 3, "\(ends)")
    }
    /// The same for somebody who has said both how far and what for. All that's both comes first, and whatever isn't says which half it gives up.
    @Test(arguments: 0..<6) func bothHalvesAreKeptOrItSaysWhich(_ part: Int) async {
        var seen = Seen(), wrong: [String] = []
        for seed in part * 1000 + 200_000..<part * 1000 + 200_300 {
            var day = Day(UInt64(seed), in: .of(seed), goesNow: seed % 1000 >= 240, saysHours: seed % 4 == 1, slides: true, saysBoth: true)
            wrong += await day.live().map { "\(day.week), seed \(seed), \($0)" }; seen.add(day)
        }
        let ends = seen.ends; seen.isEverywhere(["both", "farther", "something else"])
        #expect(wrong.isEmpty, "\(wrong.count) wrong, such as\n\(wrong.prefix(12).joined(separator: "\n"))")
        for end in ["both", "farther", "something else"] { #expect(ends[end, default: 0] > 5, "\(end): \(ends)") }
    }
    /// The same for somebody who has said the earliest they'd leave tomorrow (W3). Nothing goes up before that, not the first one, not beside it, not after a no and not as a better day, and whatever the board says about it is true from then on.
    /// Hardly any of these days has a walk that a warning moves, so each part takes 600 of them.
    @Test(arguments: 0..<3) func nothingGoesUpBeforeTheirTime(_ part: Int) async {
        var seen = Seen(), wrong: [String] = []
        for seed in [part * 2, part * 2 + 1].flatMap({ $0 * 1000 + 400_000..<$0 * 1000 + 400_300 }) {
            var day = Day(UInt64(seed), in: .of(seed), goesNow: false, saysHours: seed % 4 == 1, closes: seed % 8 == 3, slides: seed % 3 == 0, saysBoth: seed % 5 == 0, saysFrom: true)
            wrong += await day.live().map { "\(day.week), seed \(seed), \($0)" }; seen.add(day)
        }
        let ends = seen.ends; seen.isEverywhere(["at their time"])
        #expect(wrong.isEmpty, "\(wrong.count) wrong, such as\n\(wrong.prefix(12).joined(separator: "\n"))")
        for (end, most) in [("at their time", 3), ("after their day", 3), ("nothing fits", 3), ("stay in", 3), ("once more", 3), ("moved by a warning", 0)] { #expect(ends[end, default: 0] > most, "\(end): \(ends)") }
    }
    /// The same for somebody who has dumplings or curry on their list and wants to go now, in towns with kitchens that may have those. One that's open comes before anything they never asked for, and a look takes no more questions for it than any other.
    /// Hardly any of these evenings has no kitchen open at all, so each part takes 800 days to have enough of both.
    @Test(arguments: 0..<3) func noOpenKitchenIsPassedOver(_ part: Int) async {
        var ends: [String: Int] = [:], wrong: [String] = []
        for seed in [part * 2, part * 2 + 1].flatMap({ $0 * 1000 + 300_000..<$0 * 1000 + 300_400 }) {
            var day = Day(UInt64(seed), in: .of(seed), goesNow: true, saysHours: seed % 4 != 0, closes: seed % 8 == 3, kitchens: true)
            wrong += await day.live().map { "\(seed), \($0)" }
            for (end, n) in day.ends { ends[end, default: 0] += n }
        }
        #expect(wrong.isEmpty, "\(wrong.count) wrong, such as\n\(wrong.prefix(12).joined(separator: "\n"))")
        #expect(ends["a kitchen instead", default: 0] > 5 && ends["no kitchen open", default: 0] > 5, "\(ends)")
    }
    /// Days that once went wrong. Every want has another number each time, and that decides whatever is a toss-up, so each of them comes up a few times. They were all in New York in May, and stay there.
    @Test(arguments: [1_406_197, 1_505_110, 1_601_160, 6796, 7195, 26_969, 106_431, 207_738]) func aDayThatOnceWentWrongDoesntAnyMore(_ seed: Int) async {
        for _ in 0..<12 { var day = Day(UInt64(seed), in: .newYorkInMay, goesNow: seed % 1000 >= 400); let wrong = await day.live(); #expect(wrong.isEmpty, "\(wrong)") }
    }
    /// The same for somebody who has said both how far and what for.
    @Test(arguments: [202_274, 201_007, 204_287]) func aDayWithBothThatOnceWentWrongDoesntAnyMore(_ seed: Int) async {
        for _ in 0..<12 { var day = Day(UInt64(seed), in: seed == 202_274 ? .newYorkInMay : .of(seed), goesNow: seed % 1000 >= 240, saysHours: seed % 4 == 1, slides: true, saysBoth: true); let wrong = await day.live(); #expect(wrong.isEmpty, "\(wrong)") }
    }
    /// The same for somebody with a dish on their list who wants to go now. In Denver in January, before the sun was up, it knew of nothing near, and the map had found a park that there was no question left for. With a café in its place, it said that everything is shut.
    @Test(arguments: [301_013, 305_260]) func aDayWithKitchensThatOnceWentWrongDoesntAnyMore(_ seed: Int) async {
        for _ in 0..<12 { var day = Day(UInt64(seed), in: .of(seed), goesNow: true, saysHours: seed % 4 != 0, kitchens: true); let wrong = await day.live(); #expect(wrong.isEmpty, "\(wrong)") }
    }
    /// The same, with places that say when they're open. It said that everything is shut, and there was one it hadn't heard from, or one that was open and too late for them.
    @Test(arguments: [107, 463, 1153, 1540, 2171, 7035]) func nothingIsCalledShutThatNobodyHasHeardFrom(_ seed: Int) async {
        for _ in 0..<6 { var day = Day(UInt64(seed), in: .newYorkInMay, goesNow: seed % 1000 >= 400, saysHours: seed % 2 == 1, closes: seed % 4 == 3); let wrong = await day.live(); #expect(wrong.isEmpty, "\(wrong)") }
    }
    /// What's checked here goes by another sun than the app does. `DaylightTests` holds both to the observatory's table, and this puts them side by side on every day there is here.
    @Test func bothSunsAgreeWhereverItIs() throws {
        for week in Week.all { for n in 0...8 {
            let noon = week.at(12, ahead: n), theirs = try #require(Daylight.on(noon, latitude: week.region.at.latitude, longitude: week.region.at.longitude, calendar: week.cal)), plain = PlainSun.light(on: noon, week.cal, at: week.region.at)
            #expect(abs(theirs.start.timeIntervalSince(plain.start)) <= PlainSun.apart && abs(theirs.end.timeIntervalSince(plain.end)) <= PlainSun.apart, "\(week), \(noon): \(theirs) and \(plain)")
        } }
    }
}

/// A town with its own clock, its own sun and its own weather.
private struct Region: Sendable {
    let name: String, at: Dot, zone: String
    /// What an ordinary day goes from and to there, in Fahrenheit and roughly: in January, March, April, July, October and November.
    let temps: [ClosedRange<Double>]
    /// Hawaii and Arizona leave their clocks alone.
    var changes: Bool { !["Pacific/Honolulu", "America/Phoenix"].contains(zone) }

    static let newYork = Region(name: "New York", at: SweetWalkCoreTests.home, zone: "America/New_York", temps: [28...40, 36...50, 46...62, 71...85, 52...65, 42...54])
    static let all = [
        Region(name: "Honolulu", at: Dot(21.31, -157.86), zone: "Pacific/Honolulu", temps: [67...80, 68...81, 70...83, 75...88, 75...87, 72...84]),
        Region(name: "Anchorage", at: Dot(61.22, -149.90), zone: "America/Anchorage", temps: [11...23, 19...34, 29...44, 52...66, 29...41, 17...28]),
        Region(name: "Phoenix", at: Dot(33.45, -112.07), zone: "America/Phoenix", temps: [46...67, 55...78, 61...85, 85...106, 66...89, 54...76]),
        Region(name: "Denver", at: Dot(39.74, -104.99), zone: "America/Denver", temps: [18...45, 28...56, 35...62, 60...90, 38...65, 27...53]),
        // Across the lake from Chicago, and as far east as its clocks go. The next county is an hour ahead.
        Region(name: "Michigan City", at: Dot(41.71, -86.90), zone: "America/Chicago", temps: [18...31, 29...45, 38...57, 64...82, 44...62, 34...48]),
        Region(name: "Miami", at: Dot(25.76, -80.19), zone: "America/New_York", temps: [61...76, 66...81, 70...83, 78...91, 75...87, 69...82]),
        Region(name: "Seattle", at: Dot(47.61, -122.33), zone: "America/Los_Angeles", temps: [38...48, 41...54, 44...59, 57...77, 48...60, 42...52]),
        Region(name: "Portland", at: Dot(45.52, -122.68), zone: "America/Los_Angeles", temps: [37...48, 41...57, 44...62, 59...82, 48...64, 41...53]),
        newYork,
        // About as far east as New York's clocks go, so the sun is down early.
        Region(name: "Bangor", at: Dot(44.80, -68.77), zone: "America/New_York", temps: [8...28, 21...40, 32...53, 58...80, 37...57, 28...45]),
    ]
}

/// Nine days in one of those towns, by the clock on the wall there. None of them is a holiday the app knows.
private struct Week: Sendable, CustomStringConvertible {
    /// `temps` is which of the town's temperatures it has.
    struct Season: Sendable { let name: String, starts: (month: Int, day: Int), temps: Int, changes: Bool }
    /// Half an hour, with its hour, its midnight and its light.
    struct Slot: Sendable {
        let leave: Date, clock: Int, midnight: Date, light: DateInterval
        /// The light without so many seconds at either end.
        func light(but edge: Double) -> (start: Date, end: Date) { (light.start + edge, light.end - edge) }
    }
    static let seasons = [
        Season(name: "January", starts: (1, 13), temps: 0, changes: false), Season(name: "April", starts: (4, 14), temps: 2, changes: false),
        Season(name: "July", starts: (7, 14), temps: 3, changes: false), Season(name: "October", starts: (10, 13), temps: 4, changes: false),
        // Tomorrow is the day in one week, and today in the other.
        Season(name: "the day before the clocks go forward", starts: (3, 7), temps: 1, changes: true), Season(name: "the day the clocks go forward", starts: (3, 8), temps: 1, changes: true),
        Season(name: "the day before the clocks go back", starts: (10, 31), temps: 5, changes: true), Season(name: "the day the clocks go back", starts: (11, 1), temps: 5, changes: true),
    ]
    let region: Region, season: Season, cal: Calendar, slots: [Slot]
    /// What the thermometer shows on a bad day, and on any other.
    let odd: [Double], usual: ClosedRange<Double>
    private let midnights: [Date]
    var description: String { "\(region.name), \(season.name)" }

    init(_ region: Region, _ season: Season, usual: ClosedRange<Double>? = nil, odd: [Double]? = nil) {
        let cal = calendar(region.zone), first = cal.date(from: DateComponents(year: 2026, month: season.starts.month, day: season.starts.day))!, temps = usual ?? region.temps[season.temps]
        let midnights = (0...9).map { cal.startOfDay(for: cal.date(byAdding: .day, value: $0, to: first)!) }
        self.region = region; self.season = season; self.cal = cal; self.midnights = midnights; self.usual = temps
        self.odd = odd ?? [temps.lowerBound - 25, temps.lowerBound - 10, temps.lowerBound, temps.upperBound, temps.upperBound + 10, temps.upperBound + 15]
        // A day has 46 of these when the clocks go forward, and 50 when they go back.
        slots = (0..<7).flatMap { n -> [Slot] in
            let light = PlainSun.light(on: midnights[n] + 43_200, cal, at: region.at)
            return stride(from: 0.0, to: midnights[n + 1].timeIntervalSince(midnights[n]), by: 1800).map { let leave = midnights[n] + $0; return Slot(leave: leave, clock: cal.component(.hour, from: leave), midnight: midnights[n], light: light) }
        }
    }
    /// Every town at every time of the year.
    static let all: [Week] = (0..<Region.all.count * seasons.count).map { n in let town = n % Region.all.count; return Week(Region.all[town], seasons[(town + n / Region.all.count) % seasons.count]) }
    /// Four days in a row share one, because whether places say when they're open goes by fours.
    static func of(_ seed: Int) -> Week { all[seed / 4 % all.count] }
    /// Where every day was once: long and mild ones, from Tuesday 12 May on.
    static let newYorkInMay = Week(.newYork, Season(name: "May", starts: (5, 12), temps: 0, changes: false), usual: 61...61, odd: [10, 25, 40, 61, 90, 99])

    /// By the clock on the wall, so many days from the first. An hour that's skipped is the one after it, and 26 is two in the morning.
    func at(_ h: Int, _ m: Int = 0, ahead: Int = 0) -> Date {
        let midnight = midnights[ahead + h / 24]; return h % 24 == 0 && m == 0 ? midnight : cal.date(bySettingHour: h % 24, minute: m, second: 0, of: midnight)!
    }
    func at(hour: Double, ahead: Int) -> Date { let minutes = Int((hour * 60).rounded()); return at(minutes / 60, minutes % 60, ahead: ahead) }
    /// The way a place writes it on its page.
    func text(_ date: Date) -> String { let c = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date); return String(format: "%04d-%02d-%02dT%02d:%02d", c.year!, c.month!, c.day!, c.hour!, c.minute!) }
    func isTheChange(_ date: Date) -> Bool { let midnight = cal.startOfDay(for: date), next = cal.date(byAdding: .day, value: 1, to: midnight)!; return next.timeIntervalSince(midnight) != 86_400 }
    var changesClocks: Bool { midnights.contains(where: isTheChange) }
}

/// Somebody, somewhere, some day.
private struct Day {
    private static let things: [(String, Want.Kind)] = [("dumplings", .food), ("good bread", .food), ("curry", .food), ("lemons, basil, pasta", .food), ("ice cream", .food), ("breakfast", .food), ("a bookshop", .place), ("live music", .place),
        ("the view at sunset", .place), ("the pond", .place), ("a climbing wall", .place), ("somewhere I've never been", .place), ("a museum", .place), ("Maya", .person)]
    private static let warnings = ["Wind Advisory", "Winter Storm Warning", "Special Weather Statement", "Dense Fog Advisory", "Small Craft Advisory", "Tornado Warning", "Heat Advisory"]
    private static let severities: [String?] = ["Minor", "Moderate", "Moderate", "Severe", "Extreme", "Unknown", nil]
    private static let searches = Set(Kind.allCases.compactMap { $0.standIn?.lookup.query } + things.map { Lookup.rules(for: Want($0.0, $0.1)!).query }).sorted()
    private struct Block { var tempF: Double, wind = 5.0, rain = 0.0 }
    private typealias Slot = Week.Slot

    /// Where and when that is. Whatever is said here about hours, days and light goes by this, and never by New York.
    let week: Week
    private var cal: Calendar { week.cal }
    private var home: Dot { week.region.at }
    private func at(_ h: Int, _ m: Int = 0, ahead: Int = 0) -> Date { week.at(h, m, ahead: ahead) }

    var s: Stall, around: Around, r: SplitMix, ends: [String: Int] = [:]
    let shops: [Town.Shop]
    /// As far as anything may be on this day: what they said at first, before any "Closer".
    private var reach = 0
    /// When each of them is open that week, for the ones that say so, and which of them the helper has been asked about.
    private var hours: [String: [DateInterval]] = [:]
    private var told: Set<String> { Set((around.helper?.asks ?? []).flatMap(\.places).map(\.name)) }
    /// What they've said "Go anyway" to, and until when that's good.
    var said: [(reason: Against, until: Date)] = []
    /// The same, but only what the board listed. Whatever comes up later that evening is still in the way.
    var listed: [(reason: Against, until: Date)] = []
    /// What STAY IN was about then, and the end of that day.
    var answered: [(reason: Sky.Reason, until: Date)] = []

    /// Every place that was up since they began looking, but for what stood beside one that has closed.
    private var seen: Set<String> = []
    /// The ones that have closed for good, those where only a namesake has, and those where they've said so themselves, by the name their spot goes by.
    private var gone: Set<String> = [], elsewhere: Set<String> = [], theirs: Set<String> = [], die: SplitMix?

    init(_ seed: UInt64, in week: Week, goesNow: Bool, saysHours: Bool = false, closes: Bool = false, slides: Bool = false, saysBoth: Bool = false, saysFrom: Bool = false, kitchens: Bool = false) {
        self.week = week; let cal = week.cal, midnight = week.at(0)
        var r = SplitMix(seed &* 7919 &+ 11)
        defer { if closes { die = SplitMix(seed &* 15_485_863 &+ 7) }; if saysHours { publish(seed) } else { publishAsUsual() } }
        func any<T>(_ all: [T]) -> T { all.randomElement(using: &r)! }
        func odds(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &r) < p }
        func hour(_ range: Range<Int> = 0..<156) -> Date { midnight + Double(Int.random(in: range, using: &r)) * 3600 }

        // The town: from hardly anything to all of it.
        let there = any([0.02, 0.08, 0.3, 0.9]), pay = any([Pay.foot, .foot, .bike, .either]), farthest = any(slides ? [20, 60, 130] : [20, 45, 60]), lengths = slides ? (0..<4).map { _ in Int.random(in: 5...120, using: &r) } : [10, 15, 25, 40]
        var shops: [Town.Shop] = []
        for search in Self.searches where odds(there) { for n in 1...any([1, 2, 3, 4]) { shops.append(Town.Shop(search: search, name: "\(search) \(n)", minutes: Int.random(in: 1...farthest, using: &r), way: any(pay.ways))) } }
        // Kitchens have a die of their own, and so do the two dishes they may have.
        var cook = SplitMix(seed &* 49_979_687 &+ 5); let dish = kitchens ? Want(Bool.random(using: &cook) ? "dumplings" : "curry", .food)! : nil
        if kitchens { for search in Set(["dumplings", "curry"].flatMap(Kitchen.makers)).sorted() where Bool.random(using: &cook) { for n in 1...Int.random(in: 1...2, using: &cook) { shops.append(Town.Shop(search: search, name: "\(search) \(n)", minutes: Int.random(in: 1...farthest, using: &cook), way: pay.ways.randomElement(using: &cook)!)) } } }
        self.shops = shops

        // The sky, in blocks of six hours, with a warning now and then and some numbers missing.
        let bad = any([0.0, 0.0, 0.15, 0.6, 1.0]), holes = odds(0.2)
        let blocks: [Block] = (0..<26).map { n in
            // It's coldest before six in the morning, warmest from noon on, and in between for the rest of the day.
            let usual = [week.usual.lowerBound, (week.usual.lowerBound + week.usual.upperBound) / 2, week.usual.upperBound, (week.usual.lowerBound + week.usual.upperBound) / 2][n % 4]
            return odds(bad) ? Block(tempF: any(week.odd), wind: any([5, 5, 24, 26, 40]), rain: any([0, 30, 50, 51, 90])) : Block(tempF: usual)
        }
        let hours: [Sky.Hour] = (0..<156).map { i in
            let start = midnight + Double(i) * 3600, block = blocks[i / 6]
            return Sky.Hour(start: start, end: start + 3600, tempF: holes && i % 17 == 3 ? nil : block.tempF, windMph: holes && i % 11 == 5 ? nil : block.wind, rainPct: holes && i % 7 == 2 ? nil : block.rain)
        }
        let alerts: [Sky.Alert] = (0..<any([0, 0, 1, 2, 3])).map { _ in
            let from: Date? = odds(0.3) ? nil : hour(0..<60), until: Date? = odds(0.3) ? nil : hour(4..<100)
            return Sky.Alert(event: any(Self.warnings), severity: any(Self.severities), from: from, until: until, headline: odds(0.3) ? "SOMETHING IS GOING ON OUT THERE" : nil)
        }
        let busy: [DateInterval] = (0..<any([0, 1, 5, 9])).map { _ in DateInterval(start: hour(), duration: Double(any([1, 3, 9, 30, 60])) * 3600) }
        // Early evenings come up more often than the clock has them, because that's when the dark is in the way.
        let now = week.at(odds(0.3) ? Int.random(in: 17..<21, using: &r) : Int.random(in: 0..<24, using: &r), any([0, 10, 40]))
        around = Around(town: Town(shops, home: week.region.at), sky: Sky(hours: hours, alerts: alerts), busy: busy, now: now)

        // And who they are.
        var rules = Rules(); rules.pay = pay; rules.longestWalk = any(lengths); rules.afterDark = odds(0.3); rules.earliestHour = any([6, 8, 8, 11]); rules.latestHour = any([14, 20, 23, 23])
        let parts = Set(PartOfDay.allCases.filter { _ in odds(0.8) }); if !parts.isEmpty { rules.parts = parts }
        rules.comfort.coldest = any([20, 20, 32, 45]); rules.comfort.hottest = any([75, 95, 95]); rules.comfort.rainIsFine = odds(0.3)
        if slides {
            let first = Int.random(in: 16...76, using: &r) * 15; rules.out = first...Int.random(in: first / 15 + 4...95, using: &r) * 15
            let low = Int.random(in: 20...80, using: &r); rules.comfort.keep(low...Int.random(in: low + 5...95, using: &r), in: .fahrenheit)
        }
        var list = Self.things.filter { _ in odds(0.2) }.map { Want($0.0, $0.1)! }; let thing = any(Self.things)
        if let dish, !list.contains(where: { $0.hasSameWords(as: dish) }) { list = Array(list.prefix(2)) + [dish] }
        s = somebody(list, now: now) { $0.rules = rules; if rules.afterDark { $0.trade([Swap(Swap.orderingIn)], calendar: cal) } }
        for shop in shops where odds(0.1) { s.avoid(Spot(name: shop.name, latitude: around.town.at(shop).latitude, longitude: around.town.at(shop).longitude, minutes: 0).key, true) }
        let other = Want(thing.0, thing.1)!, times: [Ask.When?] = [nil, .laterToday, .tonight, .tomorrow, .tomorrowMorning, .tomorrowAfternoon]
        let asks: [Ask?] = [nil, .want(list.randomElement(using: &r) ?? other, any(times)), .want(other, any(times)), .minutes(any(lengths), any([.soon, .laterToday, .tonight, .tomorrow, .tomorrowMorning, .tomorrowAfternoon])), .minutes(any(lengths), .soon)]; var ask = any(asks)
        // Two in ten of those who've said when have moved the slider of today instead. Tomorrow's has days of its own further up. They're drawn apart, so every other day stays the one it was.
        var own = SplitMix(seed &* 6_700_417 &+ 3)
        if !slides, let was = ask, was.when != nil, Int.random(in: 0..<10, using: &own) < 2 { ask = was.what.at(.todayFrom([600, 780, 930, 1080, 1140].randomElement(using: &own)!)) }
        // Every third of those who want to go now has named something, and every ninth a band, which has an hour of its own behind a door that's open all day.
        let first: Ask? = goesNow ? seed % 3 == 0 ? .want(seed % 9 == 0 ? Want("live music", .place)! : list.randomElement(using: &r) ?? other, .now) : .minutes(rules.longestWalk, .now) : ask
        let both = saysBoth ? .want(first?.want ?? other, first?.when ?? .tomorrow, within: lengths[Int(seed / 7 % 4)]) : first
        // What they'd have asked for, with the earliest they'd leave tomorrow. That takes nothing from the die, so the other days stay what they are.
        let from = Ask.When.tomorrowFrom([480, 555, 690, 780, 930, 1080, 1155][Int(seed / 3 % 7)])
        s.look(for: saysFrom ? (both ?? .minutes(rules.longestWalk, from)).what.at(from) : both, now: now, calendar: cal)
        self.r = r
    }

    /// Every place says that it's open at the usual hours for what it is, and where there are none to go by, always.
    private mutating func publishAsUsual() {
        let week = self.week
        for shop in shops {
            let kind = Kind.named(in: shop.search) ?? .somewhere
            var open: [DateInterval] = []
            for n in 0...7 {
                // Where there's a band at night there's a bar all day.
                if kind.hasShows { open.append(DateInterval(start: week.at(8, ahead: n), end: week.at(23, 30, ahead: n))); continue }
                for span in usual(kind, on: week.at(0, ahead: n)) ?? [] { open.append(DateInterval(start: week.at(hour: span.lowerBound, ahead: n), end: week.at(hour: span.upperBound, ahead: n))) }
            }
            hours[shop.name] = open.isEmpty ? [DateInterval(start: week.at(0), end: week.at(0, ahead: 8))] : open
        }
        around.helper = Helper(hours.mapValues { ["hours": ["by": "site", "open": $0.map { [week.text($0.start), week.text($0.end)] }] as [String: Any]] }, theRestIsOpen: false)
    }
    /// What the places in town say about when they're open. It has a die of its own, so the days are the same with and without it.
    private mutating func publish(_ seed: UInt64) {
        var r = SplitMix(seed &* 104_729 &+ 3), says: [String: [String: Any]] = [:]; let week = self.week
        // Now and then it's a week when nobody opens at all, and everybody says so.
        let rare = [0.1, 0.4, 0.8, 1].randomElement(using: &r)!
        for shop in shops where Double.random(in: 0..<1, using: &r) < max(rare, 0.8) {
            let usual = [(8, 18), (11, 21), (17, 23), (7, 15), (0, 24), (10, 14), (12, 22), (20, 26)].randomElement(using: &r)!
            let open = (0...7).filter { _ in Double.random(in: 0..<1, using: &r) > rare }.map { DateInterval(start: week.at(usual.0, ahead: $0), end: week.at(usual.1, ahead: $0)) }.reduce(into: [DateInterval]()) { all, next in
                if let last = all.last, last.end >= next.start { all[all.count - 1].end = max(last.end, next.end) } else { all.append(next) }
            }
            hours[shop.name] = open.map { DateInterval(start: $0.start, end: min($0.end, week.at(0, ahead: 8))) }; says[shop.name] = ["hours": ["by": "site", "open": hours[shop.name]!.map { [week.text($0.start), week.text($0.end)] }] as [String: Any]]
        }
        // It has a die of its own too. Their own page says so, or a list does. That can also mean another one with the same name, half a kilometer on.
        if die != nil {
            for shop in shops where Double.random(in: 0..<1, using: &die!) < 0.3 {
                let at = around.town.at(shop), how = Int.random(in: 0..<3, using: &die!), there = String(format: "%.4f,%.4f", at.latitude + (how == 2 ? 0.0045 : 0), at.longitude)
                if how < 2 { gone.insert(shop.name) } else { elsewhere.insert(shop.name) }
                says[shop.name, default: [:]]["still"] = how == 0 ? ["is": "gone", "by": "site"] : ["is": "gone", "by": "Overture", "at": [there]] as [String: Any]
            }
        }
        around.helper = Helper(says, theRestIsOpen: false)
    }

    /// A few looks in a row, each with something to say about the last one. Returns whatever wasn't right.
    mutating func live() async -> [String] {
        reach = most(s)
        for step in 1...4 {
            // Empty, with nothing on their list, isn't a look.
            guard s.phase == .looking else { return [] }
            let town = Town(shops, home: home), was = s, asks = around.helper?.asks.count ?? 0; around.town = town; around.lately = Lately()
            var look = Look(s, at: home, cards: around.cards, now: around.now, calendar: cal, using: &r); look.time = .seconds(600); look.thinks = look.time; look.patience = look.time
            let answer = await look.run(around)
            s.searched(look.searched); s.hear(look.closed, now: around.now)
            if let pick = s.pick(answer, now: around.now, calendar: cal, using: &r) { s.putUp(pick, now: around.now) }
            let wrong = check(look, was, town, asks)
            guard wrong.isEmpty else {
                let what = "look \(step) for \(was.ask.map { "\($0)" } ?? "today")\(was.wish.map { ", \($0)" } ?? ""), at most \(was.limits.longestWalk) min by \(was.limits.pay), \(look.wants.map(\.words)) or \((look.instead ?? []).map(\.words)), \(town.questions.count) questions, ends at \(s.phase.name)"
                return wrong.map { "\($0): \(what)" }
            }

            around.now += 60
            if s.reasonToStay != nil, s.mayGoAnyway {
                let walk = s.storm!.walk, midnight = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: walk))!
                said += against(walk, midnight).map { reason in (reason, min(reason.until, midnight)) }; answered.append((s.reasonToStay!, midnight))
                listed += s.storm!.reasons.map(against).map { ($0, min($0.until, midnight)) }
                s.goAnyway(now: around.now, calendar: cal); count("went anyway")
            } else if let warned = s.current?.miss?.warned, s.current!.mayGoAnyway, Bool.random(using: &r) {
                // The same yes on one that a warning has moved. It's for the time they'd have left at, and what was up may come back.
                let midnight = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: warned.leave))!, was = s.current!
                said += against(warned.leave, midnight).map { ($0, min($0.until, midnight)) }; answered.append((warned.reasons[0], midnight)); listed += warned.reasons.map(against).map { ($0, min($0.until, midnight)) }
                seen.subtract(([was] + s.others).map(\.spot.key)); s.goAnyway(with: was, now: around.now, calendar: cal); count("went anyway, sooner")
            } else if let lift = s.current?.lift, Bool.random(using: &r) {
                seen.subtract(([s.current!] + s.others).map(\.spot.key)); s.lift(lift, now: around.now, calendar: cal); count("lifted")
            } else if s.current != nil {
                let reason = [Taste.Reason.tooFar, .badTime, .notInTheMood].randomElement(using: &r)!, isGone = die != nil && Int.random(in: 0..<3, using: &die!) == 0
                if isGone { theirs.insert(s.current!.spot.key); count("stood in front of it"); seen.subtract(s.others.map(\.spot.key)) } else { seen.formUnion(([s.current!] + s.others).map(\.spot.key)) }
                s.better(isGone ? .gone : reason, now: around.now, calendar: cal)
            } else { return [] }
        }
        return []
    }
    private mutating func count(_ end: String) { ends[end, default: 0] += 1 }
    /// As far as anything may be: forty minutes, their own limit, or a quarter past that for whoever has said both how far and what for.
    private func most(_ s: Stall) -> Int { let limit = s.limits.longestWalk; return max(40, limit, s.ask?.want != nil && s.ask?.what.minutes != nil ? limit * 5 / 4 : 0) }

    // MARK: What has to hold

    /// `was` is what they were looking for, and with which limits.
    private mutating func check(_ look: Look, _ was: Stall, _ town: Town, _ asks: Int) -> [String] {
        var wrong: [String] = []
        func must(_ holds: Bool, _ what: @autoclosure () -> String) { if !holds { wrong.append(what()) } }
        let all = look.wants + (look.instead ?? []), limits = was.limits, limit = limits.longestWalk, asked = town.questions, most = most(was), saysBoth = was.ask?.want != nil && was.ask?.what.minutes != nil
        let count = asked.count + around.forecasts + 2; around.notes.all.withLock { $0.forecasts = 0 }
        must(count < 30 && look.questions == asked.count, "\(count) questions, and it says \(look.questions)")
        must(Set(asked).count == asked.count, "asked twice")
        // The helper has four asks for each look, of eight places each, and hears about none of them twice.
        let heard = around.helper?.asks ?? []; must(heard.count - asks <= 4 && heard.allSatisfy { $0.places.count <= 8 }, "\(heard.count - asks) asks"); must(heard.flatMap(\.places).count == told.count, "asked about a place twice")
        // Every place there is for each of the things it looked for, and whether the map was asked how far that is.
        let places = all.flatMap { want -> [Place] in
            shops.filter { $0.search == want.lookup.query && !was.avoided.contains(key($0)) && !isGone($0.name) && !theirs.contains(key($0)) && !was.wasTurnedDown(key($0)) && !(want.lookup.newOnly && was.been.contains(key($0))) }.flatMap { shop in
                let at = town.at(shop)
                return limits.pay.ways.map { way in Place(want: want, name: shop.name, minutes: Int((home.meters(to: at) / way.metersPerMinute).rounded(.up)), guess: Int((1.4 * home.meters(to: at) / way.metersPerMinute).rounded(.up)), isFound: [way, .bike].contains { asked.contains("\(shop.search), \($0)") }, isKnown: asked.contains { $0.hasPrefix("\(at.latitude), \(at.longitude), \(way)") }) }
            }
        }
        let isNamed = if case .want? = was.ask { true } else { false }
        // Whoever has said the earliest they'd leave is never told of anything before that, so nothing before it counts as there.
        let theirTime = was.ask?.when.flatMap { when in when.earliest.map { cal.date(bySettingHour: $0 / 60, minute: $0 % 60, second: 0, of: cal.date(byAdding: .day, value: when.isTomorrow ? 1 : 0, to: around.now)!)! } }, start = theirTime ?? around.now
        /// What they asked for by name, or if they didn't, anything on their list.
        func isTheirs(_ want: Want) -> Bool { look.wants.contains(want) || !isNamed && was.wants.contains { $0.id == want.id } }
        // The look knows of everything the map found that's far enough for a walk, whether anybody asked the way there or not. Without that it goes by one and a half times the straight line, nearly. What the map wasn't asked for, nobody knows of.
        let within = places.filter { $0.minutes <= limit && ($0.isKnown || $0.isFound && $0.guess >= Stall.fewest) }
        let known = places.filter(\.isKnown), near = known.filter { $0.minutes <= limit }, real = near.filter { isTheirs($0.want) }
        // "Get me moving" is for anything at all, and so is "Something different", but for what was up already. Whoever has named something still wants that.
        let isAnything = if case .minutes? = was.ask { true } else { was.wish == .notInTheMood && !isNamed }, isOld = { (o: Outing) in was.wasUp.contains { $0.want.id == o.want.id && $0.spot == o.spot } }

        let hasSaidWhen = was.ask?.when != nil && was.ask?.when != .soon
        /// One of these that they could leave for right now, but for the dark or their hours and whatever the weather does. Nil after a no, and where a few minutes of light decide it.
        func darkAndWet(_ some: [Place]) -> String? {
            guard was.ask?.isNow == true, was.wish == nil, whenTheyMeant(some, .now, limits, inAnyWeather: true, but: -PlainSun.apart) == nil else { return nil }
            return whenTheyMeant(some, .now, Lift(dark: true, hours: true).off(limits), inAnyWeather: true)
        }

        // Nobody's ever sent to a door that's shut, not even as another choice, or on a better day. Nor to one that nobody says is open, unless they've named that very place.
        for o in [s.current].compactMap(\.self) + s.others + s.goodDays { must(isOpen(o.spot.name, o.arrive) ?? (!o.hasDoor || o.want.isOnePlace), "\(o.want.words) at \(o.arrive), and it's \(isOpen(o.spot.name, o.arrive) == nil ? "a guess" : "shut")"); if isOpen(o.spot.name, o.arrive) == true { self.count("open"); if !isUsual(o.kind, o.arrive) { self.count("open at an odd hour") } } }
        // And nobody's ever sent to one that has closed for good, whoever said so.
        for o in [s.current].compactMap(\.self) + s.others + s.goodDays { must(!isGone(o.spot.name) && !theirs.contains(o.spot.key), "\(o.spot.name) has closed for good"); if told.contains(o.spot.name), elsewhere.contains(o.spot.name) { self.count("closed somewhere else") } }
        if !told.isDisjoint(with: gone) { self.count("closed for good") }
        switch s.phase {
        case .offer(let lead):
            for o in [lead] + s.others {
                // After "Closer" with nothing closer, the same walk comes back and says so. That one is as far as they said they'd go, and no farther.
                must(o.minutes <= (o.isAgain && isOld(o) ? reach : most), "\(o.minutes) minutes"); if o.minutes > 40 { self.count("farther than forty") }
                // Nothing goes up under a warning or against a limit, unless that's what they said "Go anyway" to. That goes for all that was in the way of any walk then, and one of those can begin ten minutes before the one that STAY IN goes by.
                for reason in against(o.leave, o.home) {
                    must(!reason.isExtreme, "sent out in \(reason)")
                    must((said + listed).contains { $0.reason.isAYes(to: reason) && o.leave < $0.until }, "nobody said yes to \(reason)")
                    must(o.outlook?.despite.isEmpty == false, "it doesn't say it's in spite of \(reason)")
                }
                if o.outlook?.mayOrder == true { must(around.sky!.objections(from: o.leave, to: o.home).isEmpty, "an order the runner refuses"); must(o.outlook!.despite.isEmpty, "an order after going anyway"); self.count("ordered") }
                must(!was.avoided.contains(o.spot.key), "somewhere they avoid")
                if !o.isAgain { wrong += againstTheHour(o, limits) }
                self.count(o.dark == true ? "home in the dark" : "home in the light"); if o.isBeforeSunrise == true { self.count("out before sunrise") }; if week.isTheChange(o.leave) { self.count("the clocks changed") }
                must((limits.anyHour && o.goesNow || clock(o.leave) >= limits.earliest) && (o.goesNow ? o.leave == around.now : o.leave >= around.now + 900) && !around.busy.contains { $0.start < o.home + 600 && $0.end > o.leave }, "not a time they have: \(o.leave)")
            }
            let days = cal.dateComponents([.day], from: cal.startOfDay(for: around.now), to: cal.startOfDay(for: lead.leave)).day!
            // The lead keeps to the limit, unless there's nothing that does, or unless it's what they asked for, a bit farther, and there's none of that any nearer at the time they meant.
            // For the first suggestion ever, that's the pair from setup, and it goes on being that when the first place turned out to have closed for good.
            let bit = min(limit + min(limit, 10), most), hasAsked = isNamed || was.isFirst && [nil, .gone].contains(was.wish), isABit = lead.minutes > limit && lead.minutes <= bit && hasAsked && !was.wantsCloser && look.wants.contains(lead.want) && lead.miss == nil
            func isAsked(_ want: Want) -> Bool { look.wants.contains(want) && (isNamed || was.wants.contains { $0.id == want.id }) }
            if isABit { self.count("a bit farther"); if let nearer = whenTheyMeant(near.filter { isAsked($0.want) }, was.ask?.when, limits) { must(false, "\(lead.want.words) \(lead.minutes) minutes away, with \(nearer)") } }
            // After minutes that's for when there's none of the pair within them. With one that's near it's theirs to choose from, as it always was.
            // Whoever wants a band hears of another bar only when somebody plays there, and that's for the evenings below.
            if hasAsked, was.wish == nil, !isAsked(lead.want), lead.friend == nil, !was.hasShows(was.ask?.what), isNamed || whenTheyMeant(near.filter { isAsked($0.want) }, was.ask?.when, limits) == nil, let real = whenTheyMeant(known.filter { isAsked($0.want) && $0.minutes <= bit }, was.ask?.when, limits) { must(false, "\(lead.want.words), with \(real)") }
            // Whoever has said the earliest they'd leave goes as early as that place lets them.
            if theirTime != nil, !lead.isAgain, was.sameWalk == nil, days == 1, !lead.want.isSunset, let sooner = whenTheyMeant(known.filter { $0.want == lead.want && $0.name == lead.spot.name && $0.minutes == lead.minutes }, was.ask?.when, limits, before: lead.leave) {
                // A warning has moved it and it says so, or it waits for the end of weather they've said "Go anyway" to for as long as there's nothing better, and says that.
                let isWeather = if case .weather? = lead.waits { !said.isEmpty } else { false }; must(isWeather || lead.miss?.warned != nil, "\(lead.want.words) at \(lead.leave), and \(sooner), \(lead.waits.map { "\($0)" } ?? "without a word")")
            }
            if lead.waits != nil { self.count("says why it's later"); must(theirTime.map { lead.leave > $0 } == true, "nothing keeps them until \(lead.leave)") }
            if (lead.minutes > limit || lead.isAgain) && !isABit, let better = first(of: near, from: start, limits) { must(false, "\(lead.want.words) \(lead.minutes) minutes away, with \(better)") }
            must(Set(([lead] + s.others).map { "\($0.want.id) \($0.spot.key) \($0.company ?? "")" }).count == 1 + s.others.count, "the same thing twice")
            // What would do instead is for today if there's something for today.
            if days == 1, was.ask?.when == nil, !lead.isAgain, !isTheirs(lead.want), let good = whenTheyMeant(near.filter { $0.minutes >= 3 }, nil, limits, isToday: true) { must(false, "\(lead.want.words) tomorrow, with \(good)") }
            // What they asked for comes first under what would do instead. Under one that's both, that goes for the others that are both and for those that aren't, each by itself: Maya at the pool in 4 minutes comes before Maya over a coffee in 23, for whoever has said 18.
            if !isAnything, !isTheirs(lead.want), let first = s.others.first(where: { look.wants.contains($0.want) }) {
                let alike = s.others.filter { lead.gives != nil || ($0.gives == nil) == (first.gives == nil) }
                must(alike.first?.id == first.id, "\(([lead] + s.others).map { "\($0.want.words) with \($0.company ?? "nobody") at \($0.minutes) min, \($0.leave), gives \($0.gives.map { "\($0)" } ?? "nothing")" }), so the real thing isn't first")
            }
            // Which half each one gives up, for whoever has said both. With one that's both in front, those that aren't come last.
            let board = [lead] + s.others
            for o in board { must(o.gives == (!saysBoth ? nil : o.minutes > limit ? .far(by: o.minutes - limit) : isTheirs(o.want) || o.friend != nil ? nil : .other(than: was.ask!.want.flatMap(was.name), within: limit)), "it says it gives up \(o.gives.map { "\($0)" } ?? "nothing"), for \(o.want.words) at \(o.minutes) min") }
            if saysBoth { if lead.gives == nil { must(zip(board, board.dropFirst()).allSatisfy { $0.gives == nil || $1.gives != nil }, "what's both isn't first") }; for o in board { self.count(o.gives == nil ? "both" : o.minutes > limit ? "farther" : "something else") } }
            for o in s.others where o.minutes > limit { must(Words(calendar: cal).apart(o, limit: limit)?.isEmpty == false, "doesn't say it's farther") }

            // Whoever wants to go now hears of a kitchen that's open before they hear of what they never asked for. That's for when a dish on their list is shut and nothing else of theirs is any good, whatever the weather is like.
            if was.ask?.isNow == true, !isNamed, was.wish == nil, lead.goesNow {
                func isMine(_ want: Want) -> Bool { was.wants.contains { $0.id == want.id } }
                func isAsked(_ search: String) -> Bool { asked.contains { $0.hasPrefix("\(search), ") } }
                let dishes = look.wants.compactMap { want in was.wants.first { $0.id == want.id } }.map { ($0, Kitchen.makers(of: Lookup.rules(for: $0).query)) }.filter { dish in !dish.1.isEmpty && Kind.of(dish.0).makesSense(around.now + 900, cal, light: nil) && !near.contains { $0.want.id == dish.0.id && isOpen($0.name, around.now + Double($0.minutes) * 60) == true } }
                if isMine(lead.want) { if lead.want.means?.hoped != nil { self.count("a kitchen instead") } } else if !dishes.isEmpty, whenTheyMeant(near.filter { isMine($0.want) }, .now, limits, inAnyWeather: true) == nil {
                    let kitchens = dishes.flatMap(\.1).filter(isAsked), there = shops.filter { kitchens.contains($0.search) && !was.avoided.contains(key($0)) && !isGone($0.name) && !theirs.contains(key($0)) }.flatMap { shop in limits.pay.ways.map { way in Place(want: dishes[0].0, name: shop.name, minutes: Int((home.meters(to: town.at(shop)) / way.metersPerMinute).rounded(.up)), guess: 0, isFound: true, isKnown: asked.contains { $0.hasPrefix("\(town.at(shop).latitude), \(town.at(shop).longitude), \(way)") }) } }
                    if let good = whenTheyMeant(there.filter { $0.isKnown && $0.minutes <= limit }, .now, limits) { must(false, "\(lead.want.words), with \(good)") }
                    self.count("no kitchen open"); if kitchens.count < min(Look.swaps, dishes.flatMap(\.1).count) { self.count("no question left for a kitchen"); must(asked.count >= 8, "only \(kitchens) were looked for, with \(asked.count) questions") }
                }
            }

            // There's a line exactly when it isn't what they asked for, or there's news.
            let above = Words(calendar: cal, locale: Locale(identifier: "en_US")).above(lead, now: around.now), about = above?.about
            let isThen = switch was.ask?.when { case nil: days <= 1; case .soon: lead.leave < around.now + 7200; case .laterToday: days == 0 && lead.leave >= around.now + 2700; case .tonight: days == 0 && cal.component(.hour, from: lead.leave) >= 17; case .tomorrow: days == 1; case .tomorrowMorning: days == 1 && cal.component(.hour, from: lead.leave) < 12; case .tomorrowAfternoon: days == 1 && cal.component(.hour, from: lead.leave) >= 12; case .now: lead.goesNow; case .tomorrowFrom(let first): days == 1 && cal.minutes(of: lead.leave) >= first; case .todayFrom(let first): days == 0 && cal.minutes(of: lead.leave) >= first }
            // Whoever has said the earliest they'd leave is never sent off before that, whatever else there is.
            if theirTime != nil { if case .todayFrom? = was.ask?.when { self.count("the earliest today") }; self.count(isThen ? "at their time" : "after their day"); must(([lead] + s.others).allSatisfy { $0.leave >= start }, "before they said") }
            must(!lead.goesNow || was.ask?.isNow == true, "sent out without being asked"); must(!lead.goesNow || s.others.allSatisfy(\.goesNow), "some of the others aren't for right now")
            let isIt = isThen && (lead.minutes <= limit || isABit) && (isAnything || isTheirs(lead.want)) && !lead.isAgain
            // "Something different" can be a kind they've never picked, and that's worth a line too. What they've named is always what they get, or it says why not.
            let isOff = was.wantsDifferent && !isNamed && was.wants.contains { $0.kind != .person } && !was.wants.contains { $0.id == lead.want.id || Kind.of($0) == lead.kind && lead.kind != .somewhere }
            must((lead.isUnpicked == true) == isOff, "\(isOff ? "doesn't say" : "says") that \(lead.want.words) isn't anything they picked"); if isOff { self.count("nothing they picked") }
            // Nor is it anywhere they've seen since they began looking.
            if was.wantsDifferent, !lead.isAgain { for o in [lead] + s.others { must(!seen.contains(o.spot.key), "\(o.spot.name) again") } }
            must((about == nil) == (isIt && !isOff && lead.want.means?.hoped == nil && lead.miss?.warned == nil), "\(isIt ? "says" : "doesn't say") why: \(about ?? "nothing"), for \(lead.want.words) at \(lead.minutes) min, \(lead.leave)")
            func once(_ some: [Outing]) -> [String] { some.map(\.want.words).reduce(into: []) { if !$0.contains($1) { $0.append($1) } } }
            // A warning is never silent. Whoever has said when, and could be at that very place sooner but for one, hears of it. One it speaks of is really there at the time they'd have left.
            let there = near.filter { $0.want == lead.want && $0.name == lead.spot.name }
            if let warned = lead.miss?.warned {
                self.count("moved by a warning"); must(warned.leave >= start && warned.leave < lead.leave && isWarned(warned.leave, warned.leave + Double(2 * most + 20) * 60), "no warning at \(warned.leave) has moved it to \(lead.leave)")
            } else if was.ask?.when != nil, !lead.isAgain, whenTheyMeant(there, was.ask?.when, limits, before: lead.leave) == nil, let sooner = whenTheyMeant(there, was.ask?.when, limits, inAnyWeather: true, isWarned: true, before: lead.leave) {
                must(false, "nobody hears of the warning, and without it there'd be \(sooner)")
            }
            let up = once([lead] + s.others), before = once(was.wasUp); must(!lead.isAgain || up == before.filter(up.contains), "\(up) and not \(before)")
            must(lead.isAgain ? isOld(lead) : was.wish != .notInTheMood || !(was.owed!.things ?? []).contains(lead.want.id) && !was.wasTurnedDown(lead.spot.key), "\(lead.want.words) was up already")
            // And what it says is true.
            func none(_ some: [Place], _ limits: Rules = limits) -> Bool { first(of: some, from: start, limits) == nil }
            let own = lead.lift ?? Lift(), miss = lead.miss?.inside
            let isTrue = switch miss {
            case nil: true
            case .near(_, let most)?: most == limit && isNamed && !places.contains { look.wants.contains($0.want) && $0.minutes <= limit } || was.wants.count { $0.kind != .person } == 1 && real.isEmpty
            case .other(let name)?: isNamed && look.wants.contains { was.wasTurnedDown(for: $0.id) } && (name == nil || about!.contains("No other \(Words(calendar: cal, locale: Locale(identifier: "en_US")).bare(name!)) nearby.")) && !places.contains { look.wants.contains($0.want) && $0.minutes <= limit }
            case .list(let most)?: most == limit && real.isEmpty && was.wants.allSatisfy { one in one.kind == .person || all.contains { $0.id == one.id } }
            case .unlisted?: !was.wants.contains { $0.id == lead.want.id }
            case .far(let most, let isOther)?: most == limit && near.isEmpty && isOther == (was.wish == .notInTheMood)
            case .unfit(let most)?: most == limit && !near.isEmpty && none(near)
            // Nobody has tapped a gap in here, so nobody hears about one.
            case .gap?: false
            case .time(let when, let isOther)?: when == was.ask?.when && isOther == (when == .now ? was.wish != nil : was.wish == .badTime) && !isThen
            case .never(_, let isOther)?: isOther == (was.wish == .badTime) && !real.isEmpty && none(real)
            case .again(let reason)?: reason == was.wish && none(known.filter { $0.minutes <= most })
            // Something's in the way of leaving this minute, and it's really there.
            case .now(let hurdle)?: was.ask?.isNow == true && was.wish == nil && !isThen && !isNamed && isInTheWay(hurdle)
            case .next(let name, let hurdle)?: isNamed && was.ask?.isNow == true && was.wish == nil && !isThen && (name == nil || about!.contains(name!)) && (hurdle.map { isInTheWay($0, of: look.wants[0], real) } ?? true)
            // No door they asked about is open then, whatever their own hours are, and that's from the places themselves. Where some of them say nothing, it only says that it knows of none.
            case .shut(let what, let when, let next, let isOther)?: when == was.ask?.when && [nil, .gone].contains(was.wish) && isOther == (!isAnything && !isTheirs(lead.want)) && (isOther || !isThen) && isShutOut(within.filter { isAnything || look.wants.contains($0.want) }, when, next, isSaid: what != .open && what != .openNear)
            // Nobody in this town has said what's on, so all there is to say about a band is that we know of none.
            case .quiet(.known, let when, nil, let isOther)?: when == was.ask?.when && [nil, .gone].contains(was.wish) && isNamed && isOther == !isTheirs(lead.want) && (isOther || !isThen) && isQuiet(within.filter { look.wants.contains($0.want) }, when)
            // It's all they asked for, only later.
            case .warned?: isIt
            case .unknown?, .unsure?, .dark?, .beforeSunrise?, .late?, .early?, .quiet?, .seeing?, .plays?: false
            }
            must(isTrue, "that's not true: \(about ?? "nothing"), with \(near.map { "\($0.want.words) \($0.minutes)" }) and a list of \(was.wants.map(\.words))")
            // Their own limits are what's in the way exactly when they could go for what they asked if those were fine with them. The hours only count for somebody who's said when, and both only when it takes both.
            let isLate = switch miss { case .time?, .now?, .next?, .never?, .unfit?, .again?: true; default: false }, wanted = near.filter { isAnything || look.wants.contains($0.want) }
            if isLate, wanted.allSatisfy({ !$0.want.isSunset && !$0.want.isOnePlace }) {
                let lifts = [Lift(dark: true), Lift(hours: true), Lift(dark: true, hours: true)].filter { !($0.dark && limits.afterDark) && !($0.hours && (limits.anyHour || !hasSaidWhen)) }
                /// The first of those that's enough, and the one after the last when none is.
                func needed(with more: [Place], _ edge: Double) -> (n: Int, fits: String?) {
                    // With something that fits as it is, like a pond two minutes away, none of them is in the way.
                    if let good = whenTheyMeant(wanted + more, was.ask?.when, limits, but: edge) { return (lifts.count, good) }
                    for (n, lift) in lifts.enumerated() {
                        var free = limits; if lift.dark { free.afterDark = true }; if lift.hours { free.anyHour = true }
                        if let good = whenTheyMeant(wanted + more, was.ask?.when, free, but: edge) { return (n, good) }
                    }
                    return (lifts.count, nil)
                }
                /// Where a few minutes of light decide it, either answer is right. Without them there can be too little left for the park itself, and with them they'd be home in time, so what's between the two counts as well.
                func isRight(with more: [Place]) -> Bool {
                    let some = [-PlainSun.apart, 0, PlainSun.apart].map { needed(with: more, $0).n }
                    return (some.min()!...some.max()!).contains { own == ($0 < lifts.count ? lifts[$0] : Lift()) }
                }
                // A place there was no question left for goes by an estimate, and that's as far as it can be from here.
                let guessed = places.filter { !$0.isKnown && 1.4 * Double($0.minutes) <= Double(limit) && (isAnything || look.wants.contains($0.want)) }
                must(isRight(with: []) || own != Lift() && isRight(with: guessed), "it blames \(own), and with \(lifts) it's number \(needed(with: [], PlainSun.apart))")
                // Before sunrise isn't after dark, whatever else it is.
                var free = limits; if own.dark { free.afterDark = true }; if own.hours { free.anyHour = true }
                let line = "\(about ?? "") \(own == Lift() ? "" : Words(calendar: cal, locale: Locale(identifier: "en_US")).fine(lead.miss))"
                if line.localizedCaseInsensitiveContains("after dark") { must(whenTheyMeant(wanted + guessed, was.ask?.when, free, endsDark: true, but: -PlainSun.apart) != nil, "that isn't after dark: \(line)") }
            } else { must(!(own.dark && limits.afterDark) && !(own.hours && (limits.anyHour || !hasSaidWhen)), "that's fine with them already") }
            // With the weather in the way as well that's for STAY IN to say. A card for later would leave them without a reason and without a way to go all the same.
            if isLate, own == Lift(), !lead.goesNow, let wet = darkAndWet(wanted) { must(false, "nobody hears that it's dark and wet, with \(wet)") }
            for case .late(let hour, _)? in [lead.miss, lead.miss.flatMap { switch $0 { case .dark(let miss), .beforeSunrise(let miss): miss; default: nil } }] { must(cal.dateComponents([.hour, .minute], from: hour) == DateComponents(hour: limits.latest / 60, minute: limits.latest % 60), "their last hour isn't \(hour)") }
            for case .early(let hour, _)? in [lead.miss, lead.miss.flatMap { switch $0 { case .dark(let miss), .beforeSunrise(let miss): miss; default: nil } }] { must(clock(hour) == limits.earliest && around.now < hour && was.ask?.isNow == true, "it isn't before \(hour)") }
            if own.dark { self.count("after dark") }; if own.hours { self.count("after hours") }
            if was.ask?.isNow == true {
                self.count(isThen ? isNamed ? "named, right now" : "right now" : "not now"); switch miss { case .now(.busy)?, .now(.busyUntil)?, .next(_, .busy?)?, .next(_, .busyUntil?)?: self.count("something on"); case .now(.dark)?, .next(_, .dark?)?: self.count("dusk"); case .next(_, .tooEarly?)?, .next(_, .tooLate?)?, .next(_, .tooDark?)?: self.count("no hour for it"); default: break }
                if !isThen, !lead.isAgain, let good = whenTheyMeant((isAnything ? near : wanted).filter { $0.minutes >= 3 }, .now, limits) { must(false, "not right now, with \(good)") }
            }
            must((above?.weather != nil) == (!against(lead.leave, lead.home).isEmpty || isNews(lead.leave, lead.home) || lead.miss?.warned != nil), "about the weather: \(above?.weather?.text ?? "nothing")")
            if case .other? = miss { self.count("no other place for it") }
            if case .shut(_, _, _, let isOther)? = miss { self.count(isOther ? "shut, and something else" : "shut, and later") }
            self.count(isIt ? "as asked" : lead.isAgain ? "once more" : lead.minutes > limit ? "the closest" : isTheirs(lead.want) ? "the next one" : "close by"); if lead.outlook?.news != nil { self.count("news") }
        case .closed(.weather):
            // They're only kept in by something that's really there, and it says what's good after that.
            must(!against(s.storm!.walk, s.storm!.walk + max(3 * 3600, Double(2 * most + 20) * 60)).isEmpty, "nothing's wrong with the weather")
            must(!answered.contains { $0.reason == s.reasonToStay && s.storm!.walk < $0.until }, "they've answered that: \(s.reasonToStay!.words)")
            let some = real.isEmpty ? near : real, walks = some.filter { $0.minutes >= 3 }
            if s.goodDays.isEmpty, let good = first(of: walks.isEmpty ? some : walks, from: s.storm!.walk + 86400, limits, isFine: true) { must(false, "no good day, with \(good)") }
            if let good = whenTheyMeant(walks.isEmpty ? some : walks, was.ask?.when, limits) { must(false, "kept in, with \(good)") }
            for o in s.goodDays { must(o.leave >= start, "a good day before they said"); must(against(o.leave, o.home).isEmpty, "a good day with \(against(o.leave, o.home))"); must(o.leave > s.storm!.walk, "asked for \(s.storm!.walk), and offered \(o.leave)"); wrong += againstTheHour(o, limits) }
            let wanted = near.filter { isAnything || look.wants.contains($0.want) }, own = s.storm!.own?.lifts
            if own != nil { must(hasSaidWhen && was.wish == nil && whenTheyMeant(wanted, was.ask?.when, limits, inAnyWeather: true) == nil, "it blames \(own!), and it's only the weather"); self.count("dark and wet") } else if let wet = darkAndWet(wanted) { must(false, "it's only the weather, and it's dark too: \(wet)") }
            must(s.mayGoAnyway != s.storm!.reasons.contains { $0.isFinal }, "Go anyway"); self.count("stay in"); if !s.mayGoAnyway { self.count("extreme") }
        case .closed(.nearby):
            must(!places.contains { $0.minutes <= most }, "there's \(places.filter { $0.minutes <= most }.map { "\($0.want.words) at \($0.minutes)" })")
            // All that most people like was looked for, but for what they won't have, now or ever, and there was nothing up before.
            let refused = Set(was.taste.strong.filter { !$0.isUp }.map(\.id)); must(was.wasUp.isEmpty, "\(was.wasUp.map(\.want.words)) was up a moment ago")
            for kind in [Kind.park, .coffee, .bakery, .bookshop] {
                let want = kind.standIn!, isOut = ([want] + was.wants).contains { Kind.of($0) == kind && (refused.contains("want/\($0.id)") || was.owed?.things?.contains($0.id) == true) } || all.contains { Kind.of($0) == kind || $0.hasSameWords(as: want) }
                must(isOut || asked.contains { $0.hasPrefix(want.lookup.query + ",") }, "nobody looked for \(want.words)")
            }
            self.count("nothing near")
        case .closed(.time):
            if let fits = first(of: known.filter { $0.minutes <= most }, from: start, limits) { must(false, "\(fits) fits") }
            if case .shut(let what, let when, let next, _)? = s.nothingFits { must(isShutOut(within.filter { isAnything || look.wants.contains($0.want) }, when, next, isSaid: what != .open && what != .openNear), "it isn't shut, for whoever goes out in the \(limits.parts.map(\.rawValue).sorted())"); self.count("shut, and that's all") }
            if case .quiet(let what, let when, let next, _)? = s.nothingFits { must(what != .all && next == nil && isQuiet(within.filter { look.wants.contains($0.want) }, when), "somebody plays"); self.count("nobody plays, and that's all") }
            self.count("nothing fits")
        default: must(false, "that's no way to end")
        }
        return wrong
    }

    // MARK: The same rules, the long way round

    private struct Place { var want: Want, name: String, minutes: Int, guess: Int, isFound: Bool, isKnown: Bool }
    /// Whether somebody who's there from then on finds it open for as long as they stay, by what it says itself. Nil when it doesn't, or when nobody has asked.
    private func isOpen(_ name: String, _ arrive: Date) -> Bool? { told.contains(name) ? hours[name].map { $0.contains { $0.start <= arrive && arrive + 1200 <= $0.end } } : nil }
    /// By that. Where nobody says, it's only good without a door. A place for music needs its usual hours as well, because an open bar isn't a band.
    private func isGood(_ place: Place, _ arrive: Date, _ light: (start: Date, end: Date)) -> Bool {
        let kind = Kind.of(place.want), isLight = !needsLight(place.want) || arrive >= light.start && arrive + 1200 <= light.end, isItsTime = isLight && isUsual(kind, arrive)
        return isOpen(place.name, arrive).map { $0 && isLight && (isItsTime || !kind.hasShows) } ?? (isItsTime && !place.want.hasDoor)
    }
    /// By what the map was asked for. Somebody to see is looked for at a park, and that's as dark at night as any other.
    private func needsLight(_ want: Want) -> Bool { want.kind == .person ? Kind.named(in: want.lookup.query)?.needsLight == true : Kind.of(want).needsLight }
    /// The usual hours for that on the day it is there. The list of them is the app's, and which of them count then is worked out here.
    private func usual(_ kind: Kind, on date: Date) -> [ClosedRange<Double>]? { let n = cal.component(.weekday, from: date); return kind.hours(on: n == 1 ? .sunday : n == 7 ? .saturday : .weekday) }
    private func isUsual(_ kind: Kind, _ arrive: Date) -> Bool {
        guard let hours = usual(kind, on: arrive) else { return true }
        return hours.contains { Int(($0.lowerBound * 60).rounded()) <= clock(arrive) && clock(arrive) + 20 <= Int(($0.upperBound * 60).rounded()) }
    }
    /// What the sun and the clock there have against a walk. Home before dark and before their last hour, unless that's fine with them, and nobody's sent into the dark for a view. A sunset is what it is, and whoever named one place knows best.
    /// It only counts where both suns would say so.
    private func againstTheHour(_ o: Outing, _ limits: Rules) -> [String] {
        let light = PlainSun.light(on: o.leave, cal, at: home), apart = PlainSun.apart; var wrong: [String] = []
        if !limits.afterDark, o.leave < light.start - apart || o.home > light.end + apart { wrong.append("out from \(o.leave) to \(o.home), and it's light from \(light.start) to \(light.end)") }
        if abs(o.home.timeIntervalSince(light.end)) > apart, (o.dark == true) != (o.home > light.end) { wrong.append("\(o.dark == true ? "says" : "doesn't say") that it's dark by \(o.home), and the sun is down at \(light.end)") }
        if abs(o.leave.timeIntervalSince(light.start)) > apart, (o.isBeforeSunrise == true) != (o.leave < light.start) { wrong.append("\(o.isBeforeSunrise == true ? "says" : "doesn't say") that it's dark at \(o.leave), and the sun is up at \(light.start)") }
        if needsLight(o.want), !o.want.isSunset, !o.want.isOnePlace, o.arrive < light.start - apart || o.arrive + 1200 > light.end + apart { wrong.append("\(o.want.words) in the dark, at \(o.arrive)") }
        if !limits.anyHour, !o.want.isSunset, clock(o.home) > limits.latest || !cal.isDate(o.home, inSameDayAs: o.leave) { wrong.append("home at \(week.text(o.home)), and their last hour is \(limits.latest / 60):\(limits.latest % 60)") }
        return wrong
    }
    /// It has closed for good, and the helper was asked about it. What somebody heard in an earlier look still counts.
    private func isGone(_ name: String) -> Bool { gone.contains(name) && told.contains(name) }
    private func key(_ shop: Town.Shop) -> String { let at = around.town.at(shop); return Spot(name: shop.name, latitude: at.latitude, longitude: at.longitude, minutes: 0).key }

    /// Something the weather has against a walk.
    struct Against: CustomStringConvertible {
        var name: String, grade: Int, isExtreme = false, until = Date.distantFuture
        var description: String { "\(name), graded \(grade)" }
        /// A yes to this one goes for that one too, if that's no worse.
        func isAYes(to other: Against) -> Bool { name == other.name && other.grade <= grade }
    }
    private func grade(_ severity: String?) -> Int { ["Minor": 0, "Moderate": 2, "Severe": 3, "Extreme": 4][severity ?? ""] ?? 1 }
    private func inForce(_ from: Date, _ to: Date) -> [Sky.Alert] { around.sky!.alerts.filter { $0.event != "Small Craft Advisory" && ($0.from ?? .distantPast) < to && ($0.until ?? .distantFuture) > from } }
    private func isOnlyNews(_ alert: Sky.Alert) -> Bool { alert.severity == "Minor" || alert.event == "Special Weather Statement" && alert.severity != "Severe" && alert.severity != "Extreme" }
    private func isWarned(_ from: Date, _ to: Date) -> Bool { !inForce(from, to).allSatisfy(isOnlyNews) }
    private func isNews(_ from: Date, _ to: Date) -> Bool { inForce(from, to).contains(where: isOnlyNews) }
    /// The hours of the forecast that a walk falls in. They follow each other from the first midnight on.
    private func hours(_ from: Date, _ to: Date) -> ArraySlice<Sky.Hour> {
        let all = around.sky!.hours, first = Int(from.timeIntervalSince(at(0)) / 3600), last = Int((to.timeIntervalSince(at(0)) / 3600).rounded(.up))
        return first < all.count ? all[first..<min(last, all.count)] : []
    }
    private func against(_ reason: Sky.Reason) -> Against {
        switch reason {
        case .warning(let alert): Against(name: alert.event, grade: grade(alert.severity), isExtreme: alert.severity == "Extreme", until: alert.until ?? .distantFuture)
        case .limit(let what, let isTheirs): Against(name: what.rawValue, grade: isTheirs ? 0 : 1)
        }
    }
    private func against(_ from: Date, _ to: Date) -> [Against] {
        var all = inForce(from, to).filter { !isOnlyNews($0) }.map { Against(name: $0.event, grade: grade($0.severity), isExtreme: $0.severity == "Extreme", until: $0.until ?? .distantFuture) }
        let comfort = s.rules.comfort
        for hour in hours(from, to) {
            if let f = hour.tempF {
                if f < 20 { all.append(Against(name: "cold", grade: 1)) } else if f < Double(comfort.coldest) { all.append(Against(name: "cold", grade: 0)) }
                if f > 95 { all.append(Against(name: "heat", grade: 1)) } else if f > Double(comfort.hottest) { all.append(Against(name: "heat", grade: 0)) }
            }
            if hour.windMph ?? 0 > 25 { all.append(Against(name: "wind", grade: 1)) }
            if hour.rainPct ?? 0 > 50, !comfort.rainIsFine { all.append(Against(name: "rain", grade: 1)) }
        }
        return all
    }

    /// The same for the time they meant, where every quarter of an hour counts for somebody who wants to leave soon. `but` is how much of the light at either end nobody counts on, because two suns are never the same to the minute.
    private func whenTheyMeant(_ places: [Place], _ when: Ask.When?, _ rules: Rules, isToday: Bool = false, endsDark: Bool = false, inAnyWeather: Bool = false, isWarned: Bool = false, before: Date = .distantFuture, but edge: Double = PlainSun.apart) -> String? {
        let today = cal.startOfDay(for: around.now), tomorrow = cal.date(byAdding: .day, value: 1, to: today)!, end = cal.date(byAdding: .day, value: 2, to: today)!
        func part(_ slot: Slot) -> PartOfDay { slot.clock < 12 ? .morning : slot.clock < 17 ? .afternoon : .evening }
        // Later today is one of the parts of the day they like, unless there's none of them left for even ten minutes there and back.
        let rest: Date? = switch when { case .laterToday: around.now + 2700; case .todayFrom(let first): max(around.now + 900, cal.date(bySettingHour: first / 60, minute: first % 60, second: 0, of: today)!); default: nil }
        let anyPart = [.soon, .now, .tonight].contains(when) || rest != nil && !week.slots.contains { slot in
            slot.midnight == today && clock(slot.leave) >= rules.earliest && rules.parts.contains(part(slot)) && (!rules.anyHour || clock(slot.leave) < rules.latest)
                && [slot.leave, slot.leave + 900].contains { $0 >= rest! && (rules.afterDark || $0 >= slot.light(but: -edge).start) && isHome($0 + 2400, slot, rules, but: -edge) }
        }
        for slot in week.slots { for leave in [.soon, .laterToday, .tonight].contains(when) || when?.earliest != nil ? [slot.leave, slot.leave + 900] : when == .now ? 0..<1800 ~= around.now.timeIntervalSince(slot.leave) ? [around.now] : [] : [slot.leave] {
            let isThen = switch when { case nil: leave < (isToday ? tomorrow : end); case .soon: leave < min(around.now + 7200, tomorrow); case .laterToday: leave >= around.now + 2700 && leave < tomorrow; case .tonight: slot.clock >= 17 && leave < tomorrow; case .tomorrow: leave >= tomorrow && leave < end; case .tomorrowMorning: leave >= tomorrow && leave < end && slot.clock < 12; case .tomorrowAfternoon: leave >= tomorrow && leave < end && slot.clock >= 12; case .now: true; case .tomorrowFrom(let first): leave >= tomorrow && leave < end && cal.minutes(of: leave) >= first; case .todayFrom(let first): leave < tomorrow && cal.minutes(of: leave) >= first }
            guard isThen, leave < before, when == .now || leave >= around.now + 900, rules.anyHour && when == .now || clock(slot.leave) >= rules.earliest && (!rules.anyHour || clock(slot.leave) < rules.latest), rules.afterDark || leave >= slot.light(but: edge).start, anyPart || rules.parts.contains(part(slot)), !rules.spared.contains(Note.Part(leave, cal)) else { continue }
            for place in places {
                let out = Double(place.minutes) * 60, home = leave + 2 * out + 20 * 60, during = hours(leave, home)
                guard isHome(home, slot, rules, but: edge), !endsDark || home > slot.light(but: -edge).end, !place.want.isSunset, !place.want.isOnePlace, !around.busy.contains(where: { $0.start < home + 600 && $0.end > leave }), let last = during.last, last.end >= home, during.contains(where: { $0.tempF != nil }) else { continue }
                guard !isWarned || self.isWarned(leave, home), inAnyWeather || against(leave, home).allSatisfy({ reason in !reason.isExtreme && listed.contains { $0.reason.isAYes(to: reason) && leave < $0.until } }) else { continue }
                if isGood(place, leave + out, slot.light(but: edge)) { return "\(place.want.words) \(place.minutes) minutes away at \(leave)" }
            }
        } }
        return nil
    }
    /// None of these is known to be open at any time they could mean, whatever else is in the way of that. The first of them opens then. `isSaid` is for when each of them has to say so itself, and otherwise one of them has to say nothing.
    /// They're only sent off every quarter of an hour, so a door that shuts within half an hour of when they could be there may count as shut.
    private func isShutOut(_ places: [Place], _ when: Ask.When?, _ next: Date?, isSaid: Bool) -> Bool {
        let today = cal.startOfDay(for: around.now), tomorrow = cal.date(byAdding: .day, value: 1, to: today)!, end = cal.date(byAdding: .day, value: 2, to: today)!, now = around.now
        func clockTime(_ minutes: Int, on day: Date) -> Date { cal.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)! }
        let (from, to) = switch when { case nil: (now + 900, end); case .soon: (now + 900, min(now + 7200, tomorrow)); case .laterToday: (now + 2700, tomorrow); case .tonight: (max(now + 900, at(17)), tomorrow); case .tomorrow: (tomorrow, end); case .tomorrowMorning: (tomorrow, cal.date(bySettingHour: 12, minute: 0, second: 0, of: tomorrow)!); case .tomorrowAfternoon: (cal.date(bySettingHour: 12, minute: 0, second: 0, of: tomorrow)!, end); case .now: (now, now); case .tomorrowFrom(let first): (clockTime(first, on: tomorrow), end); case .todayFrom(let first): (max(now + 900, clockTime(first, on: today)), tomorrow) }
        let isShut = places.allSatisfy { place in
            // Whoever sets off at a quarter to twelve is there on another day, and at half past eleven in the morning it's noon when they arrive.
            let out = Double(place.minutes) * 60, last = when == .now || when == .soon || when == .tomorrowMorning ? to + out : to, slack: Double = when == .now ? 0 : 1800
            return isKnown(place) ? hours[place.name]!.allSatisfy { open in max(open.start, from + out) + 1200 + slack > min(open.end, last + 1200) } : place.want.hasDoor
        }
        func isKnown(_ place: Place) -> Bool { told.contains(place.name) && hours[place.name] != nil }
        return !places.isEmpty && isShut && places.allSatisfy(isKnown) == isSaid && (next.map { next in places.contains { isKnown($0) && hours[$0.name]!.contains { $0.start == next } } && next > now } ?? true)
    }
    /// The same for a kind that plays at certain hours, whoever of them has said when they're open.
    private func isQuiet(_ places: [Place], _ when: Ask.When?) -> Bool { !places.isEmpty && places.allSatisfy { Kind.of($0.want).hasShows } && [true, false].contains { isShutOut(places, when, nil, isSaid: $0) } }
    /// The minutes since midnight, by the clock on the wall.
    private func clock(_ date: Date) -> Int { let c = cal.dateComponents([.hour, .minute], from: date); return c.hour! * 60 + c.minute! }
    /// Home before their last hour, unless any hour goes, and before dark, unless that's fine.
    private func isHome(_ home: Date, _ slot: Slot, _ rules: Rules, but edge: Double = PlainSun.apart) -> Bool { (rules.anyHour || home <= cal.date(bySettingHour: rules.latest / 60, minute: rules.latest % 60, second: 0, of: slot.midnight)!) && (rules.afterDark || home <= slot.light(but: edge).end) }
    private func isInTheWay(_ hurdle: Miss.Hurdle, of want: Want? = nil, _ places: [Place] = []) -> Bool {
        func hours(_ date: Date) -> [ClosedRange<Double>] { want.flatMap { usual(Kind.of($0), on: date) } ?? [] }
        let today = week.slots.first { cal.isDate($0.midnight, inSameDayAs: around.now) }!, there = places.filter { $0.want == want }.map { around.now + Double($0.minutes) * 60 }
        func clock(_ date: Date) -> Double { let c = cal.dateComponents([.hour, .minute], from: date); return Double(c.hour!) + Double(c.minute!) / 60 }
        switch hurdle {
        case .tooEarly(let then): return there.contains { date in hours(date).contains { $0.lowerBound == clock(then) } && clock(date) < clock(then) }
        case .tooLate(let then): return there.contains { hours($0).last?.upperBound == clock(then) && (clock($0) + 1.0 / 3 > clock(then) || $0 < cal.startOfDay(for: around.now) || !cal.isDate($0, inSameDayAs: around.now)) }
        case .tooDark: return want.map(needsLight) == true && there.contains { $0 < today.light(but: PlainSun.apart).start || $0 + 1200 > today.light(but: PlainSun.apart).end }
        default: break
        }
        return switch hurdle {
        case .tooEarly, .tooLate, .tooDark: false
        case .busy(let then): then > around.now && around.busy.contains { $0.start == then }
        case .busyUntil(let then): around.busy.contains { $0.start <= around.now && $0.end == then && then > around.now }
        case .dark(let then?): abs(then.timeIntervalSince(today.light.end)) <= PlainSun.apart && around.now >= today.light(but: -PlainSun.apart).start && around.now <= then
        // Without a time it's dark already, or still.
        case .dark(nil): around.now <= today.light(but: PlainSun.apart).start || around.now >= today.light(but: PlainSun.apart).end
        }
    }
    /// The first of these with a half hour in the forecast when they could go there and be home in time. `isFine` leaves out what the weather has something against.
    private func first(of places: [Place], from start: Date, _ rules: Rules, isFine: Bool = false) -> String? {
        for place in places {
            let out = Double(place.minutes) * 60
            // A sunset goes by the sun, and they know best when the one place they named is open. Neither is counted on here.
            guard !place.want.isSunset, !place.want.isOnePlace else { continue }
            for slot in week.slots where slot.leave >= max(start, around.now + 900) && slot.leave < cal.date(byAdding: .day, value: 6, to: around.now)! {
                let home = slot.leave + 2 * out + 20 * 60
                guard clock(slot.leave) >= rules.earliest, !rules.anyHour || clock(slot.leave) < rules.latest, isHome(home, slot, rules), rules.afterDark || slot.leave >= slot.light(but: PlainSun.apart).start else { continue }
                guard !rules.spared.contains(Note.Part(slot.leave, cal)), rules.parts.contains(slot.clock < 12 ? .morning : slot.clock < 17 ? .afternoon : .evening), !around.busy.contains(where: { $0.start < home + 600 && $0.end > slot.leave }) else { continue }
                let hours = hours(slot.leave, home)
                guard let last = hours.last, last.end >= home, hours.contains(where: { $0.tempF != nil }), !isFine || against(slot.leave, home).isEmpty else { continue }
                if isGood(place, slot.leave + out, slot.light(but: PlainSun.apart)) { return "\(place.want.words) \(place.minutes) minutes away at \(slot.leave)" }
            }
        }
        return nil
    }
}
private extension Outing { var isAgain: Bool { switch miss?.inside { case .again?: true; default: false } } }
private extension Stall.Phase { var name: String { switch self { case .offer(let o): "\(o.want.words), \(o.minutes) min"; case .closed(let why): "\(why)"; default: "\(self)" } } }

// MARK: - Evenings when somebody plays

extension EveryLookTests {
    /// The same towns at the same times of the year, and around New Year, with places where somebody plays or puts on a play. Movie theaters are in MoviesTests, because one comes up without a film as well. Whoever asks for that hears about the next one they can get to, and what's said about it is true.
    @Test(arguments: 0..<4) func whoeverAsksForWhatsOnHearsWhoPlaysNext(_ part: Int) async {
        var ends: [String: Int] = [:], by: [String: Set<String>] = [:], wrong: [String] = []
        for seed in part * 1000 + 400_000..<part * 1000 + 400_240 {
            var evening = Evening(UInt64(seed)); wrong += await evening.live().map { "\(evening.week), seed \(seed), \($0)" }
            for end in evening.ends { ends[end, default: 0] += 1; by[evening.week.region.name, default: []].insert(end); by[evening.week.season.name, default: []].insert(end) }
        }
        print("EVENINGS " + ends.keys.sorted().map { "\($0) \(ends[$0]!)" }.joined(separator: ", "))
        #expect(wrong.isEmpty, "\(wrong.count) wrong, such as\n\(wrong.prefix(12).joined(separator: "\n"))")
        for end in ["as asked", "the next one", "after hours", "after dark", "only the day", "none in seven days", "stay in", "another day", "another year"] { #expect(ends[end, default: 0] > 1, "\(end): \(ends)") }
        for one in Region.all.map(\.name) + Evening.seasons.map(\.name) { #expect(by[one]?.contains("somebody plays") == true, "never in \(one): \(by[one] ?? [])") }
    }
}

/// Somebody who asks for one of the two that are on at certain hours, in a town that has some.
private struct Evening {
    static let seasons = Week.seasons + [30, 31].map { Week.Season(name: "December \($0)", starts: (12, $0), temps: 0, changes: false) } + [Week.Season(name: "New Year's Day", starts: (1, 1), temps: 0, changes: false)]
    private struct Show { var place: String, minutes: Int, name: String, starts: Date, isAllDay: Bool, isOut: Bool }
    let week: Week
    private let cal: Calendar, now: Date, when: Ask.When, ask: Ask, around: Around, shows: [Show], wet: [DateInterval]
    private(set) var ends: Set<String> = []
    private var s: Stall

    init(_ seed: UInt64) {
        var r = SplitMix(seed &* 15_485_867 &+ 3); func any<T>(_ all: [T]) -> T { all.randomElement(using: &r)! }; func odds(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &r) < p }
        let town = Int(seed) % Region.all.count, week = Week(Region.all[town], Self.seasons[Int(seed) / Region.all.count % Self.seasons.count], usual: 61...61), cal = week.cal; self.week = week; self.cal = cal
        // Today is the first day of it or the one after, so there's a December 31 with yesterday behind it, too.
        let ahead = Int.random(in: 0...1, using: &r), now = week.at(Int.random(in: 0..<24, using: &r), any([0, 10, 40, 59]), ahead: ahead), midnight = week.at(0, ahead: ahead); self.now = now
        let stage = any(ShowsTests.live), when = any([Ask.When.now, .now, .soon, .laterToday, .tonight, .tomorrow, .tomorrowMorning, .tomorrowAfternoon, .tomorrowFrom(any([480, 840, 1020])), .todayFrom(any([600, 1020]))]); self.when = when; ask = stage.ask(when)

        // Up to three stages, each with up to three things on in these eight days, and what would do instead of them.
        var shops = [Town.Shop(search: "park", name: "Heron Park", minutes: 6), Town.Shop(search: "record store", name: "Corner Market", minutes: 8)], says: [String: [String: Any]] = [:], shows: [Show] = []
        for n in 1...any([1, 2, 3]) {
            let name = "Stage \(n)", minutes = Int.random(in: 2...45, using: &r), days = (0...7).filter { _ in odds(0.2) }; shops.append(.init(search: stage.search, name: name, minutes: minutes))
            let own = days.map { day in
                let time = any([(10, 30), (14, 0), (18, 0), (19, 30), (19, 50), (21, 0), (22, 30)]), isAllDay = odds(0.2); return Show(place: name, minutes: minutes, name: "\(name), day \(day)", starts: isAllDay ? week.at(0, ahead: ahead + day) : week.at(time.0, time.1, ahead: ahead + day), isAllDay: isAllDay, isOut: odds(0.15))
            }
            shows += own; let day = String(week.text(midnight).prefix(10))
            says[name] = ["read": day, "hours": ["by": "map", "open": (0...7).map { [week.text(week.at(17, ahead: ahead + $0)), week.text(week.at(23, 30, ahead: ahead + $0))] }] as [String: Any], "on": ["by": "site", "whole": true, "all": own.map { show in
                ["name": show.name, "starts": show.isAllDay ? String(week.text(show.starts).prefix(10)) : week.text(show.starts)].merging(show.isAllDay ? ["allDay": true] : [:]) { $1 }.merging(show.isOut ? ["state": "sold"] : [:]) { $1 } as [String: Any]
            }] as [String: Any]]
        }
        self.shows = shows
        // Now and then it rains for six hours, and now and then they have something on.
        // Sometimes that's for all of two days.
        let wet = (0..<any([0, 0, 1, 3])).map { _ in DateInterval(start: midnight + Double(Int.random(in: 0..<20, using: &r)) * 21_600, duration: 21_600) } + (odds(0.15) ? [DateInterval(start: midnight, duration: 2 * 86_400)] : []); self.wet = wet
        let busy = (0..<any([0, 0, 1, 3])).map { _ in DateInterval(start: midnight + Double(Int.random(in: 0..<150, using: &r)) * 3600, duration: 7200) }
        around = Around(town: Town(shops, home: week.region.at), sky: clear(from: midnight, hours: 156) { hour in if wet.contains(where: { $0.start < hour.end && $0.end > hour.start }) { hour.rainPct = 90 } }, busy: busy, now: now, helper: Helper(says))
        s = somebody([], now: now) { s in s.rules.afterDark = odds(0.4); s.rules.latestHour = any([18, 20, 23]); s.rules.earliestHour = any([8, 11]); s.rules.longestWalk = any([10, 25, 40]) }
    }

    /// Everything they get, against what's worked out here from the town alone.
    mutating func live() async -> [String] {
        var wrong: [String] = []; func must(_ isIt: Bool, _ what: @autoclosure () -> String) { if !isIt { wrong.append(what()) } }
        let rules = s.rules; s.look(for: ask, now: now, calendar: cal); var r = SplitMix(9), look = Look(s, at: week.region.at, now: now, calendar: cal, using: &r)
        look.time = .seconds(600); look.thinks = look.time; look.glance = look.time; look.patience = look.time; look.glimpse = around.glimpse
        let answer = await look.run(around); s.searched(look.searched); s.hear(look.closed, now: now); if let pick = s.pick(answer, dropped: look.dropped, now: now, calendar: cal, using: &r) { s.putUp(pick, now: now) }
        must(s.rules == rules, "their own hours have changed")

        let midnight = cal.startOfDay(for: now), words = Words(calendar: cal, locale: Locale(identifier: "en_US")); func day(_ date: Date) -> Int { cal.dateComponents([.day], from: midnight, to: cal.startOfDay(for: date)).day! }; func clock(_ date: Date) -> Int { let c = cal.dateComponents([.hour, .minute], from: date); return c.hour! * 60 + c.minute! }
        func isThen(_ show: Show) -> Bool {
            let n = day(show.starts), hour = show.isAllDay ? nil : clock(show.starts) / 60
            return switch when { case .now, .soon: false; case .laterToday: n == 0; case .tonight: n == 0 && hour ?? 17 >= 17; case .tomorrow: n == 1; case .tomorrowMorning: n == 1 && hour ?? 0 < 12; case .tomorrowAfternoon: n == 1 && 12..<17 ~= hour ?? 12; case .tomorrowFrom: n == 1; case .todayFrom: n == 0 }
        }
        /// From when on it's at the time they meant or after it.
        func at(_ hour: Int, ahead: Int) -> Date { cal.date(byAdding: .day, value: ahead, to: midnight).flatMap { cal.date(bySettingHour: hour, minute: 0, second: 0, of: $0) }! }
        let from = switch when { case .now, .soon, .laterToday: now; case .tonight: max(now, at(17, ahead: 0)); case .tomorrow, .tomorrowMorning: at(0, ahead: 1); case .tomorrowAfternoon: at(12, ahead: 1); case .tomorrowFrom(let first): at(first / 60, ahead: 1); case .todayFrom(let first): max(now, at(first / 60, ahead: 0)) }
        // Nothing leaves before the time they've said, and nobody who plays is worth that.
        let first = when.earliest == nil ? now : from
        let near = shows.filter { $0.minutes <= rules.longestWalk && !$0.isOut }
        // Nobody could miss one of these: there's an hour to spare before it, and it's dry and free for an hour around it.
        let sure = near.filter { show in
            let leave = show.starts - 600 - Double(show.minutes) * 60, home = show.starts + 1200 + Double(show.minutes) * 60, whole = DateInterval(start: leave - 3600, end: home + 3600)
            return !show.isAllDay && leave > max(now + 3600, first + 1800) && day(show.starts) <= 6 && !(wet + around.busy).contains { $0.intersects(whole) }
        }
        let up = [s.current].compactMap(\.self) + s.others, all = up.isEmpty ? s.goodDays : up
        for o in all {
            guard let showing = o.showing else { continue }; ends.insert("somebody plays")
            guard let show = shows.first(where: { $0.place == o.spot.name && $0.name == showing.name && $0.starts == showing.starts && $0.isAllDay == showing.isAllDay && !$0.isOut }) else { must(false, "\(showing.name) at \(o.spot.name) isn't on"); continue }
            // One past their limit can stand beside what's close by, as anything can that they've asked for, and it says how much farther it is. It only leads when it's on at the time they meant, a bit farther, and nobody plays then any nearer.
            let mayLead = isThen(show) && show.minutes <= min(rules.longestWalk + min(rules.longestWalk, 10), 40) && !sure.contains(where: isThen)
            if show.minutes > rules.longestWalk { ends.insert("farther"); must((o.id != up.first?.id || mayLead) && words.apart(o, limit: rules.longestWalk) != nil, "\(show.name) is \(show.minutes) minutes away") }
            must(day(show.starts) <= 6 && day(o.leave) == day(show.starts), "\(show.name) is on day \(day(show.starts)), and they leave on day \(day(o.leave))"); must(o.leave >= first && o.minutes == show.minutes, "they leave at \(o.leave), and it's \(now)")
            let trip = DateInterval(start: o.leave, end: o.home); must(!around.busy.contains { $0.start < trip.end && $0.end > trip.start }, "they have something on"); must(!wet.contains { $0.start < trip.end && $0.end > trip.start }, "it rains")
            // What it says about the day is true, wherever that is and whatever the clocks do.
            let said = words.says(o, now: now) ?? "", name = day(show.starts) == 0 ? "today" : day(show.starts) == 1 ? "tomorrow" : show.starts.formatted(Date.FormatStyle(locale: Locale(identifier: "en_US"), calendar: cal, timeZone: cal.timeZone).weekday(.wide))
            func says(_ word: String) -> Bool { said.range(of: ", \(word)[,.]", options: .regularExpression) != nil }
            if show.isAllDay { ends.insert("only the day"); must(says(name) && said.contains("The time is on their page."), "it's \(name), and it says \(said)"); must(!words.facts(o, now: now).contains { $0.hasPrefix("Home by") } && !(words.goodDay(o, now: now).contains { $0.isNumber }), "a time nobody has said: \(words.facts(o, now: now)), \(words.goodDay(o, now: now))"); continue }
            must(o.arrive <= show.starts && o.arrive >= show.starts - 1800, "there at \(o.arrive) for \(show.starts)"); must(["today", "tomorrow"].allSatisfy { !says($0) || $0 == name }, "it's \(name), and it says \(said)"); if o.miss != nil { must(says(name), "it's \(name), and it says \(said)") }
            // Which of their own limits it's outside of, in the plainest way there is.
            let light = PlainSun.light(on: show.starts, cal, at: week.region.at), latest = cal.date(bySettingHour: rules.latest / 60, minute: 0, second: 0, of: show.starts)!, isLate = o.home > latest, isEarly = clock(o.leave) < rules.earliest, isDark = !rules.afterDark && o.home > light.end, isClear = abs(o.home.timeIntervalSince(light.end)) > PlainSun.apart
            var quiet: Miss?, limits = (isDark: false, after: Date?.none, before: Date?.none); if case .plays(let why, let dark, let after, let before)? = o.miss { quiet = why; limits = (dark, after, before) } else { quiet = o.miss }
            must((limits.after != nil) == isLate && limits.after.map { $0 == latest } != false, "home at \(o.home), and they're home by \(latest)"); must((limits.before != nil) == isEarly, "off at \(o.leave)"); if isClear, o.leave > light.start + PlainSun.apart { must(limits.isDark == isDark, "home at \(o.home), and the sun's down at \(light.end)") }
            if isLate { ends.insert("after hours") }; if limits.isDark { ends.insert("after dark") }
            if when != .now, when != .soon, s.current?.id == o.id { must((quiet == nil) == isThen(show), "\(isThen(show) ? "says" : "doesn't say") that nobody plays \(words.inWords(when)), and \(show.name) is at \(show.starts)") }
            ends.insert(quiet == nil ? "as asked" : "the next one"); if day(show.starts) > 1 { ends.insert("another day") }; if cal.component(.year, from: show.starts) != cal.component(.year, from: now) { ends.insert("another year") }
        }
        // What would do instead never comes before somebody who plays.
        must(!zip(up, up.dropFirst()).contains { $0.showing == nil && $1.showing != nil && $1.minutes <= rules.longestWalk }, "\(up.map(\.spot.name))")
        if up.isEmpty {
            guard case .closed(.weather) = s.phase else { must(sure.isEmpty, "\(s.phase), and \(sure[0].name) is on"); return wrong }
            ends.insert("stay in"); if sure.contains(where: { day($0.starts) >= 2 }) { must(s.goodDays.first?.showing != nil, "nobody plays in \(s.goodDays.map(\.spot.name))") }; return wrong
        }
        guard let lead = up[0].showing else {
            must(sure.isEmpty, "\(up[0].spot.name), and \(sure[0].name) is on at \(sure[0].starts)"); let about = words.above(up[0], now: now)?.about ?? ""
            must(!about.contains("open"), about); if about.contains("in the next seven days") { ends.insert("none in seven days"); must(!near.contains { $0.starts > now && $0.starts < now + 7 * 86_400 }, "\(about) And \(near.map(\.starts)) are on") }; return wrong
        }
        // It's the next one there is. One at the time they meant comes first, and one that's sooner than that comes last.
        // Where one that's only known by the day suits them in every way, one with a time is only better if it does as well.
        func suits(_ show: Show) -> Bool {
            let out = Double(show.minutes) * 60, leave = show.starts - 600 - out, home = show.starts + 1200 + out
            return clock(leave) >= rules.earliest && home <= cal.date(bySettingHour: rules.latest / 60, minute: 0, second: 0, of: show.starts)! && (rules.afterDark || home < PlainSun.light(on: show.starts, cal, at: week.region.at).end - PlainSun.apart)
        }
        let better = sure.filter { (up[0].miss != nil || suits($0)) && $0.name != lead.name && $0.starts >= from && (lead.starts < (lead.isAllDay ? cal.startOfDay(for: from) : from) || (lead.isAllDay ? day($0.starts) <= day(lead.starts) : $0.starts < lead.starts)) }
        must(better.isEmpty, "\(better.first?.name ?? "") is on at \(better.first?.starts ?? now), before \(lead.name) at \(lead.starts), for \(words.inWords(when))"); return wrong
    }
}
