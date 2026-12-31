import Foundation
import Testing
@testable import SweetWalkCore

/// What every line has to be, whoever it came from.
func expectPlain(_ tips: [Tip], sourceLocation: SourceLocation = #_sourceLocation) {
    for tip in tips {
        #expect((1...Tip.longestLine).contains(tip.line.count) && (1...Tip.longestThing).contains(tip.thing.count), "\(tip.line)", sourceLocation: sourceLocation)
        #expect(tip.line.hasSuffix(".") && !tip.line.hasSuffix("..") && (tip.line.first!.isUppercase || tip.line.first!.isNumber), "\(tip.line)", sourceLocation: sourceLocation)
        #expect(!tip.line.contains { "\u{2014}\u{2013}!()[]\"\u{201C}\u{201D}\n".contains($0) } && !tip.line.contains("  "), "\(tip.line)", sourceLocation: sourceLocation)
        #expect(tip.line.range(of: #"\ba [aeio]|\ban (?!8|1[18])[^aeiouhAEIOUH]"#, options: .regularExpression) == nil || tip.line.contains("a one") || tip.line.contains("a eu"), "\(tip.line)", sourceLocation: sourceLocation)
        #expect(tip.line.lowercased().contains(tip.thing.lowercased()), "the line says what it's about: \(tip.line)", sourceLocation: sourceLocation)
        #expect(tip.until > tip.asOf, "\(tip.line)", sourceLocation: sourceLocation)
    }
    #expect(Set(tips.map(\.line)).count == tips.count, "nothing is said twice", sourceLocation: sourceLocation)
}

/// The same answer with a few of its bytes changed, repeated, moved or missing: every time it throws, or what it gives is plain. And it was damaged enough to try both.
func expectDamageIsSurvived(_ good: [UInt8], times: Int = 1500, sourceLocation: SourceLocation = #_sourceLocation, _ read: (Data) throws -> [Tip]) {
    var r = SplitMix(UInt64(good.count)), refused = 0
    for _ in 0..<times {
        var b = good
        for _ in 0..<Int.random(in: 1...3, using: &r) {
            let i = Int.random(in: 0..<b.count, using: &r)
            switch Int.random(in: 0..<8, using: &r) {
            case 0..<4: b[i] = Array("aZ0 9.,:;'\"\\{}[]()-\u{0}\u{7f}".utf8).randomElement(using: &r)!
            case 4: b.insert(contentsOf: Array(["\\n", "\\u0660", "\\u2013", ". ", ", ", " is ", " and ", "null", "e999"].randomElement(using: &r)!.utf8), at: i)
            case 5: b.insert(contentsOf: b[i..<min(b.count, i + 40)], at: Int.random(in: 0...b.count, using: &r))
            case 6: b.removeSubrange(i..<min(b.count, i + Int.random(in: 1...12, using: &r)))
            default: b[i] ^= 1 << UInt8.random(in: 0..<8, using: &r)
            }
        }
        if let tips = try? read(Data(b)) { expectPlain(tips, sourceLocation: sourceLocation) } else { refused += 1 }
    }
    #expect((times / 20...times * 19 / 20).contains(refused), "\(refused) of \(times) refused", sourceLocation: sourceLocation)
}

struct AroundTests {
    private let here = Dot(41.8800, -87.6200)
    private func thing(_ kind: String, _ name: String? = nil, north meters: Double = 50) -> Ground.Thing { .init(kind: kind, name: name, at: Dot(here.latitude + meters / 111_320, here.longitude)) }
    private func lines(_ things: Ground.Thing..., within: Double = 200) -> [String] { Sights.around(here, on: [Ground(things: things)], within: within, now: at(9)).map(\.line) }

