import Foundation
import Testing
@testable import SweetWalkCore

struct TongueTests {
    static let spanish = Tongue.spanishSentences
    func inSpanish<T>(_ check: () throws -> T) rethrows -> T { try Tongue.$pretend.withValue(.spanish, operation: check) }

    /// Every piece of text in the source, the way `Phrase` would look it up, and what stands right before it. Text inside the gaps of other text counts too.
    static func texts(in source: String) -> [(before: Substring, key: String)] {
        var found: [(Substring, String)] = []
        /// From just after an opening quote to just after the closing one.
        func literal(_ s: Substring) -> (key: String, rest: Substring) {
            var s = s, key = ""
            while let c = s.first, c != "\"" {
                s = s.dropFirst()
                guard c == "\\", let next = s.first else { key.append(c); continue }
                s = s.dropFirst()
                switch next {
                case "(":
                    var depth = 1, before = s.startIndex
                    while depth > 0, let c = s.first {
                        let here = s.startIndex; s = s.dropFirst()
                        if c == "\"" { let (inside, rest) = literal(s); found.append((s.base[before..<here], inside)); s = rest; before = s.startIndex } else if c == "(" { depth += 1 } else if c == ")" { depth -= 1 }
                    }
                    key.append("%")
                case "n": key.append("\n")
                case "u":
                    let end = s.firstIndex(of: "}")!
                    key.unicodeScalars.append(Unicode.Scalar(UInt32(s[s.index(after: s.startIndex)..<end], radix: 16)!)!)
                    s = s[s.index(after: end)...]
                default: key.append(next)
                }
            }
            return (key, s.dropFirst())
        }
        for line in source.split(separator: "\n") where !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
            var rest = line, before = line.startIndex
            while let c = rest.first {
                if rest.hasPrefix("//") { break }
                // A pattern isn't text, and it can have half a pair of quotes in it.
                if rest.hasPrefix("#/"), let end = rest.dropFirst(2).firstRange(of: "/#") { rest = rest[end.upperBound...]; continue }
                let here = rest.startIndex; rest = rest.dropFirst()
                if c == "\"" { let (key, after) = literal(rest); found.append((line.base[before..<here], key)); rest = after; before = rest.startIndex }
            }
        }
        return found
    }
    static func keys(in text: String) -> [String] { texts(in: text).filter { $0.before.hasSuffix("say(") }.map(\.key) }

    @Test func everySentenceIsInSpanish() {
        let said = PromiseTests.files.flatMap { file in Self.keys(in: file.text).map { (file.path, $0) } }
        #expect(said.count > 250, "the scan is looking in the right place")
        for (path, key) in said { #expect(Self.spanish[key] != nil, "\(path): \(key)") }
    }
    /// Lists of words to look things up by, and what the models and other programs are told. Nobody sees these.
    static let vocabulary = ["Alive", "Craving", "Fit", "Fixture", "Joy", "Kind", "Reader", "Sealed", "Sky", "Spanish", "Staged", "StagedAccount", "StagedPractice", "Stories"].map { "/\($0).swift" }
    /// Names, and what a programmer reads when something is wrong.
    static let names: Set<String> = ["Sweet Walk", "Sweet Walk.png", "Wikipedia, CC BY-SA 4.0", "OpenFreeMap", "\u{00A9} OpenMapTiles", "OpenStreetMap", "Overture Maps Foundation", "Lucky Fold", "Heron Park", "Corner Market"]
    static let forProgrammers: Set<String> = ["what's in the way", "how was it?", "did it hold?", "Not a trail", "Another version", "Too few or too many", "Not in the world", "The forecast", "grocery store", " in effect", "detour runner 1 sign in", "Hang up", "every now", " by itself"]
    /// `say` can only be checked where it's used. This finds what somebody could read that never went through it: two words or more anywhere, and a single one on a button or a page.
    @Test func nothingIsSaidOnlyInEnglish() {
        func isShown(_ before: Substring) -> Bool { before.firstMatch(of: #/(Text|Button|Label|Toggle|Picker|Section|accessibilityLabel|accessibilityValue|accessibilityHint|navigationTitle)\($/#) != nil }
        var looked = 0
        for (path, text) in PromiseTests.files where !Self.vocabulary.contains(where: path.hasSuffix) && !path.hasPrefix("SweetWalkKit/Sources") || ["Account", "AccountKeeper", "Ahead", "Call", "Cards", "Deck", "Friends", "Goal", "Outing", "Place", "PlaceCard", "Planner", "Practice", "Run", "Runner", "Says", "Shout", "Sights", "Stall", "Sticker", "Streak", "Swap", "Taste", "Telling", "Tip", "Want", "Way", "Words", "You"].contains(where: { path == "SweetWalkKit/Sources/\($0).swift" }) {
            for (before, key) in Self.texts(in: text) where !before.hasSuffix("say(") && !before.hasSuffix("say(kept: ") {
                // Patterns and the like have marks in them that no sentence has.
                let words = key.matches(of: #/\p{L}{2,}/#), isPattern = key.contains(#/[|\[\]{}\\<>=]/#); looked += 1
                guard !isPattern, words.count >= 2 && key.contains(" ") || !words.isEmpty && isShown(before) else { continue }
                #expect(Self.spanish[key] != nil || Self.names.contains(key) || Self.forProgrammers.contains(key), "\(path) says \u{201C}\(key)\u{201D} without say(...)")
            }
        }
        #expect(looked > 400, "the scan is looking in the right place: \(looked)")
    }
    /// All the words that are kept or arrive in English and are said with `say(kept:)`: habits, ready joys, what the note to choose by has in it, and everything the runner says about itself.
    @Test func whatArrivesInEnglishIsInSpanishToo() throws {
        let note: [String] = Kind.allCases.map(\.rawValue) + Note.Part.allCases.map(\.rawValue) + Note.Day.allCases.map(\.rawValue) + Note.Air.allCases.map(\.rawValue) + Note.Instead.allCases.map(\.rawValue) + Note.Trait.allCases.map(\.rawValue)
        var kept: [String] = note; for joy in Joy.written { kept.append(joy.words); kept += joy.kinds.map(\.words) }; for lure in Lure.allCases { kept += lure.ready.map(\.name); kept.append(lure.called) }
        kept += Venue.allCases.map(\.name); kept += Venue.allThere; kept += Pastime.named.map(\.there)
        for words in kept { #expect(Self.spanish[words] != nil, "\(words)") }
        struct Trips: Decodable { struct Step: Decodable { struct Line: Decodable { var hears: RunnerNews }; var says: [Line] }; var rules: RunnerRules, plain, hostile, table: [Step] }
        let trips = try RunnerJSON.decoder.decode(Trips.self, from: Data(contentsOf: repo.appending(path: "shared/trips.json"))), errands = (trips.plain + trips.hostile + trips.table).flatMap(\.says).flatMap(\.hears.errands)
        #expect(errands.count > 20)
        for words in trips.rules.may + trips.rules.never + errands.compactMap(\.why) { #expect(Self.spanish[Phrase(kept: words).key] != nil, "\(words)") }
        inSpanish { let words = Words(calendar: cal, locale: Locale(identifier: "es_US")); for errand in errands { #expect(words.did(errand) != errand.did, "\(errand.did)") }
            #expect(words.why(Errand(at: at(9), did: "Order dumplings", ok: false, why: "Not until you ask for it. No order without a price"))?.hasSuffix(". Ningún pedido sin precio") == true, "each of several reasons is said") }
    }
    /// Every line the helper can write, straight from what both sides agreed on. What it used to write is in saved files, and the test above goes through that.
    @Test func everythingTheHelperCanSayIsInSpanish() throws {
        struct File: Decodable { struct Says: Decodable { var did, why: [String] }; var rules: RunnerRules, says: Says }
        let file = try RunnerJSON.decoder.decode(File.self, from: Data(contentsOf: repo.appending(path: "shared/runner.json"))); #expect(file.says.did.count > 12 && file.says.why.count > 10)
        for words in file.rules.may + file.rules.never + file.says.why { #expect(Self.spanish[Phrase(kept: words).key] != nil, "\(words)") }
        // What it did has names in it, and those stay. So does "a", which is a word in both.
        let names: Set<Substring> = ["luckyfold.example", "dumplings", "$9.50", "2", "Folding", "night", "a"], words = Words(calendar: cal, locale: Locale(identifier: "es_US"))
        inSpanish { for did in file.says.did { let said = words.did(Errand(at: at(9), did: did, ok: true)); #expect(Set(said.split(separator: " ")).intersection(did.split(separator: " ")).isSubset(of: names) && said != did, "\(did): \(said)") } }
        // Some reasons are two sentences, and there can be more than one of them.
        inSpanish {
            let two = "The weather changed. Pick another time"; #expect(words.why(Errand(at: at(9), did: "Order dumplings", ok: false, why: two)) == "Cambió el tiempo. Elige otra hora")
            #expect(words.why(Errand(at: at(9), did: "Order dumplings", ok: false, why: "No order without a price. \(two)")) == "Ningún pedido sin precio. Cambió el tiempo. Elige otra hora")
            #expect(words.why(Errand(at: at(9), did: "Order dumplings", ok: false, why: "\(two). No order without a price")) == "Cambió el tiempo. Elige otra hora. Ningún pedido sin precio")
            #expect(words.why(Errand(at: at(9), did: "Order dumplings", ok: false, why: "No answer, so this may or may not have gone through. Ask the place before you order again"))?.hasPrefix("No hubo respuesta") == true)
            // The name of a warning is only what stands right before "in effect", whatever else was wrong.
            for other in ["No order without a price", "Something nobody has Spanish for"] { #expect(words.why(Errand(at: at(9), did: "Order dumplings", ok: false, why: "\(other). Flood Watch in effect"))?.hasSuffix(". Alerta oficial: Flood Watch") == true, "\(other)") }
        }
        for did in file.says.did { #expect(words.did(Errand(at: at(9), did: did, ok: true)) == did, "and in English it's what the helper wrote") }
    }
    @Test func wordsKeptInEnglishAreInSpanishToo() {
        var picky = Comfort(); picky.coldest = 32; picky.hottest = 85
        let wrong = Sky.objections(alerts: [], tempF: 0, windMph: 99, rainPct: 100) + Sky.objections(alerts: [], tempF: 120, windMph: 0, rainPct: 0)
            + Sky.objections(alerts: [], tempF: 25, windMph: 0, rainPct: 0, comfort: picky) + Sky.objections(alerts: [], tempF: 90, windMph: 0, rainPct: 0, comfort: picky)
        #expect(wrong.count == 6)
        for words in wrong + Swap.habits + Want.starters.map(\.words) + Typed.prepared.map(\.words) { #expect(Self.spanish[words] != nil, "\(words)") }
        inSpanish { #expect(say(kept: "Wind Advisory in effect") == "Alerta oficial: Wind Advisory") }
    }
    @Test func translationsKeepEveryGap() {
        for (english, spanish) in Self.spanish {
            let gaps = spanish.matches(of: #/%([1-9])/#).map { Int($0.1)! }.sorted()
            #expect(gaps == Array(1..<(english.count { $0 == "%" } + 1)), "\(english)")
        }
    }
    @Test func aGapTakesWordsAsTheyAre() {
        inSpanish {
            #expect(say("\("%2") with \("Maya")") == "%2 con Maya")
            #expect(say("Something nobody translated \(3)") == "Something nobody translated 3")
        }
        #expect(Tongue.$pretend.withValue(.english) { say("Up to \(25) minutes") } == "Up to 25 minutes")
    }

    /// A full stop and a comma, or any other two marks in a row, the way nobody writes them. "8 p.m.," is a time, and three dots are three.
    static func doubled(_ said: String) -> Bool { said.replacing(#/[ap]\.\s?m\./#, with: "pm").contains(#/[.!?\u{2026}:;,]["\u{201D}\u{00BB})]?\s*[,;:.!?]/#) }
    /// Somebody who hears the app heard "home by 14:41., Wet and 55°.": a full stop, and then the comma that iOS puts between two lines. So whatever is read out as one is put together here, and any sentence there is can stand first or last in it.
    @Test func nothingIsReadOutWithTwoMarksInARow() {
        #expect(["Stay 20 minutes, home by 14:41.", "Wet and 55°."].aloud == "Stay 20 minutes, home by 14:41. Wet and 55°." && ["Dumplings, 14 minutes on foot", "Lucky Fold"].aloud == "Dumplings, 14 minutes on foot, Lucky Fold")
        #expect(["\u{201C}Really?\u{201D}", "Maya", ""].aloud == "\u{201C}Really?\u{201D} Maya" && [nil, "Maya", nil].aloud == "Maya" && [String]().aloud.isEmpty); #expect(["home by 1:18., Wet", "Really?, Sam", "Sam,, Maya", "Now.."].allSatisfy(Self.doubled) && !["8 p.m., $15", "Home by 5:10 p.m. Dry.", "Who's going? Maya."].contains(where: Self.doubled))
        var seen = 0
        // One that begins with a mark is only ever the end of another, like ", with your signed yes to it".
        for (english, spanish) in Self.spanish { for said in [english, spanish] where !said.contains("...") && !",:;".contains(said.prefix(1)) {
            let said = said.replacing(#/%\d?/#, with: "3"); seen += 1; #expect(!Self.doubled(said), "\(said)")
            for lines in [[said, "OpenStreetMap, Dec 21"], ["Lucky Fold", said], [said, said]] { #expect(!Self.doubled(lines.aloud), "\(lines.aloud)") }
        } }
        #expect(seen > 2000, "the scan is looking in the right place: \(seen)")
    }
    /// The same for what stands on a card and behind it, the way each is read out.
    @Test(arguments: Tongue.allCases) func norIsAnythingAboutAWalk(_ tongue: Tongue) {
        Tongue.$pretend.withValue(tongue) {
            let words = Words(calendar: cal, locale: Locale(identifier: tongue == .english ? "en_GB" : "es_ES")); var seen = 0
            func check(_ lines: [String?]) { seen += 1; #expect(!Self.doubled(lines.aloud), "\(lines.aloud)") }
            for (kind, name) in [(Want.Kind.food, "dumplings"), (.person, "Maya"), (.place, "live music")] { for way in Way.allCases { for rain in [0.0, 40, 90] { for isDark in [false, true] { for miss in [nil, .time(.now), .near("noodles", within: 25), .shut(.open, .now, next: nil)] as [Miss?] {
                var o = Outing(want: want(name, kind), spot: spot("Lucky Fold", 14), leave: at(14), hour: clear().hours[14]); o.hour?.rainPct = rain; o.dark = isDark; o.miss = miss; o.spot.way = way; o.card = o.kind.hasDoor ? deck([(o.spot, card([:]))]).card(o.spot, for: o.want) : nil
                check(words.facts(o, now: at(9))); check(["Lucky Fold"] + words.plan(o, now: at(9))); check([words.spoken(o), o.spot.name]); check([words.above(o)?.about]); check([words.far(o), words.hours(o, now: at(9))?.text, words.hours(o, now: at(9))?.source])
                for saying in words.sayings(o, now: at(9)) { check([saying.text, saying.source]) }
            } } } } }
            for (source, line) in [(Tip.Source.theirs, "Cardamom buns, $4.50."), (.encyclopedia, "Kite is a sculpture by Sam."), (.map, "There's a mural round the corner."), (.sightings, "A heron was here on Friday.")] { for menu in [nil, true] as [Bool?] {
                var tip = Tip(.art, "mural", line, from: source, asOf: at(9), until: at(23)); tip.menu = menu; check([words.line(tip), words.source(tip, now: at(9))]); check([words.found(tip), words.source(tip, now: at(9), inFull: true)]); check(words.glance(nil, [], [tip], at: outing(), now: at(9)).says)
            } }
            #expect(seen > 1000, "\(seen)")
        }
    }

    /// "Home by 5:10 p.m." and "Crumb & Co." have a full stop of their own, and a sentence that ends in one of those has no other. VoiceOver reads out a second one.
    @Test func oneFullStopIsEnough() {
        let places: [(Tongue, String)] = [(.english, "en_US"), (.english, "en_CA"), (.spanish, "es_US"), (.spanish, "es_MX")]
        for (tongue, place) in places { Tongue.$pretend.withValue(tongue) { stopsOnce(place) } }
        #expect(say("\("Crumb")...") == "Crumb...", "three are three")
    }
    private func stopsOnce(_ place: String) {
        let words = Words(calendar: cal, locale: Locale(identifier: place))
        func check(_ said: String?, _ what: String) { #expect(said?.contains("..") != true, "\(what): \(said ?? "")") }
        var o = Outing(want: want("dumplings"), spot: spot("Crumb & Co."), leave: at(12, 30), hour: clear().hours[12])
        for kind in [Want.Kind.food, .person, .place] { for way in [Way.foot, .bike] { o.want = want(kind == .place ? "live music" : "Maya", kind); o.spot.way = way; for day in [12, 11, 8] { for line in words.facts(o, now: at(9, 0, day: day)) { check(line, "facts") } } } }
        check(words.nudge(o, now: at(9)).body, "nudge"); check(words.arrival(o).body, "arrival"); check(Words.coming(o), "lock screen"); check(words.invitation(o, now: at(9)), "invitation"); check(words.known(nil, o.spot.name), "known"); for line in words.plan(o, now: at(9)) { check(line, "plan") }
        // So can what's on their menu, who plays there and when.
        for says in [["menu": ["all": [["name": "Dumplings by Mac & Co."]]]], ["menu": ["whole": true, "all": [["name": "Fried rice"]]]], open("11-13"), on(["name": "Jo & Co.", "starts": "2026-05-12T20:00"]), on(["name": "Jo & Co.", "starts": "2026-05-12", "allDay": true, "cents": 0])] as [[String: Any]] {
            for want in [want("dumplings at Joe's Co."), dumplings, want("live music", .place)] {
                var o = outing(leave: at(12, 30)); o.want = want; let deck = deck([(o.spot, card(says))]); o.card = deck.card(o.spot, for: want)
                if case .at(let shows) = deck.bill(o.spot, on: o.leave) { o.showing = shows.first } else if case .sometime(let show) = deck.bill(o.spot, on: o.leave) { o.showing = show }
                for line in words.facts(o, now: at(9)) + words.sayings(o, now: at(9)).flatMap({ [$0.text, $0.source ?? ""] }) { check(line, "says") }
            }
        }
        #expect(say("\("Crumb & Co.").") == "Crumb & Co." && say("Phone away. Riding to \("Crumb & Co.").").hasSuffix("Crumb & Co."))
        let whens: [Ask.When?] = [nil, .soon, .laterToday, .tonight, .tomorrow, .tomorrowMorning, .tomorrowAfternoon, .tomorrowFrom(780), .todayFrom(780), .now], hurdles: [Miss.Hurdle] = [.dark(at(13, 30)), .dark(nil), .busy(at(13)), .busyUntil(at(13)), .tooEarly(at(13)), .tooLate(at(21, 30)), .tooDark], others = [false, true]
        var misses: [Miss] = [.near("a slice at Joe's Co.", within: 25), .near(nil, within: 25), .other("a slice at Joe's Co."), .other(nil), .list(within: 25), .unlisted, .unfit(within: 25), .unsure, .never("a drink at Joe's Co."), .never(nil), .shut(.it("a drink at Joe's Co."), .tonight, next: nil), .quiet(.it("a drink at Joe's Co."), nil, next: nil), .shut(.open, .now, next: nil), .shut(.open, .tonight, next: at(20), isOther: true)]
        for isOther in others { misses.append(.far(within: 25, isOther: isOther)); for when in whens { misses.append(.time(when, isOther: isOther)) } }
        for reason in Taste.Reason.allCases { misses.append(.again(reason)) }
        for case let when? in whens { misses.append(.unknown(when)) }
        for hurdle in hurdles { misses.append(.now(hurdle)) }
        for what in ["a drink at Joe's Co.", nil] as [String?] { misses.append(.next(what, nil)); for hurdle in hurdles { misses.append(.next(what, hurdle)) } }
        for miss in misses {
            let all: [Miss] = [miss, .dark(miss), .beforeSunrise(miss), .late(at(20), miss), .early(at(8), miss), .dark(.late(at(20), miss))]
            for miss in all { o.miss = miss; check(words.above(o)?.about, "\(miss)") }
        }
    }

    /// What was saved and shown on receipts from before says "runner". Whoever reads it now has a helper, and the file stays as it was.
    @Test func anOldReceiptSaysHelper() throws {
        let (old, _) = try KeepTests.opened("next-ordered"), words = Words(calendar: cal), again = String(decoding: try JSONEncoder().encode(old), as: UTF8.self)
        #expect(old.receipt.contains { $0.to == "Your helper" } && again.contains("Your runner"), "what was saved stays as it was")
        for said in old.receipt.flatMap({ [$0.to, $0.sent] }) + old.errands.flatMap({ [words.did($0), words.why($0) ?? ""] }) { #expect(!said.localizedCaseInsensitiveContains("runner"), "\(said)") }
    }

    @Test func aWalkInSpanish() {
        inSpanish {
            let words = Words(calendar: cal, locale: Locale(identifier: "es_US"), degrees: .celsius), o = outing(company: "Maya")
            #expect(words.title(o) == "dumplings con Maya")
            #expect(words.facts(o, now: at(9))[0].hasPrefix("Quédate 20 minutos, en casa a la"))
            #expect(words.yes(o, now: at(9)).hasPrefix("Voy a las 12:30"))
            // Some systems write 1:30, some 01:30 and some 13:30.
            #expect(words.at(at(13, 30)).hasPrefix("a la ") || words.at(at(13, 30)) == "a las 13:30")
            #expect(words.month(at(9)) == "mayo")
            #expect(Shout.sweet.lines == ["¡GENIAL!"])
        }
    }
    @Test func typingInSpanishFindsTheSameThings() {
        #expect(Lookup.rules(for: want("limones, albahaca, pasta")).query != "grocery store")
        inSpanish {
            #expect(Lookup.rules(for: want("limones, albahaca, pasta")).query == "grocery store")
            #expect(Lookup.rules(for: want("un buen café")).query == "coffee")
            let unseen = Lookup.rules(for: want("un parque que no conozco", .place))
            #expect(unseen.query == "park" && unseen.newOnly)
            #expect(Lookup.rules(for: want("un atardecer", .place)).query == "park" && want("un atardecer", .place).isSunset)
            #expect(Purpose.of("limones") == .food)
            #expect(Want.starters.map { Lookup.rules(for: $0).query } == ["park", "coffee", "bookstore"])
        }
    }

    @Test func anIPadIsntCalledAPhone() {
        #expect(Words().device == "phone" && Words(isPad: true).device == "iPad"); inSpanish { #expect(Words().device == "teléfono" && Words(isPad: true).device == "iPad") }
    }
    @Test func temperatures() {
        #expect([20, 32, 45].map { Degrees.celsius.write(Double($0)) } == ["-7°", "0°", "7°"])
        #expect([75, 85, 95].map { Degrees.celsius.write(Double($0)) } == ["24°", "29°", "35°"])
        #expect(Degrees.fahrenheit.write(60.6) == "61°")
    }
    /// It's kept to know when iOS has changed it, and saves from before there was one still open.
    @Test func itRemembersWhatItLastSpoke() throws {
        var stall = offered(); #expect(try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(stall)).tongue == nil)
        stall.speak(.spanish); #expect(try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(stall)).tongue == .spanish)
        stall.forgetEverything(); #expect(stall.tongue == .spanish)
    }
}
