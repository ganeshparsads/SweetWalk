import Foundation
import Testing
@testable import SweetWalkCore

/// `shared/friends.json`: what both ends have agreed on.
struct Agreed: Decodable {
    struct Example: Decodable {
        struct Person: Decodable { var secret: String, open, print: String? }
        struct Link: Decodable { var secret, name: String }
        struct Box: Decodable { var at, word, key: String, n: Int, nonce, text, print: String }
        struct Letter: Decodable { var n: Int, nonce, text, print: String }
        struct Bell: Decodable { var at, word, key, about, nonce, text, print: String }
        var sam, maya, once: Person, link: Link, own, agreed, shared: String, boxes: [String: Box]
        /// What somebody writes in the same boxes once there's an invitation, and what they ring with.
        var later: [String: Letter], bells: [String: Bell], phone: String
        enum CodingKeys: CodingKey { case sam, maya, once, link, own, agreed, shared, boxes, later, bells, phone }
        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self); sam = try c.decode(Person.self, forKey: .sam); maya = try c.decode(Person.self, forKey: .maya); once = try c.decode(Person.self, forKey: .once); link = try c.decode(Link.self, forKey: .link)
            own = try c.decode(String.self, forKey: .own); agreed = try c.decode(String.self, forKey: .agreed); shared = try c.decode(String.self, forKey: .shared); boxes = try c.decode([String: Box].self, forKey: .boxes); phone = try c.decode(String.self, forKey: .phone)
            // Each has a sentence beside its examples that says what they are.
            func only<T: Decodable>(_ key: CodingKeys, _ type: T.Type = T.self) throws -> [String: T] { try c.decode([String: Kept<T>].self, forKey: key).compactMapValues(\.value) }
            later = try only(.later); bells = try only(.bells)
        }
        private struct Kept<T: Decodable>: Decodable { var value: T?; init(from decoder: any Decoder) throws { value = (try? decoder.singleValueContainer().decode(String.self)) == nil ? try T(from: decoder) : nil } }
    }
    struct Knock: Decodable { var text, sealed: Int }
    struct Days: Decodable { var link, friends, coach: Int }
    struct Most: Decodable { var read, phones, knocks: Int }
    var letter, sealed: Int, knock: Knock, days: Days, most: Most, examples: Example
    static let file = try! JSONDecoder().decode(Agreed.self, from: Data(contentsOf: repo.appending(path: "shared/friends.json")))
    static func text(_ box: String) -> (Data, Int) { let b = file.examples.boxes[box]!; return (Data(b.text.utf8), b.n) }
}

/// What letters say, and what happens when two devices of one person have both written. No sealing in here, so all of it runs on Linux, too.
@Suite struct BookTests {
    // MARK: The way the file says

