import SweetWalkCore
import Foundation
import Testing
@testable import SweetWalk

/// Your key for friends, and where it's kept.
@Suite @MainActor struct PhoneKeysTests {
    private let safe = MadeUpSafe()
    private var ring: PhoneKeys { PhoneKeys(safe: safe.safe) { _ in } }

    @Test func aNewKeyIsOnTheReceiptBeforeItGoesAnywhere() async throws {
        var said: [(line: String, kept: Int)] = []
        let ring = PhoneKeys(safe: safe.safe) { [safe] in said.append(("\($0.to): \($0.sent)", safe.kept.count)) }
        #expect(try ring.keys().isEmpty && said.isEmpty, "looking makes none")
        let key = try await ring.new(); #expect(said.map(\.line) == ["iCloud Keychain: A new key for friends, which only your own devices can open"] && said.first?.kept == 0)
        #expect(try ring.keys().map(\.open) == [key.open] && key.open.count == 32)
    }
    /// Both ends of what makes it travel. One that may not leave this phone would never get to an iPad, and one without a lock would be there for whoever finds the phone after it was switched off.
    @Test func itGoesToYourOtherDevicesAndNowhereElse() async throws {
        let key = try await ring.new(); _ = try ring.keys(); try ring.lose(key); #expect(safe.asked.map(\.what) == ["add", "find", "lose"])
        for (what, how) in safe.asked { #expect(how["class"] == "genp" && how["svce"] == "app.sweetwalk.friends" && ["1", "true"].contains(how["sync"]) && how["agrp"] == nil && how["accc"] == nil, "\(what): \(how)") }
        #expect(safe.asked[0].how["pdmn"] == "ck", "once the phone has been unlocked for the first time, and not tied to this one"); #expect(safe.asked[1].how["m_Limit"] == "m_LimitAll", "all of them, because two devices may each have made one")
    }
    @Test func twoPeopleAgreeAndAStrangerDoesnt() async throws {
        let (yours, theirs, other) = (try await ring.new(), try await ring.new(), ring.once())
        #expect(try yours.agree(with: theirs.open) == theirs.agree(with: yours.open)); #expect(try yours.agree(with: theirs.open) != other.agree(with: yours.open))
        #expect(try ring.keys().count == 2, "one that's for a single letter isn't kept")
    }
    @Test func aThrownAwayKeyIsGoneAndTwiceIsOnce() async throws {
        let (one, other) = (try await ring.new(), try await ring.new()); try ring.lose(one); try ring.lose(one)
        #expect(try ring.keys().map(\.open) == [other.open])
    }
    /// Going on as if there were none would make a second key, and with it somebody your friends don't know.
    @Test func aLockedKeychainIsntAnEmptyOne() async throws {
        let key = try await ring.new(); safe.says = .locked
        #expect(throws: PhoneKeys.Locked.self) { try ring.keys() }; await #expect(throws: PhoneKeys.Locked.self) { try await ring.new() }; #expect(throws: PhoneKeys.Locked.self) { try ring.lose(key) }
        safe.says = .fine; #expect(try ring.keys().map(\.open) == [key.open])
    }
    @Test func whatIsNoKeyIsLeftOut() async throws {
        let key = try await ring.new(); safe.kept["short"] = Data(repeating: 7, count: 31); safe.kept["empty"] = Data()
        #expect(try ring.keys().map(\.open) == [key.open])
    }
}

/// The file about your friends on this phone.
@Suite struct FriendFileTests {
    @Test func itsOnlyOnThisPhoneAndGoneWhenItsCleared() throws {
        let folder = URL.temporaryDirectory.appending(path: "friends \(UUID())"), file = FriendFile(url: folder.appending(path: "friends.sealed")); defer { try? FileManager.default.removeItem(at: folder) }
        #expect(file.load() == nil); file.clear(); try file.save(Data("one".utf8)); try file.save(Data("two".utf8)); #expect(file.load() == Data("two".utf8))
        #expect(try file.url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true, "it's in no backup")
        file.clear(); #expect(file.load() == nil); #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false)).isEmpty)
    }
    @Test func itSaysWhenItCouldntBeWritten() { #expect(throws: (any Error).self) { try FriendFile(url: URL(filePath: "/nowhere/at all/friends.sealed")).save(Data("one".utf8)) } }
}

/// A few boxes for the phones in one test, and the bells beside them. What the real server does with the same letters is tested in the core, against its own code.
/// It answers the way `edge/friends.mjs` does. A bell rings nobody here, and that's what a server without a key for Apple says too.
actor Shelf: Carrier {
    private var boxes: [String: (word: String, n: Int, letter: String)] = [:], bells: [String: (word: String, phones: Set<String>)] = [:]
    private(set) var asked: [(line: String, body: Data)] = []
    func carry(_ ask: Data, line: String) throws -> (status: Int, body: Data) {
        asked.append((line, ask)); let ask = try JSONSerialization.jsonObject(with: ask) as! [String: Any], word = ask["word"] as? String ?? "", box = ask["box"] as? String ?? ""
        func said(_ answer: [String: Any]) throws -> (status: Int, body: Data) { (200, try JSONSerialization.data(withJSONObject: answer)) }
        if let all = ask["boxes"] as? [String] { return try said(["boxes": all.map { at -> Any in boxes[at].map { ["n": $0.n, "letter": $0.letter] as [String: Any] } ?? NSNull() }]) }
        if let there = boxes[box], there.word != word { return (404, Data()) }
        if let there = bells[box], there.word != word { return (404, Data()) }
        switch ask["do"] as? String {
        case "empty": boxes[box] = nil; return try said(["is": "empty"])
        case "write":
            guard let n = ask["n"] as? Int, let letter = ask["letter"] as? String else { return (404, Data()) }
            if let there = boxes[box], there.n >= n { return try said(["is": there.letter == letter ? "written" : "newer"]) }
            boxes[box] = (word, n, letter); return try said(["is": "written"])
        case "bell":
            guard let phone = ask["phone"] as? String else { return (404, Data()) }
            bells[box, default: (word, [])].phones.insert(phone); return try said(["is": "hung"])
        case "unbell":
            if let phone = ask["phone"] as? String { bells[box]?.phones.remove(phone) } else { bells[box] = nil }
            if bells[box]?.phones.isEmpty == true { bells[box] = nil }; return try said(["is": "down"])
        case "ring": return bells[box] == nil ? (404, Data()) : try said(["is": "silent"])
        case let other: Issue.record("These boxes don't know what to do about \(other ?? "nothing")"); return (404, Data())
        }
    }
}

/// All of the phone's own parts together, on two phones: the key, the file, the letters and what the pages read from.
@Suite @MainActor struct TwoPhonesTests {
    private let shelf = Shelf(), folder = URL.temporaryDirectory.appending(path: "two phones \(UUID())")
    /// With the same key and file it's the same phone, once the app has been closed and opened again.
    private func book(_ safe: MadeUpSafe, _ file: FriendFile) -> FriendBook { FriendBook(Letters(page: URL(string: "https://walk.example.com/friend")!, ring: PhoneKeys(safe: safe.safe) { _ in }, carrier: shelf, drawer: file)) }

