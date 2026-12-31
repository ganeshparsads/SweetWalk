import Foundation
import Testing
@testable import SweetWalkCore

/// Somebody to see isn't a thing to find, and isn't a place. No sentence says so, and they come along to wherever it's good to go.
struct SeeingTests {
    private static let shut: [Miss] = [.shut(.it("Maya"), .soon, next: at(18)), .shut(.it(nil), nil, next: nil, isOther: true), .quiet(.it("Maya"), .tonight, next: at(18)), .quiet(.all, nil, next: nil, isOther: true)]
    /// One of everything there is. The switch below doesn't compile without a new case, and the test asks for one of each here.
    static let every: [Miss] = [.near("Maya", within: 25), .near(nil, within: 25), .other("Maya"), .other(nil), .list(within: 25), .unlisted, .far(within: 25), .far(within: 25, isOther: true), .unfit(within: 25), .time(nil), .time(.tonight), .time(.tomorrowMorning), .time(.tomorrowAfternoon, isOther: true), .time(.tomorrowFrom(990)), .time(.now, isOther: true), .never("Maya"), .never(nil, isOther: true)]
        + [Miss.Hurdle.dark(at(20)), .dark(nil), .busy(at(18)), .busyUntil(at(17)), .tooEarly(at(8)), .tooLate(at(20)), .tooDark].flatMap { [Miss.now($0), .next("Maya", $0)] } + [.next(nil, nil), .next("Maya", nil)]
        + [Taste.Reason.tooFar, .badTime, .notInTheMood].map(Miss.again) + [.unknown(.laterToday), .unknown(.tonight), .unsure, .gap(at(13)...at(14, 30))] + shut
        + [.dark(.time(.soon)), .dark(.next("Maya", nil)), .dark(.never(nil)), .late(at(20), .time(nil)), .late(at(20), .never(nil)), .early(at(8), .now(.tooEarly(at(8)))), .dark(.late(at(20), .time(.tonight))), .beforeSunrise(.time(.tomorrowMorning)), .beforeSunrise(.next("Maya", .dark(nil))), .beforeSunrise(.never(nil))]
        + [.plays(nil, isDark: true), .plays(.quiet(.known("live music"), .now, next: at(19)), isDark: true, after: at(20)), .plays(.quiet(.known(nil), .tomorrowAfternoon, next: at(9)), before: at(10)), .quiet(.known("live music", ahead: true), nil, next: nil, isOther: true), .quiet(.known("live music"), .soon, next: at(18))]
        + [nil, .time(.now), .never(nil), .now(.dark(nil))].map { .warned([.warning(flood)], at(9), $0) }
    static let flood = Sky.Alert(event: "Coastal Flood Warning", severity: "Severe", from: at(6), until: at(12), headline: nil)
    private func name(_ miss: Miss) -> String {
        switch miss {
        case .near: "near"; case .other: "other"; case .list: "list"; case .unlisted: "unlisted"; case .far: "far"; case .unfit: "unfit"; case .time: "time"; case .gap: "gap"; case .now: "now"; case .next: "next"; case .never: "never"; case .again: "again"
        case .unknown: "unknown"; case .unsure: "unsure"; case .shut: "shut"; case .quiet: "quiet"; case .dark: "dark"; case .beforeSunrise: "before sunrise"; case .late: "late"; case .early: "early"; case .seeing: "seeing"; case .plays: "plays"; case .warned: "warned"
        }
    }
    /// Every reason there is, in both languages: it names them, it isn't what's said about a thing, and it doesn't say there's none of them.
    @Test(arguments: Tongue.allCases) func everyReasonHasItsOwnWordsForSomebody(_ tongue: Tongue) throws {
        #expect(Set(Self.every.map(name)) == ["near", "other", "list", "unlisted", "far", "unfit", "time", "gap", "now", "next", "never", "again", "unknown", "unsure", "shut", "quiet", "dark", "before sunrise", "late", "early", "plays", "warned"])
        try Tongue.$pretend.withValue(tongue) {
            let words = Words(calendar: cal, locale: Locale(identifier: tongue == .spanish ? "es_US" : "en_US")), asThing = /(?i)\b(no|sin|ning[uú]n[ao]?|nothing like|for|para|other|otr[ao]) Maya\b|\bMaya (is|est[aá]) (shut|cerrad)/
            func says(_ miss: Miss, _ want: Want) -> String? { var o = outing(minutes: 14); o.want = want; o.miss = miss; return words.above(o)?.about }
            for miss in Self.every {
                let person = try #require(says(.seeing("Maya", miss), want("a park", .place)), "\(miss)"), thing = says(miss, want("a park", .place))
                #expect(person != thing && person.contains("Maya"), "\(miss): \(person)"); #expect(person.firstMatch(of: asThing) == nil, "\(miss): \(person)")
            }
        }
    }
    @Test func theWordsAreTheOnesAFriendWouldUse() {
        let words = Words(calendar: cal, locale: Locale(identifier: "en_US")); func says(_ miss: Miss) -> String? { var o = outing(minutes: 14); o.miss = .seeing("Maya", miss); return words.above(o)?.about }
        #expect(says(.near(nil, within: 25)) == "Nowhere good to go with Maya within 25 minutes. This is close by.")
        #expect(says(.again(.tooFar)) == "There's nowhere closer to go with Maya."); #expect(says(.time(.tonight)) == "No good time to see Maya tonight. This is the next one.")
    }
    /// "Maya" alone is no heading for a reminder, and nobody arrives at a person.
    @Test(arguments: Tongue.allCases) func aReminderSaysToSeeThem(_ tongue: Tongue) {
        Tongue.$pretend.withValue(tongue) {
            let words = Words(calendar: cal, locale: Locale(identifier: "en_US")); var o = outing(minutes: 14); o.want = want("Maya", .person)
            #expect(words.heading(o.want) == (tongue == .spanish ? "Ver a Maya" : "See Maya") && words.nudge(o, now: at(9)).title.contains(words.heading(o.want)), "\(words.nudge(o, now: at(9)))")
        }
    }