    @Test func saysWhatANeighborWouldSay() {
        #expect(lines(thing("tennis"), thing("artwork", "Triad"), thing("artwork"), thing("fountain", "Buckingham Fountain"), thing("table_tennis"), thing("soccer", "Field 4")) == [
            "Buckingham Fountain is close by.", "There's an artwork called Triad close by.", "There's a ping-pong table close by.", "There's a soccer field close by.", "There's a tennis court close by.", "There's an artwork close by.",
        ], "what has a name comes first, and then what there's less of")
        #expect(Sights.around(here, on: [Ground(things: [thing("artwork", "Triad"), thing("chess")])], now: at(9)).map(\.thing) == ["Triad", "chess table"])
    }
    @Test func onlyWhatsClose() {
        #expect(lines(thing("chess", north: 199), thing("tennis", north: 201)) == ["There's a chess table close by."])
        #expect(lines(thing("chess", north: 199), within: 100).isEmpty)
        #expect(lines(thing("artwork", "Near", north: 10), thing("artwork", "Far", north: 150)).first == "There's an artwork called Near close by.")
        #expect(lines(thing("chess", north: 10), thing("chess", north: 90)).count == 1, "two of the same is still one thing to say")
    }
    @Test func nothingIsMadeOfWhatItDoesntKnow() { #expect(lines(thing("bench"), thing("toilets"), thing("")).isEmpty) }
    @Test func theMapIsGoodForAMonth() throws {
        let tip = try #require(Sights.around(here, on: [Ground(things: [thing("chess")])], now: at(9)).first)
        #expect(tip.source == .map && tip.kind == .play)
        #expect(tip.asOf == at(9, day: 5), "it's drawn again every week"); #expect(Tip.best([tip], now: at(9), arrive: at(9, day: 30)).count == 1); #expect(Tip.best([tip], now: at(9), arrive: at(9, day: 12, month: 7)).isEmpty)
    }

    /// People type these in by hand. All of them are from real squares.
    @Test(arguments: [
        ("Triad", "Triad"), ("Rosenberg Fountain (Hebe)", "Rosenberg Fountain"), ("THE VESSEL", "The Vessel"), ("Miro\u{2019}s Chicago", "Miro's Chicago"), ("La Grande Vitesse", "La Grande Vitesse"), ("BUS", "BUS"), ("Caf\u{E9} \u{201C}Hopper\u{201D}", "Caf\u{E9} Hopper"),
        ("150", nil), ("Untitled", nil), ("", nil), ("   ", nil), ("Alchemy\u{2014}Birds and Stone", nil), ("Lion \u{201C}in an attitude of defiance\u{201D} by Kemeys", nil), ("The Spirit of Progress and Industry Forever", nil),
        ("see example.com", nil), ("www.example.com", nil), ("Call 555-0142", nil), ("Call 312-555-0142", nil), ("\u{91CD}\u{6176}", nil), ("a\nb", nil), (nil, nil),
    ] as [(String?, String?)]) func onlyNamesFitToSayOutLoud(_ typed: String?, _ said: String?) { #expect(Sights.name(typed) == said) }

    @Test func realLandmarks() {
        func near(_ dot: Dot, _ square: Square) -> [String] { Sights.around(dot, on: [Real.ground(square)], now: at(9)).map(\.line) }
        #expect(near(Dot(41.8827, -87.6233), Real.grantPark).contains("There's an artwork called Cloud Gate close by."))
        #expect(near(Dot(41.8758, -87.6189), Real.grantPark).contains("Buckingham Fountain is close by."))
        #expect(near(Dot(40.77469, -73.97269), Real.centralPark).contains("Cherry Hill Fountain is close by."))
    }
    /// Every spot on a grid over four real squares.
    @Test func everyRealLineIsPlain() {
        var said = Set<String>()
        for square in [Real.grantPark, Real.centralPark, Real.west, Real.naperville] {
            for i in 0..<100 {
                let tips = Sights.around(Flat(x: square.corner.x + (Double(i % 10) + 0.5) / 10 * Square.side, y: square.corner.y + (Double(i / 10) + 0.5) / 10 * Square.side).dot, on: [Real.ground(square)], now: at(9))
                expectPlain(tips)
                #expect(Set(tips.map(\.id)).count == tips.count, "each thing once")
                said.formUnion(tips.map(\.line))
            }
        }
        #expect(said.count > 60, "\(said.count) different lines")
    }
}

struct SunTests {
    private let here = Dot(41.8800, -87.6200), chicago = calendar("America/Chicago")
    private func at(_ h: Int, _ m: Int) -> Date { chicago.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: h, minute: m))! }

    /// The almanac says 4:23 in Chicago on 22 December, and a clock there may say 16:23.
    @Test func sunsetOnlyIfYoudBeThereForIt() throws {
        let tip = try #require(Sights.sun(arrive: at(16, 10), stay: 1200, at: here, calendar: chicago))
        #expect(abs(tip.until.timeIntervalSince(at(16, 23))) < 120); #expect(tip.line == "The sun sets at \(Words(calendar: chicago).time(tip.until)), while you're there."); #expect(tip.thing == "sunset" && tip.kind == .view && tip.source == .sun)
        #expect(Sights.sun(arrive: at(16, 0), stay: 1200, at: here, calendar: chicago) == nil, "you'd have left"); #expect(Sights.sun(arrive: at(16, 25), stay: 1200, at: here, calendar: chicago) == nil, "you'd have missed it")
        #expect(Sights.sun(arrive: at(8, 0), stay: 1200, at: here, calendar: chicago) == nil, "sunrise is something else")
        #expect(Tip.best([tip], now: at(9, 0), arrive: at(16, 10)).count == 1); #expect(Tip.best([tip], now: at(9, 0), arrive: at(16, 25)).isEmpty)
    }
    @Test func noSunsetWhereTheSunStaysUp() {
        let june = chicago.date(from: DateComponents(year: 2026, month: 6, day: 21, hour: 12))!
        #expect(Sights.sun(arrive: june, stay: 86400, at: Dot(78.2232, 15.6267), calendar: chicago) == nil)
    }
}

struct ArticleTests {
    @Test(arguments: ["a heron", "an owl", "a European starling", "a ewe", "an umbrella", "a unicorn", "an uncommon loon", "an American robin", "a Utah juniper", "an iris", "a one-eyed cat", "an egret", "a yellow warbler", "an 11 foot tall statue", "an 18th-century fort", "an 1881 bronze", "an 8-story tower", "a 1920 fountain", "a 110-foot tower", "a 16-foot statue"]) func aOrAn(_ said: String) {
        #expect(String(said.split(separator: " ", maxSplits: 1)[1]).withArticle == said)
    }
}
