import Foundation
import Synchronization
import Testing
@testable import SweetWalkCore

/// Square, as far as a look hears of it: the restaurants around here, or one that takes for ever. It counts how often it's asked, and for what.
final class Sellers: Sendable {
    private let rows: [[String: any Sendable]], takes: Duration, answers: Bool, more: Bool, heard = Mutex<[SellerAsk]>([])
    var asks: [SellerAsk] { heard.withLock { $0 } }
    init(_ rows: [[String: any Sendable]], takes: Duration = .zero, answers: Bool = true, more: Bool = false) { self.rows = rows; self.takes = takes; self.answers = answers; self.more = more }
    func answer(_ ask: SellerAsk) async -> SellerNews? {
        heard.withLock { $0.append(ask) }
        if takes > .zero { try? await Task.sleep(for: takes) }
        return answers ? try! RunnerJSON.decoder.decode(SellerNews.self, from: CardTests.bytes(["sellers": rows, "more": more])) : nil
    }
    static func row(_ n: Int, _ names: [String], _ address: String, _ sells: [String] = ["dumplings"], shut: Bool = false) -> [String: any Sendable] {
        ["square": word(n), "names": names, "address": address, "sells": sells, "shut": shut]
    }
    static func word(_ n: Int) -> String { String(format: "mAdeUp_-test%04d", n) }
}

