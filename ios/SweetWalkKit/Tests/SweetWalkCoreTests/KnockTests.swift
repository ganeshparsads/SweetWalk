import Foundation
import Testing
@testable import SweetWalkCore

/// An invitation and the knock that goes with it: what's in them, what's left of one that somebody else wrote, and what a phone says about it. What happens between two phones is in `AskingTests`.
@Suite struct KnockTests {
    /// As long as one can be. Four bytes to a letter is the most that somebody can fit.
    static func fullest(_ id: String = lunch().id) -> Along {
        let along = Along(id: id, what: String(repeating: "𝔸", count: 60), place: String(repeating: "𝔹", count: 100), at: Dot(-84.99999, -179.99999), meet: at(12, 10, day: 13), zone: "America/Argentina/ComodRivadavia", isOff: true)
        #expect(along.what?.utf8.count == Along.longest.what.bytes && along.place?.utf8.count == Along.longest.place.bytes && along.zone != nil); return along
    }
    private func read(_ fields: String) -> [Along] { Shown(Data("{\"n\":1,\"v\":1,\"along\":[\(fields)]}".utf8), 1)?.along ?? [] }
    private func text(_ along: Along) throws -> String { String(decoding: try Shown(name: nil, picture: 0, along: [along]).text(1), as: UTF8.self) }

    // MARK: What's in it

