import Foundation
import Testing
@testable import SweetWalkCore

struct SkyTests {
    struct Shared: Decodable { struct Elsewhere: Decodable { var events: [String] }; var elsewhere: Elsewhere; struct Case: Decodable { struct C: Decodable { struct A: Decodable { var event: String; var severity: String? }; var alerts: [A]?; var tempF, windMph, precipPct: Double? }; var name: String; var walk: Bool; var conditions: C }; var cases: [Case] }
    @Test func thePhoneAgreesWithTheServer() throws {
        let shared = try JSONDecoder().decode(Shared.self, from: Data(contentsOf: repo.appending(path: "shared/weather-cases.json")))
        #expect(shared.cases.count >= 20)
        #expect(Sky.elsewhere == Set(shared.elsewhere.events), "alerts that aren't for walkers")
        for c in shared.cases {
            let objections = Sky.objections(alerts: c.conditions.alerts.map { $0.map { .init(event: $0.event, severity: $0.severity) } }, tempF: c.conditions.tempF, windMph: c.conditions.windMph, rainPct: c.conditions.precipPct)
            #expect(objections.isEmpty == c.walk, "\(c.name): \(objections)")
        }
    }
    @Test func realSavedAlertsStopAWalk() throws {
        struct Saved: Decodable { var alerts, hourly: AnyJSON }
        let raw = try JSONSerialization.jsonObject(with: Data(contentsOf: repo.appending(path: "test/fixtures/nws.json"))) as! [String: Any]
        let sky = try Sky.parse(alerts: JSONSerialization.data(withJSONObject: raw["alerts"]!), hourly: JSONSerialization.data(withJSONObject: raw["hourly"]!))
        #expect(sky.hours.first?.tempF == 43)
        let start = sky.hours[0].start + 60
        #expect(Sky(hours: sky.hours, alerts: []).objections(from: start, to: start + 3000).isEmpty)
        #expect(sky.objections(from: start, to: start + 3000).contains("Flood Watch in effect"))
    }
    struct AnyJSON: Decodable {}
    @Test func everyHourOfTheTripCounts() {
        let sky = clear(change: { if $0.start == at(13) { $0.rainPct = 90 } })
        #expect(sky.objections(from: at(12), to: at(12, 50)).isEmpty)
        #expect(sky.objections(from: at(12, 30), to: at(13, 10)) == ["Rain is likely"], "the walk home is in the rain")
    }
    @Test func anAlertOnlyBlocksWhileItLasts() {
        let sky = clear(alerts: [.init(event: "Wind Advisory", severity: "Moderate", from: at(9), until: at(11))])
        #expect(!sky.objections(from: at(10, 30), to: at(11, 30)).isEmpty)
        #expect(sky.objections(from: at(12), to: at(13)).isEmpty)
        #expect(!clear(alerts: [.init(event: "Flood Watch", severity: "Severe")]).objections(from: at(12), to: at(13)).isEmpty, "no dates means it's on")
    }
    @Test func aForecastThatRunsOutIsNotAYes() { #expect(!clear(hours: 13).objections(from: at(12, 30), to: at(13, 30)).isEmpty) }
}

/// Sunrise and sunset another way than the app works them out: by NOAA's series for where the sun is on each day of the year. For tests that may not take the app's word for it.
enum PlainSun {
    /// Both suns are within three minutes of the observatory's table, so no two of them are farther apart than this.
    static let apart = 360.0
    static func light(on date: Date, _ calendar: Calendar, at there: Dot) -> DateInterval {
        var utc = Calendar(identifier: .gregorian); utc.timeZone = .gmt
        let day = calendar.dateComponents([.year, .month, .day], from: date), midnight = utc.date(from: DateComponents(year: day.year, month: day.month, day: day.day))!
        let degree = Double.pi / 180, turn: Double = 2 * Double.pi / 365 * (Double(utc.ordinality(of: .day, in: .year, for: midnight)!) - 0.5)
        let (c1, s1, c2, s2, c3, s3): (Double, Double, Double, Double, Double, Double) = (cos(turn), sin(turn), cos(2 * turn), sin(2 * turn), cos(3 * turn), sin(3 * turn))
        // How far a sundial is ahead of a clock, in minutes, and how far north the sun stands.
        let yearly: Double = 0.000075 + 0.001868 * c1 - 0.032077 * s1, halfYearly: Double = 0.014615 * c2 + 0.040849 * s2, early: Double = 229.18 * (yearly - halfYearly)
        let mostly: Double = 0.006918 - 0.399912 * c1 + 0.070257 * s1, rest: Double = 0.000907 * s2 - 0.006758 * c2 + 0.00148 * s3 - 0.002697 * c3, north: Double = mostly + rest
        let up: Double = there.latitude * degree, low: Double = cos(90.833 * degree) / (cos(up) * cos(north)), lean: Double = tan(up) * tan(north), half: Double = acos(low - lean) / degree
        // The earth turns a degree in four minutes.
        let noon = 720 - 4 * there.longitude - early
        return DateInterval(start: midnight + (noon - 4 * half) * 60, end: midnight + (noon + 4 * half) * 60)
    }
}

struct DaylightTests {
    /// Sunrise and sunset from the US Naval Observatory, fetched 22 December 2026. The app's sun has to match them, and so does the one the tests compare it with.
    @Test(arguments: [
        ("New York", 40.71, -74.01, -5.0, 12, 22, "07:17", "16:32"), ("New York", 40.71, -74.01, -5, 6, 21, "04:25", "19:31"), ("New York", 40.71, -74.01, -5, 3, 20, "05:59", "18:08"),
        ("Seattle", 47.61, -122.33, -8, 12, 22, "07:55", "16:21"), ("Seattle", 47.61, -122.33, -8, 6, 21, "04:12", "20:11"), ("Miami", 25.76, -80.19, -5, 12, 22, "07:03", "17:35"),
        ("Anchorage", 61.22, -149.90, -9, 12, 22, "10:15", "15:42"), ("Phoenix", 33.45, -112.07, -7, 6, 21, "05:19", "19:41"),
    ]) func matchesTheNavalObservatory(_ city: String, _ lat: Double, _ lon: Double, _ zone: Double, _ month: Int, _ day: Int, _ rise: String, _ set: String) throws {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: Int(zone * 3600))!
        let morning = c.date(from: DateComponents(year: 2026, month: month, day: day, hour: 9))!, ours = try #require(Daylight.on(morning, latitude: lat, longitude: lon, calendar: c))
        func minutes(_ s: String) -> Double { let p = s.split(separator: ":").map { Double($0)! }; return p[0] * 60 + p[1] }
        func of(_ d: Date) -> Double { d.timeIntervalSince(c.startOfDay(for: d)) / 60 }
        for (whose, light) in [("the app's", ours), ("the plain one", PlainSun.light(on: morning, c, at: Dot(lat, lon)))] {
            #expect(abs(of(light.start) - minutes(rise)) <= 3, "\(city) sunrise, \(whose)")
            #expect(abs(of(light.end) - minutes(set)) <= 3, "\(city) sunset, \(whose)")
        }
    }
    @Test func noSunMeansNoWalk() { #expect(Daylight.on(at(12, 0, day: 21, month: 12), latitude: 71.3, longitude: -156.8, calendar: cal) == nil) }
}

struct PlannerTests {
    let food = want("dumplings"), maya = want("Maya", .person)
    func plan(_ wants: [Want]? = nil, spots: [Spot] = [spot()], sky: Sky = clear(), busy: [DateInterval] = [], rules: Rules = Rules(), now: Date = at(9)) -> Result<[Outing], Planner.NothingError> {
        let wants = wants ?? [food]
        return Planner.options(wants: wants, spots: Dictionary(uniqueKeysWithValues: wants.map { ($0.id, spots) }), sky: sky, busy: busy, latitude: 40.71, longitude: -74.01, rules: rules, now: now, calendar: cal)
    }
    @Test func neverOverlapsTheCalendar() throws {
        let busy = [DateInterval(start: at(8), end: at(12)), DateInterval(start: at(13), end: at(17))]
        let found = try plan(busy: busy).get()
        #expect(!found.isEmpty)
        for o in found { for b in busy { #expect(o.home <= b.start || o.leave >= b.end) } }
        #expect(found.contains { $0.leave == at(12) }, "home at 12:48 fits before 1:00")
        #expect(!found.contains { $0.leave == at(12, 30) }, "home at 1:18 doesn't")
    }
    @Test func homeBeforeDarkUnlessToldOtherwise() throws {
        let winter = { (h: Int, m: Int) in at(h, m, day: 22, month: 12) }, sky = clear(from: at(0, 0, day: 22, month: 12), change: { $0.tempF = 43 })
        for o in try plan(sky: sky, now: winter(13, 0)).get() { #expect(o.home <= winter(16, 35)) }
        var night = Rules(); night.afterDark = true
        #expect(try plan(sky: sky, rules: night, now: winter(13, 0)).get().contains { $0.leave == winter(17, 30) })
    }
    @Test func lateInTheDayItLooksToTomorrow() throws { for o in try plan(now: at(22)).get() { #expect(cal.isDate(o.leave, inSameDayAs: at(12, 0, day: 13))) } }
    @Test func respectsTheLongestWalk() throws {
        #expect(plan(spots: [spot("Far", 26)]) == .failure(.init(why: .nearby)))
        #expect(Set(try plan(spots: [spot("Near", 9), spot("Far", 40)]).get().map(\.spot.name)) == ["Near"])
    }
    @Test func saysWhyThereIsNothing() {
        #expect(plan(spots: []) == .failure(.init(why: .nearby)))
        #expect(plan(busy: [DateInterval(start: at(0), end: at(23, 0, day: 14))]) == .failure(.init(why: .time)))
        #expect(plan(sky: clear(change: { $0.windMph = 60 })) == .failure(.init(why: .weather("It's too windy"))))
    }
    @Test func someoneToSeeComesAlongForTheDumplings() throws {
        let found = try plan([food, maya]).get()
        #expect(Set(found.map(\.company)) == [nil, "Maya"])
        #expect(found.allSatisfy { $0.want.kind == .food })
        #expect(try plan([maya], spots: [spot("Tompkins Square Park")]).get().allSatisfy { $0.want == maya && $0.company == nil }, "on their own, they are the reason")
    }
    @Test func neverTheSameSignTwoDaysRunning() throws {
        let options = try plan([food, want("bread")]).get()
        var random = SplitMix(1)
        for _ in 0..<50 { #expect(Planner.choose(from: options, taste: Taste(), been: [], last: food.id, calendar: cal, using: &random)?.want.id != food.id) }
        #expect(Planner.choose(from: options.filter { $0.want == food }, taste: Taste(), been: [], last: food.id, calendar: cal, using: &random)?.want == food, "unless it's all there is")
    }
}