/// Real restaurants that take orders through Square: which place on the map they are, what's shown of them, and an order there. `shared/sellers.json` decides what's said about them, and the helper is held to the same file.
struct SellerTests {
    static var file: [String: Any] { try! JSONSerialization.jsonObject(with: Data(contentsOf: repo.appending(path: "shared/sellers.json"))) as! [String: Any] }
    private static func all(_ name: String) -> [[String: Any]] { file[name] as! [[String: Any]] }
    private static func bytes(_ json: Any) -> Data { CardTests.bytes(json) }
    private func sellers(_ rows: [[String: Any]]) throws -> [Seller] { try RunnerJSON.decoder.decode(SellerNews.self, from: Self.bytes(["sellers": rows])).all }
    let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))

    // MARK: What both sides agreed on

    @Test func everyAskIsWrittenTheWayBothSidesAgreed() throws {
        let asks = Self.all("asks"); #expect(asks.count == 4)
        for ask in asks { #expect(String(decoding: try RunnerJSON.encoder.encode(RunnerJSON.decoder.decode(RunnerAsk.self, from: Self.bytes(ask))), as: UTF8.self) == String(decoding: Self.bytes(ask), as: UTF8.self)) }
        #expect(try RunnerJSON.decoder.decode(RunnerAsk.self, from: Self.bytes(asks[0])) == .sellers(SellerAsk(day: .init("2026-12-27")!, area: Dot(45.5231, -122.6765).area)))
    }
    @Test func whatNobodyMaySayIsRefused() throws {
        let refused = Self.all("refused"); #expect(refused.count >= 11)
        for bad in refused { #expect(throws: (any Error).self, "\(bad["why"]!)") { try RunnerJSON.decoder.decode(RunnerAsk.self, from: Self.bytes(bad["ask"]!)) } }
    }
    @Test func theirAnswerIsRead() throws {
        let answers = Self.all("answers").map { try! RunnerJSON.decoder.decode(SellerNews.self, from: Self.bytes($0)) }; #expect(answers.map(\.all.count) == [4, 0, 0] && answers.map(\.isMore) == [false, true, false])
        let all = answers[0].all; #expect(all.map(\.names) == [["Lucky Fold"], ["Slow Pour"], ["Slow Pour"], ["The Old Hall", "Two Scoops"]] && all.map(\.isShut) == [false, false, true, false] && all[0].sells == [.dumplings, .noodles])
        #expect((Self.file["limits"] as! [String: Int])["sellers"] == Seller.most)
    }
    /// Somebody typed all of this into their till. A row with something else in it isn't one, and the others are read all the same.
    @Test func whatDoesntHoldUpIsLeftOut() throws {
        let good = Sellers.row(1, ["Lucky Fold"], "12 Elm St")
        for (why, bad) in ["no such word": ["square": "lucky fold"], "somewhere to write to": ["names": ["Lucky Fold luckyfold.example"]], "nowhere": ["address": "Elm St"], "no name": ["names": []], "three names": ["names": ["A Fold", "B Fold", "C Fold"]], "a page of text": ["address": "12 " + String(repeating: "Elm ", count: 40) + "St"], "a number": ["names": 7]] as [String: [String: Any]] {
            #expect(try sellers([(good as [String: Any]).merging(bad) { $1 }, Sellers.row(2, ["Slow Pour"], "40 Main St")]).map(\.names) == [["Slow Pour"]], "\(why)")
        }
        #expect(try sellers([Sellers.row(1, ["Lucky\n  Fold\u{200B}"], "12 Elm St")])[0].names == ["Lucky Fold"], "on one line, and with nothing in it that nobody sees")
        #expect(try sellers((0..<30).map { Sellers.row($0, ["Place \($0)"], "\($0 + 1) Elm St") }).count == 25)
        #expect(try sellers([Sellers.row(1, ["Lucky Fold"], "12 Elm St", ["dumplings", "a park", "park", "weapons"])])[0].sells == [.dumplings], "a kind that nobody knows, or nobody eats")
    }
    /// Its menu, today's hours and whether it takes orders come with the card, and are what Square says to the cent.
    @Test func aCardHasTodaysMenuAndHours() throws {
        let day = PlaceCard.Day("2026-12-27")!, answers = Self.all("cards").map { $0["answer"]! }
        let cards = try answers.map { try CardTests.cards($0, places: 2) }, fold = try #require(cards[0][0]), pour = try #require(cards[0][1])
        #expect(fold.takes == true && fold.carts == true && fold.menu?.by == .square && fold.menu?.all.map(\.name) == ["Pork dumplings", "Dan dan noodles", "Jasmine tea (Large)"] && fold.menu?.all.map(\.cents) == [950, 1300, 450] && fold.menu?.all.map(\.choose) == [nil, true, nil])
        func at(_ text: String) -> Date { PlaceCard.Time(text)!.moments(cal.timeZone).lowerBound }
        // Without hours of its own only that one day is known, and nobody says that it's shut tomorrow.
        let doors = try #require(fold.doors(cal.timeZone)); #expect(doors.at(at("2026-12-27T12:00")) == .open(until: at("2026-12-27T14:30")) && doors.at(at("2026-12-27T15:00")) == .shut && doors.at(at("2026-12-28T12:00")) == nil)
        // Their website says until four, and their till says until three today. Today the till goes first, and tomorrow the website is all there is.
        let theirs = try #require(pour.doors(cal.timeZone)); #expect(theirs.at(at("2026-12-27T15:10")) == .shut && theirs.at(at("2026-12-28T15:10")) == .open(until: at("2026-12-28T16:00")))
        #expect(pour.says(at("2026-12-27T12:00"), cal.timeZone) == .square && pour.says(at("2026-12-28T12:00"), cal.timeZone) == .site && pour.takes == nil && pour.menu?.by == .square)
        #expect(cards[1][0]?.doors(cal.timeZone)?.at(at("2026-12-27T12:00")) == .shut && cards[1][1]?.menu?.by == nil && cards[1][1]?.doors(cal.timeZone) == nil)
        // An order goes by the menu it's from. Without that one, or on another day's, there's nothing to take.
        #expect(try CardTests.card(["takes": true, "menu": ["all": [["name": "Soup", "cents": 700]]]])?.takes == nil && CardTests.card(["takes": true])?.takes == nil)
        // The word for its page is only about a place that takes orders, and nothing but a yes. A helper that says something nobody here has heard of is read all the same, which is what lets it say anything new.
        let menu: [String: Any] = ["by": "square", "all": [["name": "Soup", "cents": 700]]]; for (carts, takes) in [(true, false), (false, true), ("yes", true)] as [(Any, Bool)] { #expect(try CardTests.card(["carts": carts, "takes": takes, "menu": menu])?.carts == nil, "\(carts) \(takes)") }
        let more = try #require(try CardTests.card(["someday": ["a": 1], "takes": true, "menu": menu])); #expect(more.takes == true && more.carts == nil && more.menu?.all.count == 1)
        var next = PlaceCard(day: day.ahead(1)); next.hours = pour.hours; let renewed = fold.renewed(by: next); #expect(renewed.menu == nil && renewed.takes == nil && renewed.carts == nil && renewed.today == nil, "yesterday's menu is no menu")
        let later = fold.renewed(by: PlaceCard(day: day)); #expect(later.menu == fold.menu && later.takes == true && later.carts == true && later.today == fold.today, "and on the same day it still is")
    }
    @Test func hoursThatDontAddUpSayNothing() throws {
        for bad in [[["2026-12-27T21:00", "2026-12-27T11:00"]], [["2026-12-28T11:00", "2026-12-28T21:00"]], [["2026-12-27T11:00", "2026-12-27T21:00"], ["2026-12-27T20:00", "2026-12-27T22:00"]], [["2026-12-27T11:00"]], [["2026-12-27T11:00", "2026-12-29T01:00"]]] {
            #expect(try CardTests.card(["today": bad])?.today == nil, "\(bad)")
        }
        #expect(try CardTests.card(["today": [["2026-12-27T17:00", "2026-12-28T01:00"]]])?.today?.open.count == 1, "a bar is open past midnight")
        #expect(try CardTests.card(["hours": ["by": "square", "open": [["2026-12-27T11:00", "2026-12-27T21:00"]]]])?.hours == nil)
    }

    // MARK: Which place on the map it is

    private func isIt(_ names: [String], _ at: String, _ name: String, _ address: String?) throws -> Bool { try #require(sellers([Sellers.row(1, names, at)]).first).isSame(as: name, at: address) != nil }
    /// Each writes the same address its own way.
    @Test(arguments: [("12 Elm St", "12 Elm Street, Springfield, OR 97477"), ("12 W. Elm Street, Suite 2", "12 West Elm St, Springfield"), ("12 Elm St Ste 2", "12 Elm St"), ("12 Elm St #4", "12 Elm St, Unit 4, Springfield"), ("12-14 Elm St", "14 Elm St"), ("1201-03 Hill Ave", "1203 Hill Avenue"), ("12B Elm St", "12 Elm St"), ("12 1/2 Elm St", "12 Elm Street"),
                      ("7 Market Sq", "The Old Hall, 7 Market Square, Springfield"), ("20 E. 5th Street", "20 East Fifth St"), ("1120 N St", "1120 N Street, Springfield"), ("9 Saint Paul Blvd", "9 St. Paul Boulevard"), ("12 Elm St", "12 N Elm St"), ("40 Broadway", "40 Broadway Ave"), ("3 Peña Rd", "3 Pena Road")])
    func theSameAddressWrittenAnotherWay(square: String, map: String) throws { #expect(try isIt(["Lucky Fold"], square, "Lucky Fold", map)) }
    @Test(arguments: [("12 Elm St", "14 Elm St"), ("12 Elm St", "12 Oak St"), ("12 E Elm St", "12 W Elm St"), ("12 Elm St", "12 Elm Ave"), ("12 Elm St", "112 Elm St"), ("12-14 Elm St", "16 Elm St"), ("1120 N St", "1120 E St"), ("12 NE 5th Ave", "12 NW 5th Ave"), ("5 5th St", "5 6th St")])
    func anotherAddressIsAnotherPlace(square: String, map: String) throws { #expect(try !isIt(["Lucky Fold"], square, "Lucky Fold", map)) }
    @Test func theNameHasToBeTheSameToo() throws {
        for (names, map) in [(["Lucky Fold"], "Lucky Fold"), (["LUCKY FOLD LLC"], "The Lucky Fold Restaurant"), (["Fold Holdings Inc", "Lucky Fold"], "Lucky Fold"), (["Crumb & Sons"], "Crumb and Sons"), (["Crumb and Son's"], "Crumb & Sons"), (["E-Tang"], "Etang"), (["Café Alma"], "Alma"), (["Lucky Fold - Elm St"], "Lucky Fold"), (["Slow Pour"], "Slow Pour Coffee Roasters")] {
            #expect(try isIt(names, "12 Elm St", map, "12 Elm St"), "\(names) and \(map)")
        }
        for (names, map) in [(["Lucky Fold"], "Two Scoops"), (["The Cafe"], "The Restaurant"), (["Lucky Fold"], "Lucky Penny"), (["Slow Pour"], "Pour House")] { #expect(try !isIt(names, "12 Elm St", map, "12 Elm St"), "\(names) and \(map)") }
        #expect(try !isIt(["Lucky Fold"], "12 Elm St", "Lucky Fold", nil) && !isIt(["Lucky Fold"], "12 Elm St", "Lucky Fold", "Springfield, OR 97477"), "the map doesn't say where it is")
    }
    private func place(_ name: String, _ address: String?, _ n: Int = 0) -> Spot { Spot(name: name, latitude: 40.71 + Double(n) / 100, longitude: -74, minutes: 12, address: address) }
    /// By the name of each place on the map, the one at Square it is.
    private func joined(_ places: [(String, String?)], _ rows: [[String: Any]]) throws -> [String: String] {
        let spots = places.enumerated().map { place($1.0, $1.1, $0) }, its = Seller.among(spots, try sellers(rows))
        return Dictionary(spots.compactMap { spot in its[spot.key].map { ("\(spot.name), \(spot.address!)", $0) } }) { a, _ in a }
    }
    @Test func aChainsTwoBranchesAreTwoPlaces() throws {
        let rows = [Sellers.row(1, ["Slow Pour"], "40 W Main St Ste 2"), Sellers.row(2, ["Slow Pour"], "900 Hill Rd")]
        #expect(try joined([("Slow Pour", "900 Hill Road"), ("Slow Pour", "40 West Main Street"), ("Slow Pour", "5 Market Sq")], rows) == ["Slow Pour, 900 Hill Road": Sellers.word(2), "Slow Pour, 40 West Main Street": Sellers.word(1)], "and the third branch takes no orders")
    }
    /// A hall and everybody in it have one address. Only the name says which counter it is.
    @Test func aShopInsideAHallIsTheShop() throws {
        let hall = [("The Old Hall", "7 Market Sq"), ("Two Scoops", "7 Market Sq"), ("Slow Pour", "7 Market Sq")] as [(String, String?)]
        #expect(try joined(hall, [Sellers.row(1, ["Two Scoops"], "7 Market Sq"), Sellers.row(2, ["Slow Pour"], "7 Market Square")]) == ["Two Scoops, 7 Market Sq": Sellers.word(1), "Slow Pour, 7 Market Sq": Sellers.word(2)])
        // Its till goes by the hall's name as well as its own, and nobody says which is which. An order for one must never land at the other, so it's neither.
        #expect(try joined(hall, [Sellers.row(1, ["The Old Hall", "Two Scoops"], "7 Market Sq")]).isEmpty)
        #expect(try joined(Array(hall.dropFirst()), [Sellers.row(1, ["The Old Hall", "Two Scoops"], "7 Market Sq")]) == ["Two Scoops, 7 Market Sq": Sellers.word(1)], "with only the shop on the map it's the shop")
        #expect(try joined([hall[0]], [Sellers.row(1, ["The Old Hall", "Two Scoops"], "7 Market Sq"), Sellers.row(2, ["The Old Hall", "Slow Pour"], "7 Market Sq")]).isEmpty, "two counters are not the hall")
        // The whole name counts for more than a part of it.
        #expect(try joined([("Lucky Fold", "12 Elm St"), ("Lucky Fold Bakery", "12 Elm St")], [Sellers.row(1, ["Lucky Fold"], "12 Elm St"), Sellers.row(2, ["Lucky Fold Bakery"], "12 Elm St")]) == ["Lucky Fold, 12 Elm St": Sellers.word(1), "Lucky Fold Bakery, 12 Elm St": Sellers.word(2)])
    }
    @Test func oneThatMovedIsntWhereItWas() throws {
        #expect(try joined([("Lucky Fold", "80 Oak Ave")], [Sellers.row(1, ["Lucky Fold"], "12 Elm St")]).isEmpty, "whoever ordered there would find the door shut")
        #expect(try joined([("Heron Books", "12 Elm St")], [Sellers.row(1, ["Lucky Fold"], "12 Elm St")]).isEmpty, "and somebody else is in there now")
    }

    // MARK: Looking

    private static var sold: [String: Any] { ["today": [["2026-05-12T08:00", "2026-05-12T22:00"]], "menu": ["by": "square", "whole": true, "all": [["name": "Pork dumplings", "in": "Dumplings", "cents": 950]]], "takes": true] }
    /// It's on the map, and what they type doesn't find it. Its name and its address do.
    private static func town(_ more: [Town.Shop] = [], at address: String = "12 Elm Street") -> Town { Town([.init(search: "Lucky Fold, 12 Elm St", name: "Lucky Fold", minutes: 14, address: address)] + more) }
    private static let fold = Sellers.row(1, ["Lucky Fold"], "12 Elm St")

    /// The dumplings are at a place the map doesn't come up with, and it's shown with the way there as the map has it and with what Square sells.
    @Test func oneThatOnlySquareNamedComesUpWithItsMenu() async throws {
        let square = Sellers([Self.fold]), helper = Helper(["Lucky Fold": Self.sold]), around = Around(town: Self.town(), helper: helper, square: square); var s = somebody(); let asked = await s.ask(.want(dumplings), around)
        let o = try #require(s.current); #expect(o.spot.name == "Lucky Fold" && o.minutes == 14 && o.spot.square == Sellers.word(1) && o.sale == Sale(square: Sellers.word(1), dish: "Pork dumplings"))
        #expect(words.says(o, now: at(9)) == nil && words.sayings(o, now: at(9)).map(\.source) == ["Square, today"])
        #expect(square.asks == [SellerAsk(day: .init("2026-05-12")!, area: "40.71,-74.01")] && helper.asks.flatMap(\.places).map(\.square) == [Sellers.word(1)], "about where they are, and not a word about what they'd like")
        #expect(asked <= Look.most)
    }
    /// The map doesn't have it at that address any more, or has never heard of it.
    @Test func oneThatTheMapDoesntKnowIsntShown() async {
        for town in [Self.town(at: "80 Oak Ave"), Town([.init(search: "Lucky Fold, 12 Elm St", name: "Elm Street Noodles", minutes: 5, address: "12 Elm St")]), Town([Town.Shop]())] {
            var s = somebody(); await s.ask(.want(dumplings), Around(town: town, helper: Helper(["Lucky Fold": Self.sold]), square: Sellers([Self.fold]))); #expect(s.current == nil, "\(String(describing: s.current?.spot))")
            #expect(!town.questions.contains { $0.hasPrefix("40.") }, "nobody asks how long it takes to get to another place")
        }
    }
    /// Found both ways, it's there once, and it takes orders.
    @Test func onePlaceIsntThereTwice() async throws {
        let around = Around(town: Self.town([.init(search: "dumplings", name: "Lucky Fold", minutes: 14, address: "12 Elm Street")]), helper: Helper(["Lucky Fold": Self.sold]), square: Sellers([Self.fold]))
        for seed in 0..<10 as Range<UInt64> {
            var s = somebody(); await s.ask(.want(dumplings), around, seed: seed); let all = [try #require(s.current)] + s.others
            #expect(all.count { $0.spot.name == "Lucky Fold" && $0.company == nil && $0.leave == all[0].leave } == 1 && all.allSatisfy { $0.spot.square == Sellers.word(1) && $0.card?.takes == true })
        }
    }
    /// What isn't for today, or isn't what they're after, costs the map no question.
    @Test func onlyWhatTheyreAfterIsLookedFor() async {
        func named(_ row: [String: any Sendable], _ want: Want = dumplings, _ when: Ask.When = .soon) async -> Bool { let town = Self.town(); var s = somebody([want]); await s.ask(.want(want), Around(town: town, square: Sellers([row]))); return town.questions.contains { $0.hasPrefix("Lucky Fold, 12 Elm St") } }
        #expect(await named(Self.fold)); #expect(await !named(Sellers.row(1, ["Lucky Fold"], "12 Elm St", shut: true))); #expect(await !named(Sellers.row(1, ["Lucky Fold"], "12 Elm St", ["coffee"])))
        #expect(await named(Self.fold, want("something to eat")), "anybody with a meal will do for that"); #expect(await !named(Sellers.row(1, ["Lucky Fold"], "12 Elm St", ["ice cream"]), want("something to eat")))
        // A park has no menu, so Square never hears of it.
        let square = Sellers([Self.fold]); var s = somebody([want("a park", .place)]); await s.ask(.want(want("a park", .place)), Around(town: Town([("park", "Heron Park", 9)]), square: square)); #expect(square.asks.isEmpty && s.current?.spot.name == "Heron Park")
    }
    /// With a list of things and either way of getting there, the whole look still keeps to its questions, and there's enough left to look further.
    @Test func theQuestionsStayWithinTheLimit() async {
        let rows = (1...25).map { Sellers.row($0, ["Fold \($0)"], "\($0) Elm St", ["dumplings", "noodles", "curry", "pizza"]) }, list = ["dumplings", "noodles", "curry", "pizza"].map { want($0) }
        for way in [Rules().pay, .either] {
            let town = Town((1...25).map { .init(search: "Fold \($0), \($0) Elm St", name: "Fold \($0)", minutes: 5 + $0 % 9, address: "\($0) Elm St") }), far = Town([Town.Shop]())
            for some in [town, far] {
                var s = somebody(list) { $0.rules.pay = way }; let asked = await s.ask(nil, Around(town: some, square: Sellers(rows))); #expect(asked <= Look.most - Look.forecast - Look.streets, "\(asked)")
                // The number itself, not `Look.named`: whoever raises it has to say so here too.
                #expect(some.questions.count { $0.contains("Elm St") } <= 2, "\(some.questions)")
            }
            #expect(Kind.mostLiked.allSatisfy { kind in far.questions.contains { $0.hasPrefix("\(kind.standIn!.lookup.query), ") } }, "everything most people like was still looked for")
        }
    }
    /// Nobody at the other end costs nothing: what goes up is what would have gone up without it, and it isn't asked again right away.
    @Test func aSilentOneCostsNothing() async throws {
        let shops = [Town.Shop(search: "dumplings", name: "Lucky Fold", minutes: 14, address: "12 Elm Street"), .init(search: "dumplings", name: "Corner Market", minutes: 12, address: "3 Hill Rd")]
        for seed in 0..<5 as Range<UInt64> {
            let square = Sellers([Self.fold], answers: false), cards = Cards(); var s = somebody(), plain = somebody(); let asked = await s.ask(.want(dumplings), Around(town: Town(shops), cards: cards, square: square), seed: seed), before = await plain.ask(.want(dumplings), Around(town: Town(shops)), seed: seed)
            #expect(s.current?.spot == plain.current?.spot && s.current != nil && asked == before)
            await s.ask(.want(dumplings), Around(town: Town(shops), cards: cards, square: square), seed: seed); #expect(square.asks.count == 1, "it's left alone for a minute")
        }
    }
    /// One that hangs does so for an hour, so ending at all is the proof. What it says later is there for whoever looks next.
    @Test(.timeLimit(.minutes(5))) func nobodyWaitsForASlowOne() async {
        let slow = Around(town: Town([("dumplings", "Corner Market", 12)]), square: Sellers([Self.fold], takes: .seconds(3600)), glimpse: .milliseconds(50)), s = await within(.seconds(240)) { var s = somebody(); await s.ask(.want(dumplings), slow); return s }
        #expect(s?.current?.spot.name == "Corner Market"); #expect(Look.glimpse == .seconds(0.5), "that's what the app has")
        let cards = Cards(), about = SellerAsk(day: .init("2026-05-12")!, area: "40.71,-74.01"), late = Sellers([Self.fold]), (isTime, clock) = AsyncStream.makeStream(of: Void.self)
        #expect(await cards.sellers(about, at: at(9), within: .milliseconds(50)) { for await _ in isTime { break }; return await late.answer($0) }.isEmpty, "it says nothing until it's told to, however slow this computer is"); clock.yield()
        #expect(await cards.sellers(about, at: at(9), within: .seconds(600)) { await late.answer($0) }.count == 1 && late.asks.count == 1, "one ask, and both hear it")
    }
    /// The list is good for an hour, and what Square hadn't finished saying only for a moment.
    @Test func theListIsKept() async {
        let about = SellerAsk(day: .init("2026-05-12")!, area: "40.71,-74.01")
        for (more, then, asks) in [(false, at(9, 59), 1), (false, at(10, 1), 2), (true, at(9, 1), 2)] {
            let cards = Cards(), square = Sellers([Self.fold], more: more); for now in [at(9), then] { #expect(await cards.sellers(about, at: now, within: .seconds(600)) { await square.answer($0) }.count == 1) }
            #expect(square.asks.count == asks, "\(more), \(then)")
        }
    }
    /// What was read of a place before anybody knew that it's at Square has no menu from there, so that's asked for.
    @Test func aCardFromBeforeItWasKnownIsReadAgain() async {
        let cards = Cards(), helper = Helper(["Lucky Fold": Self.sold]), plain = place("Lucky Fold", "12 Elm St"); var known = plain; known.square = Sellers.word(1)
        for spot in [plain, known, known] { await cards.read([spot], Allowance(2), at: at(9), cal.timeZone, until: .now + .seconds(600)) { await helper.answer($0) } }
        #expect(helper.asks.map { $0.places[0].square } == [nil, Sellers.word(1)] && cards.known([known], at(9)).count == 1)
    }

    // MARK: Which one goes up

    private func plan(_ name: String, _ minutes: Int, takes: Bool, choose: Bool? = nil) -> Outing {
        var card = PlaceCard(day: .init("2026-05-12")!); card.hours = .init(by: .site, open: [PlaceCard.Time("2026-05-12T08:00")!..<PlaceCard.Time("2026-05-12T22:00")!])
        card.menu = .init(isWhole: false, all: [.init(name: "Pork dumplings", cents: 950, choose: choose)], by: takes ? .square : nil); card.takes = takes ? true : nil
        var o = Outing(want: dumplings, spot: Spot(name: name, latitude: 40.71, longitude: -74, minutes: minutes, address: "12 Elm St"), leave: at(12, 30), hour: clear().hours[12]); o.spot.square = takes ? Sellers.word(1) : nil; o.card = card; return o
    }
    private func leads(_ options: [Outing]) -> [String] { (0..<60 as Range<UInt64>).map { seed in var r = SplitMix(seed); return Planner.choose(from: options, taste: Taste(), been: [], last: nil, calendar: cal, using: &r)!.spot.name } }
    /// Where nothing else tells two places apart, it's the one the helper can do something at.
    @Test func whereAllElseIsAsGoodTheOneThatTakesOrdersLeads() {
        #expect(Set(leads([plan("Corner Market", 13, takes: false), plan("Lucky Fold", 14, takes: true)])) == ["Lucky Fold"])
        #expect(Set(leads([plan("Corner Market", 13, takes: false), plan("Lucky Fold", 14, takes: false)])) == ["Lucky Fold", "Corner Market"])
        // One where something has to be chosen first can't be had with a tap, so it's a place like any other.
        #expect(Set(leads([plan("Corner Market", 13, takes: false), plan("Lucky Fold", 14, takes: true, choose: true)])) == ["Lucky Fold", "Corner Market"])
    }
    /// And it never takes the place of one that's better: whatever leads by however little still does.
    @Test func itNeverBeatsABetterOne() {
        let near = plan("Corner Market", 13, takes: false), with = leads([near, plan("Lucky Fold", 24, takes: true)]), without = leads([near, plan("Lucky Fold", 24, takes: false)])
        #expect(with == without && Set(with).count == 2, "\(with)")
    }

    // MARK: An order there

    /// A plan to go to a real restaurant, at the moment the helper has said what it costs.
    static func offer(site: String? = nil, takes: Bool = true, choose: Bool? = nil, sky: Bool = true) -> Stall {
        var s = Stall(now: at(9), secret: secret), r = SplitMix(3); s.rules.week = 1500; s.answerJoys(now: at(9)); s.add(dumplings); s.look(now: at(9), calendar: cal)
        var o = SellerTests().plan("Lucky Fold", 14, takes: takes, choose: choose); o.spot.site = site; o.outlook = .init(asked: at(9), mayOrder: sky)
        s.found(.success([o]), now: at(9), calendar: cal, using: &r); s.sendRunner(); return s
    }
    static func tell(_ s: inout Stall, _ order: RunnerNews.Order.State, cents: Int = 950, number: String? = nil) {
        guard let ask = s.toSay else { Issue.record("nothing was said"); return }
        let trip: UUID? = switch ask { case .go(let trip): trip.trip; case .news(let id), .off(let id), .stop(let id): id; default: nil }
        guard let trip else { Issue.record("\(ask)"); return }
        s.hear(RunnerNews(trip: trip, state: .back, order: .init(state: order, items: ["Pork dumplings"], cents: cents, ready: number == nil ? nil : at(12, 44), number: number, pay: true)), to: ask, now: at(12, 30), calendar: cal)
    }
    /// The page such an order has there, by its shape. This one is nobody's.
    static let page = "https://cash.app/$luckyfold/checkout/EXAMPLE_-EXAMPLE0123456789abcdef"
    static func planned() -> Stall { var s = offer(); tell(&s, .none); s.yes(now: at(9), calendar: cal); return s }
    static func agreed() -> Stall { var s = planned(); s.haveItReady(); tell(&s, .waiting); return s }
    static func left() -> Stall { var s = agreed(); s.setOff(now: at(12, 30)); tell(&s, .unpaid); return s }
    static func said(_ state: RunnerPay.State, _ s: Stall, link: String? = page) -> RunnerPay { RunnerPay(trip: s.run!.id, state: state, cents: 950, until: state == .unpaid ? at(12, 40) : nil, link: state == .unpaid ? link : nil, number: "4207", ready: at(12, 44)) }
    /// The page is there to pay on. And then they've opened it.
    static func unpaid() -> Stall { var s = left(); s.hear(said(.unpaid, s)); return s }
    static func opened() -> Stall { var s = unpaid(); s.opens(s.run!.checkout(now: at(12, 31))!); return s }
    private let now = at(12, 31)

    /// The yes names exactly this place, this thing and this price. What goes out with it is what's on its menu, and the helper looks the price up again.
    @Test func theYesIsToExactlyThat() throws {
        var s = Self.offer(); guard case .go(let look)? = s.toSay else { Issue.record("nothing went out"); return }
        #expect(look.place.square == Sellers.word(1) && look.place.dish == "Pork dumplings" && look.place.site == nil && look.yes == nil && look.items.isEmpty, "without a website of its own it goes there all the same")
        Self.tell(&s, .none); s.yes(now: at(9), calendar: cal); let deal = try #require(s.deal); #expect(deal.shop == "square:\(Sellers.word(1))" && deal.items == ["Pork dumplings"] && deal.cents == 950)
        s.haveItReady(deal, pens: FakePens(), now: at(9)); guard case .go(let order)? = s.toSay else { Issue.record("no order"); return }
        #expect(order.yes?.deal == deal && order.items == ["Pork dumplings"] && order.place.square == Sellers.word(1) && order.place.dish == "Pork dumplings")
        // The helper took the yes, and nothing goes in before they've left.
        Self.tell(&s, .waiting); #expect(s.toSay == nil); s.setOff(now: at(12, 30)); #expect(s.toSay == .off(deal.trip))
    }
    /// The helper that's live may be older than the word for this page, and it takes nothing it doesn't know. Its card doesn't have the word either. So there the app says what it always said, to the letter, and where the card has it, it says that it knows the page: before the yes, with it, and nowhere else.
    @Test func itSaysThatItKnowsThePageOnlyWhereItWasAsked() throws {
        func says(_ ask: RunnerAsk?) throws -> [String: Any] { let ask = try #require(ask); return try #require(JSONSerialization.jsonObject(with: RunnerJSON.encoder.encode(ask)) as? [String: Any]) }
        for asks in [false, true] {
            var s = Self.offer(), o = s.current!; o.card?.carts = asks ? true : nil; s.phase = .offer(o); s.sendRunner(); #expect(s.run?.sale == Sale(square: Sellers.word(1), dish: "Pork dumplings", carts: asks ? true : nil))
            let always: Set = ["v", "do", "trip", "want", "items", "place", "leave", "minutes", "pays"], more: Set = asks ? ["carts"] : [], look = try says(s.toSay); #expect(Set(look.keys) == always.union(more) && look["carts"] as? Bool == (asks ? true : nil) && Set((look["place"] as! [String: Any]).keys) == ["name", "area", "square", "dish"])
            Self.tell(&s, .none); s.yes(now: at(9), calendar: cal); s.haveItReady(try #require(s.deal), pens: FakePens(), now: at(9)); #expect(try Set(says(s.toSay).keys) == always.union(more).union(["yes"])); s = try PayTests.reopened(s); #expect(try says(s.toSay)["carts"] as? Bool == (asks ? true : nil), "and after it was closed in between")
            Self.tell(&s, .waiting); s.setOff(now: at(12, 30)); #expect(try Set(says(s.toSay).keys) == ["v", "do", "trip", "pays"])
        }
    }
    /// A new price is a new question, at a restaurant as at any shop.
    @Test func anotherPriceTakesAnotherYes() throws {
        var s = Self.agreed(); s.setOff(now: at(12, 30)); Self.tell(&s, .changed, cents: 1050); let board = words.trouble(.changed, s.run!)
        #expect(s.run?.snag(isSilent: false) == .changed && board.text == "You said yes to $9.50, so nothing was ordered." && board.note == "Pork dumplings, now $10.50. Tax and fees are added on Square's page." && s.deal?.cents == 1050 && s.deal?.shop == "square:\(Sellers.word(1))")
    }
    /// Where nobody takes orders, where something has to be chosen, and where it has no price, there's the way there and nothing to say yes to.
    @Test func withoutASaleNothingIsAskedFor() {
        for s in [Self.offer(takes: false), Self.offer(choose: true)] { #expect(s.current?.sale == nil && s.run == nil && s.toSay == nil && s.deal == nil) }
        // With a website the helper reads that, as anywhere else, and never hears of Square.
        let s = Self.offer(site: "https://luckyfold.example/", takes: false); guard case .go(let trip)? = s.toSay else { Issue.record("it reads their website"); return }; #expect(trip.place.square == nil && trip.place.dish == nil && s.run?.sale == nil)
    }
    /// What they sell can be known after the helper has gone, or have sold out since. Before a yes it goes by what's true now, and after one by what they said yes to.
    @Test func itGoesByWhatIsSoldNow() throws {
        var s = Self.offer(site: "https://luckyfold.example/", takes: false); Self.tell(&s, .none, cents: 0); let id = try #require(s.run?.id)
        let its = Self.offer().current!; var o = s.current!; o.card = its.card; o.spot.square = its.spot.square; s.phase = .offer(o); s.sendRunner(); guard case .go(let trip)? = s.toSay else { Issue.record("it goes again"); return }
        #expect(trip.trip == id && trip.place.dish == "Pork dumplings" && s.run?.sale != nil); Self.tell(&s, .none); s.yes(now: at(9), calendar: cal); var asked = s; asked.haveItReady()
        for wants in [false, true] { var t = wants ? asked : s, o = t.current!; o.card?.menu = nil; t.phase = t.phase.with(o); t.sendRunner(); #expect((t.run?.sale != nil) == wants && (t.deal == nil), "\(wants)") }
    }
    /// In practice there's nothing real, whatever the card says.
    @Test func practiceNeverGoesToARealOne() { let o = Self.offer().current!; #expect(o.sale != nil && Run(o, most: 5000, isPractice: true).sale == nil && Run(o, most: 5000).sale != nil) }

    // MARK: Their page to pay on

    @Test func onlyAPageWeKnowIsOpened() throws {
        let links = Self.file["links"] as! [String: [String]]; #expect(Self.file["hosts"] as? [String] == Checkout.theirs)
        for link in links["good"]! { let page = try #require(Checkout(theirs: link)); #expect(page.url.absoluteString == link && !page.isTest) }
        for link in links["refused"]! + ["https://sandbox.square.link/u/EXAMPLE", "https://cash.app//$somebody", "https://cash.app/./$somebody", "https://cash.app/order/../$somebody", Self.page + "\n", " " + Self.page, Self.page.replacingOccurrences(of: "ky", with: "\u{212A}y"), Self.page.replacingOccurrences(of: "u", with: "\u{FC}")] { #expect(Checkout(theirs: link) == nil, "\(link)") }
        #expect(links["refused"]!.count > 40 && Checkout(Self.page) == nil, "the shop to practice at has no page there")
        // And only for this order: at its price, for this trip, while there's time.
        var s = Self.left(); for change in [{ $0.cents = 1250 }, { $0.link = Self.page.replacingOccurrences(of: "cash.app", with: "elsewhere.example") }, { $0.link = "https://sandbox.square.link/u/EXAMPLE" }, { $0.until = at(12, 30) }, { $0.until = nil }] as [(inout RunnerPay) -> Void] {
            var pay = Self.said(.unpaid, s); change(&pay); s.hear(pay); #expect(s.run?.checkout(now: now) == nil)
        }
        var other = Self.said(.unpaid, s); other.trip = UUID(); let was = s; s.hear(other); #expect(s == was)
        s.hear(Self.said(.unpaid, s)); #expect(s.run?.checkout(now: now)?.url.absoluteString == Self.page && s.run?.due(now: now) == .unpaid && s.run?.checkout(now: at(12, 40)) == nil)
    }
    /// Nobody but them knows what they did there, so they're asked, however they come back. A yes is between them and the restaurant from then on.
    @Test func onlyTheyKnowWhetherTheyPaid() throws {
        let s = try PayTests.reopened(Self.opened()), page = try #require(s.current?.unsaid?.page); #expect(page.isCheckout && words.asking(page, s.current!) == .init(lines: ["DID YOU", "ORDER?"], spoken: "Did you order?", text: "We can't see whether you paid, so tell us.", note: nil))
        var yes = s; yes.tells(.order, true); let o = try #require(yes.current); #expect(o.did(.order) != nil && yes.run?.isWanted == false && yes.run?.due(now: now) == nil && yes.toSay == nil && yes.deal == nil && yes.run?.mayBeOrdered == false)
        #expect(words.seats(yes) == [.init(heading: "Pick up your order", text: "Dumplings, ordered on their site.")] && words.dropping(o.done[0], o).text == "You ordered from Lucky Fold, so only they can cancel it. Check there before you drop the plan.")
        var no = s; no.tells(.order, false); #expect(no.current?.done.isEmpty == true && no.current?.unsaid == nil && no.run?.due(now: now) == nil && no.toSay == nil && words.order(no) == nil)
        // Without a word about it the page can be opened again until its time is up, and then nobody says that nothing was bought.
        var none = s; none.tells(.order, nil); #expect(none.run?.due(now: now) == .unpaid && none.run?.checkout(now: now) != nil && none.run?.due(now: at(12, 40)) == .theirs); none.goOn(after: .theirs); #expect(none.run?.due(now: at(12, 41)) == nil)
    }
    /// With a website of its own that's where the plan leads from then on. Whoever has the link to pay could open their order.
    @Test func thePageIsForgottenOnceTheyveSaid() throws {
        var s = Self.opened(); var o = s.current!; o.spot.site = "luckyfold.example"; s.phase = s.phase.with(o); func file(_ s: Stall) -> String { String(decoding: try! JSONEncoder().encode(s), as: UTF8.self) }
        #expect(file(s).contains("cash.app")); for did in [true, false] { var t = s; t.tells(.order, did); #expect(!file(t).contains("cash.app") && t.current?.did(.order)?.url.host() == (did ? "luckyfold.example" : nil)) }
    }
    /// Without the page nobody can have paid, and with it nobody here knows. Whatever anybody claims beyond that isn't believed.
    @Test(arguments: RunnerPay.State.allCases) func nothingMoreIsBelievedThanCanBeKnown(_ state: RunnerPay.State) throws {
        var before = Self.unpaid(); before.hear(Self.said(state, before)); var after = Self.opened(); after.tells(.order, nil); after.hear(Self.said(state, after)); before = try PayTests.reopened(before); after = try PayTests.reopened(after)
        let due: RunnerPay.State = switch state { case .asking: .asking; case .unpaid: .unpaid; case .refused, .nothing: .refused; case .off: .off; default: .late }
        #expect(before.run?.due(now: now) == due && after.run?.due(now: now) == (state == .unpaid ? .unpaid : .theirs) && before.run?.news?.order.number == nil && after.run?.news?.order.number == nil && before.run?.order != .placed && after.run?.order != .placed)
        #expect(after.toSay == nil && (before.toSay != nil) == (state == .asking), "there's nobody to ask")
    }
    /// The helper read a stranger's page, so it isn't believed either when it says that something was sold.
    @Test func theHelperCantSayThatItsBought() {
        for state in [RunnerNews.Order.State.placed, .cancelled, .unsure] {
            var s = Self.agreed(); s.setOff(now: at(12, 30)); Self.tell(&s, state, number: "D42"); let run = s.run!
            #expect(run.order == .unsure && run.news?.order.number == nil && run.news?.order.ready == nil && words.pickUp(run) == nil && words.inPocket(run) == nil && s.toSay == .pay(run.id), "\(state)")
        }
    }
    /// Calling off is known at once, as far as it ever is.
    @Test func callingOffSaysWhatIsTrue() throws {
        var before = Self.unpaid(); #expect(before.run?.mayBeOrdered == false, "nothing can have been bought, so nobody is asked twice"); before.changeOfPlan(now: now); #expect(words.closing(before) == "Called off. Nothing was bought." && words.ending(before) == .nothing && before.toSay == .stop(before.run!.id))
        Self.tell(&before, .refused); #expect(before.toSay == nil && words.closing(before) == "Called off. Nothing was bought.", "and there's nothing more to ask")
        var after = Self.opened(); after.tells(.order, nil); let asked = words.cancelling(after.run!); #expect(after.run?.mayBeOrdered == true && asked.text == "If you paid, only Lucky Fold can call it off. Call them." && asked.note == nil)
        after.changeOfPlan(now: now); #expect(words.closing(after) == "If you paid, only Lucky Fold can call it off. Call them." && words.calledOff(after) == ["STILL", "ON?"] && after.toSay == .stop(after.run!.id)); Self.tell(&after, .unsure); #expect(after.toSay == nil && words.ending(after) == .unsure)
        // Going without it is the same, and the walk goes on.
        var without = Self.unpaid(); without.goWithout(); guard case .walking = without.phase else { Issue.record("the walk goes on"); return }; #expect(without.run?.isOff == true && without.run?.checkout(now: now) == nil && words.order(without) == "Called off. Nothing was bought.")
    }
    /// At the door the page is no use any more.
    @Test func arrivingWithoutPaying() {
        var s = Self.unpaid(); s.arrive(now: now, calendar: cal); #expect(words.atTheCounter(s.run) == nil && words.pickUp(s.run) == nil)
        var seen = Self.opened(); seen.arrive(now: now, calendar: cal); #expect(words.atTheCounter(seen.run)?.heading == nil && words.atTheCounter(seen.run)?.text == "We can't see whether you paid. If you did, Lucky Fold has your order.")
    }

    // MARK: What's said

    @Test func whoPaysAndWhereStandsBeforeTheYes() throws {
        let s = Self.planned(), said = words.proposal(try #require(s.ahead(now: at(9))), for: s.current!, s.run)
        #expect(said.button == "Have it ready, $9.50" && said.parts == ["Pork dumplings, $9.50. Tax and fees are added on Square's page.", "You pay there once you've set off. After that Lucky Fold tells you when it's ready, and only they can cancel or refund it."] && said.text == said.parts.joined(separator: " "))
        let set = Self.agreed(); #expect(words.plan(set.current!, set.run).lines == ["SEE YOU", "OUT THERE"] && words.heading(set.run!) == "Pork dumplings, $9.50" && words.order(set) == "When you set off, you pay for it at Square.")
        #expect(words.costs(Self.agreed()) == "Without it your order at Lucky Fold gets called off.")
        let board = words.paying(.unpaid, Self.unpaid().run!, now: now); #expect(board == .init(lines: ["$9.50", "ON THEIR PAGE"], spoken: "$9.50 on their page", text: "Pork dumplings. Pay on their page at Square and they make it.", note: "Tax and fees are added there. Only Lucky Fold can cancel or refund it. You have until 12:40."))
    }
    /// Every sentence there is about an order at a real restaurant, at every step, whatever anybody claims, in both languages. None of them has a number, says that it's paid, bought or ready, or that somebody keeps asking.
    @Test func nothingIsSaidThatNobodyKnows() throws {
        var steps: [Stall] = [Self.offer(), Self.planned(), Self.agreed(), Self.left(), Self.unpaid(), Self.opened()]
        for state in RunnerPay.State.allCases { for start in [Self.unpaid(), { var s = Self.opened(); s.tells(.order, nil); return s }()] { var s = start; s.hear(Self.said(state, s)); steps.append(s) } }
        for state in [RunnerNews.Order.State.none, .waiting, .placed, .refused, .unsure, .cancelled, .changed, .unpaid] { var s = Self.agreed(); s.setOff(now: at(12, 30)); Self.tell(&s, state, number: "4207"); steps.append(s) }
        for step in steps { var off = step; off.changeOfPlan(now: now); steps.append(off); var there = step; there.arrive(now: now, calendar: cal); steps.append(there); if step.run?.hasLeft == true { var without = step; without.goWithout(); steps.append(without) } }
        let claims: [(Tongue, Regex<Substring>, Regex<Substring>)] = [
            (.english, /(?i)nothing (?:was )?(?:bought|ordered)|don't count on it being ready|you paid|their page at square|you pay for it at square|you'd pay at square|have it ready|has your order|before you order|your order (?:at Lucky Fold )?gets called off|did you order|on square's page|tells you when it's ready|can cancel or refund it/, /(?i)4207|\b(?:paid|bought|ordered|ready|counter|money|refund|keep asking)\b|at square/),
            (.spanish, /(?i)no se compró nada|nada comprado|no se pidió nada|nada pedido|que esté listo|si pagaste|si lo hiciste|tenerlo listo|tenlo listo|te dice cuándo está listo/, /(?i)4207|pagado|compr(?:ó|ado)|\blisto\b|mostrador|dinero|seguiremos/),
        ]
        for (tongue, fine, claims) in claims { try Tongue.$pretend.withValue(tongue) {
            var seen = Set<String>()
            for s in steps {
                let run = try #require(s.run), o = s.current ?? s.before?.phase.outing
                let boards = RunnerPay.State.allCases.map { words.paying($0, run, now: now) } + [words.cancelling(run), words.trouble(.refused, run), words.trouble(.silent, run), words.trouble(.unsigned, run)] + (run.yes != nil ? [words.trouble(.changed, run)] : []) + (s.run?.due(now: at(12, 41)).map { [words.paying($0, run, now: at(12, 41))] } ?? [])
                var all = boards.flatMap { [$0.lines.joined(separator: " "), $0.spoken, $0.text, $0.note ?? ""] }
                all += [false, true].flatMap { [words.runner(run, silent: $0), words.order(s, silent: $0), words.closing(s, silent: $0)] }.compactMap(\.self)
                all += [words.heading(run), words.pickUp(run), words.inPocket(run), words.atTheCounter(run)?.heading, words.atTheCounter(run)?.text, words.costs(s)].compactMap(\.self) + words.calledOff(s)
                if let o { let plan = words.plan(o, run); all += plan.lines + [plan.spoken, words.entry(o, run).note] + (s.ahead(now: at(9)).map { let it = words.proposal($0, for: o, run); return [it.text] } ?? []) }
                for text in all { #expect(!text.replacing(fine, with: "").contains(claims) && !text.contains("\u{2014}"), "\(tongue), \(run.order), \(String(describing: run.pay?.state)): \(text)"); seen.insert(text) }
            }
            #expect(seen.count > 25, "\(seen.count)")
        } }
    }
}