    /// I3 of what we promised: what for, where and when, and not a word more.
    @Test func anInvitationHasTheseFieldsAndNoOthers() throws {
        func fields(_ data: Data, _ path: String...) throws -> Set<String> { var it = try JSONSerialization.jsonObject(with: data) as! [String: Any]; for one in path { it = (it[one] as! [[String: Any]])[0] }; return Set(it.keys) }
        let answer = Along.Answer(true, to: lunch()), letter = try Shown(name: "Sam", picture: 3, asked: "2026-05-12", along: [lunch()], answers: [answer]).text(1)
        #expect(try fields(letter, "along") == ["id", "for", "place", "at", "meet", "zone"]); #expect(try fields(letter, "answers") == ["id", "in", "meet", "at"]); #expect(try fields(letter) == ["v", "n", "name", "picture", "walks", "sweet", "asked", "along", "answers"])
        for news in Knock.News.allCases { #expect(try fields(Knock(news, lunch()).text(1)) == ["v", "n", "is", "id", "for", "place", "meet", "zone"]) }
        #expect(Set(Knock.News.allCases.map(\.rawValue)) == ["asks", "moved", "off", "in", "cant"])
    }
    /// Both phones have to come to the same, or one of them would always think that something has moved.
    @Test func whatGoesOutComesBackAsItWas() throws {
        var r = SplitMix(9)
        for _ in 0..<500 {
            let along = Along(what: "dumplings", place: "Crumb & Sons", at: Dot(.random(in: -85...85, using: &r), .random(in: -180...180, using: &r)), meet: at(9) + .random(in: 60...500_000, using: &r), zone: "Asia/Tokyo", isOff: .random(using: &r))
            #expect(try Shown(Shown(name: "Sam", picture: 0, along: [along]).text(1), 1)?.along == [along]); let knock = Knock(.moved, along); #expect(try Knock(knock.text(1), 1) == knock)
        }
        #expect(Set((0..<200).map { _ in Along.newID() }).count == 200); #expect(Data(base64url: Along.newID(), count: 16) != nil)
    }
    @Test func theFullestKnockThereCanBeFits() throws {
        for along in [Self.fullest(), Along(what: String(repeating: "\"\\", count: 90) + "a", place: "a" + String(repeating: "\"\\", count: 90), at: Dot(0, 0), meet: at(12), zone: "America/Argentina/ComodRivadavia")] {
            let size = try Knock(.moved, along).text(1).count; print("the fullest knock takes \(size) of \(Agreed.file.knock.text) bytes"); #expect(size < Agreed.file.knock.text)
        }
    }

    // MARK: From a friend with a changed app

    @Test func anInvitationThatMakesNoSenseIsNone() {
        func one(_ change: (inout [String: String]) -> Void = { _ in }) -> [Along] {
            var it = ["id": #""iT1bgR4joyFuzJnLlide9g""#, "for": #""dumplings""#, "place": #""Lucky Fold""#, "at": #""40.73230,-73.98740""#, "meet": "\(Int(lunch().meet.timeIntervalSince1970))", "zone": #""America/New_York""#]; change(&it)
            return read("{\(it.map { "\"\($0)\":\($1)" }.joined(separator: ","))}")
        }
        #expect(one() == [lunch()]); #expect(one { $0["off"] = "true" }.map(\.isOff) == [true] && one { $0["off"] = "\"no\"" } == [lunch()] && one { $0["mood"] = "{\"new\":[1]}" } == [lunch()])
        for id in ["7", "null", "\"\"", "\"short\"", "\"iT1bgR4joyFuzJnLlide9h\"", "\"iT1bgR4joyFuzJnLlide9g=\"", "\"../../../../etc/passwd\""] { #expect(one { $0["id"] = id }.isEmpty, "\(id)") }
        for place in ["null", "[40.7,-73.9]", "\"40.7323,-73.9874\"", "\"90.00000,-73.98740\"", "\"40.73230,-200.00000\"", "\"nan,nan\"", "\"40.73230, -73.98740\"", "\"1e300,1\"", "\"٤٠.٧٣٢٣٠,-٧٣.٩٨٧٤٠\""] { #expect(one { $0["at"] = place }.isEmpty, "\(place)") }
        for meet in ["null", "\"tomorrow\"", "0", "-5", "1e300", "1798488600.5", "9223372036854775807", "8589934592"] { #expect(one { $0["meet"] = meet }.isEmpty, "\(meet)") }
        // One that can't be read doesn't take the other along, and neither does a name that nobody can say.
        #expect(read("7,null,{},\(String(decoding: try! JSONEncoder().encode(lunch()), as: UTF8.self))") == [lunch()])
        for (field, value) in [("for", "7"), ("for", "\"  \""), ("place", "\"\u{200B}\""), ("place", "[]"), ("zone", "\"Mars/Olympus\""), ("zone", "5")] { let left = one { $0[field] = value }; #expect(left.count == 1 && left[0].id == lunch().id && left[0].meet == lunch().meet, "\(field) \(value)") }
        #expect(one { $0["for"] = nil; $0["place"] = nil; $0["zone"] = nil } == [lunch(what: nil, place: nil, zone: nil)])
    }
    /// It stands in our sentence, on somebody's lock screen. So there's nothing in it that leads anywhere, hides anything or turns the words around it.
    @Test func whatTheyWriteCantLeadAnywhere() {
        func what(_ text: String) -> String? { lunch(what: text).what }; func place(_ text: String) -> String? { lunch(place: text).place }
        #expect(place("St.Johns Cafe") == "St. Johns Cafe" && place("Crumb & Sons") == "Crumb & Sons" && place("The 9.50 Club") == "The 9.50 Club" && place("Café Olé №5") == "Café Olé №5" && what("a slice at Joe's") == "a slice at Joe's")
        for (text, left) in [("dumplings evil.example/pay", "dumplings evil. example/pay"), ("see https://evil.example now", "see now"), ("www.evil.example", nil), ("@someone dumplings", "dumplings"), ("call 555-1234", "call"), ("call 555 1234", nil), ("evil dot com", nil), ("me@evil.example", nil), ("!!! ???", nil), ("🥟🥟", nil)] as [(String, String?)] { #expect(what(text) == left, "\(text): \(what(text) ?? "nothing")") }
        #expect(what("dum\u{202E}plings\u{200B}\u{0007}\n\n for   two") == "dumplings for two"); #expect(what("a" + String(repeating: "\u{0301}", count: 500))?.unicodeScalars.count ?? 99 <= 4)
        #expect(what(String(repeating: "dumplings ", count: 5000)) == "dumplings dumplings dumplings dumplings", "a fifth would go past 48, and no word is cut in two"); #expect(place(String(repeating: "x", count: 300))?.count == 80)
        // Twice is once, or the two phones would never agree.
        for text in ["St.Johns Cafe", "see https://evil.example now", "a.b.c.d.example", "Joe's Co.", "x.\u{0301}yz evil.co.uk", String(repeating: "evil.example ", count: 40), "555 1234 555 1234", "a" + String(repeating: "🥟", count: 90)] { for f in [what, place] { let once = f(text); #expect(once.flatMap(f) == once, "\(text)"); #expect(once.map(Backed.saysWhere) != true, "\(text)") } }
        // The same goes for what's in a knock.
        let knock = Knock(Data(#"{"n":1,"v":1,"is":"asks","id":"iT1bgR4joyFuzJnLlide9g","for":"www.evil.example","place":"St.Johns","meet":1798488600,"zone":"Mars"}"#.utf8), 1); #expect(knock?.what == nil && knock?.place == "St. Johns" && knock?.zone == nil && knock != nil)
        for bad in [#""is":"asks""#, #""is":"seen""#, #""id":"iT1bgR4joyFuzJnLlide9g","is":"asks""#, #""id":"x","is":"asks","meet":1798488600"#] { #expect(Knock(Data("{\"n\":1,\"v\":1,\(bad)}".utf8), 1) == nil) }
    }
    @Test func threeAtMostAndNoneWhoseTimeHasPassed() {
        func one(_ n: Int, _ hour: Int, isOff: Bool = false) -> Along { var it = lunch(at(hour), id: Data(repeating: UInt8(n), count: 16).base64url); it.isOff = isOff; return it }
        let all = [one(1, 12), one(2, 13), one(3, 14), one(4, 15)]; #expect(all.left(at(11)) == Array(all[1...]), "the oldest makes room"); #expect([all[0], one(2, 13, isOff: true), all[2], all[3]].left(at(11)) == [all[0], all[2], all[3]], "but what's called off goes first")
        #expect(all.left(at(13)) == Array(all[2...]), "over at the very minute"); #expect(all.left(at(20)).isEmpty); #expect([one(1, 12), one(2, 13), one(1, 16)].left(at(11)) == [one(2, 13), one(1, 16)], "each once, the way it was said last")
        #expect([lunch(at(11, day: 19)), lunch(at(12, day: 20), id: all[0].id)].left(at(11)) == [lunch(at(11, day: 19))], "nobody plans farther ahead than that")
        #expect((0..<600).map { one($0 % 200, 12) }.left(at(11)).count == 3); let old = Along.Answer(true, to: lunch(at(10))); #expect([old].left(at(11)).isEmpty)
    }

    // MARK: What a phone says

    private func words(_ locale: String = "en_US", _ zone: String = "America/New_York") -> Words { Words(calendar: calendar(zone), locale: Locale(identifier: locale)) }
    private func said(_ news: Knock.News, _ along: Along = lunch(), now: Date = at(11), by words: Words? = nil) -> String { let note = (words ?? self.words()).note(Knock(news, along), from: "Maya", now: now); return "\(note.title) / \(note.body)" }
    @Test func aKnockSaysWhoWhatWhereAndWhen() {
        #expect(said(.asks) == "Maya / Dumplings at Lucky Fold, tomorrow (Wednesday) at 12:10. Coming?"); #expect(said(.asks, now: at(9, day: 13)) == "Maya / Dumplings at Lucky Fold, today at 12:10. Coming?")
        #expect(said(.moved) == "Maya moved it / Dumplings at Lucky Fold, tomorrow (Wednesday) at 12:10. Coming?"); #expect(said(.off) == "Maya called it off / Dumplings at Lucky Fold, tomorrow (Wednesday) at 12:10."); #expect(said(.isIn) == "Maya's in / Dumplings at Lucky Fold, tomorrow (Wednesday) at 12:10."); #expect(said(.cant) == "Maya can't / Dumplings at Lucky Fold, tomorrow (Wednesday) at 12:10.")
        #expect(said(.asks, lunch(what: nil)) == "Maya / Meet at Lucky Fold, tomorrow (Wednesday) at 12:10. Coming?"); #expect(said(.asks, lunch(place: nil)) == "Maya / Dumplings, tomorrow (Wednesday) at 12:10. Coming?"); #expect(said(.asks, lunch(what: nil, place: nil)) == "Maya / A walk together, tomorrow (Wednesday) at 12:10. Coming?")
        // On a board that's looked at right now nobody needs the weekday, and on another day it's the weekday anyway.
        #expect(words().meeting(lunch(), now: at(11)) == "Dumplings at Lucky Fold, tomorrow at 12:10"); #expect(words().meeting(lunch(at(12, 10, day: 15)), now: at(11)) == "Dumplings at Lucky Fold, Friday at 12:10")
    }
    @Test func anHourThatCouldBeEitherSaysWhich() {
        #expect(words().meeting(lunch(at(19, 30)), now: at(11)) == "Dumplings at Lucky Fold, today at 7:30 in the evening"); #expect(words().meeting(lunch(at(8, 5, day: 13)), now: at(11)) == "Dumplings at Lucky Fold, tomorrow at 8:05 in the morning")
        #expect([(6, "in the morning"), (9, "in the morning"), (10, nil), (16, nil), (17, "in the afternoon"), (18, "in the evening"), (21, "in the evening"), (22, "at night"), (0, "at night")].allSatisfy { hour, part in let said = words().meeting(lunch(at(hour, 5, day: 13)), now: at(11)); return part.map(said.hasSuffix) ?? said.hasSuffix(":05") })
        #expect(words("en_GB").meeting(lunch(at(19, 30)), now: at(11)) == "Dumplings at Lucky Fold, today at 19:30")
    }
    /// The friend's own time, and the one there beside it when that's another.
    @Test func theTimeIsTheOneOnTheirOwnClock() {
        let west = words("en_US", "America/Los_Angeles"); #expect(west.meeting(lunch(), now: at(11)) == "Dumplings at Lucky Fold, tomorrow at 9:10 in the morning (12:10 there)")
        #expect(west.meeting(lunch(zone: nil), now: at(11)) == "Dumplings at Lucky Fold, tomorrow at 9:10 in the morning"); #expect(words("en_US", "America/Toronto").meeting(lunch(), now: at(11)) == "Dumplings at Lucky Fold, tomorrow at 12:10", "another name for the same time says nothing")
    }
    @Test func aKnockInSpanish() {
        Tongue.$pretend.withValue(.spanish) {
            let words = words("es_US"); #expect(said(.asks, by: words) == "Maya / Dumplings en Lucky Fold, mañana (miércoles) a las 12:10. ¿Vienes?"); #expect(said(.moved, by: words) == "Maya cambió el plan / Dumplings en Lucky Fold, mañana (miércoles) a las 12:10. ¿Vienes?"); #expect(said(.off, by: words) == "Maya lo canceló / Dumplings en Lucky Fold, mañana (miércoles) a las 12:10.")
            #expect(said(.isIn, by: words) == "Maya se apunta / Dumplings en Lucky Fold, mañana (miércoles) a las 12:10."); #expect(said(.cant, by: words) == "Maya no puede / Dumplings en Lucky Fold, mañana (miércoles) a las 12:10."); #expect(said(.asks, lunch(what: "good coffee"), by: words).contains("Un buen café en Lucky Fold"), "what was ready to tap is said in their own language")
            #expect(words.meeting(lunch(at(19, 30)), now: at(11)) == "Dumplings en Lucky Fold, hoy a las 7:30 de la noche"); #expect(say(kept: Heard.unopened) != Heard.unopened)
        }
    }
    /// What stands there until a knock has been opened is the same word for word at the server, on the phone, and in what both agreed on.
    @Test func theSentenceForAKnockThatCantBeOpenedIsTheSameEverywhere() throws {
        for file in ["edge/push.mjs", "shared/friends.json"] { #expect(try String(contentsOf: repo.appending(path: file), encoding: .utf8).contains(Heard.unopened), "\(file)") }
    }

    #if canImport(CryptoKit)
    // MARK: Opening one

    private let maya = Box(Data(repeating: 7, count: 32), .ringsMaker), jo = Box(Data(repeating: 8, count: 32), .ringsMaker)
    private var both: [Knocker] { [Knocker(name: "Jo", key: jo.key), Knocker(name: "Maya", key: maya.key)] }
    private func heard(_ knock: Knock, from bell: Box? = nil, _ all: [Knocker]? = nil, now: Date = at(11)) throws -> Heard? {
        let bell = bell ?? maya, about = bell.about(knock.id); return Heard(about: about.base64url, knock: try bell.knock(knock.text(1), about: about).base64url, from: all ?? both, words: words(), now: now)
    }
    @Test func whoKnocksIsWhoeverHasThatBell() throws {
        let one = try #require(try heard(Knock(.asks, lunch()))); #expect(one.note?.title == "Maya" && one.id == lunch().id && one.meet == lunch().meet && one.isAsked); #expect(try heard(Knock(.asks, lunch()), from: jo)?.note?.title == "Jo")
        for news in Knock.News.allCases { #expect(try heard(Knock(news, lunch()))?.isAsked == (news == .asks || news == .moved), "only a question has answers") }
        // Somebody who isn't a friend any more, or never was, and nonsense.
        #expect(try heard(Knock(.asks, lunch()), [both[0]]) == nil && heard(Knock(.asks, lunch()), []) == nil); let about = maya.about(lunch().id), knock = try maya.knock(Knock(.asks, lunch()).text(1), about: about)
        for (a, k) in [(nil, nil), (about.base64url, nil), (nil, knock.base64url), (jo.about(lunch().id).base64url, knock.base64url), (about.base64url, String(knock.base64url.dropLast())), ("", ""), (about.base64url, Data(repeating: 9, count: Box.knocked).base64url)] { #expect(Heard(about: a, knock: k, from: both, words: words(), now: at(11)) == nil) }
        for text in ["", "{}", #"{"v":1,"n":2,"is":"asks"}"#, #"{"v":2,"n":1}"#] { #expect(Heard(about: about.base64url, knock: try maya.knock(Data(text.utf8), about: about).base64url, from: both, words: words(), now: at(11)) == nil, "\(text)") }
    }
    @Test func onceTheTimeHasPassedNothingIsSaid() throws {
        #expect(try heard(Knock(.asks, lunch()), now: lunch().meet - 1)?.note != nil); for now in [lunch().meet, lunch().meet + 9000, lunch().meet - 9 * 86_400] { let one = try #require(try heard(Knock(.asks, lunch()), now: now)); #expect(one.note == nil && !one.isAsked) }
    }
    /// What the small program that opens knocks puts on a notification. S3 of what we promised: an old one shows nothing new.
    @Test func aKnockThatComesAgainSaysNothingNew() throws {
        var rung = Rung(); let about = maya.about(lunch().id).base64url
        func sealed(_ news: Knock.News, _ along: Along = lunch()) throws -> String { try maya.knock(Knock(news, along).text(1), about: maya.about(along.id)).base64url }
        func shows(_ knock: String?, _ now: Date = at(11)) -> Rung.Shows { rung.shows(about: about, knock: knock, from: both, words: words(), now: now) }
        let asks = try sealed(.asks), off = try sealed(.off), first = shows(asks); #expect(first.note?.title == "Maya" && first.isAsked && !first.isQuiet)
        // Played again, or sealed once more because no answer came: the same stands there, and nothing makes a sound.
        var same = first; same.isQuiet = true; #expect(shows(asks) == same); #expect(try shows(sealed(.asks)) == same)
        // She has called it off since. The old question isn't asked again, and what's so now can still stand there.
        let gone = shows(off); #expect(gone.note?.title == "Maya called it off" && !gone.isQuiet && !gone.isAsked); #expect(shows(asks) == Rung.Shows(isQuiet: true)); #expect(shows(off).note == gone.note && shows(off).isQuiet)
        // To another time, back, and there again is something new each time.
        for hour in [15, 13, 15] { let moved = try shows(sealed(.moved, lunch(at(hour, day: 13)))); #expect(moved.note != nil && moved.isAsked && !moved.isQuiet, "\(hour)") }
        // Moved to an earlier time, and that has passed: the old one was for later, and still shows nothing.
        let late = try sealed(.moved, lunch(at(20, day: 13))); _ = shows(late); _ = try shows(sealed(.moved, lunch())); #expect(shows(late, lunch().meet + 60) == Rung.Shows(isQuiet: true)); #expect(try shows(sealed(.asks), lunch().meet) == Rung.Shows(isQuiet: true))
        // Somebody it can't open is as it came. And all it remembers is prints, until the last of those times has passed.
        #expect(rung.shows(about: about, knock: asks, from: [], words: words(), now: at(11)) == Rung.Shows() && shows(nil) == Rung.Shows()); let kept = String(decoding: try JSONEncoder().encode(rung), as: UTF8.self); #expect(kept.contains(about)); for word in ["Maya", "umplings", "Lucky", "12:10", lunch().id] { #expect(!kept.contains(word), "\(word)") }
        _ = shows(asks, at(20, day: 13)); #expect(rung == Rung())
    }
    #endif
}
