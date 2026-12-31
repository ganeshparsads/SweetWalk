import Foundation
import Testing
@testable import SweetWalkCore

/// The picture of a walk goes out into the world. It says what they went for and where, and nothing that's nobody else's business.
struct PosterTests {
    private static let mural = "a mural behind the bakery"
    /// Dumplings at Lucky Fold on a Tuesday, a little under a mile there, with everything saved that there is to save.
    private static func walk(_ words: String = "dumplings", _ place: String = "Lucky Fold", with who: String? = nil, at when: Date = at(12, 14), change: (inout Stall.Slice) -> Void = { _ in }) -> Stall.Slice {
        var spot = Spot(name: place, latitude: 40.7323, longitude: -73.9874, minutes: 14, site: "https://luckyfold.example", address: "57 Mott St, New York, NY 10013")
        spot.square = "mAdeUp_-test0001"
        var walk = Stall.Slice(id: UUID(), words: words, place: place, minutes: 14, when: when, worthIt: true, insteadOf: "ordering in", tookItsPlace: true, with: who, wasNew: true, shout: .neededThat, spot: spot,
                               trail: Trail([Dot(40.7223, -73.9874), Dot(40.7323, -73.9874)]), tempF: 61, own: [], since: when - 840)
        change(&walk); return walk
    }
    private static func stall(_ all: [Stall.Slice]) -> Stall { var s = offered(); s.crate = all; return s }
    private static func poster(_ all: Stall.Slice..., saysWhere: Bool = true, practice: Bool? = nil, adding numbers: Walked? = nil, own: String? = nil, without: Set<Poster.Part> = [], isDark: Bool? = nil) -> Poster {
        var s = stall(all); s.isPractice = practice
        return Words(calendar: cal, locale: Locale(identifier: Tongue.current == .spanish ? "es_US" : "en_US")).poster(of: all.last!, in: s, with: parts(saysWhere).union(own == nil ? [] : [.own]).subtracting(without), adding: numbers, own: own ?? "", isDark: isDark)
    }
    private static func parts(_ saysWhere: Bool) -> Set<Poster.Part> { Poster.Part.usual.union(saysWhere ? [.place] : []) }
    /// Everything on it that can be read or heard.
    private static func said(_ p: Poster) -> [String] { p.sign + [p.at, p.fact, p.line?.tag, p.line?.words, p.line?.under, p.line?.spoken, p.spoken].compactMap(\.self) }
    private func has(_ p: Poster, _ words: String) -> Bool { Self.said(p).contains { $0.localizedStandardContains(words) } }

