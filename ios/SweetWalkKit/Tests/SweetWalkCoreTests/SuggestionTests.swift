import Foundation
import Testing
@testable import SweetWalkCore

/// What a card with a suggestion on it says, and what comes after "None of these".
struct SuggestionTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), spanish = Words(calendar: cal, locale: Locale(identifier: "es_US"))
    /// Somebody who doesn't mind going out at night, so only doors and the hour are in the way.
    private static func late(_ wants: [Want], now: Date) -> Stall { somebody(wants, now: now) { $0.rules.earliestHour = 8; $0.rules.latestHour = 21 } }

    // MARK: How few words

    /// Forty of them: what it is, where, how far and when. Whatever has a door says until when it's open. Half are on an ordinary day. With the other half there's news about the weather, and it isn't quite what was asked for, each time for another reason.
    /// Even then there are 28 words at most, in both languages, and 24 on an ordinary day. Until when it's open takes four of those. The buttons aren't counted, and neither is what one tap opens. A place with a longer name than these adds its own words.
    @Test func aCardHasFewWords() {
        var seen = 0, most = 0
        let things = [("dumplings", "dumplings", Want.Kind.food), ("a coffee", "un caf\u{00E9}", .food), ("live music", "m\u{00FA}sica en vivo", .place), ("a park", "un parque", .place), ("a bookshop", "una librer\u{00ED}a", .place)], places = ["Lucky Fold", "Crumb & Sons", "The Small Hours", "Second Chapter"]
        let whens: [Ask.When?] = [nil, .soon, .laterToday, .tonight, .tomorrow, .tomorrowMorning, .tomorrowAfternoon, .tomorrowFrom(990), .now], own = "a slice of pizza at that place by the water", eight = at(20)
        var misses: [Miss] = [.time(.now), .near(own, within: 25), .near(nil, within: 25), .other(own), .list(within: 25), .unlisted, .far(within: 25), .far(within: 25, isOther: true), .unfit(within: 25), .now(.dark(eight)), .next(own, .tooEarly(eight)), .next(nil, nil), .never(own), .never(nil, isOther: true), .unsure,
                              .shut(.it(own), .now, next: nil), .shut(.open, .now, next: eight), .quiet(.it(own), nil, next: nil), .dark(.late(eight, .time(.now))), .dark(.time(.tomorrow)), .beforeSunrise(.time(.tomorrow)), .seeing("Maya", .next(nil, .tooLate(eight)))] + Taste.Reason.allCases.map { .again($0) } + [.unknown(.tonight)]
        misses += whens.flatMap { [.time($0), .time($0, isOther: true)] }
        let slick = Sky.Alert(event: "Special Weather Statement", severity: "Moderate", headline: "SLICK SPOTS DEVELOPING LATE TONIGHT INTO TOMORROW MORNING")
        for (thing, cosa, kind) in things { for place in places { for isOrdinary in [true, false] {
            seen += 1
            for (tongue, words, thing) in [(Tongue.english, words, thing), (.spanish, spanish, cosa)] { for miss in isOrdinary ? [nil] : misses.map(Optional.some) { Tongue.$pretend.withValue(tongue) {
                var o = Outing(want: want(thing, kind), spot: spot(place, 14), leave: at(12, 30), hour: clear().hours[12]); o.miss = miss
                o.card = o.hasDoor ? deck([(o.spot, card(open("11-21:30")))]).card(o.spot, for: o.want) : nil; if !isOrdinary { o.outlook = .init(asked: at(9), news: slick) }
                let above = words.above(o), minutes = "\(o.minutes) min \(o.way.sign)", short = words.inShort(o); #expect((short == nil) == (above?.about == nil) && (short?.split(separator: " ").count ?? 0) <= (tongue == .english ? 4 : 3), "\(tongue): \(short ?? "nothing") for \(above?.about ?? "nothing")")
                let all = words.sign(o) + [minutes, place] + words.facts(o, now: at(9)) + [short, above?.weather?.sign].compactMap(\.self), count = all.joined(separator: " ").split(whereSeparator: \.isWhitespace).filter { $0.contains { $0.isLetter || $0.isNumber } }.count
                most = max(most, count); #expect(count <= (isOrdinary ? 24 : 28), "\(tongue): \(count) words, \(all)")
                // One from their wish list says so, and with something in the way it has no more words in front than without.
                var listed = o; listed.isListed = true; #expect(words.inShort(listed) == short ?? say("On your Want to go list."), "\(words.inShort(listed) ?? "nothing")"); #expect(words.above(listed)?.about?.hasPrefix(say("It's on your Want to go list.")) == true)
                // The other side has all the rest, and who says until when they're open.
                if isOrdinary { #expect(above == nil && words.facts(o, now: at(9)).allSatisfy { !$0.contains("°") && !$0.contains("Check") || o.kind.hasShows && $0 == say("Check what's on.") }, "\(all)") }
            } } }
        } } }
        #expect(seen == 40 && most > 15, "\(seen) of them, \(most) words at most")
    }
    /// The bar over it says "tomorrow", so the yes doesn't. On a day the bar doesn't name, the yes does, and nothing else.
    @Test func theDayIsSaidOnce() {
        for (ask, leave, yes) in [(Ask.want(dumplings, .tomorrow), at(12, 30, day: 13), "I'll go at 12:30"), (.want(dumplings, .tomorrow), at(12, 30, day: 14), "I'll go Thursday at 12:30"), (.want(dumplings, .tomorrowAfternoon), at(12, 30, day: 13), "I'll go at 12:30"), (.want(dumplings, .tomorrowFrom(720)), at(12, 30, day: 13), "I'll go at 12:30"), (.want(dumplings, .laterToday), at(12, 30, day: 13), "I'll go tomorrow at 12:30"), (.want(dumplings, .laterToday), at(12, 30), "I'll go at 12:30")] {
            var s = somebody(); s.look(for: ask, now: at(9), calendar: cal); let o = outing(leave: leave); s.putUp(o, now: at(9))
            let all = [words.title(of: s), words.yes(o, in: s, now: at(9))] + words.facts(o, now: at(9)); #expect(all[1] == yes, "\(all)")
            #expect(all.joined(separator: " ").lowercased().components(separatedBy: "tomorrow").count <= 2, "\(all)")
        }
    }
    /// A sign for the weather has six words at most. All of it is behind a tap, in the service's words and in normal letters, and the gravest is never small.
    @Test func aWarningIsASmallSign() {
        func sign(_ severity: String, _ headline: String?, event: String = "Wind Advisory") -> [Words.Weather] {
            var o = outing(); let alert = Sky.Alert(event: event, severity: severity, headline: headline); o.outlook = .init(asked: at(9), news: alert); var over = o; over.outlook = .init(asked: at(9), despite: [.warning(alert)])
            return [words.above(o)?.weather, words.above(over)?.weather, words.warning(.warning(alert))].compactMap(\.self)
        }
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) {
            for one in sign("Moderate", "RAINFALL WILL CONTINUE TO LEAD TO AN INCREASED THREAT OF LANDSLIDES IN WASHINGTON") {
                #expect(one.sign.split(separator: " ").count <= 6 && !one.isGrave && one.source != nil, "\(one)"); #expect(one.text == "Rainfall will continue to lead to an increased threat of landslides in Washington")
            }
            for limit in [Sky.Limit.rain, .wind, .cold, .heat] { for isTheirs in [true, false] { var o = outing(); o.outlook = .init(asked: at(9), despite: [.limit(limit, isTheirs: isTheirs)]); #expect(words.above(o)!.weather!.sign.split(separator: " ").count <= 6) } }
        } }
        #expect(sign("Extreme", "TAKE COVER NOW", event: "Tornado Warning").last == .init(sign: "Weather warning", text: "Take cover now", source: "US weather service", isGrave: true))
        #expect(sign("Severe", nil).allSatisfy { $0.text == "Wind Advisory" })
    }
    @Test(arguments: [("WIND ADVISORY REMAINS IN EFFECT UNTIL 6 PM PST SUNDAY", "Wind advisory remains in effect until 6 PM PST Sunday"), ("Wind Advisory until 6 PM", "Wind Advisory until 6 PM"), ("HEAVY SNOW IN NEW YORK AND WEST VIRGINIA", "Heavy snow in New York and West Virginia"), ("FLOODING. THE NATIONAL WEATHER SERVICE MAY CALL", "Flooding. The National Weather Service may call"), ("WIND IN ARKANSAS UNTIL 10 A.M. TODAY", "Wind in Arkansas until 10 a.m. today"), ("ICE", "ICE"), ("", "")])
    func nobodyShouts(_ given: String, _ line: String) { #expect(given.inNormalLetters == line) }

    /// A look that takes long begins with what it's doing, and then one warm word after another, each of them once before the first comes back.
    @Test func aLongLookHasAWarmWord() {
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) {
            let all = (0..<18).map(words.meanwhile); #expect(all.indices.filter { all[$0] == nil } == [0, 9] && Array(all.prefix(9)) == Array(all.suffix(9)) && all[1]?.isEmpty == false && Words.patience <= 4, "a look of four seconds has said something kinder")
            let kind = all.prefix(9).compactMap(\.self); #expect(Set(kind).count == 8 && kind.allSatisfy { $0.split(separator: " ").count <= 10 && !$0.contains("!") }, "\(kind)")
        } }
    }

    // MARK: Their own words

    /// What they've typed stays part of every look after it, whatever they say about what came up, and the board goes on saying it.
    /// Up to three places for it are up at once, and "None of these" is about all of them. So the next ones are others, and once there's none left the board says that.
    @Test func typedWordsStay() async throws {
        let ramen = want("ramen"), town = [("ramen", "Lucky Fold", 12), ("ramen", "Slow Pour", 9), ("ramen", "The Kettle", 6), ("ramen", "Two Scoops", 15), ("ramen", "The Cellar", 18), ("ramen", "Kite Hill", 21), ("dumplings", "Corner Market", 8), ("park", "Heron Park", 7)]
        for when in [Ask.When.now, .laterToday, .tomorrow] { for reasons in [[Taste.Reason.notInTheMood, .tooFar], [.tooFar, .notInTheMood], [.badTime, .notInTheMood], [.gone, .notInTheMood], [.notInTheMood, .notInTheMood]] {
            let around = Around(town: Town(town), sky: clear(from: at(0), hours: 156), now: at(11)); var s = somebody([dumplings, bread], now: at(11)); await s.ask(.want(ramen, when), around)
            func up() -> [Outing] { [s.current].compactMap(\.self) + s.others }
            #expect(up().count == 3 && up().allSatisfy { $0.want == ramen }, "\(when): \(up().map(\.spot.name))"); var refused: Set<String> = []
            for (i, reason) in reasons.enumerated() {
                let was = Set(up().filter { $0.want == ramen }.map(\.spot.name)); s.better(reason, now: at(11), calendar: cal); #expect(s.ask?.want == ramen, "\(when), \(reasons)"); await s.finish(around)
                let o = try #require(s.current, "\(when), \(reasons)"), now = up().filter { $0.want == ramen }.map(\.spot.name); if reason == .notInTheMood { refused.formUnion(was) }
                if reason != .tooFar { #expect(words.title(of: s).hasPrefix("Ramen, "), "\(words.title(of: s))") }
                guard reason == .notInTheMood else { #expect(o.want == ramen, "\(when), \(reasons): \(up().map(\.want.words))"); continue }
                #expect(was.isDisjoint(with: now), "\(when), \(reasons): \(now) after \(was)")
                // There were six. Whoever has said no to three gets the next three, and whoever has said no to all of them hears that there's no other.
                if refused.count < 6, i == 0 { #expect(o.want == ramen && Set(now).count == 3, "\(when), \(reasons): \(up().map(\.spot.name)) after \(was)") }
                if refused.count == 6 { #expect(now.isEmpty && line(s)?.hasPrefix("No other ramen nearby.") == true, "\(when), \(reasons): \(line(s) ?? "nothing"), \(up().map(\.spot.name))") }
            }
        } }
    }
    /// They like green places and nothing else. They saw a park, wanted something different, and the same park came back under another name, with coffee beside it that nobody had asked for.
    @Test func somethingDifferentIsSomewhereElse() async throws {
        let green = [Joy.Kind("a patch of green", "park"), Joy.Kind("a trail", "trail"), Joy.Kind("a look around a garden", "garden")], joy = try #require(Joy("Green places", green))
        let town = [("park", "Heron Park", 9), ("trail", "Heron Park", 9), ("park", "Kite Hill", 14), ("trail", "Kite Hill Trail", 17), ("garden", "The Old Mill", 12), ("coffee", "Small Hours", 6), (SweetWalkCoreTests.query(for: "a bookshop"), "Second Chapter", 11), ("bakery", "Crumb & Sons", 13)]
        for when in [Ask.When.now, .laterToday] { for seed in 0..<6 as Range<UInt64> {
            let around = Around(town: Town(town), now: at(12)); var s = somebody([], now: at(12)) { $0.enjoy(joy, green) }, seen: Set<String> = [], unpicked = 0
            await s.ask(.minutes(35, when), around, seed: seed); #expect(s.current != nil && ([s.current!] + s.others).allSatisfy { $0.isUnpicked == nil }, "minutes are all they asked for, so it's what they wanted")
            for step in 1...8 {
                let up = [try #require(s.current)] + s.others; if up[0].miss?.inside == .again(.notInTheMood) { break }
                seen.formUnion(up.map(\.spot.name)); s.better(.notInTheMood, now: at(12), calendar: cal); await s.finish(around, seed: seed + UInt64(step)); let next = [try #require(s.current)] + s.others
                // It ends when there's nowhere left, and then the board says that.
                if next[0].miss?.inside == .again(.notInTheMood) { #expect(line(s) == "There's nothing else that fits." && seen.count >= 6, "\(when), \(seed): \(seen)"); continue }
                #expect(seen.isDisjoint(with: next.map(\.spot.name)), "\(when), \(seed): \(next.map { "\($0.want.words) at \($0.spot.name)" }) after \(seen)")
                for o in next {
                    let isTheirs = ["Heron Park", "Kite Hill", "Kite Hill Trail", "The Old Mill"].contains(o.spot.name), above = words.above(o)?.about ?? ""; unpicked += isTheirs ? 0 : 1
                    #expect(above.contains("This isn't on your list") != isTheirs, "\(o.want.words): \(above)")
                }
            }
            #expect(unpicked > 0 && s.current?.miss?.inside == .again(.notInTheMood), "\(when), \(seed): \(seen)")
            #expect(s.nowhere.isEmpty, "that they've seen them all doesn't mean there are none")
            // Once more, and it's still nothing else, and not all of it from the start.
            s.better(.notInTheMood, now: at(12), calendar: cal); await s.finish(around); #expect(line(s) == "There's nothing else that fits.")
        } }
    }
    /// They liked it, wanted it later, and then something different after all. It isn't what was up before that either.
    @Test func whatWasLikedIsntDifferentEither() async throws {
        let around = Around(town: Town([("park", "Heron Park", 9), ("coffee", "Small Hours", 6), ("bakery", "Crumb & Sons", 13), (SweetWalkCoreTests.query(for: "a bookshop"), "Second Chapter", 11), ("garden", "The Old Mill", 12), ("noodles", "Slow Pour", 15)]), now: at(12))
        var s = somebody([want("a park", .place), want("good coffee")], now: at(12)), seen: Set<String> = []
        await s.ask(.minutes(25, .now), around); for reason in [Taste.Reason.badTime, .notInTheMood] { seen.formUnion(([try #require(s.current)] + s.others).map(\.spot.name)); s.better(reason, now: at(12), calendar: cal); await s.finish(around) }
        let up = [try #require(s.current)] + s.others; #expect(up[0].miss?.inside == .again(.notInTheMood) || seen.isDisjoint(with: up.map(\.spot.name)), "\(up.map(\.spot.name)) after \(seen)")
    }
    /// The weather is in the way as well, and one of the two doesn't hide the other.
    @Test func itSaysSoInTheRainToo() async throws {
        var rain = Around(town: Town([("park", "Heron Park", 9)]), sky: clear(hours: 156) { $0.rainPct = 90 }, now: at(12)), s = somebody([want("a park", .place)], now: at(12))
        await s.ask(.minutes(25, .now), rain); #expect(s.reasonToStay != nil); s.goAnyway(now: at(12), calendar: cal); await s.finish(rain); #expect(s.current?.spot.name == "Heron Park" && line(s) == nil)
        rain.town = Town([("park", "Heron Park", 9), ("coffee", "Small Hours", 6)]); rain.lately = Lately(); s.better(.notInTheMood, now: at(12), calendar: cal); await s.finish(rain)
        let o = try #require(s.current), above = try #require(words.above(o)); #expect(o.spot.name == "Small Hours" && above.about == "This isn't on your list." && words.inShort(o) == "Not on your list." && above.weather?.sign == "Rain is likely", "\(o.spot.name): \(above)")
        #expect(Tongue.$pretend.withValue(.spanish) { spanish.above(o)?.about } == Tongue.$pretend.withValue(.spanish) { say("This isn't on your list.") } && Tongue.$pretend.withValue(.spanish) { spanish.above(o)?.about } != above.about)
    }
    /// She liked the comic shop, and wanted that one later. The antique shop came back.
    @Test func anotherTimeIsForTheSamePlace() async throws {
        let shops = [("antique shop", "Second Chapter", 17), ("comic shop", "Kite Hill Comics", 11), ("park", "Heron Park", 9)], untilEight = [DateInterval(start: at(12, 55), end: at(20))]
        // It's open this afternoon, or it shuts at one and opens again tomorrow. Or it's shut for the rest of the week, or that's what it is once they're home from what's in their calendar. Only then is it the antique shop again, and not just a park.
        for (comicsAreOpen, busy, ends, isToday) in [(nil, [], "Kite Hill Comics", true), (open("11-21"), [], "Kite Hill Comics", true), (open("11-13"), [], "Kite Hill Comics", false), (open("11-12:45", on: 0..<1), [], "Second Chapter", true), (open("11-13:30", on: 0..<1), untilEight, "Second Chapter", false)] as [([String: Any]?, [DateInterval], String, Bool)] {
            var s = somebody([want("something weird", .place)], now: at(12)); s.read(try #require(s.unread().first), as: Meaning(places: [.antiqueShop, .comicShop]))
            let around = Around(town: Town(shops), busy: busy, now: at(12), helper: comicsAreOpen.map { Helper(["Kite Hill Comics": $0, "Second Chapter": open("11-21")]) })
            // They'd be back from the antique shop after what's in their calendar has begun, so then the comic shop is the only one.
            await s.ask(.want(s.wants[0], .now), around); if let one = s.others.first(where: { $0.spot.name == "Kite Hill Comics" }) { s.prefer(one) }
            let comics = try #require(s.current); #expect(comics.spot.name == "Kite Hill Comics" && comics.goesNow && s.others.map(\.spot.name) == (busy.isEmpty ? ["Second Chapter"] : []), "\(ends), \(isToday): \(s.others.map { "\($0.spot.name) at \($0.leave)" }), \(words.didntFit(s.others.last ?? comics))")
            s.better(.badTime, now: at(12), calendar: cal); await s.finish(around); let later = try #require(s.current)
            #expect(later.spot.name == ends && later.leave > comics.leave && cal.isDate(later.leave, inSameDayAs: comics.leave) == isToday && s.ask?.when == .laterToday, "\(ends), \(isToday ? "today" : "tomorrow"): \(later.spot.name) at \(later.leave)")
            #expect(later.want.words == (ends == comics.spot.name ? comics.want.words : "an antique shop"), "\(later.want.words)")
        }
    }
    /// It's open until half past one, so all it has left is an hour from now. Another place has the whole afternoon.
    @Test func alsoWhenItHasOnlyALittleLater() async throws {
        let around = Around(town: Town([("dumplings", "Lucky Fold", 11), ("dumplings", "Corner Market", 13)]), now: at(11), helper: Helper(["Lucky Fold": open("11-13:30"), "Corner Market": open("15-21")]))
        var s = somebody(now: at(11)); await s.ask(.want(dumplings, .now), around); let first = try #require(s.current); #expect(first.spot.name == "Lucky Fold" && first.goesNow)
        s.better(.badTime, now: at(11), calendar: cal); await s.finish(around); #expect(s.current.map { $0.spot == first.spot && $0.leave > first.leave } == true, "\(s.current.map { "\($0.spot.name) \($0.leave)" } ?? "\(s.phase)")")
    }
    /// Tomorrow and the days after both are shut, so it's today after all, and there it only has the hour they've just said no to. That's no other time, so it's another place.
    @Test func theSameHourIsNoOtherTime() async throws {
        var led = 0; let around = Around(town: Town([("dumplings", "Lucky Fold", 11), ("dumplings", "Corner Market", 13)]), now: at(11), helper: Helper(["Lucky Fold": open("12-12:45", on: 0..<1), "Corner Market": open("15-21", on: 0..<1)]))
        for seed in 0..<8 as Range<UInt64> {
            var s = somebody(now: at(11)); await s.ask(.want(dumplings, .laterToday), around, seed: seed); let first = try #require(s.current); guard first.spot.name == "Lucky Fold" else { continue }
            led += 1; s.better(.badTime, now: at(11), calendar: cal); await s.finish(around, seed: seed); #expect(s.current?.spot.name == "Corner Market", "\(seed): \(s.current.map { "\($0.spot.name) \($0.leave)" } ?? "\(s.phase)")")
        }
        #expect(led > 0)
    }
    /// However many kinds a joy has and however many places there are for one, what they liked is looked for again.
    @Test func whatTheyLikedIsAlwaysLookedForAgain() async throws {
        let kinds = ["bookstore", "public library", "comic shop", "museum", "record store", "art gallery", "cafe"].map { Joy.Kind("a \($0)", $0) }, joy = try #require(Joy("Rainy days", kinds))
        // Nine for each kind, so what's asked about is a choice.
        let shops = kinds.flatMap { kind in (6..<15).map { (kind.search, "\(kind.search.capitalized) \($0)", $0 + 5) } }
        for seed in 0..<12 as Range<UInt64> {
            let around = Around(town: Town(shops), now: at(12)); var s = somebody(now: at(12)) { $0.enjoy(joy, kinds) }, r = SplitMix(seed)
            await s.ask(.want(try #require(s.joys.first { $0.id == joy.id }?.whole), .now), around, seed: seed); for _ in 0..<2 { s.better(.notInTheMood, now: at(12), calendar: cal); await s.finish(around, seed: r.next()) }
            let liked = try #require(s.current); s.better(.badTime, now: at(12), calendar: cal); await s.finish(around, seed: r.next())
            #expect(s.current?.spot.key == liked.spot.key && s.current?.want.id == liked.want.id && s.current.map { $0.leave > liked.leave } == true, "\(seed): \(s.current?.spot.name ?? "\(s.phase)") after \(liked.spot.name)")
        }
    }
    /// "Not this one" about the only place there is for it. The same one again would be no answer, and neither would forgetting what they want. So it's something else that's close by, and the board says that there's no other.
    @Test func theOnlyOneDoesntComeBack() async throws {
        let around = Around(town: Town([("dumplings", "Lucky Fold", 6), ("park", "Heron Park", 9)]), now: at(12)); var s = somebody([dumplings]); await s.ask(.want(dumplings), around); #expect(s.current?.spot.name == "Lucky Fold")
        s.better(.notInTheMood, now: at(12), calendar: cal); await s.finish(around)
        #expect(s.current?.spot.name == "Heron Park" && s.ask?.want == dumplings && line(s) == "No other dumplings nearby. This is close by.", "\(s.current?.spot.name ?? "\(s.phase)"): \(line(s) ?? "nothing")")
        // One farther than they like is still for the same thing, so that one is beside it. Where it's only a bit farther, it's what they've asked for and comes first.
        for (minutes, names) in [(38, ["Heron Park", "Slow Pour"]), (33, ["Slow Pour", "Heron Park"])] {
            let more = Around(town: Town([("dumplings", "Lucky Fold", 6), ("dumplings", "Slow Pour", minutes), ("park", "Heron Park", 9)]), now: at(12)); s = somebody([dumplings]); await s.ask(.want(dumplings), more); s.better(.notInTheMood, now: at(12), calendar: cal); await s.finish(more)
            #expect(([s.current].compactMap(\.self) + s.others).map(\.spot.name) == names, "\(minutes): \(s.phase)")
        }
    }

    // MARK: Open at night

    private static let diner = want("24 hour diner"), query = Lookup.rules(for: diner).query
    private static func night(_ says: [String: [String: Any]], _ shops: [(String, String, Int)] = [(query, "Lucky Fold", 6), (query, "The Small Hours", 19)], now: Date = at(1, 26)) -> Around { Around(town: Town(shops), sky: clear(from: at(0), hours: 156), now: now, helper: Helper(says)) }
    /// Half past one at night, and somebody wants a diner that's open. Their hours and the dark are no reason to say no, because that's what they've asked for.
    @Test func whatsOpenNowComesFirst() async throws {
        for seed in 0..<12 as Range<UInt64> {
            var s = Self.late([Self.diner], now: at(1, 26)); await s.ask(.want(Self.diner, .now), Self.night(["Lucky Fold": open("7-15"), "The Small Hours": ["hours": ["by": "site", "open": [["2026-05-11T00:00", "2026-05-20T00:00"]]]]]), seed: seed)
            let o = try #require(s.current, "\(s.phase)"); #expect(o.goesNow && o.spot.name == "The Small Hours" && o.miss == nil, "\(o.spot.name) \(o.leave), \(line(s) ?? "nothing")")
        }
    }
    /// Nothing is open that we know of. It says so in one sentence, and what's up is the next time there is. Before, it said that eight is early for that.
    @Test func whenNothingIsOpenItSaysSo() async throws {
        for says in [["Lucky Fold": open("7-15"), "The Small Hours": open("9-15")], ["Lucky Fold": open("7-15")], [:]] as [[String: [String: Any]]] {
            var s = Self.late([Self.diner], now: at(1, 26)); await s.ask(.want(Self.diner, .now), Self.night(says)); let o = try #require(s.current, "\(s.phase)")
            #expect(line(s) == "We know of nothing like that open right now. This is the next good time." && !o.goesNow && o.leave > at(1, 26), "\(line(s) ?? "nothing"), \(o.leave)")
        }
        // Somebody who wants the same without saying "24 hour" hears what's true for them, as before.
        let plain = want("diner"); var s = Self.late([plain], now: at(1, 26)); await s.ask(.want(plain, .now), Self.night([:], [(Lookup.rules(for: plain).query, "Lucky Fold", 6)])); #expect(line(s)?.contains("We know of nothing") != true, "\(line(s) ?? "nothing")")
    }
    @Test func whoWantsSomethingOpenSaysSo() {
        for typed in ["24 hour diner", "24h pharmacy", "24/7 food", "something still open", "a cafe open late", "food open now", "late night tacos", "all-night diner", "anything open", "una farmacia abierta", "algo abierto", "farmacia 24 horas"] { #expect(want(typed).isForLate, "\(typed)") }
        for typed in ["open mic", "an open air market", "open house", "a diner", "the 24th Street park", "openers", "dinner tonight", "coffee"] { #expect(!want(typed).isForLate, "\(typed)") }
        #expect(Ask.want(Self.diner, .now).isLate && Ask.want(Self.diner, .tonight).isLate && !Ask.want(Self.diner, .tomorrow).isLate && !Ask.minutes(25, .now).isLate)
    }

    // MARK: Their maps app

    /// Apple's own name and point go to Apple and to nobody else, so another app gets a place only as OpenStreetMap has it. The name has to be the same and it has to be right there.
    @Test func onlyOpenDataGoesToAnotherApp() throws {
        let here = Dot(40.71, -74), near = Dot(40.7104, -74), far = Dot(40.7204, -74)
        func same(_ name: String, _ all: [(String?, Dot)]) -> Dot? { Ground.same(name, at: here, on: [Ground(named: all.map { .init(kind: "cafe", name: $0.0, at: $0.1) })])?.at }
        #expect(same("Lucky Fold", [("Corner Market", here), ("Lucky Fold", near)]) == near && same("The Kettle", [("Kettle", near)]) == near && same("Crumb & Sons", [("Crumb & sons", near)]) == near)
        #expect(same("Lucky Fold", [("Lucky Fold", far), ("Lucky", near), (nil, here)]) == nil && same("", [("", here)]) == nil, "another one of that name, or one that only sounds like it")
        #expect(same("Lucky Fold", [("Lucky Fold", Dot(40.711, -74)), ("Lucky Fold", near)]) == near, "the nearest of two")
        for app in MapsApp.allCases {
            let link = try #require(app.link(to: "Slow + Pour & Co.", at: near, from: URL(string: "\(app.scheme ?? "https")://\(app == .apple ? "maps.example/" : "")")!)), parts = try #require(URLComponents(url: link, resolvingAgainstBaseURL: false)); #expect(!link.absoluteString.contains("+") && parts.queryItems?.first == .init(name: "q", value: "Slow + Pour & Co."), "\(link)")
            #expect(parts.scheme == app.scheme ?? "https" && parts.queryItems?.contains { $0.value == "40.7104,-74.0" } == true, "\(link)")
        }
    }
    /// The way there in Google Maps walks or cycles, from where they typed or else from where the phone is. Waze has no walking, so it only gets where to go. Apple Maps is asked another way.
    @Test func theWayGoesToTheirMaps() throws {
        let to = Dot(40.7104, -74), from = Dot(40.71, -74.01)
        func query(_ app: MapsApp, _ start: Dot?, _ way: Way) -> [URLQueryItem]? { app.way(to: to, from: start, by: way, door: URL(string: "\(app.scheme ?? "https")://")!).flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems } }
        #expect(query(.google, nil, .foot) == [.init(name: "daddr", value: "40.7104,-74.0"), .init(name: "directionsmode", value: "walking")])
        #expect(query(.google, from, .bike) == [.init(name: "saddr", value: "40.71,-74.01"), .init(name: "daddr", value: "40.7104,-74.0"), .init(name: "directionsmode", value: "bicycling")])
        #expect(query(.google, nil, .run)?.last == .init(name: "directionsmode", value: "walking"), "a run goes along the same streets as a walk")
        #expect(query(.waze, from, .bike) == [.init(name: "ll", value: "40.7104,-74.0"), .init(name: "navigate", value: "yes")])
        #expect(query(.apple, nil, .foot) == nil)
    }
    /// A square of the open map knows its places by name.
    @Test func aSquareKnowsItsPlaces() throws {
        let square = Square(containing: Dot(41.8800, -87.6200)), file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../Fixtures/squares/grant-park-14-4204-6089.pbf"), ground = try Ground(Data(contentsOf: file), on: square)
        #expect(ground.named.count > 100 && ground.named.allSatisfy { $0.name != nil }, "\(ground.named.count)"); let one = try #require(ground.named.first { ($0.name?.count ?? 0) > 6 }); #expect(Ground.same(one.name!, at: one.at, on: [ground])?.at == one.at)
    }
}