    // MARK: Where the two of them go

    /// Anywhere good on their list will do, with them along. It used to be the park, and nothing but the park.
    @Test func theyComeAlongToWhateversOnTheList() async throws {
        let maya = want("Maya", .person), list = [want("dumplings"), want("a bookshop", .place), maya], shops = [("dumplings", "Lucky Fold", 8), ("bookstore", "Second Chapter", 12), ("park", "Heron Park", 19)]
        var went: Set<String> = []
        for seed in 0..<30 as Range<UInt64> { for when in [Ask.When.soon, .now, .tomorrow, .tomorrowMorning, .tomorrowAfternoon, .tomorrowFrom(720)] {
            var s = somebody(list); await s.ask(.want(maya, when), Around(town: Town(shops), now: at(12)), seed: seed); let o = try #require(s.current, "\(s.phase)")
            for o in [o] + s.others { #expect(o.friend == "Maya", "\(o.want.words) without anybody") }; #expect(line(s) == nil, "\(line(s) ?? "")"); went.insert(o.spot.name)
        } }
        #expect(went.isSuperset(of: ["Lucky Fold", "Second Chapter"]), "only ever \(went)")
        // Somebody with nothing else on the list gets what most people like.
        var bare = somebody([maya]); await bare.ask(.want(maya), Around(town: Town([("coffee", "The Kettle", 7)]))); #expect(bare.current?.spot.name == "The Kettle" && bare.current?.friend == "Maya" && line(bare) == nil, "\(bare.phase)")
    }
    /// Whoever helps choose decides which of those it is.
    @Test func whoeverChoosesPicksThePlaceForTwo() async throws {
        let maya = want("Maya", .person), shops = [("dumplings", "Lucky Fold", 8), ("bookstore", "Second Chapter", 12), ("park", "Heron Park", 19)]
        for (kind, name) in [(Kind.dumplings, "Lucky Fold"), (.bookshop, "Second Chapter")] {
            var s = somebody([want("dumplings"), want("a bookshop", .place), maya]); s.getHelp(true)
            await s.ask(.want(maya), Around(town: Town(shops), now: at(12))) { note in Advice(order: note.places.indices.sorted { note.places[$0].kind == kind && note.places[$1].kind != kind }.map { $0 + 1 }) }
            #expect(s.current?.spot.name == name && s.current?.friend == "Maya", "\(s.phase)")
        }
    }
}