    /// Not what it took the place of, who came along, the streets, the time or an order, in either language and whether or not it says where.
    @Test func nothingThatsNobodysBusinessGetsOnIt() {
        let walks = [Self.walk(with: "Maya"), Self.walk("Maya", with: "Maya"), Self.walk("coffee with Maya", with: "Maya"), Self.walk("an evening with Maya"), Self.walk("coffee at Maya's", with: "Maya"), Self.walk { $0.own = ["Maya's lost hat"]; $0.with = "Maya" }]
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) {
            for walk in walks { for saysWhere in [true, false] {
                let p = Self.poster(walk, saysWhere: saysWhere); #expect(has(p, "14"), "the scan is looking in the right place")
                for words in ["Maya", "instead", "en vez", "ordering", Swap.said("ordering in"), "Mott", "luckyfold.example", "mAdeUp", "step", "pasos", "calor", "$", "Tuesday", "martes", "\u{00B0}", "0.7"] { #expect(!has(p, words), "\(tongue) \(walk.words): \(words)") }
                // The minutes are all the numbers there are.
                let numbers = Set(Self.said(p).flatMap { $0.matches(of: #/\d+([.,]\d+)?/#).map { String($0.output.0).replacing(",", with: ".") } }); #expect(numbers.isSubset(of: ["14"]), "\(numbers)")
            } }
        } }
    }
    /// Steps and calories are only on it once somebody has added them, and then on the same line as the minutes.
    @Test func numbersAreOnItOnceTheyreAdded() {
        let both = Walked([.steps: 2300, .calories: 95])
        for (tongue, minutes, words) in [(Tongue.english, "14 minutes", ["2,300 steps, 95 calories", "2,300 steps", "95 calories"]), (.spanish, "14 minutos", ["2,300 pasos, 95 calorías", "2,300 pasos", "95 calorías"])] { Tongue.$pretend.withValue(tongue) {
            let without = Self.poster(Self.walk())
            for (added, says) in zip([[.steps, .calories], [.steps], [.calories]] as [Set<Figure>], words) {
                let p = Self.poster(Self.walk(), adding: both.only(added)); #expect(p.fact == "\(minutes), \(says)" && p.spoken.contains(says), "\(p.fact ?? "")")
                #expect(Self.poster(Self.walk(), adding: both.only(added), without: [.minutes]).fact == says)
            }
            #expect(Self.poster(Self.walk(), adding: both.only([])) == without, "nothing is picked for anybody")
        } }
    }
    /// How long it was and how they went, on one line.
    @Test func theOneFactIsHowLongItWas() {
        func fact(_ change: (inout Stall.Slice) -> Void = { _ in }) -> String? { Self.poster(Self.walk(change: change)).fact }
        #expect(fact() == "14 minutes on foot" && fact { $0.minutes = 1 } == "One minute on foot" && fact { $0.spot?.way = .run } == "14 minutes running" && fact { $0.spot?.way = .bike } == "14 minutes by bike")
        #expect(Self.poster(Self.walk { $0.minutes = 1 }, adding: Walked([.steps: 90])).fact == "One minute, 90 steps")
        let bare = Self.poster(Self.walk { $0.trail = nil; $0.tempF = nil; $0.shout = nil; $0.wasNew = nil; $0.spot = nil; $0.since = nil })
        #expect(bare.shout == nil && bare.line == nil && bare.spoken.hasPrefix("Dumplings at Lucky Fold. "), "nobody picks a word for them, and nothing is made up")
    }
    /// Whatever they take off is gone, for whoever hears it too. What they went for stays.
    @Test func everythingButWhatItWasForComesOff() {
        let walk = Self.walk { $0.own = [Self.mural] }, whole = Self.poster(walk); #expect(whole.place == "Lucky Fold" && whole.fact != nil && whole.line?.words == Self.mural && whole.shout == .neededThat)
        #expect(Self.poster(walk, without: [.minutes]).fact == nil && Self.poster(walk, without: [.line]).line == nil && Self.poster(walk, without: [.word]).shout == nil && Self.poster(walk, without: [.place]).place == nil)
        let least = Self.poster(walk, without: Set(Poster.Part.allCases)); #expect(least.sign == ["DUMPLINGS"] && least.spoken == "Dumplings")
        let dark = Self.poster(walk, isDark: true); #expect(!whole.isDark && dark.isDark && dark.paint == whole.paint.turned && dark.line?.paint == whole.paint && dark.sign == whole.sign)
    }
    /// Its color is that of its card and its day on the calendar, and it says what the walk was for. The other one is always plum, in every light, and all there is to read on it can be read.
    @Test func itsColorSaysWhatTheWalkWasFor() {
        for (purpose, words, name) in [(Purpose.food, "dumplings", "Lucky Fold"), (.outdoors, "a park", "Heron Park"), (.activity, "live music", "The Cellar"), (.walk, "some air", "Main Street")] {
            let walk = Self.walk(words, name); #expect(walk.purpose == purpose, "\(words)")
            for isDark in [false, true] {
                let p = Self.poster(walk, own: "Go", isDark: isDark); #expect(p.paint == (isDark ? purpose.paint.turned : purpose.paint) && [p.paint.ground, p.paint.paint].contains(Paint.page.ground))
                #expect(p.paint.contrast >= 4.5 && p.line?.paint == p.paint.turned)
            }
        }
        let toMaya = Self.walk { $0.words = "Maya"; $0.with = "Maya" }; #expect(Self.poster(toMaya).paint == Purpose.people.paint && !Self.poster(toMaya).spoken.contains("Maya"))
    }
    /// Words of their own come before what they found, which is on it all the same. Nothing the app has to say stands under them.
    @Test func theirOwnWordsComeFirst() {
        let found = Self.walk { $0.own = [Self.mural] }, line = Self.poster(found, own: "  Worth it.\nGo now! ").line
        #expect(line?.words == "Worth it. Go now!" && line?.isOwn == true && line?.tag == nil && line?.under == "FOUND \(Self.mural)" && line?.spoken == "Worth it. Go now! Found: \(Self.mural)", "\(String(describing: line))")
        let plain = Self.poster(Self.walk(), own: "Go").line; #expect(plain?.words == "Go" && plain?.under == nil && plain?.spoken == "Go", "not that it was the first walk there")
        #expect(Self.poster(found, own: "Go", without: [.line]).line?.under == nil && Self.poster(found, own: " \n").line == Self.poster(found).line && Self.poster(found, own: "Go", without: [.own]) == Self.poster(found))
        #expect(Poster.own("Yum \u{1F600}\u{2764}\u{FE0F}!") == "Yum !" && Poster.own("\u{1F600}") == nil && Poster.own("!?") == nil && Poster.own("10 of 10") == "10 of 10")
        #expect(!Poster.isTooLong(String(repeating: "a", count: Poster.mostOwn)) && Poster.isTooLong(String(repeating: "a", count: Poster.mostOwn + 1)))
    }
    /// It's the first that's true, and always the same one for the same walk.
    @Test func theOneLineIsWhatThisWalkHasToItself() {
        let before = Self.walk(at: at(12, 14, day: 5)), withSam = Self.walk(with: "Sam", at: at(12, 14, day: 6))
        func line(_ all: Stall.Slice..., saysWhere: Bool = true) -> String? { let s = Self.stall(all), w = Words(calendar: cal, locale: Locale(identifier: "en_US")), p = w.poster(of: all.last!, in: s, with: Self.parts(saysWhere)); #expect(p == w.poster(of: all.last!, in: s, with: Self.parts(saysWhere)) && p.line == w.line(for: all.last!, in: s, sayingWhere: saysWhere)); return p.line?.words }
        #expect(line(before, Self.walk(with: "Maya") { $0.own = [Self.mural]; $0.spotted = [heron] }) == Self.mural && line(Self.walk { $0.spotted = [heron] }) == "great blue heron", "what they typed comes first")
        #expect(line(Self.walk("sunset", "Kite Hill", at: at(20, 10)) { $0.since = at(19, 50) }) == "The sun went down on the way" && line(Self.walk("sunset", "Kite Hill", at: at(20, 10)) { $0.since = nil }) == "First walk there")
        #expect(line(Self.walk()) == "First walk there" && line(before, Self.walk()) == "Second walk there" && line(before, Self.walk("tacos", "Side B")) == "First walk there" && line(before, Self.walk { $0.spot?.way = .bike }) == "First ride there")
        #expect(line(Self.walk(with: "Maya")) == "First walk there, with a friend" && line(before, Self.walk(with: "Maya")) == "Second walk there, the first with a friend" && line(before, withSam, Self.walk(with: "Maya")) == "Third walk there, with a friend")
        #expect(line(Self.walk { $0.wasNew = false }) == nil, "they'd been there before anybody counted")
        #expect(line(before, Self.walk(with: "Maya"), saysWhere: false) == "With a friend" && line(before, Self.walk(at: at(8)), saysWhere: false) == "Out before nine" && line(Self.walk { $0.tempF = 30 }, saysWhere: false) == "Out in the cold" && line(before, Self.walk(), saysWhere: false) == nil, "how often they go there says something about where")
    }
    /// A place the app found is named to begin with. One of their own, an address or a walk to somebody isn't.
    @Test func sayingWhereStartsOffWhereItCouldBeSomebodysHome() {
        var s = Self.stall([]); #expect(s.saysWhere(Self.walk()) && s.saysWhere(Self.walk("a park", "Heron Park")) && s.saysWhere(Self.walk("live music", "The Cellar")))
        #expect(!s.saysWhere(Self.walk("Lucky Fold")) && !s.saysWhere(Self.walk("the bench at Heron Park", "Heron Park")), "they typed that themselves")
        #expect(!s.saysWhere(Self.walk("Maya", with: "Maya")) && !s.saysWhere(Self.walk("coffee", "Maya's kitchen", with: "Maya")) && !s.saysWhere(Self.walk("coffee", "57 Mott St")) && !s.saysWhere(Self.walk("coffee", "Mott Street House") { $0.spot?.address = "Mott Street House, New York" }) && !s.saysWhere(Self.walk { $0.spot = nil }))
        s.save(SavedPlace(Self.walk().spot!, added: at(9))); #expect(!s.saysWhere(Self.walk()), "it's on their own list")
    }
    /// With the switch off the name is nowhere, not even in what they found there or in what they went for.
    @Test func withoutTheSwitchThePlaceIsNowhere() {
        let walks = [Self.walk { $0.own = ["the Lucky Fold cat", Self.mural] }, Self.walk("Lucky Fold"), Self.walk("dumplings at Lucky Fold"), Self.walk("lemons, Lucky Fold")]
        for walk in walks { for practice in [nil, true] as [Bool?] {
            #expect(has(Self.poster(walk, practice: practice), "Lucky Fold")); let p = Self.poster(walk, saysWhere: false, practice: practice); #expect(!has(p, "Lucky") && !has(p, "Fold") && !p.sign.isEmpty && !p.thing.isEmpty, "\(Self.said(p))")
        } }
        #expect(Self.poster(walks[0], saysWhere: false).line?.words == Self.mural); #expect(Self.poster(Self.walk("a park", "Heron Park"), saysWhere: false).sign == ["A PARK"] && Self.poster(Self.walk("a park", "Heron Park")).sign == ["HERON PARK"])
    }
    /// Whoever gets it isn't told that somebody was out when nobody was.
    @Test func practiceSaysThatItIs() {
        for (tongue, shop, hidden) in [(Tongue.english, "Lucky Fold isn't a real shop", "Practice"), (.spanish, "Lucky Fold no es una tienda de verdad", "Práctica")] { Tongue.$pretend.withValue(tongue) {
            for (saysWhere, words) in [(true, shop), (false, hidden)] { for own in [nil, "Yum"] {
                func hear(_ practice: Bool?) -> String { Self.poster(Self.walk { $0.own = [Self.mural] }, saysWhere: saysWhere, practice: practice, own: own, without: [.line]).spoken }
                #expect(hear(true).contains(words) && !hear(nil).contains(words), "it can't be taken off")
            } }
        } }
    }
}
