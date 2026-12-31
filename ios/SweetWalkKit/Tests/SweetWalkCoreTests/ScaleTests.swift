import Foundation
import Testing
@testable import SweetWalkCore

/// The sliders, without the board they're drawn on: minutes there, from when to when, and the coldest and the hottest (S14, S15).
struct ScaleTests {
    private static let all: [Scale] = [Scale.minutes, Rules.hours, Comfort.scale(.fahrenheit), Comfort.scale(.celsius)]

    @Test func minutesGoFromFiveToTwoHours() {
        #expect(Scale.minutes.all == 5...120 && [4, 5, 47, 120, 500].map(Scale.minutes.within) == [5, 5, 47, 120, 120])
        #expect([0, 0.5, 1, 7, -3].map(Scale.minutes.value) == [5, 65, 120, 120, 5], "wherever the finger goes, also past the ends")
        #expect(Scale.minutes.next(to: 45, isUp: true) == 50 && Scale.minutes.next(to: 45, isUp: false) == 40 && Scale.minutes.next(to: 47, isUp: true) == 50 && Scale.minutes.next(to: 47, isUp: false) == 45 && Scale.minutes.next(to: 120, isUp: true) == 120)
    }
    /// For one walk it goes as far as the longest they've set, also when that's between two steps or the least there is.
    @Test func oneWalkEndsAtTheirLongest() {
        #expect([25, 47, 120, 500].map { Scale.minutes(upTo: $0).all } == [5...25, 5...47, 5...120, 5...120])
        let some = Scale.minutes(upTo: 25); #expect(some.within(40) == 25 && [0, 0.5, 1].map(some.value) == [5, 15, 25] && some.share(of: 25) == 1 && some.next(to: 25, isUp: true) == 25)
        let least = Scale.minutes(upTo: 5); #expect(least.all == 5...5 && least.share(of: 5) == 1 && [0, 0.5, 1].map(least.value) == [5, 5, 5])
    }
    /// Nothing near: a quarter of an hour past where it has looked already, and never past two hours.
    @Test func fartherIsFartherThanItHasLooked() {
        func farther(_ longest: Int) -> Int? { somebody([dumplings]) { $0.rules.longestWalk = longest }.farther }
        #expect([10, 25, 40, 60, 110, 120].map(farther) == [55, 55, 55, 75, 120, nil])
    }
    /// Whatever a finger does or somebody types, both ends stay on the scale, in their order and as far apart as they have to be.
    @Test(arguments: all) func twoEndsNeverCross(_ scale: Scale) {
        var r = SplitMix(7), both = scale.put(.first, of: scale.all, at: scale.all.lowerBound)
        for _ in 0..<4000 {
            let end = Bool.random(using: &r) ? Scale.End.first : .last, n = Int.random(in: scale.all.lowerBound - 200...scale.all.upperBound + 200, using: &r), isTyped = Bool.random(using: &r), was = both
            both = scale.put(end, of: both, at: n, isTyped: isTyped)
            #expect(scale.all.contains(both.lowerBound) && scale.all.contains(both.upperBound) && both.upperBound - both.lowerBound >= scale.apart, "\(was), \(end) at \(n): \(both)")
            if !isTyped { #expect(end == .first ? both.upperBound == was.upperBound : both.lowerBound == was.lowerBound, "a finger on one end leaves the other alone") }
            for n in both.lowerBound...min(both.upperBound, both.lowerBound + 40) { #expect(abs(scale.value(at: scale.share(of: n)) - n) <= scale.step / 2 + 1) }
        }
        // What somebody typed counts as they typed it, as long as there's such a number.
        for n in stride(from: scale.all.lowerBound, through: scale.all.upperBound - scale.apart, by: 7) { #expect(scale.put(.first, of: scale.all.lowerBound...scale.all.lowerBound + scale.apart, at: n, isTyped: true).lowerBound == n) }
    }
    @Test func numbersAreReadTheWayPeopleWriteThem() {
        #expect(["45", "45 min", " 45", "1:30", "2h", "1 h 30", "", "soon"].map(Scale.minutes(in:)) == [45, 45, 45, 90, 120, 90, nil, nil])
        let eight = 8 * 60, evening = 20 * 60
        for (typed, was, now) in [("7:30", eight, 450), ("7.30", eight, 450), ("730", eight, 450), ("7", eight, 420), ("7:30", evening, 1170), ("9", evening, 1260), ("7:30 am", evening, 450), ("7 PM", eight, 1140), ("19:30", eight, 1170), ("1915", eight, 1155), ("12", evening, 720), ("midnight", evening, nil), ("25", eight, nil), ("7:75", eight, nil), ("0", evening, 1440), ("12 am", evening, 1440), ("0:00", eight, 0)] as [(String, Int, Int?)] {
            #expect(Rules.read(typed, near: was) == now, "\(typed) near \(was)")
        }
        #expect(["41", "41°", "-5", "\u{2212}5 °C", "", "warm"].map(Degrees.read) == [41, 41, -5, -5, nil, nil])
    }

    // MARK: Degrees

    /// An end nobody touched stays what it was, whichever way the phone writes degrees, and one that moved is never less strict than what's shown.
    @Test func degreesAreKeptAsTheyWereShown() {
        for coldest in [20, 32, 45] { for hottest in [75, 85, 95] {
            for degrees in [Degrees.fahrenheit, .celsius] {
                var c = Comfort(); c.coldest = coldest; c.hottest = hottest; let was = c, shown = c.between(degrees)
                c.keep(shown, in: degrees); #expect(c == was, "nothing was moved")
                c.keep(shown.lowerBound...shown.upperBound - 1, in: degrees); #expect(c.coldest == coldest && c.hottest < hottest && c.between(degrees) == shown.lowerBound...shown.upperBound - 1)
            }
        } }
        let scale = Comfort.scale(.celsius)
        for low in scale.all.lowerBound...scale.all.upperBound - scale.apart { for high in low + scale.apart...scale.all.upperBound {
            var c = Comfort(); c.keep(low...high, in: .celsius); #expect(c.between(.celsius) == low...high, "it comes back as they left it")
            for f in stride(from: 15.0, through: 100, by: 0.5) where Sky.objections(alerts: [], tempF: f, windMph: 0, rainPct: 0, comfort: c).isEmpty { let warm = (f - 32) * 5 / 9; #expect(warm >= Double(low) - 0.4 && warm <= Double(high) + 0.4, "\(f) °F is fine with \(low) to \(high) °C") }
        } }
    }

    // MARK: From when to when

    /// Whoever picked parts of the day before there was a slider keeps exactly those, and it shows them from the first to the last. Once they move an end, that's what counts.
    @Test func partsOfTheDayGoOnCounting() throws {
        func rules(_ parts: Set<PartOfDay>) -> Rules { var r = Rules(); r.parts = parts; return r }
        #expect(Rules().out == 480...1200 && rules([.morning]).out == 480...720 && rules([.afternoon, .evening]).out == 720...1200 && rules([.evening]).out == 1020...1200)
        #expect(rules([.morning, .evening]).out == 480...1200 && rules([.morning, .evening]).skipsTheAfternoon && !Rules().skipsTheAfternoon)
        var r = rules([.morning, .evening]); r.out = 450...1200; #expect(r.parts.count == 3 && !r.skipsTheAfternoon && r.out == 450...1200)
        let old = try JSONDecoder().decode(Rules.self, from: Data(#"{"longestWalk":25,"afterDark":false,"earliestHour":7,"latestHour":21,"parts":["morning"]}"#.utf8))
        #expect(old.parts == [.morning] && old.out == 420...720 && old.earliestHour == 7 && old.latestHour == 21); #expect(try JSONDecoder().decode(Rules.self, from: JSONEncoder().encode(old)) == old)
    }
    /// To the quarter of an hour: not out of the door before, and home by then.
    @Test func nobodyIsOutBeforeOrAfter() {
        var s = somebody([dumplings]) { $0.rules.out = 9 * 60 + 45...11 * 60 + 15; $0.rules.longestWalk = 120 }; let now = at(6)
        let all = Planner.windows(Planner.meant(.laterToday)[0], Planner.Around(sky: nil, busy: [], at: Dot(0, 0), rules: s.rules, now: now, calendar: cal))
        #expect(all.map(\.lowerBound) == [at(9, 45)] && all.allSatisfy { $0.upperBound < at(11, 15) }, "\(all)")
        s.rules.out = 9 * 60 + 45...18 * 60; #expect(Planner.windows(Planner.meant(.laterToday)[0], Planner.Around(sky: nil, busy: [], at: Dot(0, 0), rules: s.rules, now: now, calendar: cal)).first?.lowerBound == at(9, 45))
        #expect(Words(calendar: cal, locale: Locale(identifier: "en_US")).hour(585).plain == "9:45 AM")
    }

    // MARK: How far

    /// Two hours is as far as anybody can say, and then it's looked for as far as that. Nobody who says less is sent farther than they were.
    @Test func whoeverGoesFartherIsSentFarther() {
        var r = Rules(); #expect(Reach.farthest(for: r) == 40); r.longestWalk = 10; #expect(Reach.farthest(for: r) == 40); r.longestWalk = 85; #expect(Reach.farthest(for: r) == 85)
        #expect(Ask.What.usual(r) == .minutes(85)); r.longestWalk = 31; #expect(Ask.What.usual(r) == .minutes(31), "a number from before there were sliders stays what it was"); r.longestWalk = 300; #expect(Ask.What.usual(r) == .minutes(120))
    }
}
