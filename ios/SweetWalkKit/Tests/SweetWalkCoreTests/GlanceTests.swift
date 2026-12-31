import Foundation
import Testing
@testable import SweetWalkCore

/// The banner on the back of a card: how often they've been there, a word or two that are sure, and the same in whole sentences.
struct GlanceTests {
    private static let english = Words(calendar: cal, locale: Locale(identifier: "en_US")), spanish = Words(calendar: cal, locale: Locale(identifier: "es_US"))
    private static func tip(_ kind: Tip.Kind, _ thing: String, _ line: String, _ source: Tip.Source) -> Tip { Tip(kind, thing, line, from: source, asOf: at(8), until: at(20)) }
    private static let lemons = tip(.taste, "Meyer lemons", "The first Meyer lemons are in.", .theirs), heron = tip(.alive, "heron", "A heron was here on Friday.", .sightings)
    /// Somewhere they've been on these days in May.
    private static func place(_ days: [Int]) -> Place? { var s = blank(); for (n, day) in days.enumerated() { goOut(&s, on: day, hour: 12 + n % 2 * 5) }; return s.place(at: spot(), calendar: cal) }
    private static func on(_ map: [String: String?]) -> [Tip] { Sights.around(Dot(40.71, -74), on: [Ground(things: map.map { Ground.Thing(kind: $0.key, name: $0.value, at: Dot(40.71, -74)) })], now: at(9)) }

    /// Days and not walks: twice on one Saturday is one visit.
    @Test func itSaysHowOftenTheyveBeenThere() {
        for (days, short, long) in [([], "First visit", "It's your first time here!"), ([9], "1 visit", "You've been here once!"), ([9, 9], "1 visit", "You've been here once!"), ([8, 9], "2 visits", "You've been here twice!"), ([5, 7, 9], "3 visits", "You've been here 3 times!")] as [([Int], String, String)] {
            let it = Self.english.glance(Self.place(days), [], [Self.lemons], at: outing(), now: at(9))
            #expect(it.visits == short && it.says == [long, "The first Meyer lemons are in."] && it.highlights == ["Meyer lemons"], "\(days): \(it)")
        }
    }
    /// Nothing is ever made up. It says that nothing is known, and sends them out all the same.
    @Test func withNothingKnownItSaysSo() {
        let new = Self.english.glance(nil, [], [], at: outing(), now: at(9))
        #expect(new.highlights == ["Nothing known yet"] && new.says == ["This one's a mystery, and that's half the fun!", "Go see what's there, and come back with a story."])
        let again = Self.english.glance(Self.place([8, 9]), [], [], at: outing(), now: at(9))
        #expect(again.visits == "2 visits" && again.highlights.isEmpty && again.says == ["You've been here twice!", "Take a different street this time and see what's down there."])
        // Not before everybody has answered.
        let early = Self.english.glance(nil, [], [], at: outing(), isFindingOut: true, now: at(9)); #expect(early.highlights.isEmpty && early.says.last == "Finding out what's worth it there.")
    }
    /// A word stands there by itself, so it has to be sure. Whatever isn't is only in the sentence it's from.
    @Test func onlyWhatsSureIsAWordOfItsOwn() {
        func words(_ tip: Tip) -> [String] { Self.english.glance(nil, [], [tip], at: outing(), now: at(9)).highlights }
        #expect(words(Self.lemons) == ["Meyer lemons"] && words(Self.heron) == ["Local nature"])
        #expect(words(Self.tip(.taste, "grandmother's braised pork belly", "Try grandmother's braised pork belly.", .theirs)).isEmpty, "it would be cut off")
        #expect(words(Self.tip(.taste, "special", "Soup of the day, $5.", .theirs)).isEmpty, "that isn't what they wrote"); #expect(words(Self.tip(.taste, "soup $5", "Try our soup $5.", .theirs)).isEmpty, "a price says nothing by itself")
        #expect(words(Self.tip(.story, "Old Mill", "The Old Mill burned down in 1906.", .encyclopedia)) == ["Local history"] && words(Self.tip(.art, "Kite", "Kite is a sculpture by Sam.", .encyclopedia)) == ["Local art!"] && words(Self.tip(.view, "Hill", "Hill is a hill.", .encyclopedia)).isEmpty)
        #expect(words(Self.tip(.art, "mural", "There's a mural round the corner.", .map)).isEmpty, "no rule of ours wrote that")
    }
    /// What the map has comes with a name or without. The name is never the word for it.
    @Test func whatsOnTheMapIsCalledByItsKind() {
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) {
            let words = tongue == .english ? Self.english : Self.spanish
            for (kind, it) in Sights.worth { for name in [nil, "Lafayette", "Bethesda Fountain"] as [String?] {
                let tip = Self.on([kind: name])[0], called = Sights.called(tip); #expect(called?.what == it.called || name?.contains("Fountain") == true && called?.what == "fountain" || it.kind == .play && called?.hasName == false, "\(tip.line)")
                let seen = words.glance(nil, [], [tip], at: outing(), now: at(9)); #expect(seen.highlights.allSatisfy { $0.count <= Glance.longest && !$0.contains("Lafayette") && !$0.contains("Bethesda") } && seen.says.count == 2, "\(seen)")
                if tongue == .english, called?.hasName == false { #expect(seen.says[1] == (kind == "artwork" ? "Keep an eye out for some local art around the corner!" : "Keep an eye out for \(it.called.withArticle) around the corner!")) }
            } }
        } }
    }
    /// Two at most, the best first, and nothing twice.
    @Test func thereAreTwoAtMost() {
        let murals = Self.on(["artwork": nil]), it = Self.english.glance(nil, [], [Self.lemons] + murals + [Self.tip(.art, "Kite", "Kite is a sculpture by Sam.", .encyclopedia), Self.heron], at: outing(), now: at(9))
        #expect(it.highlights == ["Meyer lemons", "Local art!"] && it.says.count == 5, "\(it)")
        var o = outing("live music", kind: .place); o.showing = Showing(name: "Jo & the Slow Dogs", starts: at(20), ends: nil, cents: nil, by: .tickets); #expect(Self.english.glance(nil, [], [], at: o, now: at(9)).says.count == 2)
        let line = Self.english.sayings(o, now: at(9)); #expect(!line.isEmpty && Self.english.glance(nil, line, [], at: o, now: at(9)).highlights == ["Something's on!"])
        o.showing?.state = .sold; #expect(Self.english.glance(nil, line, [], at: o, now: at(9)).highlights.isEmpty)
    }
    /// "Open when you get there" is left out: until when is enough.
    @Test func howFarAndUntilWhenIsOneLine() {
        var o = outing(); o.card = deck([(o.spot, card(open("11-22")))]).card(o.spot, for: o.want); #expect(Self.english.atAGlance(o, now: at(9)).plain == "14 minutes on foot. Open until 10 PM.")
        #expect(Tongue.$pretend.withValue(.spanish) { Self.spanish.atAGlance(o, now: at(9)) }.plain.hasPrefix("14 minutos a pie. Abierto hasta las 10"))
        o.card = deck([(o.spot, card([:]))]).card(o.spot, for: o.want); #expect(Self.english.atAGlance(o, now: at(9)) == "14 minutes on foot. We couldn't find their hours.")
        let park = outing("a park", kind: .place); #expect(Self.english.atAGlance(park, now: at(9)).plain.hasPrefix("14 minutes on foot. Out in the open. Light until "))
    }
}
