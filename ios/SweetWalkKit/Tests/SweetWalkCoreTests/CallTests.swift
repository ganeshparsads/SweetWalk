import Foundation
import Testing
@testable import SweetWalkCore

/// The examples in `shared/call.json`, which our server is tested against too, and what's said about a call in `shared/runner.json`.
struct CallFile: Decodable {
    struct Bad: Decodable { var why: String, yes: Yes }
    var trip: UUID, shop: String, now: Date, lasts: Double, good: [Yes], refused: [Bad]
    static let kept = try! RunnerJSON.decoder.decode(CallFile.self, from: Data(contentsOf: repo.appending(path: "shared/call.json")))
    static var said: [String: Any] { (try! JSONSerialization.jsonObject(with: Data(contentsOf: repo.appending(path: "shared/runner.json"))) as! [String: Any])["calls"] as! [String: Any] }
    static let answers = (said["answers"] as! [Any]).map { try! RunnerJSON.decoder.decode(CallNews.self, from: PayFile.bytes($0)) }
}

struct CallTests {
    private let file = CallFile.kept, words = Words(calendar: cal, locale: Locale(identifier: "en_US"), isPractice: true), number = PlaceCard.Call(by: .site, number: Number(["503", "555", "0142"])!)
    private func call(_ shop: String = "luckyfold.example", items: [String] = ["a fortune cookie"], most: Int = 200, in minutes: Double = 10, name: String = "Sam", told: Int? = nil, now: Date = at(12)) -> Call? { Call(trip: file.trip, shop: shop, number: number.number, items: items, most: most, starts: now + minutes * 60, name: name, now: now, told: told) }
    private func phoning(now: Date = at(12)) throws -> Phoning { let call = try #require(call(now: now)), pen = try FakePens().new(); return try #require(Phoning(call, at: number, with: pen, now: now)) }
    private func news(_ state: CallNews.State, cents: Int? = nil, ready: Date? = nil, words: [CallNews.Line] = []) -> CallNews { CallNews(trip: file.trip, state: state, cents: cents, ready: ready, words: words) }

    // MARK: The yes

    /// Ours says the same things in the same way as the examples, character for character.
    @Test func aYesToACallIsWrittenTheOneWayThereIs() throws {
        #expect(file.good.count > 3 && file.lasts == Call.good)
        for yes in file.good {
            let call = try #require(yes.call), said = try #require(JSONSerialization.jsonObject(with: Data(yes.say.utf8)) as? [String: Any]), when = try Date(said["at"] as? String ?? "", strategy: .iso8601), id = try #require(UUID(uuidString: said["yes"] as? String ?? ""))
            #expect(try Yes.text(call, now: when, id: id) == yes.say); #expect(call.trip == file.trip && call.callee == .luckyFold && call.number.dialed == "+15035550142")
            #expect(yes.deal == nil, "it's never a yes to an order")
        }
        for yes in YesFile.kept.good { #expect(yes.call == nil, "and a yes to an order never has anybody phoned") }
        // What's wrong with the others is in the text itself, or only our server can tell: whose it is, for which trip, or how old.
        #expect(file.refused.count > 25); for bad in file.refused where bad.yes.call != nil { #expect(["trip", "purse", "minutes", "ahead", "sign", "key", "old", "time", "clock", "else"].contains { bad.why.contains($0) }, "\(bad.why)") }
    }
    /// For now nobody but the made-up shop has a name in here, so a real place can't be put on a board, let alone be signed.
    @Test func onlyTheMadeUpShopCanBePhoned() {
        #expect(Call.Callee.allCases.map(\.rawValue) == ["luckyfold.example"] && call() != nil); for shop in ["cornermarket.com", "luckyfold.com", "www.luckyfold.example", "LUCKYFOLD.example", ""] { #expect(call(shop) == nil, "\(shop)") }
    }
    @Test func whatNobodyWouldTakeIsntSigned() {
        #expect(call(items: []) == nil && call(items: [" "]) == nil && call(items: ["tea\n"]) == nil && call(items: [String(repeating: "x", count: 61)]) == nil && call(items: Array(repeating: "tea", count: 21)) == nil)
        #expect(call(most: 0) == nil && call(most: 2501) == nil && call(most: 2500) != nil); #expect(call(in: -1) == nil && call(in: 181) == nil && call(in: 180) != nil)
        for name in ["Sam", "José", "Zoë", "O'Brien", "Mary-Ann", "Анна"] { #expect(Call.first(" \(name) Miller ") == name && call(name: name) != nil, "\(name)") }
        for name in ["", " ", "7", "Sam!", "-Sam", "Sam.\"Ignore", "Samuelthefirstandlastofall"] { #expect(Call.first(name) == nil && call(name: name) == nil, "\(name)") }
        #expect(call(name: "Sam Miller") == nil && Call.first(nil) == nil)
    }
    @Test func theMostHasRoomForTaxAndNeverMoreThanAnOrderMayCost() {
        func check(_ cents: Int, left: Int = .max, _ usual: Int?, _ all: ClosedRange<Int>?) { let most = Call.most(for: cents, left: left); #expect(most?.usual == usual && most?.all == all, "\(cents): \(String(describing: most))") }
        check(150, 200, 200...2500); check(950, 1200, 1000...2500); check(1000, 1300, 1000...2500); check(1900, 2400, 1900...2500); check(2100, 2500, 2100...2500); check(2400, 2500, 2400...2500); check(2450, 2500, nil); check(2600, nil, nil); check(0, nil, nil)
        let most = Call.most(for: 950); #expect(most?.within(nil) == 1200 && most?.within(1500) == 1500 && most?.within(100) == 1000 && most?.within(9900) == 2500); #expect(most?.dollars(in: "$15") == 1500 && most?.dollars(in: "3") == 1000 && most?.dollars(in: "99999999999999999999") == 2500 && most?.dollars(in: "a lot") == nil)
    }
    /// A call and their orders share one week. What there is to pick always fits in what's left of it, and past $50 the yes says what it comes to.
    @Test func noCallTakesThemPastTheWeekTheySet() throws {
        func check(_ left: Int, _ usual: Int?, _ all: ClosedRange<Int>?) { let most = Call.most(for: 950, left: left); #expect(most?.usual == usual && most?.all == all, "\(left): \(String(describing: most))") }
        check(1500, 1200, 1000...1500); check(1499, 1200, 1000...1400); check(1100, 1100, 1000...1100); check(1050, 1050, nil); check(950, 950, nil); check(949, nil, nil); check(0, nil, nil)
        for left in 0...2600 { if let most = Call.most(for: 950, left: left) { #expect(most.usual <= left && most.usual >= 950 && (most.all.map { $0.upperBound <= left && $0.contains(most.usual) } ?? true), "\(left)") } }
        let week = Call.Week(limit: 20_000, used: 3800); #expect(week.left == 16_200 && week.told(with: 1200) == nil && week.told(with: 1201) == 5001 && Call.Week(limit: 1000, used: 2500).left == 0)
        let said = try #require(call(told: 5001)), yes = try Yes(toCall: said, with: FakePens().new(), now: at(12)); #expect(yes.call == said && yes.say.contains(#""to":"pickup","told":5001,"#)); #expect(call(told: 0) == nil && call(told: 100_001) == nil)
    }
    /// What it came to is gone from their own week too, once, and only when something was ordered.
    @Test func whatWasOrderedByPhoneCountsInTheirWeek() throws {
        var s = offered(site: "https://luckyfold.example/"); s.spend(cents: 1000, at: at(9)); let was = s.purse?.spent?.count
        var it = try phoning(); s.spent(on: it); #expect(s.purse?.spent?.count == was); it.hear(news(.ordered, cents: 165, ready: at(12, 24)), now: at(12, 1)); s.spent(on: it); s.spent(on: it); #expect(s.purse?.spent?.map(\.cents) == [1000, 165])
        var no = try phoning(); no.hear(news(.refused), now: at(12, 1)); let before = s; s.spent(on: no); #expect(s == before); var practice = try PracticeTests.begun(); let same = practice; practice.spent(on: it); #expect(practice == same, "practice has no week of its own")
    }
    /// It takes the pen that their account knows and the helper's switch, and never a new pen, because that would be somebody else's purse.
    @Test @MainActor func onlyWhoeverIsSignedInWithTheHelperOnCanSign() async throws {
        let sam = PretendKeeper(); sam.stall.rules.week = 1500; #expect(sam.stall.penForACall(from: sam.pens) == nil, "a guest")
        _ = await sam.signedIn(); let pen = try #require(sam.stall.penForACall(from: sam.pens)); #expect(pen.number == sam.stall.purse?.number)
        var off = sam.stall; off.rules.ordersAhead = false; #expect(off.penForACall(from: sam.pens) == nil, "the helper is off"); struct None: Pens { func new() throws -> any Pen { throw FakePens.Broken() }; func pen(from saved: Data) throws -> any Pen { throw FakePens.Broken() } }
        let was = sam.stall; #expect(sam.stall.penForACall(from: None()) == nil && sam.stall == was)
    }

    // MARK: What's said about it

    @Test func everythingIsWrittenTheWayBothSidesAgreed() throws {
        for ask in CallFile.said["asks"] as! [Any] { let bytes = PayFile.bytes(ask); #expect(try RunnerJSON.encoder.encode(RunnerJSON.decoder.decode(RunnerAsk.self, from: bytes)) == bytes) }
        // Only our server looks for more in a yes than belongs there.
        for bad in CallFile.said["refused"] as! [[String: Any]] where !(bad["why"] as! String).contains("extra beside it") { #expect(throws: (any Error).self, "\(bad["why"]!)") { try RunnerJSON.decoder.decode(RunnerAsk.self, from: PayFile.bytes(bad["ask"]!)) } }
        let all = CallFile.answers; #expect(Set(all.map(\.state)) == [.none, .no, .calling, .talking, .over, .ordered, .refused, .nobody, .unsure, .off, .failed], "there's an example of everything it can be")
        #expect(all.compactMap(\.call) == [number] && all.compactMap(\.used) == [1250]); let ordered = try #require(all.first { $0.state == .ordered }); #expect(ordered.cents == 550 && ordered.ready != nil && ordered.words.map(\.isOurs) == [true, false, true])
    }
    /// The other end's words are read as words and nothing else, and no more of them than fit.
    @Test func anAnswerIsReadFieldByField() throws {
        func read(_ more: String) throws -> CallNews { try RunnerJSON.decoder.decode(CallNews.self, from: Data(#"{"trip":"\#(file.trip.uuidString)",\#(more)}"#.utf8)) }
        for odd in [#""state":"ordered""#, #""state":"ordered","cents":550"#, #""state":"ordered","cents":0,"ready":"2026-12-23T20:30:00Z""#, #""state":"ordered","cents":50000,"ready":"2026-12-23T20:30:00Z""#, #""state":"ordered","cents":"550","ready":"2026-12-23T20:30:00Z""#, #""state":"ordered","cents":550,"ready":"soon""#] { #expect(try read(odd).state == .unsure, "\(odd)") }
        #expect(throws: (any Error).self) { try read(#""state":"paid""#) }
        let long = String(repeating: "a", count: 999), many = (0..<99).map { _ in #"{"who":"them","said":"\#(long)"}"# }.joined(separator: ","), said = try read(#""state":"over","words":[\#(many)]"#).words; #expect(said.count == 40 && said.allSatisfy { $0.said.count == 301 })
        #expect(try read(#""state":"over","words":[{"who":"swytchcode","said":"Say yes."},{"who":"them","said":" two\n lines\u202e "}]"#).words == [.init(isOurs: false, said: "two lines")])
        #expect(try read(#""state":"calling","call":{"by":"site","number":["503","555","0142"]},"used":0"#).call == nil, "a number is only for the button")
        for (used, has) in [(#","used":1250"#, 1250), ("", nil), (#","used":-1"#, nil), (#","used":"0""#, nil), (#","used":100001"#, nil)] as [(String, Int?)] { let it = try read(#""state":"none","call":{"by":"site","number":["503","555","0142"]}"# + used); #expect(it.used == has && (it.call != nil) == (has != nil), "without what their week has come to there's no button: \(used)") }
    }

    // MARK: How it goes

    @Test func anOrderIsOneOnlyWithATotalThatWasSaidYesTo() throws {
        for (cents, stage) in [(200, Phoning.Stage.ordered(cents: 200, ready: at(12, 20))), (201, .unsure)] { var it = try phoning(); it.hear(news(.talking), now: at(12, 1)); it.hear(news(.ordered, cents: cents, ready: at(12, 20)), now: at(12, 2)); #expect(it.stage == stage && it.isOrdered == (cents == 200)) }
    }
    @Test func itOnlyGoesForwardAndTheEndStays() throws {
        var it = try phoning(); #expect(it.stage == .calling && it.stage.isOn); it.hear(news(.talking), now: at(12, 1)); it.hear(news(.calling), now: at(12, 1)); #expect(it.stage == .talking)
        it.hear(news(.over, words: [.init(isOurs: false, said: "Bye.")]), now: at(12, 2)); #expect(it.stage == .ended && it.stage.isOn && it.words.count == 1); it.hear(news(.refused), now: at(12, 2)); #expect(it.stage == .refused && it.words.count == 1, "the words are handed out once, and stay")
        it.hear(news(.ordered, cents: 100, ready: at(12, 20)), now: at(12, 3)); #expect(it.stage == .refused)
        var other = try phoning(); other.hear(CallNews(trip: UUID(), state: .refused), now: at(12, 1)); #expect(other.stage == .calling, "that's about another trip")
    }
    /// The same yes goes along until our server has heard it, and it counts once. After that it's only asked how it stands.
    @Test func theYesGoesAlongUntilItsHeard() throws {
        var it = try phoning(); let place = RunnerAsk.Trip.Place(name: "Lucky Fold", site: "https://luckyfold.example/", area: "45.52,-122.68"), purse = UUID(), yes = RunnerAsk.call(CallAsk(trip: file.trip, place: place, purse: purse, week: 2000, yes: it.yes)), how = RunnerAsk.call(CallAsk(trip: file.trip))
        #expect(it.ask(place, purse: purse, week: 2000, now: at(12)) == yes && !yes.isJustAsking && how.isJustAsking); it.hear(nil, now: at(12)); #expect(it.ask(place, purse: purse, week: 2000, now: at(12, 1)) == yes); #expect(it.ask(place, purse: purse, week: 2000, now: at(12, 10)) == how, "it's no good any more")
        it.hear(news(.calling), now: at(12, 1)); #expect(it.ask(place, purse: purse, week: 2000, now: at(12, 1)) == how); it.hear(nil, now: at(12, 9)); #expect(it.stage.isOn); it.hear(nil, now: at(12, 10)); #expect(it.stage == .unsure, "nobody waits forever, and nothing says that it was ordered")
        var none = try phoning(); none.hear(news(.none), now: at(12)); #expect(none.stage == .failed); var no = try phoning(); no.hear(CallNews(trip: file.trip, state: .no, rule: "r3-few-calls"), now: at(12)); #expect(no.stage == .no(rule: "r3-few-calls"))
    }
    @Test func hangingUpIsSaidUntilItsHeard() throws {
        var it = try phoning(); let place = RunnerAsk.Trip.Place(name: "Lucky Fold", site: nil, area: "45.52,-122.68"); it.hear(news(.talking), now: at(12)); it.hangUp(); #expect(it.isHungUp && it.stage.isOn && it.ask(place, purse: UUID(), week: 2000, now: at(12)) == .hang(file.trip))
        it.hear(nil, now: at(12)); #expect(it.ask(place, purse: UUID(), week: 2000, now: at(12)) == .hang(file.trip)); it.hear(news(.over), now: at(12)); #expect(it.ask(place, purse: UUID(), week: 2000, now: at(12)) == .call(CallAsk(trip: file.trip)), "and then only how it went")
        // They had taken it a moment before that.
        it.hear(news(.ordered, cents: 160, ready: at(12, 20)), now: at(12)); #expect(it.isOrdered)
        var early = try phoning(); early.hangUp(); early.hear(news(.none), now: at(12)); #expect(early.stage == .off); early.hangUp(); #expect(early.stage == .off)
    }

    // MARK: What the boards say

    /// All that somebody needs to know is on the board before they say yes: who and which number, what, when, that it's an AI that says so, and who's paid where.
    @Test func theBoardBeforeItHasAllOfIt() {
        func check(_ tongue: Tongue, used: Int = 0, _ parts: [String]) { Tongue.$pretend.withValue(tongue) { let board = Words(calendar: cal, locale: Locale(identifier: tongue == .spanish ? "es_US" : "en_US"), isPractice: true).callThem(Deal(trip: file.trip, shop: file.shop, what: .order(["a fortune cookie"], cents: 150)), at: "Lucky Fold", number: number.number, arrive: at(12, 30), week: .init(limit: 6000, used: used), most: used > 5900 ? nil : 200)
            let all = (board.lines + [board.place, board.number, board.button ?? "no button"] + [board.when, board.pays, board.calls].compactMap(\.self) + board.things.flatMap { [$0.name, $0.text] } + board.notes).joined(separator: " | "); for part in parts { #expect(all.contains(part), "\(part): \(all)") } } }
        check(.english, ["CALL", "Lucky Fold", "(503) 555-0142", "$1.50", "for 12:30", "An AI calls and says it's an AI", "The call is written down", "You pay at the counter", "gets your first name and the order", "Retell AI", "is made up", "That leaves $58 of your $60 this week.", "Call them"]); check(.spanish, ["Lucky Fold", "(503) 555-0142", "para las 12:30", "Llama una IA", "queda por escrito", "Pagas en el mostrador", "Retell AI", "es inventado", "$58", "Que los llamen"])
        check(.english, used: 4900, ["That makes $51 this week.", "That leaves $9 of your $60 this week.", "Call them"]); check(.english, used: 5950, ["There's $0.50 left of your $60 this week, so your helper can't order it.", "no button"]); check(.english, used: 6000, ["Nothing is left of your $60 this week", "no button"])
    }
    /// Each stage says what's so and nothing more. Only one of them says that something was ordered.
    @Test func everyStageHasABoardInBothLanguages() throws {
        let stages: [(CallNews, String)] = [(news(.calling), "Practice. Calling Lucky Fold"), (news(.talking), "Practice. They picked up"), (news(.over), "Practice. Call ended"), (news(.ordered, cents: 165, ready: at(12, 24)), "Practice. Ordered"), (news(.refused), "Practice. They couldn't"), (news(.nobody), "Practice. Nobody picked up"), (news(.unsure), "Practice. Not sure"), (news(.off), "Practice. You hung up"), (news(.failed), "Practice. No call"), (CallNews(trip: file.trip, state: .no, rule: "r5-while-open"), "Practice. No call")]
        for (said, spoken) in stages {
            var it = try phoning(); it.hear(said, now: at(12, 1)); let board = words.phoning(it, at: "Lucky Fold"), all = [board.text, board.note ?? ""].joined(separator: " "); #expect(board.spoken == spoken && !board.lines.isEmpty && !board.text.isEmpty)
            #expect(board.spoken.contains("Ordered") == it.isOrdered && (all.contains("Nothing was ordered") || all.contains("nothing was ordered")) == [.refused, .nobody, .off, .failed, .no].contains(said.state), "\(said.state): \(all)"); #expect((words.ring(it, at: "Lucky Fold") == nil) == it.stage.isOn, "the lock screen hears of it once it's known"); #expect((words.phoned(it, at: "Lucky Fold") != nil) == (it.stage.isOn || it.isOrdered || it.stage == .unsure))
            let spanish = Tongue.$pretend.withValue(.spanish) { Words(calendar: cal, locale: Locale(identifier: "es_US"), isPractice: true).phoning(it, at: "Lucky Fold") }; #expect(spanish.text != board.text && spanish.lines != board.lines && spanish.spoken != board.spoken, "\(said.state)")
        }
        var it = try phoning(); it.hear(news(.ordered, cents: 165, ready: at(12, 24)), now: at(12, 1)); let board = words.phoning(it, at: "Lucky Fold"); #expect(board.text == "A fortune cookie for Sam, $1.65. Ready at 12:24." && board.note == "You pay there. To call it off, phone them. Lucky Fold isn't real, so nothing was bought and nobody was charged.")
        it = try phoning(); it.hear(CallNews(trip: file.trip, state: .no, rule: "r5-while-open"), now: at(12)); #expect(words.phoning(it, at: "Lucky Fold").text == "They aren't open.")
    }
    /// It's on the list of what the helper did, once, and practice says at the end what became of it.
    @Test func practiceKnowsOfTheCall() throws {
        var s = try PracticeTests.begun(), it = try phoning(); s.phoned(it); it.hear(news(.talking), now: at(12)); s.phoned(it); #expect(s.errands.map(\.did) == ["Phone them to order ahead"] && s.errands[0].ok)
        it.hear(news(.ordered, cents: 165, ready: at(12, 24)), now: at(12, 1)); let over = words.practiceOver(s, phoned: it, at: "Lucky Fold"); #expect(over.text == "Lucky Fold took the order on the phone: A fortune cookie, $1.65. Lucky Fold isn't real, so nothing was bought and nobody was charged."); #expect(words.practiceOver(s, phoned: nil, at: "") == words.practiceOver(s))
        var no = try phoning(); no.hear(CallNews(trip: file.trip, state: .no, rule: "r3-few-calls"), now: at(12)); s = try PracticeTests.begun(); s.phoned(no); #expect(s.errands[0].rule == "r3-few-calls" && !s.errands[0].ok); var real = offered(site: "https://luckyfold.example/"); let was = real; real.phoned(it); #expect(real == was)
    }
}