    @Test func fromALinkToLettingGo() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (sams, mayas) = (MadeUpSafe(), MadeUpSafe()), files = ["sam", "maya"].map { FriendFile(url: folder.appending(path: "\($0).sealed")) }, sam = book(sams, files[0]), maya = book(mayas, files[1])
        await sam.does(.call(Me("Sam Exampleson", picture: 3)!)); await sam.getLink(); let link = try #require(sam.link); #expect(Friends.isLink(link) && sam.friends?.people.isEmpty == true)
        await maya.open(link); let who = try #require(maya.friends?.invitations.first); #expect(who.name == "Sam Exampleson" && maya.friends?.from == who.id)
        await maya.does(.call(Me("Maya of Nowhere", picture: 2)!)); #expect(await maya.does(.answer(who.id, true)) && maya.friends?.people.map(\.name) == ["Sam Exampleson"])
        await sam.look(); #expect(sam.friends?.people.map(\.name) == ["Maya of Nowhere"] && sam.friends?.saidYes.count == 1); #expect(sams.kept.count == 1 && mayas.kept.count == 1)
        // Somebody else with the same link is too late, and the app says so.
        let late = book(MadeUpSafe(), FriendFile(url: folder.appending(path: "late.sealed"))); await late.open(link); #expect(late.noWay == .usedUp)
        // Neither key is anywhere but in the keychain, and neither is what the link had in it.
        let secrets = [sams.kept.values.first!, mayas.kept.values.first!, try #require(link.fragment.flatMap { Data(base64Encoded: $0.replacing("-", with: "+").replacing("_", with: "/") + "=") })]
        let out = await shelf.asked.flatMap { [$0.body, Data($0.line.utf8)] } + files.compactMap { $0.load() }; #expect(out.count > 10)
        for secret in secrets { for form in [secret, Data(secret.base64EncodedString().dropLast().utf8), Data(secret.base64EncodedString().dropLast().replacing("+", with: "-").replacing("/", with: "_").utf8), Data(secret.map { String(format: "%02x", $0) }.joined().utf8)] { #expect(out.allSatisfy { $0.range(of: form) == nil }) } }
        // Long names, because in this much noise a short one turns up by itself every few runs.
        let parts = try files.flatMap { file in let all = try #require(file.load()), sealed = try #require((JSONSerialization.jsonObject(with: all) as? [String: Any])?["sealed"] as? String); return [all, try #require(Data(base64Encoded: sealed))] }
        for name in ["Exampleson", "Nowhere"] { #expect(parts.allSatisfy { $0.range(of: Data(name.utf8)) == nil }, "neither file says anybody's name") }
        // The app was closed. It knows them by itself, without asking anybody.
        let before = await shelf.asked.count, again = book(sams, files[0]); await again.knows(); #expect(again.friends?.people.map(\.name) == ["Maya of Nowhere"]); #expect(await shelf.asked.count == before)
        await again.forget(); #expect(sams.kept.isEmpty && files[0].load() == nil && again.friends == nil); await maya.look(); #expect(maya.friends?.walks.isEmpty == true)
    }
}

/// A made-up town that remembers what it was asked, and can be told to wait or to say no.
actor CountedTown: Crew {
    private let town: StandIn
    private(set) var asked: [String] = []
    private var isHeld = false, waiting: [CheckedContinuation<Void, Never>] = [], no: NotDone.Why?
    init(_ town: StandIn.Town = .all, now: Date = .now, meet: Date? = nil) { self.town = StandIn(town, now: now, meet: meet) }
    func hold() { isHeld = true }
    func letGo() { isHeld = false; let all = waiting; waiting = []; all.forEach { $0.resume() } }
    func say(no: NotDone.Why?) { self.no = no }
    private func ask(_ what: String) async throws { asked.append(what); if isHeld { await withCheckedContinuation { waiting.append($0) } }; if let no { throw NotDone(no) } }
    func known() async -> Friends? { asked.append("known"); return await town.known() }
    func hasNobody() async -> Bool { asked.append("hasNobody"); return await town.hasNobody() }
    func look() async throws -> Friends { try await ask("look"); return try await town.look() }
    func does(_ deed: Deed) async throws -> Friends { try await ask("does"); return try await town.does(deed) }
    func link() async throws -> URL { try await ask("link"); return try await town.link() }
    func open(_ link: URL) async throws -> Friends { try await ask("open"); return try await town.open(link) }
    func forget() async { asked.append("forget"); await town.forget() }
    func finish() { asked.append("finish") }
}

/// What the pages about friends read from. Nobody is asked before there's a reason to, and what's on the board is what has happened.
@Suite @MainActor struct FriendBookTests {
    private let theirs = URL(string: "sweetwalk://friend#sams")!, noon = Date(timeIntervalSince1970: 1_798_056_000)
    private func until(_ is: () async -> Bool) async throws { for _ in 0..<200 { if await `is`() { return }; try await Task.sleep(for: .milliseconds(10)) }; throw NotDone() }

    /// For whoever has no friends in here, opening the app has nothing to do with any.
    @Test func openingTheAppAsksNobody() async {
        let crew = CountedTown(.nobody), book = FriendBook(crew); for hours in [0.0, 1, 30, 300] { await book.wake(now: noon + hours * 3600) }
        #expect(await Set(crew.asked) == ["known", "finish"]); #expect(book.friends == nil && !book.hasFriends)
    }
    /// "With a friend" says how to add one to whoever has none, also in a copy that has never been on the friends' page. No server hears of it, and where nobody can say it stays quiet.
    @Test func whoeverNeverHadAFriendIsToldHowToAddOne() async {
        for (town, hasNone) in [(StandIn.Town.nobody, true), (.all, false), (.away, false)] {
            let crew = CountedTown(town), book = FriendBook(crew); await book.wake(now: noon); #expect(!book.hasNone, "\(town): nobody has wanted to know yet"); let before = await crew.asked.count { $0 == "look" }
            await book.looksForAny(); #expect(book.hasNone == hasNone, "\(town)"); #expect(await crew.asked.count { $0 == "look" } == before, "\(town)")
        }
        let book = FriendBook(CountedTown(.all)); await book.look(); #expect(!book.hasNone); await book.forget(); #expect(book.hasNone)
    }
    /// With a friend it looks each time. They may have asked them along, and it's not said that their phone could say so.
    @Test func withAFriendItLooksEachTime() async {
        let crew = CountedTown(.asked), book = FriendBook(crew); var heard: [Int] = []; book.hears = { heard.append($0.asksYou.count) }
        for minutes in [0.0, 1, 30] { await book.wake(now: noon + minutes * 60) }
        #expect(await crew.asked.count { $0 == "look" } == 3); #expect(book.hasFriends && heard.last == 1)
        // Nobody can be reached, and nothing that was known is lost by that.
        await crew.say(no: .away); await book.wake(now: noon + 3600); #expect(book.isAway && book.friends?.asksYou.count == 1)
    }
    /// Somebody may have said yes to it, and that's kept for a week. So once a day is enough, and when nobody answers it's tried again the next time.
    @Test func aLinkThatsOutIsLookedForOnceADay() async throws {
        let crew = CountedTown(.nobody), book = FriendBook(crew); await book.does(.call(Me("Jo", picture: 1)!)); await book.getLink(); #expect(book.link != nil && book.friends?.isWaiting == true)
        func looks() async -> Int { await crew.asked.count { $0 == "look" } }
        await crew.say(no: .away); await book.wake(now: noon); await book.wake(now: noon + 60); #expect(await looks() == 2 && book.isAway)
        await crew.say(no: nil); await book.wake(now: noon + 120); await book.wake(now: noon + 23 * 3600); #expect(await looks() == 3 && !book.isAway)
        await book.wake(now: noon + 25 * 3600); #expect(await looks() == 4)
    }
    @Test func aFriendsLinkBecomesAnInvitation() async {
        let book = FriendBook(CountedTown(.nobody)); await book.open(theirs)
        #expect(book.friends?.invitations.map(\.name) == ["Sam"] && book.friends?.from == "d4" && book.opening == nil && book.noWay == nil)
        // It was put off before, and now they've opened it once more. So they want to see it.
        book.putOff("d4"); await book.open(theirs); #expect(book.later.isEmpty)
    }
    /// Until it's clear who it's from it can be tried again, and it stays until they've read why.
    @Test func aLinkThatLeadsNowhereSaysWhy() async {
        let crew = CountedTown(.nobody), book = FriendBook(crew); await crew.say(no: .away); await book.open(theirs)
        #expect(book.noWay == .away && book.opening == theirs && book.friends == nil); await crew.say(no: nil); await book.open(theirs); #expect(book.noWay == nil && book.opening == nil && book.friends?.invitations.count == 1)
        for why in [NotDone.Why.usedUp, .yours] { await crew.say(no: why); await book.open(theirs); #expect(book.noWay == why); book.closeLink(); #expect(book.noWay == nil && book.opening == nil) }
    }
    /// They've gone to another page in the meantime. What comes back then isn't put in front of them.
    @Test func nobodyHearsAboutALinkTheyveLeft() async throws {
        let crew = CountedTown(.nobody), book = FriendBook(crew); await crew.hold(); await crew.say(no: .usedUp)
        let opening = Task { await book.open(theirs) }; try await until { await crew.asked.contains("open") }; #expect(book.opening == theirs)
        book.closeLink(); await crew.letGo(); await opening.value; #expect(book.noWay == nil && book.opening == nil)
    }
    /// Two had the same link, and the other one was first.
    @Test func whoeverWasTooLateHearsIt() async {
        let crew = CountedTown(.invited), book = FriendBook(crew); await book.look(); await crew.say(no: .usedUp)
        #expect(await !book.does(.answer("d4", true))); #expect(book.noWay == .usedUp && book.failed?.why == .usedUp)
    }
    /// Erasing is over at once, whatever was on its way, and nothing that comes back afterwards brings anybody back.
    @Test func forgettingIsOverAtOnce() async throws {
        let crew = CountedTown(.joined), book = FriendBook(crew); await book.look(); book.putOff("b2"); #expect(book.friends?.people.count == 4)
        await crew.hold(); let looking = Task { await book.look() }; try await until { await crew.asked.count { $0 == "look" } == 2 }
        let forgetting = Task { await book.forget() }; try await until { await crew.asked.contains("forget") }
        #expect(book.friends == nil && book.later.isEmpty, "while somebody's still looking"); await crew.letGo(); await looking.value; await forgetting.value
        #expect(book.friends == nil && !book.isAway && book.link == nil); await book.look(); #expect(book.friends == { var none = Friends(); none.areSamples = true; return none }())
    }
    /// A thumb that taps twice says it once, and what went wrong is told until they've moved on.
    @Test func theSameThingTwiceAtOnceIsOnce() async throws {
        let crew = CountedTown(.all), book = FriendBook(crew); await crew.hold()
        let asks = Deed.askAlong("a1", Along(what: "dumplings", place: "Lucky Fold", at: Dot(40.7323, -73.9874), meet: .now + 3600, zone: nil)), one = Task { await book.does(asks) }; try await until { await crew.asked.contains("does") }
        #expect(await !book.does(asks)); #expect(book.underWay == [asks]); await crew.letGo(); #expect(await one.value); #expect(book.underWay.isEmpty && book.friends?.asks.map(\.friend) == ["a1"])
        #expect(await crew.asked.count { $0 == "does" } == 1); await crew.say(no: .away); await book.does(.remove("a1")); #expect(book.failed == .init(deed: .remove("a1"), why: .away) && book.friends?.people.count == 4)
        book.moveOn(); #expect(book.failed == nil)
    }
}
