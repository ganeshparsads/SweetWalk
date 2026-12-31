import Foundation
import Testing
@testable import SweetWalkCore

private typealias Story = Sights.Story

struct StoriesTests {
    private func said(_ name: String, near place: Dot, _ named: String) throws -> [Tip] {
        let tips = try Sights.stories(fixture("encyclopedia/\(name).json"), near: place, named: named, now: at(9))
        expectPlain(tips)
        return tips
    }
    /// Whole answers, from the middle of Millennium Park and from the little bridge in Boston's Public Garden.
    @Test func realLandmarks() throws {
        let chicago = try said("millennium-park", near: Dot(41.8827, -87.6233), "Millennium Park"), boston = try said("public-garden", near: Dot(42.3541, -71.0697), "Boston Public Garden")
        #expect(chicago.map(\.line) == ["Cloud Gate is nicknamed The Bean because of its fabiform shape.", "Crown Fountain is an interactive public artwork and video sculpture."])
        #expect(chicago.map(\.thing) == ["Cloud Gate", "Crown Fountain"]); #expect(chicago.allSatisfy { $0.kind == .art && $0.source == .encyclopedia })
        #expect(boston.map(\.line) == [
            "Bagheera Fountain is a 1939 fountain by Lilian Swann Saarinen.", "Japanese Lantern is a 1587 lantern sculpture.", "Triton Babies Fountain is a fountain and sculpture by Anna Coleman Ladd.",
            "There's an equestrian statue of George Washington by Thomas Ball.", "Small Child Fountain is a fountain and sculpture by Mary E. Moore.",
        ], "nearest first, and nothing about the ball clubs, plaques and hotels around them")
    }

    /// Only what's right next to it, or the place itself wherever its middle is. The place itself can be a restaurant, and the one next door can't.
    @Test func thePlaceItselfOrRightNextToIt() throws {
        let page = #"{"title":"Lucky Fold (Chicago)","extract":"Lucky Fold is a restaurant in Chicago. It is known for its dumplings.","description":"Restaurant in Chicago","coordinates":[{"lat":41.8840,"lon":-87.6200}]}"#
        let fountain = #"{"title":"Fern Fountain","extract":"Fern Fountain is a 1920 bronze fountain in Chicago.","coordinates":[{"lat":41.8840,"lon":-87.6200}]}"#
        func said(_ page: String, from meters: Double, _ name: String) throws -> [String] {
            try Sights.stories(Data(#"{"batchcomplete":true,"query":{"pages":[\#(page)]}}"#.utf8), near: Dot(41.8840 + meters / 111_320, -87.6200), named: name, now: at(9)).map(\.line)
        }
        #expect(try said(fountain, from: 140, "Lucky Fold") == ["Fern Fountain is a 1920 bronze fountain."]); #expect(try said(fountain, from: 160, "Lucky Fold").isEmpty)
        #expect(try said(page, from: 400, "The Lucky Fold") == ["Lucky Fold is known for its dumplings."]); #expect(Story.key("Saint Fern's Caf\u{E9} (Chicago)") == Story.key("St. Fern's Cafe")); #expect(try said(page, from: 10, "Lucky Fold Annex").isEmpty); #expect(try said(page, from: 10, "").isEmpty)
    }
    @Test func theNearestComesFirstAndItsGoodForAMonth() throws {
        let pages = [("Far Fountain", 41.8850), ("Near Fountain", 41.8841)].map { #"{"title":"\#($0)","extract":"\#($0) is a bronze fountain in Chicago.","coordinates":[{"lat":\#($1),"lon":-87.62}]}"# }.joined(separator: ",")
        let tips = try Sights.stories(Data(#"{"query":{"pages":[\#(pages),{"title":"Half a page"}]}}"#.utf8), near: Dot(41.8840, -87.62), named: "Lucky Fold", now: at(9))
        #expect(tips.map(\.thing) == ["Near Fountain", "Far Fountain"], "and a page that can't be read is left out")
        #expect(Tip.best(tips, now: at(9), arrive: at(9, day: 10, month: 6)).map(\.thing) == ["Near Fountain"]); #expect(Tip.best(tips, now: at(9), arrive: at(9, day: 12, month: 6)).isEmpty)
    }
    /// With nothing near, it leaves out the whole list. An error, or something else altogether, isn't the same as nothing.
    @Test func nothingNearIsAnAnswerAndAnErrorIsnt() throws {
        #expect(try said("nothing", near: Dot(45.8918, -123.9615), "Cannon Beach").isEmpty)
        for broken in [#"{"error":{"code":"ratelimited","info":"You've exceeded your rate limit."}}"#, "{}", "[]", "", "<!DOCTYPE html>", #"{"query":{}}"#] {
            #expect(throws: (any Error).self, "\(broken)") { try Sights.stories(Data(broken.utf8), near: Dot(0, 0), named: "", now: at(9)) }
        }
    }
    @Test func itAsksAboutThePlaceAndNothingElse() throws {
        let url = Sights.storiesURL(near: Dot(41.882712, -87.623345)), parts = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)), asks = Dictionary(uniqueKeysWithValues: (parts.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        #expect(parts.scheme == "https" && parts.host == "en.wikipedia.org" && parts.path == "/w/api.php" && parts.user == nil && parts.port == nil)
        #expect(asks["ggscoord"] == "41.883|-87.623", "to about a hundred meters"); #expect(asks["colimit"] == "20", "without it, half of them come without a place")
        #expect(Set(asks.keys) == ["action", "format", "formatversion", "generator", "ggscoord", "ggsradius", "ggslimit", "prop", "exintro", "explaintext", "exsentences", "exlimit", "colimit"])
    }
}

struct LineTests {
    private struct Real: Decodable { var title, extract, description: String; var near, itself: String? }
    private static let real = try! JSONDecoder().decode([Real].self, from: fixture("encyclopedia/lines.json"))

    /// Real articles, and what there is to say about each: next to something else, and when it's the place itself. All of them were read next to the article.
    @Test func realArticles() {
        for page in Self.real {
            #expect(Story.best(page.title, page.extract, page.description)?.line == page.near, "\(page.title)")
            #expect(Story.best(page.title, page.extract, page.description, isThePlace: true)?.line == page.itself, "\(page.title)")
        }
        #expect(Self.real.filter { $0.near != nil }.count > 40 && Self.real.filter { $0.itself == nil }.count > 30)
    }
    /// It doesn't add a word. Everything in a line is in the article, apart from the few that hold it together.
    @Test func everyWordIsTheArticles() throws {
        for page in Self.real {
            guard let story = Story.best(page.title, page.extract, page.description, isThePlace: true) else { continue }
            let theirs = Set(Backed.words([page.title, page.extract, page.description].joined(separator: " "))).union(["there's", "is", "a", "an", "the", "artwork"])
            #expect(Set(Backed.words(story.line)).isSubset(of: theirs) && Backed.numbers(story.line).isSubset(of: Backed.numbers(page.extract + " " + page.description)), "\(story.line)")
            expectPlain([Tip(.story, story.thing, story.line, from: .encyclopedia, asOf: at(9), until: at(10))])
        }
    }

    private func line(_ text: String, _ title: String = "Fern Fountain", _ description: String = "") -> String? { Story.best(title, text, description)?.line }

    /// Whatever the words are, in whatever order, there's nothing to say or it's a plain line. It never stops the app.
    @Test func anyWordsAtAll() {
        var r = SplitMix(5), said = 0
        let odd = ["is", "is", "was", "a", "an", "the", "The", "one", "of", "by", "and", "It", "it", "known", "for", ",", ".", "(", ")", "...", ".,", "-", "'", "\u{2026}", "\u{2013}", "1893\u{2013}1894", "\u{0}", "\u{301}", "\u{1F986}", "oldest", "fountain", "Fern", "Fern,", "Fern.", "J.", "8", "\n"]
        for _ in 0..<3000 {
            let page = Self.real.randomElement(using: &r)!
            var words = page.extract.split(separator: " ").prefix(40).map(String.init), title = page.title, description = page.description.split(separator: " ").map(String.init)
            for _ in 0..<Int.random(in: 1...6, using: &r) {
                let i = Int.random(in: 0...words.count, using: &r)
                switch Int.random(in: 0..<5, using: &r) {
                case 0: words.insert(odd.randomElement(using: &r)!, at: i)
                case 1: words.removeSubrange(i..<min(words.count, i + 3))
                case 2: words.swapAt(Int.random(in: 0..<max(1, words.count), using: &r) % max(1, words.count), 0)
                case 3: description.insert(odd.randomElement(using: &r)!, at: Int.random(in: 0...description.count, using: &r))
                default: title = [title + " " + odd.randomElement(using: &r)!, String(title.dropFirst(3)), odd.randomElement(using: &r)!].randomElement(using: &r)!
                }
                if words.isEmpty { words = ["Fern"] }
            }
            guard let story = Story.best(title, words.joined(separator: " "), description.joined(separator: " "), isThePlace: Bool.random(using: &r)) else { continue }
            said += 1
            expectPlain([Tip(.story, story.thing, story.line, from: .encyclopedia, asOf: at(9), until: at(10))])
        }
        #expect(said > 300, "\(said) of them still said something")
    }
    @Test func aDamagedAnswerIsRefusedOrPlain() throws {
        let page = #"{"title":"Fern Fountain (Chicago)","extract":"Fern Fountain, also known as the Fern, is a bronze fountain in Chicago. It is known for its lanterns, beans and dumplings.","description":"Fountain by Ann Lee in Chicago","coordinates":[{"lat":41.8840,"lon":-87.6200}]}"#
        expectDamageIsSurvived([UInt8]("{\"batchcomplete\":true,\"query\":{\"pages\":[\(page)]}}".utf8)) { try Sights.stories($0, near: Dot(41.8840, -87.6200), named: "Lucky Fold", now: at(9)) }
        for spot in ["1e308", "-1e308", "1e400", "91", "null", #""41.88""#, "[]"] {
            let answer = Data("{\"query\":{\"pages\":[\(page.replacingOccurrences(of: "41.8840", with: spot))]}}".utf8)
            #expect(((try? Sights.stories(answer, near: Dot(41.8840, -87.6200), named: "", now: at(9))) ?? []).isEmpty, "\(spot)")
        }
    }

    /// If anything hints that it isn't there now, it isn't worth the walk.
    @Test(arguments: [
        "Fern Fountain was a bronze fountain in Chicago.", "Fern Fountain is a former bronze fountain in Chicago.", "Fern Fountain is a bronze fountain in Chicago. It was demolished in 2019.", "Fern Fountain is a bronze fountain in Chicago. It was removed for repairs.",
        "Fern Fountain is a bronze fountain in Chicago. It was displayed at Grant Park from April 2025 to October 2026.", "Fern Fountain is a bronze fountain currently undergoing disassembly in Chicago.", "Fern Fountain is a proposed bronze fountain in Chicago.",
        "Fern Fountain is a bronze fountain in Chicago. It has been in storage since 2020.", "Fern Fountain is a bronze fountain in Chicago. It has been moved to Milwaukee.", "Fern Fountain is a bronze fountain in Chicago. The fountain has been closed since 2024.",
    ]) func neverWhatsGone(_ text: String) { #expect(line(text) == nil); #expect(line("Fern Fountain is a bronze fountain in Chicago.") == "Fern Fountain is a bronze fountain.") }

    /// A line can stop early, but never so early that it stops being true, or being a sentence.
    @Test(arguments: [
        ("Fern House is a house in Chicago. It is one of the oldest houses in the Loop, and was built in 1840.", "Fern House is one of the oldest houses in the Loop."),
        ("Fern House is a house in Chicago. It is one of the oldest wooden houses in the northern part of the city and its closest suburbs.", nil),
        ("Fern Museum is a museum in Chicago. It is the oldest, largest and most visited museum of its kind in the northern part of the state.", nil), ("Fern Museum is a museum in Chicago. It is the oldest museum in the state.", "Fern Museum is the oldest museum in the state."),
        ("Fern Tower is a tower in Chicago. The tower is the second-tallest in the city and state.", nil), ("Fern Station is a park in Chicago. It is the southern end of the 5 train on weekends, and of the 4 train at all other times.", nil),
        ("Fern House is a house in Chicago. It is the oldest house in the United States that still has all of its original furniture.", nil), // Only the oldest of those that do.
        ("Fern House is a house in Chicago. It is the second-oldest house that was built within the first limits of the city.", nil), ("Fern Bridge is a cast iron bridge located in Chicago, crossing over the river.", "Fern Bridge is a cast iron bridge."),
        ("Fern Fountain is a fountain by Ann Lee, Bo Diaz, and the foundry Cass and Sons, installed in Chicago in 1920 for the fair.", nil), ("Fern Fountain is a fountain by Ann Lee and Bo Diaz, installed in Chicago.", "Fern Fountain is a fountain by Ann Lee and Bo Diaz."),
        ("Fern Garden is a garden in Chicago. It is named for the Alcazar in Seville, Spain; its design is patterned after it.", "Fern Garden is named for the Alcazar in Seville, Spain."),
        ("Fern Statue is a small wooden statue of the Madonna and Child now in Chicago.", "Fern Statue is a small wooden statue."),
        ("Fern Fountain is an 1893\u{2013}1894 granite fountain in Chicago.", nil), ("Fern Fountain is a granite 1893\u{2013}1894 fountain in Chicago.", "Fern Fountain is a granite fountain."), ("Fern Monument is a 16-foot (5 m) bronze monument in Chicago.", "Fern Monument is a 16-foot bronze monument."),
        ("Fern Fountain is a bronze fountain honoring the scholar Dr.", "Fern Fountain is a bronze fountain."), ("Fern Fountain is a fountain named after the scholar Dr.", nil),
    ] as [(String, String?)]) func whereItCanEnd(_ text: String, _ said: String?) { #expect(line(text, text.split(separator: " ").prefix(2).joined(separator: " ")) == said) }

    /// What it is can stop at "a cast iron bridge". A claim about it has to be all there, or stop after a name.
    @Test(arguments: [
        ("It is known for its role in the film Fern Street.", "Fern Bridge is known for its role in the film Fern Street."),
        ("It is known for its role in the longest and most expensive film ever made on the banks of the river.", nil), ("It is named for the street on which it stood until they built the present one in 1930.", nil),
        ("It was designed by Ann Lee in a style that was popular at the end of the nineteenth century.", "Fern Bridge was designed by Ann Lee."), ("It was designed by the Skidmore, Owings & Merrill architecture and engineering firm.", nil),
        ("It was designed by Ann Lee and finished in 1902, at the height of the fair.", "Fern Bridge was designed by Ann Lee and finished in 1902."),
        ("It was designed by the noted American architect, Bartholomew Fernsworth Leeuwenhoek-Smith the Younger.", nil), ("It was designed by the firm of Lee & Sons.", "Fern Bridge was designed by the firm of Lee & Sons."),
        ("It was designed by Ann Lee and finished at the height of the fair by a few of her most promising students.", nil), ("It depicts three women with lanterns, and stands on a base that was cast in the same foundry.", "Fern Bridge depicts three women with lanterns."),
    ] as [(String, String?)]) func aClaimIsWhole(_ next: String, _ said: String?) { #expect(line("Fern Bridge is a bridge in Chicago. " + next, "Fern Bridge") == said) }

    /// What the next sentences say counts only as long as they're still about it.
    @Test func itHasToBeAboutIt() {
        #expect(line("Fern Pavilion is a bandshell in Chicago. Named after Jay Fern, whose family is known for owning hotels, the pavilion opened in 2004.", "Fern Pavilion") == nil)
        #expect(line("Fern Bridge is a bridge in Chicago. The architect was born in Boston. It is known for its beans.", "Fern Bridge") == nil)
        #expect(line("Fern Museum is a museum in Chicago. The museum has a gallery in the Ann Lee House. It was designed by Bo Diaz.", "Fern Museum") == nil, "that's the house")
        #expect(line("Fern Museum is a museum in Chicago. The museum has a gallery in the back. It was designed by Bo Diaz.", "Fern Museum") == "Fern Museum was designed by Bo Diaz.")
        #expect(line("Fern Bridge is a bridge in Chicago. Completed in 1920, it is known for its lanterns.", "Fern Bridge") == "Fern Bridge is known for its lanterns.")
        #expect(line("Samuel Fern is an outdoor bronze sculpture depicting the inventor Samuel Fern, installed in Chicago.", "Samuel Fern (sculpture)") == nil, "nobody is a sculpture")
        #expect(line("A statue of Samuel Fern by Ann Lee is installed in Chicago.", "Statue of Samuel Fern") == "There's a statue of Samuel Fern by Ann Lee.")
        #expect(line("A statue of Samuel Fern by Ann Lee is installed in Chicago.", "Daniel Webster Park") == nil, "that's not what the article is about")
        #expect(line("Fern Park is nicknamed Fern Park. It is a park.", "Fern Park") == nil); #expect(line("St. Fern Church is a church in Chicago. The church is named for Saint Fern.", "St. Fern Church") == nil)
    }
    /// A sign for dumplings isn't the place.
    @Test(arguments: ["Fern Monument is a bronze monument to the victims of the fire.", "Fern Museum is a museum dedicated to the war.", "Fern Park is a 15-acre park in Chicago.", "Fern Museum is a museum owned by Ann Lee.", "Fern Tower is the 22nd-tallest tower in the city.", "Fern Tower is a tower in Chicago. It is the 19th tallest building in the city.", "Fern Tower is a 121.92 m tower in Chicago."])
    func neitherSadNorDull(_ text: String) { #expect(line(text, text.split(separator: " ").prefix(2).joined(separator: " ")).map { !$0.contains("victims") && !$0.contains("war") && !$0.contains("acre") && !$0.contains("owned") && !$0.contains("tallest") && !$0.contains(".9") } ?? true) }
}
