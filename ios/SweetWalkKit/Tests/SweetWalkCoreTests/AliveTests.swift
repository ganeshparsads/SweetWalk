import Foundation
import Testing
@testable import SweetWalkCore

/// A find the way iNaturalist writes it down: a great blue heron, at eight in the morning on Sunday 10 May 2026. Each test changes the one thing it's about.
private struct Find {
    var about = [
        "quality_grade": #""research""#, "observed_on": #""2026-05-10""#, "time_observed_at": #""2026-05-10T08:00:00-04:00""#, "captive": "false", "obscured": "false",
        "geoprivacy": "null", "taxon_geoprivacy": #""open""#, "positional_accuracy": "10", "annotations": "[]",
    ]
    var taxon = ["preferred_common_name": #""Great Blue Heron""#, "rank": #""species""#, "observations_count": "488000", "introduced": "false", "ancestor_ids": "[1,2,3,67566]"]

    init() {}
    init(_ name: String, seen count: Int, in kin: Int, introduced: Bool = false, on day: Date? = nil, noted: (Int, Int)? = nil) {
        taxon["preferred_common_name"] = "\"\(name)\""; taxon["observations_count"] = "\(count)"; taxon["ancestor_ids"] = "[1,2,\(kin)]"; taxon["introduced"] = "\(introduced)"
        if let day { on(day) }
        if let noted { note(noted.0, noted.1) }
    }
    mutating func on(_ day: Date) { about["observed_on"] = "\"\(day.formatted(.iso8601.timeZone(cal).year().month().day()))\""; about["time_observed_at"] = "\"\(day.ISO8601Format())\"" }
    /// By iNaturalist's numbers for a question and an answer: 17 and 19 say it's dead.
    mutating func note(_ question: Int, _ answer: Int, votes: Int = 0) { about["annotations"] = #"[{"controlled_attribute_id":\#(question),"controlled_value_id":\#(answer),"vote_score":\#(votes)}]"# }

    private static func object(_ fields: [String: String]) -> String { "{" + fields.sorted { $0.key < $1.key }.map { "\"\($0.key)\":\($0.value)" }.joined(separator: ",") + "}" }
    static func answer(_ finds: [Find]) -> Data {
        Data(#"{"total_results":\#(finds.count),"results":[\#(finds.map { find in object(find.about.merging(["taxon": object(find.taxon)]) { $1 }) }.joined(separator: ","))]}"#.utf8)
    }
}
private extension Date.ISO8601FormatStyle { func timeZone(_ calendar: Calendar) -> Self { var style = self; style.timeZone = calendar.timeZone; return style } }

struct AliveTests {
    private func tips(_ finds: [Find], now: Date = at(9)) throws -> [Tip] { try Sights.alive(Find.answer(finds), now: now, calendar: cal) }
    private func lines(_ finds: Find..., now: Date = at(9)) throws -> [String] { try tips(finds, now: now).map(\.line) }
    private func heron(_ change: (inout Find) -> Void) throws -> [String] { var find = Find(); change(&find); return try lines(find) }

    @Test func saysWhatANeighborWouldSay() throws {
        let tip = try #require(try tips([Find()]).first)
        #expect(tip.line == "A great blue heron was around here on Sunday." && tip.thing == "great blue heron" && tip.kind == .alive && tip.source == .sightings && tip.asOf == at(8, day: 10))
        #expect(tip.page == nil && Origin(tip, site: nil) == nil, "this answer didn't say which one it was"); var known = Find(); known.about["id"] = "4711"
        #expect(try tips([known]).first.flatMap { Origin($0, site: nil)?.url.absoluteString } == "https://www.inaturalist.org/observations/4711")
        #expect(try lines(Find("Chicken of the Woods", seen: 93_000, in: 47380)) == ["A chicken of the woods mushroom was growing around here on Sunday."])
        #expect(try lines(Find("Virginia bluebells", seen: 53_000, in: 48150, noted: (12, 13))) == ["Virginia bluebells were in flower around here on Sunday."])
        #expect(try lines(Find("Red Columbine", seen: 65_000, in: 48232, noted: (12, 13))) == ["Red columbine was in flower around here on Sunday."])
    }

    /// Never one whose place iNaturalist hides, and never one in captivity. If it doesn't say, that's a no.
    /// Their names are in English, and each of these begins a sentence.
    @Test func aNameBeginsItsSentenceInSpanishToo() throws {
        let said = try Tongue.$pretend.withValue(.spanish) { try [lines(Find()), lines(Find("Mule deer", seen: 53_000, in: 42219))] }
        #expect(said == [["Great blue heron anduvo por aquí el domingo."], ["Mule deer anduvo por aquí el domingo."]])
    }
    @Test(arguments: [
        ("captive", "true"), ("captive", "null"), ("captive", nil), ("obscured", "true"), ("obscured", "null"), ("obscured", nil), ("geoprivacy", #""obscured""#), ("geoprivacy", #""private""#), ("geoprivacy", #""something new""#),
        ("taxon_geoprivacy", #""obscured""#), ("taxon_geoprivacy", #""private""#), ("taxon_geoprivacy", #""something new""#),
    ] as [(String, String?)]) func neverOneThatsHiddenOrKept(_ field: String, _ value: String?) throws { #expect(try heron { $0.about[field] = value }.isEmpty) }
    @Test func openIsOpen() throws { #expect(try heron { $0.about["geoprivacy"] = #""open""#; $0.about["taxon_geoprivacy"] = "null" }.count == 1) }

    /// Only what somebody else has checked, that's really there, and that isn't somewhere half a mile off.
    @Test func neverOneThatNobodyIsSureOf() throws {
        for (field, value) in [("quality_grade", #""needs_id""#), ("quality_grade", #""casual""#), ("positional_accuracy", "401"), ("observed_on", "null"), ("observed_on", #""last spring""#), ("observed_on", #""2026-05-13""#), ("observed_on", #""2026-04-39""#), ("time_observed_at", #""2026-05-12T23:00:00-04:00""#)] {
            #expect(try heron { $0.about[field] = value }.isEmpty, "\(field) \(value)")
        }
        for (field, value) in [("rank", #""genus""#), ("preferred_common_name", "null"), ("preferred_common_name", #""\#(String(repeating: "heron ", count: 6))""#), ("ancestor_ids", "[1,2]")] { #expect(try heron { $0.taxon[field] = value }.isEmpty, "\(field) \(value)") }
        #expect(try heron { $0.about["positional_accuracy"] = "null" }.count == 1); #expect(try heron { $0.about["positional_accuracy"] = "400" }.count == 1)
    }
    @Test func onlyTheLiving() throws {
        #expect(try heron { $0.note(17, 19) }.isEmpty, "dead"); #expect(try heron { $0.note(1, 7) }.isEmpty, "an egg"); #expect(try heron { $0.note(22, 26) }.isEmpty, "a track")
        #expect(try heron { $0.note(17, 18) }.count == 1); #expect(try heron { $0.note(22, 24) }.count == 1); #expect(try heron { $0.note(17, 19, votes: -1) }.count == 1, "somebody said so, and more people said no")
        #expect(try heron { $0.about["annotations"] = nil }.count == 1)
    }
    @Test func aFlowerHasToBeInFlower() throws {
        #expect(try lines(Find("Red Columbine", seen: 65_000, in: 48232)).isEmpty); #expect(try lines(Find("Red Columbine", seen: 65_000, in: 48232, noted: (12, 14))).isEmpty, "it's in fruit")
        #expect(try lines(Find("Lesser Celandine", seen: 183_000, in: 48232, introduced: true, noted: (12, 13))).isEmpty, "a weed somebody brought")
    }

    /// How often each had really been reported by December 2026, and the number of its group.
    @Test func neverTheEveryday() throws {
        for (name, count, kin, brought) in [
            ("Mallard", 1_010_000, 6912, false), ("Canada Goose", 505_000, 6912, false), ("House Sparrow", 592_000, 7251, true), ("American Robin", 483_000, 7251, false), ("Rock Pigeon", 488_000, 2715, true), ("American Crow", 232_000, 7251, false),
            ("Ring-billed Gull", 184_000, 67561, false), ("White-tailed Deer", 447_000, 42219, false), ("Small White", 280_000, 47224, true),
        ] { #expect(try lines(Find(name, seen: count, in: kin, introduced: brought)).isEmpty, "\(name)") }
    }
    /// And nothing that could worry somebody, or that's in none of the groups.
    @Test func neverAWorry() throws {
        for (name, count, kin) in [("American Black Bear", 100_000, 41638), ("Coyote", 170_000, 42051), ("Timber Rattlesnake", 16_000, 85553), ("Eastern Gray Squirrel", 436_000, 46017), ("Psychedelic Ovoid Mushroom", 2_000, 50814), ("Common Dandelion", 294_000, 47604)] {
            #expect(try lines(Find(name, seen: count, in: kin, noted: (12, 13))).isEmpty, "\(name)")
        }
        for name in ["Meadow Deathcamas", "Fly Poison"] { #expect(try lines(Find(name, seen: 9_000, in: 47329, noted: (12, 13))).isEmpty, "\(name)") }
        #expect(try lines(Find("White Trillium", seen: 9_000, in: 47329, noted: (12, 13))).count == 1, "their cousin")
    }
    @Test func theUncommonComesFirst() throws {
        let owl = Find("Barred Owl", seen: 87_000, in: 19350), hawk = Find("Cooper's Hawk", seen: 168_000, in: 71261), wren = Find("Winter Wren", seen: 13_000, in: 7251), warbler = Find("Hooded Warbler", seen: 15_000, in: 71349), creeper = Find("Brown Creeper", seen: 43_000, in: 7251)
        #expect(try lines(wren, owl, hawk) == ["A barred owl was around here on Sunday."], "the app shows the newest, so nothing much less of a find stands beside an owl")
        #expect(try lines(creeper, warbler, wren).first == "A hooded warbler was around here on Sunday.")
        #expect(try lines(Find("Barred Owl", seen: 87_000, in: 19350, on: at(8, day: 3)), hawk).last == "A Cooper's hawk was around here on Sunday.", "a hawk this week or an owl last week")
        let birds = (1...9).map { Find("Bird \(Character(UnicodeScalar(64 + $0)!))", seen: 24_000, in: 7251) }
        #expect(try tips(birds).count == 4)
    }
    @Test func onceIsEnough() throws {
        #expect(try lines(Find(), Find("Great Blue Heron", seen: 488_000, in: 67566, on: at(18, day: 9)), Find("great blue heron", seen: 488_000, in: 67566, on: at(6, day: 10))) == ["A great blue heron was around here on Sunday."])
        #expect(try tips([Find("Great Blue Heron", seen: 488_000, in: 67566, on: at(6, day: 10)), Find()]).first?.asOf == at(8, day: 10), "the last time somebody saw it")
    }

    /// Whenever it was seen, and whenever you'd get there, the day it says is the right one.
    @Test func theDayIsAlwaysRight() throws {
        func isRight(_ line: String, seen: Date, on day: Date) -> Bool {
            let days = cal.dateComponents([.day], from: cal.startOfDay(for: seen), to: cal.startOfDay(for: day)).day!
            if line.hasSuffix(" today.") { return days == 0 }
            if line.hasSuffix(" yesterday.") { return days == 1 }
            if line.hasSuffix(" last week.") { return days > 6 && cal.isDate(seen + 7 * 86400, equalTo: day, toGranularity: .weekOfYear) }
            return (0...6).contains(days) && line.hasSuffix(" on \(["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][cal.component(.weekday, from: seen) - 1]).")
        }
        for today in 10...16 {
            let now = at(15, day: today)
            for back in 0...15 {
                let seen = at(8, day: today) - Double(back) * 86400, said = try tips([Find("Great Blue Heron", seen: 488_000, in: 67566, on: seen)], now: now)
                #expect(!said.isEmpty || back > 6, "\(back) days before the \(today)th")
                #expect(back < 14 || said.isEmpty)
                for tip in said {
                    #expect(isRight(tip.line, seen: seen, on: now) && isRight(tip.line, seen: seen, on: tip.until), "\(tip.line) \(back) days before the \(today)th")
                    #expect(!isRight(tip.line, seen: seen, on: tip.until + 1), "\(tip.line) is still right the day after")
                }
                for later in 0...3 {
                    let arrive = now + Double(later) * 86400 + 3600
                    if let shown = Tip.best(said, now: now, arrive: arrive).first { #expect(isRight(shown.line, seen: seen, on: arrive), "\(shown.line)") } else { #expect(back + later > 6) }
                }
            }
        }
        #expect(try lines(Find("Great Blue Heron", seen: 488_000, in: 67566, on: at(8)), now: at(15)).first == "A great blue heron was around here today.")
        #expect(try lines(Find("Great Blue Heron", seen: 488_000, in: 67566, on: at(23, 30, day: 11)), now: at(0, 5)).first == "A great blue heron was around here yesterday.", "half an hour ago, and it's still yesterday")
        #expect(try lines(Find("Great Blue Heron", seen: 488_000, in: 67566, on: at(8, day: 4))).first == "A great blue heron was around here last week.")
    }
    /// The days have the right names on a phone that's set to another calendar.
    @Test func aPhoneWithAnotherCalendar() throws {
        var buddhist = Calendar(identifier: .buddhist); buddhist.timeZone = cal.timeZone
        #expect(try Sights.alive(Find.answer([Find()]), now: at(9), calendar: buddhist).map(\.line) == ["A great blue heron was around here on Sunday."])
        #expect(Sights.aliveURL(near: Dot(41.88, -87.62), now: at(9), calendar: buddhist) == Sights.aliveURL(near: Dot(41.88, -87.62), now: at(9), calendar: cal))
    }
    /// Whatever is in a record, it's left out or it makes a plain line. It never stops the app.
    @Test func nonsenseIsLeftOutOrPlain() throws {
        let odd = ["null", "true", "0", "-1", "0.5", "1e400", "99999999999999999999", "[]", "[1,2,3,67566,67566]", "{}"] + [
            "", " ", "\\n", "\\u0000", "\\ud83e\\udd86", "2026-05-10\\n", "\u{662}\u{660}\u{662}\u{666}-\u{660}\u{665}-\u{661}\u{660}", "2026-13-45", "0000-00-00", "2026-05", "----------", "2026-05-10T99:99:99Z",
            "'", "'s", "-", "St.", "a\u{301}\u{301}\u{301}", String(repeating: "a'", count: 9000), String(repeating: "Great-", count: 3000), String(repeating: "Heron ", count: 3000),
        ].map { "\"\($0)\"" }
        for value in odd {
            for field in Find().about.keys { var find = Find(); find.about[field] = value; try expectPlain(tips([find, Find("Barred Owl", seen: 87_000, in: 19350)])) }
            for field in Find().taxon.keys { var find = Find(); find.taxon[field] = value; try expectPlain(tips([find, Find("Barred Owl", seen: 87_000, in: 19350)])) }
        }
    }
    @Test func aDamagedAnswerIsRefusedOrPlain() {
        let good = [UInt8](Find.answer([Find(), Find("Red Columbine", seen: 65_000, in: 48232, noted: (12, 13))]))
        expectDamageIsSurvived(good) { try Sights.alive($0, now: at(9), calendar: cal) }
    }
    /// It isn't written down when in the day it was, so noon will do, unless that hasn't come yet.
    @Test func someFindsHaveNoTime() throws {
        var find = Find(); find.about["time_observed_at"] = "null"
        #expect(try tips([find]).first?.asOf == at(12, day: 10)); #expect(try tips([find], now: at(9, day: 10)).first?.asOf == at(9, day: 10))
    }
}

struct SpeciesTests {
    /// 795 names, next to how Wikipedia writes each in the middle of a sentence. It's careless about hyphens, so those don't count.
    @Test func namesAreWrittenTheWayPeopleWriteThem() throws {
        func plain(_ name: String) -> String { name.replacingOccurrences(of: "-", with: " ") }
        for (typed, written) in try JSONDecoder().decode([String: String].self, from: fixture("sightings/names.json")) { #expect(plain(Sights.species(typed)) == plain(written)) }
    }
    @Test(arguments: [
        ("Great Blue Heron", "great blue heron"), ("Steller\u{2019}s Jay", "Steller's jay"), ("Canada Goose", "Canada goose"), ("Black-eyed Susan", "black-eyed Susan"), ("black-eyed Susan", "black-eyed Susan"), ("Lion's-mane Mushroom", "lion's-mane mushroom"),
        ("Queen Anne's Lace", "Queen Anne's lace"), ("Rocky Mountain Columbine", "Rocky Mountain columbine"), ("Virginia's Warbler", "Virginia's warbler"), ("Eastern Tiger Swallowtail", "eastern tiger swallowtail"), ("Jack-in-the-pulpit", "jack-in-the-pulpit"),
        ("St. John's-wort", "St. John's-wort"), ("New England Aster", "New England aster"), ("Eurasian Collared-Dove", "Eurasian collared-dove"), ("California Scrub-Jay", "California scrub-jay"), ("Chuck-will's-widow", "chuck-will's-widow"),
        ("sweet william", "sweet William"), ("Dutchman's Breeches", "Dutchman's breeches"), ("Joe-Pye Weed", "Joe-Pye weed"), ("Star of Bethlehem", "star of Bethlehem"), ("Lady's Slipper", "lady's slipper"),
    ]) func fromTitleCase(_ typed: String, _ said: String) { #expect(Sights.species(typed) == said) }
    /// A name that doesn't say what it is gets a word that does.
    @Test func itSaysWhatItIs() throws {
        for (name, count, kin, said) in [
            ("Merlin", 44_000, 67570, "merlin falcon"), ("American Kestrel", 138_000, 67570, "American kestrel"), ("Redhead", 32_000, 6912, "redhead duck"), ("Wood Duck", 129_000, 6912, "wood duck"), ("Painted Lady", 221_000, 47224, "painted lady butterfly"),
            ("Brown Creeper", 43_000, 7251, "brown creeper bird"), ("Northern Parula", 37_000, 71349, "northern parula warbler"), ("Pond Slider", 267_000, 39532, "pond slider turtle"), ("Fly Agaric", 183_000, 48715, "fly agaric"), ("Hen of the Woods", 20_000, 47380, "hen of the woods mushroom"),
        ] { #expect(try Sights.alive(Find.answer([Find(name, seen: count, in: kin)]), now: at(9), calendar: cal).map(\.thing) == [said]) }
    }
}

struct WhereItAsksTests {
    /// Only about the place itself, to about a hundred meters, and never who saw anything.
    @Test func aboutThePlaceAndNothingElse() throws {
        let url = Sights.aliveURL(near: Dot(41.882712, -87.623345), now: at(9), calendar: cal), parts = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let asks = Dictionary(uniqueKeysWithValues: (parts.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        #expect(parts.scheme == "https" && parts.host == "api.inaturalist.org" && parts.path == "/v2/observations" && parts.user == nil && parts.port == nil)
        #expect(asks["lat"] == "41.883" && asks["lng"] == "-87.623" && asks["radius"] == "0.4"); #expect(asks["d1"] == "2026-04-29", "as far back as there's a short way to say when")
        #expect(asks["captive"] == "false" && asks["geoprivacy"] == "open" && asks["taxon_geoprivacy"] == "open" && asks["quality_grade"] == "research")
        #expect(url.absoluteString.range(of: #"4[01]\.\d{4}|87\.\d{4}"#, options: .regularExpression) == nil, "nothing finer gets in anywhere")
        let fields = try #require(asks["fields"])
        for word in ["user", "login", "name_autocomplete", "photo", "location", "place_guess", "uri", "geojson", "description"] { #expect(!fields.contains(word), "\(word)") }
        #expect(Set(asks.keys) == ["lat", "lng", "radius", "d1", "quality_grade", "captive", "geoprivacy", "taxon_geoprivacy", "acc_below_or_unknown", "rank", "taxon_id", "order_by", "order", "per_page", "locale", "preferred_place_id", "fields"])
    }
}

struct RealSightingsTests {
    private func said(_ name: String, _ now: Date) throws -> [String] {
        let tips = try Sights.alive(fixture("sightings/\(name).json"), now: now, calendar: cal)
        expectPlain(tips)
        return tips.map(\.line)
    }
    @Test func realLandmarks() throws {
        #expect(try said("central-park-winter", at(17, day: 22, month: 12)) == ["A barred owl was around here on Sunday."], "64 finds, and 22 of them were sparrows")
        #expect(try said("central-park-spring", at(20, day: 14)) == [
            "A black-throated blue warbler was around here yesterday.", "A black-throated blue warbler was around here on Wednesday.", "Red columbine was in flower around here on Monday.", "Mayapple was in flower around here on Tuesday.",
            "A magnolia warbler was around here yesterday.", "A magnolia warbler was around here on Wednesday.",
        ])
        #expect(try said("lincoln-park-autumn", at(20, day: 23, month: 10)) == ["A Cooper's hawk was around here on Sunday.", "A brown creeper bird was around here on Monday."])
        #expect(try said("nothing", at(9)).isEmpty, "two weeks in Times Square")
    }
    /// The same answers with each of those days' finds as the only ones, so every kind of name gets said.
    @Test func everyRealLineIsPlain() throws {
        struct Answer: Decodable { var results: [Readable<Raw>] }
        struct Raw: Decodable { var observed_on: String }
        var lines = Set<String>()
        for name in ["central-park-winter", "central-park-spring", "lincoln-park-autumn"] {
            for row in String(decoding: fixture("sightings/\(name).json"), as: UTF8.self).split(separator: "\n").dropFirst().dropLast() {
                let one = Data("{\"results\":[\(row.hasSuffix(",") ? row.dropLast() : row)]}".utf8), raw = try JSONDecoder().decode(Answer.self, from: one)
                let parts = try #require(raw.results.first?.value).observed_on.split(separator: "-").compactMap { Int($0) }, tips = try Sights.alive(one, now: at(23, 59, day: parts[2], month: parts[1]), calendar: cal)
                expectPlain(tips)
                lines.formUnion(tips.map(\.line))
            }
        }
        #expect(lines.count > 60, "\(lines.count) different lines")
    }
}