    @Test func lettersAreWrittenTheWayTheFileSays() throws {
        let (own, n) = Agreed.text("own"), book = try #require(Book(own, n)); #expect(try book.text(n) == own); #expect(book.tidied() == book)
        #expect(book.me?.name == "Sam" && book.walks.count == 2 && book.links.count == 1 && book.friends.values.map(\.name) == ["Maya"] && book.gone.count == 1 && book.blocked.values.map(\.name) == ["Jo"])
        for name in ["hello", "answer"] { let (text, n) = Agreed.text(name), hello = try #require(Hello(text, n)); #expect(try hello.text(n) == text); #expect(hello.key.count == 32) }
        for name in ["maker to guest", "guest to maker"] { let (text, n) = Agreed.text(name), shown = try #require(Shown(text, n)); #expect(try shown.text(n) == text); #expect(shown.along.isEmpty && shown.answers.isEmpty) }
        #expect(Agreed.file.examples.later.count == 2); for (name, letter) in Agreed.file.examples.later { let shown = try #require(Shown(Data(letter.text.utf8), letter.n)); #expect(String(decoding: try shown.text(letter.n), as: UTF8.self) == letter.text, "\(name)"); #expect(shown.along.count + shown.answers.count == 1) }
        var over = Book(); over.over = true; #expect(String(decoding: try over.text(7), as: UTF8.self) == #"{"n":7,"over":true,"v":1}"#); #expect(Book(try over.text(7), 7) == over)
    }
    @Test func aLetterSaysItsOwnNumberAndVersion() throws {
        let (text, n) = Agreed.text("maker to guest"); #expect(Shown(text, n + 1) == nil); #expect(Shown(text, n - 1) == nil)
        let other = Data(String(decoding: text, as: UTF8.self).replacing(#""v":1"#, with: #""v":2"#).utf8); #expect(Shown(other, n) == nil)
        for nonsense in ["", "{", "null", "[]", "7", #"{"n":\#(n)}"#, #"{"v":1}"#, #"{"v":true,"n":\#(n)}"#] { #expect(Shown(Data(nonsense.utf8), n) == nil && Book(Data(nonsense.utf8), n) == nil && Hello(Data(nonsense.utf8), n) == nil, "\(nonsense)") }
    }

    // MARK: Two devices at once

    private static func id(_ n: Int, _ size: Int = 8) -> String { Data((0..<size).map { UInt8(truncatingIfNeeded: $0 < 2 ? n >> (8 * $0) : $0) }).base64url }
    /// A few of everything from a small set, so that two of these have much in common and much against each other.
    private static func some(_ r: inout SplitMix) -> Book {
        var b = Book(); func one(_ n: Int, _ r: inout SplitMix) -> Int { Int.random(in: 0..<n, using: &r) }
        let days = ["2026-05-10", "2026-05-11", "2026-05-12"], names = ["Sam", "Maya", "Jo"]
        if one(4, &r) > 0 { b.me = Book.Name(name: names[one(3, &r)], picture: one(3, &r), turn: one(3, &r) + 1) }
        for _ in 0..<one(5, &r) { b.walks.insert("\(days[one(3, &r)]) \(Lure.allCases[one(6, &r)])") }
        for _ in 0..<one(4, &r) { let n = one(6, &r); b.friends[id(n)] = Book.Tie(maker: n % 2 == 0, name: names[one(3, &r)], picture: one(3, &r), print: id(n, 16), secret: Data(repeating: UInt8(n), count: 32), since: days[one(3, &r)]) }
        for _ in 0..<one(4, &r) { let n = one(6, &r); b.links[id(n)] = Book.Link(day: days[one(3, &r)], secret: Data(repeating: UInt8(n), count: 32), turn: one(3, &r)) }
        for _ in 0..<one(3, &r) { b.gone[id(one(6, &r))] = days[one(3, &r)] }
        for _ in 0..<one(3, &r) { b.blocked[id(one(6, &r), 16)] = Book.Name(name: names[one(3, &r)], picture: one(3, &r), turn: one(3, &r) + 1) }
        return b.joined(with: Book())
    }
    @Test func inAnyOrderAndAsOftenAsYouLikeItComesToTheSame() {
        var r = SplitMix(27)
        for _ in 0..<1500 {
            let a = Self.some(&r), b = Self.some(&r), c = Self.some(&r), both = a.joined(with: b)
            #expect(both == b.joined(with: a)); #expect(both.joined(with: c) == a.joined(with: b.joined(with: c))); #expect(both.joined(with: a) == both && both.joined(with: b) == both && a.joined(with: a) == a)
        }
    }
    @Test func noWalkGetsLostAndNobodyWhoIsGoneComesBack() {
        var r = SplitMix(28)
        for _ in 0..<1500 {
            let a = Self.some(&r), b = Self.some(&r), both = a.joined(with: b).tidied()
            #expect(both.walks == a.walks.union(b.walks)); let gone = Set(a.gone.keys).union(b.gone.keys)
            #expect(Set(both.friends.keys) == Set(a.friends.keys).union(b.friends.keys).subtracting(gone)); #expect(gone.isDisjoint(with: both.links.keys)); #expect(Set(both.links.keys).isDisjoint(with: both.friends.keys))
            for (print, name) in a.blocked where Book.isBlocked(name) { #expect(both.isBlocked(print) || (b.blocked[print]?.turn ?? 0) > name.turn, "only somebody who unblocked them later can") }
        }
    }
    /// What's dropped is the oldest, and never because this phone thinks it's another year.
    @Test func whatNoLongerFitsIsTheOldest() {
        var b = Book(); for i in 0..<300 { b.walks.insert("20\(10 + i / 12)-\(String(format: "%02d", i % 12 + 1))-07 food") }
        #expect(b.tidied().walks.count == Shown.most); #expect(b.tidied().walks.min()! > b.walks.sorted()[239])
        for i in 0..<200 { b.gone[Self.id(i)] = "20\(10 + i / 12)-\(String(format: "%02d", i % 12 + 1))-07" }; #expect(b.tidied().gone.count == Book.goneAtMost); #expect(b.tidied().gone.values.min()! >= "2021-08-07")
        // Nobody is let back in to make room.
        for i in 0..<40 { b.blocked[Self.id(i, 16)] = Book.Name(name: "Jo", picture: 0, turn: i < 30 ? 1 : 2) }
        #expect(b.tidied().blocked.count == 30 && b.tidied().blocked.values.allSatisfy(Book.isBlocked))
    }
    @Test func theFullestNoteThereCanBeFits() throws {
        // The longest name takes 48 bytes, and none of these can be made any longer.
        let name = String(repeating: "ก", count: Me.longest), days = (0..<60).map { String(format: "2026-%02d-%02d", $0 / 28 + 1, $0 % 28 + 1) }; #expect(Me(name, picture: 0)?.name == name && name.utf8.count == Me.most)
        var b = Book(); b.me = Book.Name(name: name, picture: 999, turn: 1 << 39)
        for i in 0..<Book.friendsAtMost + Book.linksAtMost { b.friends[Self.id(i)] = Book.Tie(maker: false, name: name, picture: 999, print: Self.id(i, 16), secret: Data(repeating: UInt8(i), count: 32), since: days[0]) }
        for i in 100..<100 + Book.linksAtMost { b.links[Self.id(i)] = Book.Link(day: days[0], secret: Data(repeating: UInt8(i), count: 32), turn: 1 << 39) }
        for i in 0..<Book.blockedAtMost + 2 { b.blocked[Self.id(i, 16)] = Book.Name(name: name, picture: 999, turn: 999_999) }
        for i in 0..<Book.goneAtMost { b.gone[Self.id(1000 + i)] = days[i] }
        b.walks = Set(days.map { "\($0) friend" }); #expect(b.tidied() == b)
        let text = try b.text(1 << 53 - 1); print("the fullest note takes \(text.count) of \(Agreed.file.letter) bytes"); #expect(text.count <= Agreed.file.letter); #expect(Book(text, 1 << 53 - 1) == b)
        let along = (0..<Along.most).map { i in KnockTests.fullest(Self.id(i, 16)) }, answers = along.map { Along.Answer(false, to: $0) }
        let shown = try Shown(name: name, picture: 999, walks: Array(b.walks), sweet: Array(b.walks), asked: days[0], along: along, answers: answers).text(1 << 53 - 1); print("the fullest letter takes \(shown.count) of \(Agreed.file.letter) bytes"); #expect(shown.count < Agreed.file.letter * 2 / 3)
    }

    // MARK: From a stranger

    private let days = Days(at(11), cal)
    private func shown(_ fields: String) -> Shown? { Shown(Data("{\"n\":1,\"v\":1,\(fields)}".utf8), 1) }
    @Test func whatIsntTheWayItShouldBeIsLeftOutAndTheRestCounts() throws {
        let odd = try #require(shown(#""name":["Maya"],"picture":"2","walks":[7,null,"2026-05-12 food",{"day":1},"2026-05-12","2026-05-12 food today","2026-05-12 FOOD","soon food","٢٠٢٦-٠٥-١٢ food","2026-05-11 swimming",["x"]],"sweet":"all","asked":5,"where":"Lucky Fold""#))
        #expect(odd.name == nil && odd.picture == -1 && odd.sweet.isEmpty && odd.asked == nil); #expect(odd.now(days).walks == ["2026-05-12 food", "2026-05-11 swimming"], "a kind that only a newer version knows stays for whoever knows it")
        for picture in ["-1", "1000", "1e300", "2.5", "null", "true"] { #expect(shown(#""picture":\#(picture)"#)?.picture == -1, "\(picture)") }; #expect(shown(#""picture":12"#)?.picture == 12)
        // One friend that makes no sense doesn't take the others along.
        let (own, n) = Agreed.text("own"), text = String(decoding: own, as: UTF8.self)
        for (from, to) in [(#""maker":true"#, #""maker":"yes""#), (#""since":"2026-12-25""#, #""since":"soon""#), (#""print":"x-Wm2vCzktX3a8RjYq-lYQ""#, #""print":"x""#), ("QMmvF8Me97", "QMmvF8Me9"), (#""name":"Maya""#, #""name":"!!""#)] {
            let book = try #require(Book(Data(text.replacing(from, with: to).utf8), n)); #expect(book.friends.isEmpty && book.links.count == 1 && book.walks.count == 2 && book.me?.name == "Sam", "\(to)")
        }
        #expect(Book(Data(text.replacing(#""friends":{"#, with: #""friends":{"short":{},"#).utf8), n)?.friends.count == 1); #expect(Book(Data(text.replacing(#""me":{"#, with: #""me":[{"#).replacing(#""turn":1},"n""#, with: #""turn":1}],"n""#).utf8), n)?.me == nil)
    }
    @Test func nobodyShowsMoreThanFiveWeeksOrADayThatHasntCome() throws {
        let all = (-40...3).map { "\(Stall.key(cal.date(byAdding: .day, value: $0, to: at(11))!, cal)) food" }, seen = Shown(name: "Maya", picture: 0, walks: all).now(days).walks
        #expect(seen.first == "2026-05-13 food", "tomorrow is today for somebody further east"); #expect(seen.last == "2026-04-07 food" && seen.count == 37)
        // A thousand of them, and the same one a thousand times.
        let many = (0..<1000).map { i in "\(Stall.key(cal.date(byAdding: .day, value: -(i % 30), to: at(11))!, cal)) \(["food", "green", "swim", "run"][i % 4])\(String(repeating: "a", count: i % 10))" }
        #expect(Shown(name: "Maya", picture: 0, walks: many).now(days).walks.count == Shown.most); #expect(Shown(name: "Maya", picture: 0, walks: Array(repeating: "2026-05-12 food", count: 1000)).now(days).walks.count == 1)
    }
    @Test func theWorstLettersThereCanBeDoNothing() {
        var r = SplitMix(3); let (own, n) = Agreed.text("own"), (friend, m) = Agreed.text("maker to guest")
        for deep in [#"[{"a":"#, "[", #"{"walks":"#] { let text = Data((#"{"n":1,"v":1,"walks":"# + String(repeating: deep, count: 12_000 / deep.count)).utf8); #expect(Shown(text, 1) == nil && Book(text, 1) == nil) }
        let closed = Data((#"{"n":1,"v":1,"name":"Maya","walks":"# + String(repeating: "[", count: 6000) + String(repeating: "]", count: 6000) + "}").utf8); #expect(Shown(closed, 1)?.walks.isEmpty ?? true)
        // Every byte of a good one changed to something else. Whatever comes of it, it's read or it isn't.
        for _ in 0..<2000 {
            var a = own, b = friend; for _ in 0..<Int.random(in: 1...4, using: &r) { a[Int.random(in: 0..<a.count, using: &r)] = UInt8.random(in: 0...255, using: &r); b[Int.random(in: 0..<b.count, using: &r)] = UInt8.random(in: 0...255, using: &r) }
            if let book = Book(a, n)?.joined(with: Book()).tidied() { #expect(book.friends.values.allSatisfy { $0.secret.count == 32 && Me.tidy($0.name) == $0.name }); _ = Kept(book: book).friends(days) }
            if let shown = Shown(b, m)?.now(days) { #expect(shown.walks.allSatisfy { Days.parts($0) != nil } && shown.name.map { Me.tidy($0) == $0 } ?? true) }
        }
    }

    // MARK: Names

    @Test func aNameHasNothingInItThatNobodySees() {
        func name(_ text: String) -> String? { Me(text, picture: 0)?.name }
        #expect(name("Ma\u{200B}ya\u{202E}\u{2066}") == "Maya", "nothing hidden, and nothing that turns the line around"); #expect(name("\u{0007}Ma\ny\ta\u{0000}") == "Ma y a"); #expect(name("\u{E000}Maya\u{10FFFF}") == "Maya")
        for empty in ["\u{3164}", "\u{115F}\u{1160}", "\u{2800}\u{2800}", "\u{200D}\u{200D}", "\u{FE0F}", "\u{E0041}\u{E0042}", "\u{00A0}\u{3000}", "🌿"] { #expect(name(empty) == nil, "\(empty.unicodeScalars.map(\.value))") }
        // A letter carries three marks at most, so none reaches the line above.
        let tall = name("M" + String(repeating: "\u{0336}\u{0301}\u{0489}", count: 200) + "aya"); #expect(tall?.hasSuffix("aya") == true && tall!.count == 4 && tall!.unicodeScalars.count == 7); #expect(name("\u{0301}\u{0301}Maya \u{0336}Jo") == "Maya Jo", "nor sits on the space before it")
        #expect(name("Ma\u{200D}ya\u{FE0F}") == "Ma\u{200D}ya", "a joint between two letters belongs to some scripts, and a color after one to none"); #expect(name("\u{200D}Maya\u{200D}") == "Maya")
    }
    @Test func realNamesStayTheWayTheyAre() {
        for name in ["Jo", "Zoë", "Nguyễn Thị", "Aʻolani", "O'Brien-Smith", "José María", "李小龙", "さくら", "민준", "Дарья", "نور", "עִבְרִית", "प्रिया", "សុខា", "มานี", "ირაკლი", "علی\u{200C}رضا", "ශ්\u{200D}රී", "Jo ❤️", "Mia 👩‍👩‍👧", "Kai 🇧🇷", "Lu 👋🏽"] { #expect(Me(name, picture: 0)?.name == name, "\(name)") }
        // The same letters typed another way are the same name.
        #expect(Me("Zoe\u{0308}", picture: 0) == Me("Zoë", picture: 0))
    }
    @Test func aNameIsNeverLongerThanABoardOrALetterHolds() {
        for long in [String(repeating: "a", count: 5000), String(repeating: "👩‍👩‍👧‍👦", count: 200) + "a", String(repeating: "ก", count: 900), "a" + String(repeating: "👩🏽‍🚀", count: 90), String(repeating: "प्रि", count: 300)] {
            guard let name = Me(long, picture: 0)?.name else { continue }
            #expect(name.count <= Me.longest && name.utf8.count <= Me.most && Me.tidy(name) == name)
        }
        #expect(Me(String(repeating: "9", count: 40) + "a", picture: 0) == nil, "the letter in it has to be one that's shown")
        // Once it's tidy it stays that way, whatever it was.
        var r = SplitMix(9); let bits: [Unicode.Scalar] = ["a", "é", "\u{0301}", "\u{200D}", "\u{200C}", "\u{FE0F}", " ", "\u{202E}", "❤", "👩", "ก", "ิ", "्", "न", "\u{3164}", "7", "\u{1F3FD}"]
        for _ in 0..<5000 { var text = String.UnicodeScalarView(); for _ in 0..<Int.random(in: 1...30, using: &r) { text.append(bits.randomElement(using: &r)!) }; if let name = Me.tidy(String(text)) { #expect(Me.tidy(name) == name, "\(name.unicodeScalars.map { String($0.value, radix: 16) })") } }
    }

    // MARK: Days

    @Test func aLetterHasTheDayTheRestOfTheWorldHas() {
        for (id, year) in [(Calendar.Identifier.buddhist, "2569"), (.gregorian, "2026"), (.persian, "1405"), (.hebrew, "5786"), (.islamicUmmAlQura, "1447")] {
            var here = Calendar(identifier: id); here.timeZone = cal.timeZone; let days = Days(at(11), here), key = Stall.key(at(11), here); #expect(key.hasPrefix(year), "\(key)")
            #expect(days.written(key) == "2026-05-12" && days.here("2026-05-12") == key && days.today == "2026-05-12", "\(id)"); #expect(days.ago("2026-05-12") == 0 && days.ago("2026-05-13") == -1 && days.ago("2026-04-07") == 35 && days.ago("2026-04-06") == nil && days.ago("2026-05-14") == nil)
        }
    }
    @Test func daysAreTheOnesOfWhereThisPhoneIs() {
        // Ten at night in New York is the next day in Tokyo already, and still the same one in Honolulu.
        for (zone, today) in [("America/New_York", "2026-05-12"), ("Asia/Tokyo", "2026-05-13"), ("Pacific/Honolulu", "2026-05-12"), ("Pacific/Kiritimati", "2026-05-13")] { #expect(Days(at(22), calendar(zone)).today == today, "\(zone)") }
        // An hour that's there twice or not at all makes no day go missing.
        let year = (1...12).flatMap { month in (1...31).map { String(format: "2026-%02d-%02d", month, $0) } }
        for (zone, month, day) in [("America/New_York", 3, 8), ("America/New_York", 11, 1), ("America/Santiago", 9, 6), ("Africa/Cairo", 4, 24)] {
            let c = calendar(zone), start = c.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12))!
            for hour in stride(from: 0, to: 48, by: 3) { let days = Days(start + Double(hour) * 3600, c); #expect(year.compactMap(days.ago).sorted() == Array(-1...35), "\(zone) \(hour)") }
        }
    }
}
