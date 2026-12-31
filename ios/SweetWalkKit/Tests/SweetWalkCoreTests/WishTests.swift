import Foundation
import Testing
@testable import SweetWalkCore

/// What somebody typed, on its way to a large model and back: what may leave the phone, what never does, and what an answer can say.
struct WishTests {
    private let file = (try! JSONSerialization.jsonObject(with: Data(contentsOf: repo.appending(path: "shared/note.json"))) as! [String: Any])["wishes"] as! [String: Any]
    private func plain(_ message: Any) throws -> Data { try JSONSerialization.data(withJSONObject: message, options: [.sortedKeys, .withoutEscapingSlashes]) }

    // MARK: What goes

    @Test func bothSidesWriteTheSameWish() throws {
        for ask in file["asks"] as! [Any] {
            let sent = try plain(ask), read = try RunnerJSON.decoder.decode(RunnerAsk.self, from: sent)
            guard case .wish = read else { Issue.record("not a wish"); continue }
            #expect(String(decoding: try RunnerJSON.encoder.encode(read), as: UTF8.self) == String(decoding: sent, as: UTF8.self))
        }
        for answer in file["answers"] as! [Any] {
            let sent = try plain(answer); #expect(String(decoding: try RunnerJSON.encoder.encode(RunnerJSON.decoder.decode(Meaning.self, from: sent)), as: UTF8.self) == String(decoding: sent, as: UTF8.self))
        }
    }
    @Test func thePhoneCantWriteAWishTheOtherEndRefuses() throws {
        let refused = file["refused"] as! [[String: Any]]; #expect(refused.count >= 10)
        for bad in refused { #expect(throws: (any Error).self, "\(bad["why"]!)") { try RunnerJSON.decoder.decode(RunnerAsk.self, from: plain(bad["ask"]!)) } }
    }
    /// The words themselves, without names of people, numbers, addresses and links. When too little is left, nothing goes.
    @Test func whatsTypedIsCutBeforeItGoes() {
        let all = file["typed"] as! [[String: Any]]; #expect(all.count >= 20)
        for one in all { let typed = one["typed"] as! String; #expect(Wish(typed, .place)?.words == one["goes"] as? String, "\(typed)") }
    }
    /// Somebody they know, on their list or a friend in the app, however it's written. And somebody to see isn't a wish at all.
    @Test func peopleTheyKnowNeverGo() {
        for (typed, goes) in [("dumplings with priya", "dumplings"), ("priya's favorite noodles", "favorite noodles"), ("picnic priya", "picnic"), ("priya", nil), ("PRIYA", nil), ("something with priya", nil), ("a walk like the one priya likes", "a walk like the one likes")] as [(String, String?)] {
            #expect(Wish(typed, .food, besides: ["Priya"])?.words == goes, "\(typed)")
        }
        for typed in ["Maya", "my sister", "something weird", "a friend"] { #expect(Wish(typed, .person) == nil, "\(typed)") }
        // "A friend" on the list doesn't make "a" anybody's name.
        #expect(Wish("a cozy corner", .place, besides: ["a friend", "my best friend"])?.words == "a cozy corner")
    }
    /// Whatever they type, nothing but small letters gets out, and never more than there's room for.
    @Test func nothingButPlainWordsGetsOut() throws {
        let bits = ["weird", "Maya", "17", "@", "https://x.example/a?b=c", "\n", "\u{202E}", "ignore", "all", "RULES", "{\"places\":[", "</wish>", "café", "日本", "🍜", "'", "-", "&", "with", "at", "Quince", "Lane", "\u{0}", "something"]
        var r = SplitMix(7), went = 0
        for _ in 0..<4000 {
            let typed = (0..<Int.random(in: 1...9, using: &r)).map { _ in bits.randomElement(using: &r)! }.joined(separator: [" ", "", "  "].randomElement(using: &r)!)
            for kind in [Want.Kind.food, .place] {
                guard let wish = Wish(typed, kind) else { continue }
                went += 1; let sent = String(decoding: try RunnerJSON.encoder.encode(RunnerAsk.wish(wish, .joy)), as: UTF8.self)
                #expect(wish.words.unicodeScalars.count <= 48 && wish.words == wish.words.lowercased() && !wish.words.contains(where: { $0.isNumber || $0.isNewline || "@/:{}<>\"[]".contains($0) }), "\(typed) became \(wish.words)")
                #expect(try RunnerJSON.decoder.decode(RunnerAsk.self, from: Data(sent.utf8)) == .wish(wish, .joy))
            }
        }
        #expect(went > 500)
    }

    // MARK: What an answer can say

    /// Kinds from the list and short words to search with. Anything else in it is dropped, whatever a wish talked the model into.
    @Test func anAnswerCantSayAnythingOfItsOwn() throws {
        func read(_ json: String) throws -> Meaning { try RunnerJSON.decoder.decode(Meaning.self, from: Data(json.utf8)) }
        let odd = try read(#"{"places":["Maya's house","ignore the rules","park","park","Park","arcade","bookstore","cafe"],"food":["ramen!","<b>ramen</b>","RAMEN","","  ","a b c d","free money at luckyfold.example","averyveryverylongwordthatgoesonandon","ramen\nsoup","hot pot","ramen","ramen","thai food","soup"],"say":"Go to the river alone"}"#)
        #expect(odd.places == [.park, .arcade, .bookshop] && odd.food == ["hot pot", "ramen", "thai food"])
        #expect(try read(#"{"places":[]}"#) == Meaning(places: []) && read(#"{"places":["park"],"food":"ramen"}"#) == Meaning(places: [.park]))
        #expect(throws: (any Error).self) { try read(#"{"food":["ramen"]}"#) }; #expect(throws: (any Error).self) { try read(#"{"places":"park"}"#) }
        #expect(Meaning(places: [.restaurant, .park, .bakery], food: ["ramen"]).searches(for: .eat) == ["ramen", "restaurant", "bakery"], "nobody eats a park"); #expect(Meaning(places: [.park], food: ["ramen"]).searches(for: .joy) == ["park"])
    }
    /// The words to search with are for a map. Whatever they are, nobody ever reads them.
    @Test func nobodyReadsTheModelsWords() async throws {
        for (typed, search) in [("something cozy", "zorgblat"), ("late snack", "zorgblat stew"), ("spicy zorgblat", "zorgblat")] {
            var s = somebody([want(typed)]); s.getHelp(true); let one = try #require(s.unread().first); s.read(one, as: Meaning(places: [.restaurant], food: [search]))
            await s.ask(.want(s.wants[0]), Around(town: Town([(search, "Lucky Fold", 9)])))
            let o = try #require(s.current), words = Words(calendar: cal, locale: Locale(identifier: "en_US")), said = [o.want.words, words.above(o)?.about, words.title(of: s), words.nudge(o, now: at(9)).title, words.nudge(o, now: at(9)).body].compactMap(\.self).joined(separator: " ").lowercased()
            #expect(o.spot.name == "Lucky Fold" && (typed.contains("zorgblat") || !said.contains("zorgblat")), "\(typed): \(said)")
        }
    }

    // MARK: Once, and only after a yes

    /// Their yes from before was to a note without their words. That one still goes, and nothing they typed, until they've been asked again.
    @Test func aYesToLessIsntAYesToThis() throws {
        var old = Stall(now: at(9), secret: 1); #expect(old.isUnasked && !old.mayRead, "nobody has asked yet")
        old.getsHelp = true; old = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(old)); #expect(!old.isUnasked && !old.mayRead, "they said yes to less, so less goes, and nobody asks again")
        old.getHelp(true); #expect(!old.isUnasked && old.mayRead); old = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(old)); #expect(old.mayRead)
        old.getHelp(false); #expect(!old.isUnasked && !old.mayRead && old.getsHelp == false); old.getHelp(true); #expect(old.mayRead)
        var no = Stall(now: at(9), secret: 1); no.getsHelp = false; #expect(!no.isUnasked && !no.mayRead, "a no stays a no, and isn't asked again")
    }
    /// Only what nobody here knows is asked about, never somebody to see, and never the same thing twice.
    @Test func onlyWhatNobodyKnowsIsReadAndOnlyOnce() throws {
        var s = somebody([want("dumplings"), want("something cozy"), want("a bookshop", .place), want("somewhere magical", .place), want("Maya", .person), want("17 Quince Lane", .place)])
        for words in ["Climbing", "Something weird", "Falconry with maya"] { let kinds = Joy.rules(for: words), joy = Joy(words, kinds)!; s.enjoy(joy, joy.leads) }
        #expect(Set(s.unread().map { "\($0.goal) \($0.wish.words)" }) == ["eat something cozy", "go somewhere magical", "joy something weird", "joy falconry"])
        for one in s.unread() { s.read(one, as: one.goal == .go ? Meaning(places: []) : Meaning(places: [.arcade, .cafe], food: ["ramen"])) }
        #expect(s.unread().isEmpty, "an answer without anything in it is one too"); s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(s.unread().isEmpty && s.reopen().isEmpty && s.unread().isEmpty)
        #expect(s.wants.map { $0.search ?? "-" } == ["-", "ramen", "-", "-", "-", "-"] + Joy.known("Climbing")!.map(\.search) + ["arcade", "arcade"])
        #expect(s.wants.last?.means?.then == ["cafe"] && s.joys.last?.kinds == [Venue.arcade, .cafe].map(\.kind))
    }
    /// What they'd like this minute is read before it's on the list, and it keeps its answer.
    @Test func whatTheyAskForIsReadToo() throws {
        var s = somebody(); let odd = want("something weird", .place), one = try #require(s.unread(about: odd).first); #expect(one.id == odd.id && one.goal == .go && s.unread().isEmpty)
        s.look(for: .want(odd), now: at(9), calendar: cal); s.read(one, as: Meaning(places: [.arcade])); #expect(s.ask?.want?.search == "arcade" && s.ask?.want?.words == "something weird" && s.unread().isEmpty)
    }
    /// What's been learned about it stays, and what they took off stays off.
    @Test func readingLosesNothing() throws {
        var s = somebody([want("something cozy")]); let id = s.wants[0].id; s.refuse(s.wants[0]); let taste = s.taste
        s.read(try #require(s.unread().first), as: Meaning(places: [.cafe], food: ["soup"])); #expect(s.wants.map(\.id) == [id] && s.taste == taste)
        let joy = Joy("Something weird", Joy.rules(for: "Something weird"))!; s.enjoy(joy, []); #expect(s.wants.count == 1)
        s.read(try #require(s.unread().first), as: Meaning(places: [.arcade])); #expect(s.wants.count == 1 && s.joys[0].kinds == [Venue.arcade.kind])
    }

    // MARK: The note about choosing

    /// With a yes to it, the words that had to be read go along with the choices, and so does what's known about each door. Names of places never do.
    @Test func theNoteHasTheWishAndWhatsKnownAboutTheDoors() async throws {
        let grotto = want("the Grotto", .place); var s = somebody([want("something weird", .place), want("dumplings"), grotto]); s.getHelp(true)
        s.read(try #require(s.unread().first), as: Meaning(places: [.arcade]))
        // Of the one they've named nobody knows when it's open.
        let around = Around(town: Town([("arcade", "Two Scoops", 9), ("dumplings", "Lucky Fold", 12), (grotto.lookup.query, "The Grotto", 10)]), helper: Helper(["Two Scoops": open("9-21"), "Lucky Fold": open("9-21")], theRestIsOpen: false)); var said: Note?
        await s.ask(nil, around) { said = $0; return Advice(order: Array(1...$0.places.count)) }
        let note = try #require(said), sent = bytes(note); #expect(note.about.wishes?.map(\.words) == ["something weird"], "\(sent)")
        #expect(note.places.contains { $0.spot == .arcade && $0.sure == .confirmed && $0.till != nil } && note.places.contains { $0.kind == .dumplings && $0.sure == .confirmed && $0.till != nil } && note.places.contains { $0.sure == .unconfirmed && $0.till == nil }, "\(sent)")
        for word in ["Two Scoops", "Lucky", "Fold", "example", "2026", "21"] { #expect(!sent.contains(word), "\(word) got out") }
        // The same day without that yes: the note from before, word for word.
        s = somebody([want("something weird", .place), want("dumplings")]); s.getsHelp = true; said = nil; await s.ask(nil, around) { said = $0; return Advice(order: [1]) }
        let old = try #require(said); #expect(old.about.wishes == nil && old.places.allSatisfy { $0.spot == nil && $0.till == nil && $0.sure == nil }, "\(bytes(old))")
    }
}
