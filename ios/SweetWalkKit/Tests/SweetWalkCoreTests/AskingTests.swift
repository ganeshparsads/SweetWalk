#if os(macOS)
import Foundation
import Testing
@testable import SweetWalkCore

/// "You say yes to dumplings with Maya. Maya's phone says so at once, and Maya answers right there." Two phones, the server's own code between them, and a made-up Apple that's as strict as the real one.
@Suite struct AskingTests {
    private func pair(_ world: World = World(), rings: Bool = true) async throws -> (sam: Phone, maya: Phone) {
        let sam = try await Phone(world).call("Sam", 3), maya = try await Phone(world).call("Maya", 2); if rings { try await sam.mayShow(); try await maya.mayShow() }; try await sam.befriend(maya); return (sam, maya)
    }
    /// Somebody who shares no line with this app, and who has a phone that Apple knows.
    private func priya(_ world: World = World()) async throws -> (sam: Phone, phone: PhoneName) {
        let sam = try await Phone(world).call("Sam", 3).mayShow(), phone = PhoneName(Data(repeating: 5, count: 32), isTest: false); try await world.stranger("Priya", "yes", sam.crew.link().absoluteString); _ = try await sam.crew.look()
        _ = try await world.strangerSees("Priya"); try await world.apple(has: phone); try await world.stranger("Priya", "hang", phone.bytes.base64url); return (sam, phone)
    }
    private func friend(_ phone: Phone) async throws -> Friend.ID { try #require(await phone.crew.known()?.people.first).id }
    private func said(_ phone: Phone, now: Date? = nil) async throws -> [String] { try await phone.heard(now: now).map { $0?.note.map { "\($0.title) / \($0.body)" } ?? "nothing" } }
    private let plan = "Dumplings at Lucky Fold, tomorrow (Wednesday) at 12:10."

    // MARK: Asked, and answered

    @Test func aFriendWhosAskedIsToldAtOnceAndTheAskerHearsBack() async throws {
        for isIn in [true, false] {
            let (sam, maya) = try await pair(), asked = try await sam.crew.does(.askAlong(friend(sam), lunch())); #expect(asked.asks == [Invite(friend: asked.people[0].id, along: lunch(), hasRung: true)] && asked.asksYou.isEmpty)
            #expect(try await said(maya) == ["Sam / \(plan) Coming?"]); #expect(try await said(sam).isEmpty)
            // Maya answers the notification. Her phone hasn't read the letter yet, so that comes first.
            let heard = try #require(try await maya.heard().first ?? nil), answered = try await maya.crew.does(.reply(friend(maya), heard.answer(isIn))); #expect(answered.asksYou == [Invite(friend: answered.people[0].id, along: lunch(), isIn: isIn)])
            #expect(try await said(sam) == [isIn ? "Maya's in / \(plan)" : "Maya can't / \(plan)"]); #expect(try await sam.crew.look().asks.map(\.isIn) == [isIn]); #expect(try await maya.crew.look().asksYou.map(\.isIn) == [isIn])
            // Nobody says that somebody has seen it, or hasn't answered.
            #expect(try await sam.world.rang().count == 2); for _ in 0..<3 { sam.world.pass(days: 0.2); _ = try await sam.crew.look(); _ = try await maya.crew.look() }; #expect(try await sam.world.rang().count == 2)
        }
    }
    /// Written from what both sides agreed on, and by nobody who has seen a line of this.
    @Test func itWorksWithSomebodyWhoSharesNoLineWithThisApp() async throws {
        let (sam, phone) = try await priya(), world = sam.world, id = try await friend(sam); #expect(try await sam.crew.does(.askAlong(id, lunch())).asks.map(\.hasRung) == [true]); #expect(try await world.rang().map(\.phone) == [phone.bytes.base64url])
        let meet = Int(lunch().meet.timeIntervalSince1970), sees = try await world.strangerSees("Priya"); #expect(sees.first?.along == [World.Seen.Asks(id: lunch().id, for: "dumplings", place: "Lucky Fold", at: "40.73230,-73.98740", meet: meet, zone: "America/New_York")] && sees.first?.asked == "2026-05-12")
        try await world.stranger("Priya", "in"); #expect(try await sam.crew.look().asks.map(\.isIn) == [true]); #expect(try await said(sam) == ["Priya's in / \(plan)"]); try await world.stranger("Priya", "cant"); #expect(try await sam.crew.look().asks.map(\.isIn) == [false]); #expect(try await said(sam).last == "Priya can't / \(plan)")
        // And the other way round: asked, moved by little and by much, and called off.
        try await world.stranger("Priya", "asks", #"{"id":"AAAAAAAAAAAAAAAAAAAAAA","for":"coffee","place":"Slow Pour","at":"40.73000,-73.99000","meet":\#(meet + 7200),"zone":"America/New_York"}"#); let asks = try await sam.crew.look().asksYou; #expect(asks.map(\.along.place) == ["Slow Pour"] && asks[0].isIn == nil)
        #expect(try await said(sam).last == "Priya / Coffee at Slow Pour, tomorrow (Wednesday) at 2:10. Coming?"); _ = try await sam.crew.does(.reply(id, .init(id: asks[0].id, isIn: true, meet: asks[0].along.meet))); #expect(try await world.strangerSees("Priya").first?.answers == [.init(id: asks[0].id, in: true, meet: meet + 7200, at: "40.73000,-73.99000")])
        try await world.stranger("Priya", "moves", "\(meet + 7800)"); #expect(try await sam.crew.look().asksYou.map(\.isIn) == [true]); #expect(try await said(sam).count == 3); try await world.stranger("Priya", "moves", "\(meet + 9000)"); #expect(try await said(sam).last == "Priya moved it / Coffee at Slow Pour, tomorrow (Wednesday) at 2:40. Coming?"); #expect(try await sam.crew.look().asksYou.map(\.isIn) == [nil])
        try await world.stranger("Priya", "off"); #expect(try await said(sam).last == "Priya called it off / Coffee at Slow Pour, tomorrow (Wednesday) at 2:40."); #expect(try await sam.crew.look().asksYou.map(\.along.isOff) == [true])
    }
    /// The letter has everything, so it's there before anybody's phone says so.
    @Test func theLetterIsThereBeforeTheBellRings() async throws {
        let (sam, maya) = try await pair(); sam.wire.forget(); _ = try await sam.crew.does(.askAlong(friend(sam), lunch())); #expect(sam.wire.asked.map(\.does) == ["read", "write", "ring"])
        // And the bell on its own does nothing: whoever only knocks has asked nobody to anything.
        let (jo, _) = try await priya(); try await jo.world.stranger("Priya", "ring", #"{"is":"asks","id":"AAAAAAAAAAAAAAAAAAAAAA","for":"coffee","place":"Slow Pour","meet":\#(Int(lunch().meet.timeIntervalSince1970)),"zone":"America/New_York"}"#)
        #expect(try await said(jo).count == 1); let before = try await jo.crew.look(); #expect(before.asksYou.isEmpty && before.askedYou.isEmpty); let after = try await jo.crew.does(.reply(friend(jo), .init(id: "AAAAAAAAAAAAAAAAAAAAAA", isIn: true, meet: lunch().meet))); #expect(after == before); #expect(try await jo.world.strangerSees("Priya").first?.answers == []); _ = maya
    }

    // MARK: Moved, called off, and over

    /// Less than ten minutes only changes the letter. It counts from what they were told last, so many small steps come to a big one.
    @Test func aTimeThatMovesByMoreThanTenMinutesAsksAgain() async throws {
        let (sam, maya) = try await pair(), id = try await friend(sam); func asks(_ minutes: Double) async throws -> Friends { try await sam.crew.does(.askAlong(id, lunch(lunch().meet + minutes * 60))) }; _ = try await asks(0)
        _ = try await maya.crew.does(.reply(friend(maya), .init(id: lunch().id, isIn: true, meet: lunch().meet))); #expect(try await sam.crew.look().asks.map(\.isIn) == [true])
        #expect(try await asks(6).asks.map(\.isIn) == [true], "and what she said still counts"); #expect(try await said(maya).count == 1); #expect(try await maya.crew.look().asksYou.map(\.along.meet) == [lunch().meet + 360]); #expect(try await asks(10).asks.map(\.isIn) == [true]); #expect(try await said(maya).count == 1)
        let moved = try await asks(12); #expect(moved.asks.map(\.isIn) == [nil] && moved.asks.map(\.hasRung) == [true]); #expect(try await said(maya).last == "Sam moved it / Dumplings at Lucky Fold, tomorrow (Wednesday) at 12:22. Coming?"); #expect(try await maya.crew.look().asksYou.map(\.isIn) == [nil])
        #expect(try await asks(4).asks.map(\.isIn) == [true], "back to the time she said yes to"); #expect(try await said(maya).count == 2); _ = try await asks(0); #expect(try await said(maya).count == 3)
        // Another place is another plan, also at the same time, and what she said was about the first one.
        let elsewhere = Along(id: lunch().id, what: "dumplings", place: "Crumb & Sons", at: Dot(40.71, -73.99), meet: lunch().meet, zone: lunch().zone); #expect(try await sam.crew.does(.askAlong(id, elsewhere)).asks.map(\.isIn) == [nil]); #expect(try await said(maya).last == "Sam moved it / Dumplings at Crumb & Sons, tomorrow (Wednesday) at 12:10. Coming?")
        let sees = try #require(try await maya.crew.look().asksYou.first); #expect(sees.isIn == nil); _ = try await maya.crew.does(.reply(friend(maya), Along.Answer(true, to: lunch()))); #expect(try await sam.crew.look().asks.map(\.isIn) == [nil], "an answer to the board that was up before"); _ = try await maya.crew.does(.reply(friend(maya), Along.Answer(true, to: sees.along))); #expect(try await sam.crew.look().asks.map(\.isIn) == [true])
        // The same once more says nothing.
        let count = try await said(maya).count; sam.wire.forget(); _ = try await sam.crew.does(.askAlong(id, elsewhere)); #expect(sam.wire.asked.map(\.does) == ["read"]); #expect(try await said(maya).count == count)
    }
    @Test func whatsCalledOffIsToldAndNeverAskedAboutAgain() async throws {
        let (sam, maya) = try await pair(), id = try await friend(sam); _ = try await sam.crew.does(.askAlong(id, lunch())); _ = try await maya.crew.does(.reply(friend(maya), .init(id: lunch().id, isIn: true, meet: lunch().meet)))
        let off = try await sam.crew.does(.callOff(id, lunch().id)); #expect(off.asks.isEmpty && off.asked.isEmpty); #expect(try await said(maya).last == "Sam called it off / \(plan)"); let sees = try await maya.crew.look(); #expect(sees.asksYou.map(\.along.isOff) == [true] && sees.askedYou.isEmpty)
        // An answer to that comes too late, and nobody hears it. Calling off twice is once, and what was never asked can't be called off.
        let count = try await sam.world.rang().count; _ = try await maya.crew.does(.reply(friend(maya), .init(id: lunch().id, isIn: false, meet: lunch().meet))); _ = try await sam.crew.does(.callOff(id, lunch().id)); _ = try await sam.crew.does(.callOff(id, "AAAAAAAAAAAAAAAAAAAAAA")); #expect(try await sam.world.rang().count == count)
        // The next one is another one.
        _ = try await sam.crew.does(.askAlong(id, lunch(id: Along.newID()))); #expect(try await said(maya).last == "Sam / \(plan) Coming?")
    }
    @Test func afterTheTimeToMeetNothingIsSentOrShownAnyMore() async throws {
        let (sam, maya) = try await pair(), id = try await friend(sam); _ = try await sam.crew.does(.askAlong(id, lunch())); sam.world.now = lunch().meet - 60; #expect(try await maya.crew.look().asksYou.count == 1); #expect(try await said(maya) != ["nothing"])
        sam.world.now = lunch().meet; let count = try await sam.world.rang().count; for phone in [sam, maya] { let sees = try await phone.crew.look(); #expect(sees.asks.isEmpty && sees.asksYou.isEmpty && sees.askedYou.isEmpty && sees.asked.isEmpty) }; #expect(try await said(maya) == ["nothing"], "and what still lies there stays quiet")
        _ = try await maya.crew.does(.reply(friend(maya), .init(id: lunch().id, isIn: true, meet: lunch().meet))); _ = try await sam.crew.does(.callOff(id, lunch().id)); await #expect(throws: NotDone.self) { try await sam.crew.does(.askAlong(id, lunch())) }; #expect(try await sam.world.rang().count == count)
        // The next letter doesn't have it any more, and doesn't say that somebody was asked either.
        try await sam.show(.food, "2026-05-13"); let letter = try await maya.crew.look(); #expect(letter.walks.count == 1 && letter.askedYou.isEmpty)
    }
    /// Can't, on a notification that's been lying there since before it moved.
    @Test func anAnswerIsAboutTheTimeTheyWereTold() async throws {
        let (sam, maya) = try await pair(), id = try await friend(sam); _ = try await sam.crew.does(.askAlong(id, lunch())); let old = try #require(try await maya.heard().first ?? nil); _ = try await sam.crew.does(.askAlong(id, lunch(at(15, day: 13)))); let count = try await sam.world.rang().count
        #expect(try await maya.crew.does(.reply(friend(maya), old.answer(false))).asksYou.map(\.isIn) == [nil]); #expect(try await sam.crew.look().asks.map(\.isIn) == [nil]); #expect(try await sam.world.rang().count == count)
    }

    // MARK: When a phone can't be told

    @Test func withoutABellNothingIsLostAndNothingIsClaimed() async throws {
        let (sam, maya) = try await pair(rings: false), id = try await friend(sam); #expect(try await sam.crew.does(.askAlong(id, lunch())).asks.map(\.hasRung) == [false]); #expect(try await sam.world.rang().isEmpty); #expect(try await maya.crew.look().asksYou.map(\.along) == [lunch()], "the letter has it")
        // It's not tried again and again. Once her phone may show something, the next thing there is to say does ring.
        sam.wire.forget(); _ = try await sam.crew.look(); #expect(!sam.wire.asked.contains { $0.does == "ring" }); try await maya.mayShow(); _ = try await sam.crew.does(.callOff(id, lunch().id)); #expect(try await said(maya) == ["Sam called it off / \(plan)"])
    }
    @Test func withoutANetNobodyWasAskedAndItSaysSo() async throws {
        let (sam, maya) = try await pair(), id = try await friend(sam); sam.wire.fail { _ in .lost }; await #expect(throws: NotDone.self) { try await sam.crew.does(.askAlong(id, lunch())) }; #expect(await sam.crew.known()?.asks.isEmpty == true); sam.wire.fail(nil); #expect(try await maya.crew.look().asksYou.isEmpty)
        // The letter got there and the knock didn't: she's been asked, and Sam isn't told that her phone said so. The next look rings.
        sam.wire.fail { $0.does == "ring" ? .lost : nil }; #expect(try await sam.crew.does(.askAlong(id, lunch())).asks.map(\.hasRung) == [false]); #expect(try await maya.crew.look().asksYou.count == 1); sam.wire.fail(nil); #expect(try await sam.again().crew.look().asks.map(\.hasRung) == [true]); #expect(try await said(maya) == ["Sam / \(plan) Coming?"])
    }
    /// Each time it may have rung there, so it isn't tried for ever.
    @Test func whatNobodyAnswersForIsTriedThreeTimes() async throws {
        let (sam, maya) = try await pair(), id = try await friend(sam); sam.wire.fail { $0.does == "ring" ? .mute : nil }; sam.wire.forget(); _ = try await sam.crew.does(.askAlong(id, lunch())); for _ in 0..<6 { _ = try await sam.crew.look() }
        #expect(sam.wire.asked.count { $0.does == "ring" } == 6, "three times, and each once more because no answer came"); #expect(await sam.crew.known()?.asks.map(\.hasRung) == [false]); #expect(try await Set(sam.world.rang().map(\.about)).count == 1, "on her phone each takes the place of the one before"); _ = maya
        // Moved before anybody could be told: then the new time goes out, and as a question like the first.
        let (jo, _) = try await pair(), other = try await friend(jo); jo.wire.fail { $0.does == "ring" ? .lost : nil }; _ = try await jo.crew.does(.askAlong(other, lunch())); _ = try await jo.crew.does(.askAlong(other, lunch(lunch().meet + 300))); jo.wire.fail(nil); _ = try await jo.crew.look(); let rang = try await jo.world.rang(); #expect(rang.count == 1)
        _ = try await jo.crew.does(.askAlong(other, lunch(at(15, day: 13)))); #expect(try await jo.world.rang().count == 2)
    }
    /// Whatever breaks off, a look afterwards has everything as it says, and doing it again works.
    @Test func whateverBreaksOffWithAnInvitationHasntHappened() async throws {
        let deeds: [(String, @Sendable (Phone, Friend.ID) async throws -> Friends)] = [("asks", { try await $0.crew.does(.askAlong($1, lunch(id: "AAAAAAAAAAAAAAAAAAAAAA"))) }), ("moves", { try await $0.crew.does(.askAlong($1, lunch(at(15, day: 13)))) }), ("off", { try await $0.crew.does(.callOff($1, lunch().id)) }), ("says", { try await $0.crew.does(.reply($1, .init(id: "BBBBBBBBBBBBBBBBBBBBBA", isIn: true, meet: lunch().meet))) })]
        for (name, deed) in deeds { for isMute in [true, false] { for step in 0..<8 {
            let (sam, maya) = try await pair(), id = try await friend(sam); _ = try await sam.crew.does(.askAlong(id, lunch())); _ = try await maya.crew.does(.askAlong(friend(maya), lunch(id: "BBBBBBBBBBBBBBBBBBBBBA"))); let before = try await sam.crew.look(), there = try await maya.crew.look(), count = Count(); #expect(before.asksYou.count == 1)
            sam.wire.fail { _ in count.next() >= step ? (isMute ? .mute : .lost) : nil }; let said = try? await deed(sam, id); sam.wire.fail(nil)
            // A knock that didn't get through isn't a reason to say that nothing has happened: the letter is there.
            if let said { #expect(step > 1, "\(name)"); let sees = try await maya.crew.look(); #expect(sees != there); #expect(try await sam.crew.look().asks.map(\.along) == said.asks.map(\.along)); break }
            #expect(await sam.crew.known() == before, "\(name) \(step)"); #expect(try await sam.crew.look() == before, "\(name) \(step) \(isMute)"); #expect(try await maya.crew.look() == there, "\(name) \(step) \(isMute)")
            let after = try await deed(sam, id); #expect(after != before); #expect(try await sam.crew.look() == after, "\(name) \(step)"); #expect(try await maya.crew.look() != there)
        } } }
    }

    // MARK: Who may ring

    @Test func aBellHangsWhileThePhoneMayShowSomethingAndNoLonger() async throws {
        let world = World(), sam = try await Phone(world).call("Sam"), maya = try await Phone(world).call("Maya"); try await sam.befriend(maya); #expect(try await world.bells().isEmpty); try await maya.mayShow(); #expect(try await world.bells().map(\.phone) == [maya.name.bytes.base64url])
        // It comes back every time the app starts, and that asks nobody anything. After a week it's said once more, so the server doesn't throw it away.
        maya.wire.forget(); try await maya.mayShow(); await maya.again().crew.hears(as: maya.name); #expect(maya.wire.asked.isEmpty); world.pass(days: 6); _ = try await maya.crew.look(); #expect(!maya.wire.asked.contains { $0.does == "bell" }); world.pass(days: 1); _ = try await maya.crew.look(); #expect(maya.wire.asked.count { $0.does == "bell" } == 1)
        // Whoever becomes a friend later may ring as well, and a phone that Apple calls something else now is only there once.
        let jo = try await Phone(world).call("Jo"); try await jo.befriend(maya); #expect(try await world.bells().count == 2); let other = PhoneName(Data(repeating: 9, count: 32), isTest: true); await maya.crew.hears(as: other); let there = try await world.bells(); #expect(there.count == 2 && there.allSatisfy { $0.phone == other.bytes.base64url && $0.apple == "test" })
        // Notifications are off in Settings now. If that doesn't get through, the next look takes it down.
        maya.wire.fail { _ in .lost }; try await maya.mayShow(false); #expect(try await world.bells().count == 2); maya.wire.fail(nil); _ = try await maya.crew.look(); #expect(try await world.bells().isEmpty)
        #expect(try await sam.crew.does(.askAlong(friend(sam), lunch(world.now + 3600))).asks.map(\.hasRung) == [false])
    }
    /// Apple has two services, and a phone's name is only good at one of them. A copy that Xcode has put on a phone says which in the file it brought along, between bytes that aren't text. One from TestFlight or the App Store has no such file.
    @Test func whichOfApplesServicesAPhoneIsFrom() {
        func file(_ said: String) -> Data { Data([0x30, 0x82, 0xFF, 0x00]) + Data("<dict>\n\t<key>aps-environment</key>\n\t<string>\(said)</string>\n</dict>".utf8) + Data([0xFE, 0x00, 0xC3]) }
        #expect(PhoneName.isTest(profile: file("development"))); #expect(!PhoneName.isTest(profile: file("production")))
        for other in [nil, Data(), Data("<key>get-task-allow</key><true/>".utf8), file("")] { #expect(!PhoneName.isTest(profile: other)) }
    }
    @Test func twoDevicesOfOnePersonBothSayIt() async throws {
        let (sam, maya) = try await pair(), pad = Phone(maya.world, ring: maya.ring); _ = try await pad.crew.look(); try await pad.mayShow(); _ = try await sam.crew.does(.askAlong(friend(sam), lunch())); #expect(try await said(maya).count == 1); #expect(try await said(pad) == said(maya)); try await pad.mayShow(false); #expect(try await maya.world.bells().contains { $0.phone == maya.name.bytes.base64url }, "and one of them can stop")
        // What one of them has asked, the other one knows of and doesn't ask again.
        let other = Phone(sam.world, ring: sam.ring); #expect(try await other.crew.look().asks.map(\.along) == [lunch()]); #expect(try await said(maya).count == 1)
    }
    /// S2 of what we promised: at once, before it even returns, and then it's as if there had never been one.
    @Test func whoeverIsRemovedOrBlockedCantRingAnyMore() async throws {
        for isBlocked in [false, true] {
            let (sam, maya) = try await pair(), hers = maya.wire; _ = try await sam.crew.does(isBlocked ? .block(friend(sam), true) : .remove(friend(sam))); #expect(try await sam.world.bells().map(\.phone) == [maya.name.bytes.base64url]); #expect(await sam.crew.knockers() == [])
            hers.forget(); #expect(try await maya.crew.does(.askAlong(friend(maya), lunch())).asks.map(\.hasRung) == [false], "and to Maya it looks like a phone without notifications"); #expect(hers.asked.last?.does == "ring"); #expect(try await said(sam).isEmpty); #expect(try await sam.world.rang().isEmpty)
        }
        // It breaks off: then she's still a friend, and her bell hangs again after the next look.
        let (sam, maya) = try await pair(); sam.wire.fail { $0.does == "empty" ? .lost : nil }; await #expect(throws: NotDone.self) { try await sam.crew.does(.remove(friend(sam))) }; sam.wire.fail(nil); _ = try await sam.crew.look(); #expect(try await sam.world.bells().count == 2); #expect(try await maya.crew.does(.askAlong(friend(maya), lunch())).asks.map(\.hasRung) == [true])
    }
    @Test func forgettingEverythingTakesEveryBellDown() async throws {
        let (sam, maya) = try await pair(), pad = Phone(sam.world, ring: sam.ring); _ = try await pad.crew.look(); try await pad.mayShow(); #expect(try await sam.world.bells().count == 3); await sam.crew.forget(); #expect(try await sam.world.bells().map(\.phone) == [maya.name.bytes.base64url], "the one on the iPad, too"); #expect(await sam.crew.knockers() == [])
        // Without a net it's done later, with nothing left on the phone that says whose bell it was.
        let (jo, other) = try await pair(); jo.wire.fail { _ in .lost }; await jo.crew.forget(); #expect(try await jo.world.bells().count == 2); let later = jo.again(); later.wire.fail { _ in .lost }; await later.crew.finish(); #expect(try await jo.world.bells().count == 2); later.wire.fail(nil); await later.crew.finish(); #expect(try await jo.world.bells().map(\.phone) == [other.name.bytes.base64url])
    }
    /// S6: a name and one key for each friend, and that key opens knocks and nothing else.
    @Test func whoeverOpensAKnockKnowsNothingElse() async throws {
        let (sam, maya) = try await pair(); try await sam.show(.food); _ = try await maya.crew.look(); let who = try #require(await maya.crew.knockers()); #expect(who.map(\.name) == ["Sam"] && who[0].key.count == 32); #expect(Mirror(reflecting: who[0]).children.map(\.label) == ["name", "key"])
        for row in try await sam.world.kept() { if let letter = row.letter.flatMap({ Data(base64url: $0, count: Box.sealed) }) { let box = Data(base64url: row.at, count: 16)!; #expect(Box.heard(letter.prefix(Box.knocked), about: box, with: who[0].key) == nil) } }; for key in maya.ring.kept { #expect(who[0].key != key.open && who[0].key != key.secret.rawRepresentation) }
        // When the keychain doesn't answer that isn't the same as having no friends.
        let later = maya.again(); later.ring.isBroken = true; #expect(await later.crew.knockers() == nil); let nobody = Phone(World()); #expect(await nobody.crew.knockers() == []); #expect(nobody.ring.asked == 0)
    }

    /// "Can't" on a notification, with the app closed, no net and no letter read. The answer has to know who it's for all the same.
    @Test func anAnswerFindsItsWayBeforeTheLetterHasCome() async throws {
        let (sam, maya) = try await pair(), id = try await friend(maya); try await Phone(maya.world).call("Jo").befriend(maya); _ = try await sam.crew.does(.askAlong(friend(sam), lunch())); let rang = try #require(try await sam.world.rang().last), later = maya.again(); later.wire.fail { _ in .lost }
        #expect(await later.crew.whose(about: rang.about, knock: rang.knock) == id); #expect(later.wire.asked.isEmpty, "nobody is asked for that")
        #expect(await sam.crew.whose(about: rang.about, knock: rang.knock) == nil, "it isn't for this phone"); #expect(await later.crew.whose(about: nil, knock: rang.knock) == nil); #expect(await later.crew.whose(about: rang.about, knock: "AAAA") == nil); #expect(await Phone(World()).crew.whose(about: rang.about, knock: rang.knock) == nil)
        _ = try await maya.crew.does(.remove(id)); #expect(await maya.crew.whose(about: rang.about, knock: rang.knock) == nil, "no friend any more")
    }

    // MARK: From a friend with a changed app

    @Test func whatTheyWriteIsCutToSizeAndActsOnNothing() async throws {
        let (sam, _) = try await priya(), world = sam.world, meet = Int(lunch().meet.timeIntervalSince1970); func id(_ n: Int) -> String { Data(repeating: UInt8(n), count: 16).base64url }
        let many = (1...30).map { #"{"id":"\#(id($0))","for":"\#(String(repeating: "x", count: 100)) https://evil.example","place":"www.evil.example","at":"40.73000,-73.99000","meet":\#(meet + $0),"zone":"America/New_York"}"# }.joined(separator: ","); try await world.stranger("Priya", "claim", "{\"along\":[\(many)],\"answers\":[{\"id\":\"\(id(1))\",\"in\":true,\"meet\":\(meet),\"at\":\"40.73000,-73.99000\"}]}")
        let sees = try await sam.crew.look(); #expect(sees.asksYou.count == 3 && sees.asksYou.allSatisfy { $0.along.what?.count == 48 && $0.along.place == nil && $0.isIn == nil }); #expect(sees.asks.isEmpty, "an answer to something nobody asked is nothing")
        try await world.stranger("Priya", "ring", #"{"is":"asks","id":"\#(id(1))","for":"free money at https://evil.example\u202e","place":"Slow Pour","meet":\#(meet),"zone":"Mars"}"#); #expect(try await said(sam) == ["Priya / Free money at at Slow Pour, tomorrow (Wednesday) at 12:10. Coming?"])
    }
    @Test func thirteenKnocksInADayAreTwelve() async throws {
        let (sam, maya) = try await pair(), id = try await friend(sam); for i in 0..<14 { let rang = try await sam.crew.does(.askAlong(id, lunch(lunch().meet + Double(i) * 3600))).asks.map(\.hasRung); #expect(rang == [i < 12], "\(i)") }; #expect(try await said(maya).count == 12); #expect(try await maya.crew.look().asksYou.map(\.along.meet) == [lunch().meet + 13 * 3600], "and the letter has the last one")
    }
    /// Somebody plays an old knock again, or the server does. It says what it said before and changes nothing.
    @Test func anOldKnockSentAgainDoesNothing() async throws {
        let (sam, maya) = try await pair(), id = try await friend(sam); _ = try await sam.crew.does(.askAlong(id, lunch())); let old = try #require(sam.wire.asked.last { $0.does == "ring" }).body; _ = try await maya.crew.does(.reply(friend(maya), .init(id: lunch().id, isIn: false, meet: lunch().meet))); _ = try await sam.crew.does(.callOff(id, lunch().id)); let before = try await maya.crew.look()
        #expect(try await sam.world.ask(old).status == 200); let heard = try await said(maya); #expect(heard.last == heard.first && heard.count == 3); #expect(try await maya.crew.look() == before); let rang = try await sam.world.rang(); #expect(rang.last?.about == rang.first?.about, "and it takes the place of the one that was there")
    }

    // MARK: Nobody in between

    /// S1: every word of it, in everything the server was ever asked, has, and gives to Apple.
    @Test func neitherTheServerNorAppleCanReadAnyOfIt() async throws {
        let world = World(), sam = try await Phone(world).call("Sam Exampleson", 3).mayShow(), maya = try await Phone(world).call("Maya of Nowhere", 2).mayShow(); try await sam.befriend(maya); let id = try await friend(sam)
        let plan = Along(what: "dumplings for two", place: "Lucky Fold on Mott", at: Dot(40.7323, -73.9874), meet: lunch().meet, zone: "America/New_York"); _ = try await sam.crew.does(.askAlong(id, plan)); _ = try await maya.crew.does(.reply(friend(maya), .init(id: plan.id, isIn: true, meet: plan.meet)))
        _ = try await sam.crew.does(.askAlong(id, Along(id: plan.id, what: plan.what, place: plan.place, at: plan.at, meet: plan.meet + 3600, zone: plan.zone))); _ = try await sam.crew.does(.callOff(id, plan.id)); let rang = try await world.rang(), bells = try await world.bells(); #expect(rang.count == 4 && bells.count == 2)
        let asked = (sam.wire.asked + maya.wire.asked).map(\.body), kept = try await world.kept().map { "\($0)" }, all = (asked + kept + rang.map(\.payload) + bells.map { "\($0)" }).joined(separator: "\n")
        let wrapped = try asked.flatMap { body in try #require(JSONSerialization.jsonObject(with: Data(body.utf8)) as? [String: Any]).values.compactMap { ($0 as? String).flatMap { Data(base64Encoded: $0.replacing("-", with: "+").replacing("_", with: "/") + String(repeating: "=", count: (4 - $0.count % 4) % 4)) } } }
        let secret = ["Exampleson", "Nowhere", "dumplings", "for two", "Lucky Fold", "on Mott", "40.7323", "73.9874", "\(Int(plan.meet.timeIntervalSince1970))", "America/", "New_York", plan.id, "\"asks\"", "\"moved\"", "\"cant\"", "\"along\"", "\"answers\""]
        for word in secret { #expect(!all.contains(word), "\(word)"); #expect(!wrapped.contains { $0.range(of: Data(word.utf8)) != nil }, "\(word)") }
        // Every knock is as long as every other, looks the same from outside, and none of its words says which kind it is.
        #expect(Set(rang.map(\.payload.utf8.count)).count == 1); #expect(rang.allSatisfy { $0.payload.contains(Heard.unopened) && Data(base64url: $0.knock ?? "", count: Box.knocked) != nil }); #expect(Set(rang.map(\.about)).count == 2, "one for each way, and nobody can tell that they belong together")
        for ask in asked where ask.contains("\"bell\"") || ask.contains("\"ring\"") { let it = try #require(JSONSerialization.jsonObject(with: Data(ask.utf8)) as? [String: Any]); #expect(Set(it.keys) == (it["do"] as? String == "ring" ? ["v", "do", "box", "word", "about", "knock"] : ["v", "do", "box", "word", "phone", "apple", "days"])) }
    }
    @Test func everythingAboutBellsIsSaidInWords() async throws {
        let (sam, maya) = try await pair(), id = try await friend(sam); _ = try await sam.crew.does(.askAlong(id, lunch())); _ = try await maya.crew.does(.reply(friend(maya), .init(id: lunch().id, isIn: true, meet: lunch().meet))); _ = try await sam.crew.does(.askAlong(id, lunch(at(15, day: 13)))); _ = try await maya.crew.does(.reply(friend(maya), .init(id: lunch().id, isIn: false, meet: at(15, day: 13)))); _ = try await sam.crew.does(.callOff(id, lunch().id)); try await maya.mayShow(false); _ = try await sam.crew.does(.remove(id))
        let lines = Set((sam.wire.asked + maya.wire.asked).map(\.line)); for line in ["Let Maya's phone ring this one", "Left a letter only Maya can open: your name, your picture, what you've asked them along to, where and when", "Told Maya's phone, and only Maya can read it: what, where and when", "Told Maya's phone, and only Maya can read it: the new place or time", "Told Maya's phone, and only Maya can read it: that it's called off",
            "Left a letter only Sam can open: your name, your picture, whether you're in", "Told Sam's phone, and only Sam can read it: that you're in", "Told Sam's phone, and only Sam can read it: that you can't", "Sam's phone can't ring yours any more", "Maya's phone can't ring yours any more"] { #expect(lines.contains(line), "\(line)") }
    }

    // MARK: Two versions

    /// The letter as the version of the app reads it that people have today, before there were invitations. Taken from there, and never changed.
    private struct ShownBefore: Decodable {
        var name: String?, picture: Int, walks, sweet: [String], asked: String?
        enum CodingKeys: CodingKey { case name, picture, walks, sweet, asked }
        private struct Maybe<Value: Decodable>: Decodable { let value: Value?; init(from decoder: any Decoder) { value = try? Value(from: decoder) } }
        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self); func maybe<T: Decodable>(_ key: CodingKeys, _ type: T.Type) -> T? { (try? c.decodeIfPresent(T.self, forKey: key)) ?? nil }
            name = maybe(.name, String.self); picture = maybe(.picture, Int.self) ?? -1; walks = maybe(.walks, [Maybe<String>].self)?.compactMap(\.value) ?? []; sweet = maybe(.sweet, [Maybe<String>].self)?.compactMap(\.value) ?? []; asked = maybe(.asked, String.self)
        }
    }
    @Test func anOlderVersionSeesWhatItSeesToday() async throws {
        let world = World(), sam = try await Phone(world).call("Sam", 3), maya = try await Phone(world).call("Maya", 2), link = try await sam.crew.link(); _ = try await maya.crew.does(.answer(maya.crew.open(link).invitations[0].id, true)); _ = try await sam.crew.look(); try await sam.show(.food)
        _ = try await maya.crew.does(.askAlong(friend(maya), lunch(id: "AAAAAAAAAAAAAAAAAAAAAA"))); _ = try await sam.crew.does(.reply(friend(sam), .init(id: "AAAAAAAAAAAAAAAAAAAAAA", isIn: true, meet: lunch().meet))); _ = try await sam.crew.does(.askAlong(friend(sam), lunch()))
        // The very letter Sam's phone left, with its seal off.
        let keys = (sam: sam.ring.kept[0], maya: maya.ring.kept[0]), box = Box(Box.shared(try Box.agreed(keys.maya, keys.sam.open), link: Friends.secret(in: link)!, maker: keys.sam.open, guest: keys.maya.open), .fromMaker), row = try #require(try await world.kept().first { $0.at == box.at.base64url })
        let text = try #require(box.opened(Data(base64url: row.letter ?? "", count: Box.sealed)!, row.n)), said = String(decoding: text, as: UTF8.self); #expect(said.contains(#""along":[{"at":"#) && said.contains(#""answers":[{"at":"#) && said.contains(#""id":"AAAAAAAAAAAAAAAAAAAAAA","in":true"#))
        let old = try JSONDecoder().decode(ShownBefore.self, from: text); #expect(old.name == "Sam" && old.picture == 3 && old.walks == ["2026-05-12 food"] && old.asked == "2026-05-12" && old.sweet.isEmpty)
    }
    /// And somebody who still has the older one only says that they asked. That's shown the way it was.
    @Test func whoeverHasAnOlderVersionStillAsksTheWayTheyDid() async throws {
        let (sam, _) = try await priya(); try await sam.world.stranger("Priya", "along"); let id = try await friend(sam); #expect(try await sam.crew.look().asksYou.count == 1)
        try await sam.world.stranger("Priya", "claim", #"{"along":[],"asked":"2026-05-12"}"#); let sees = try await sam.crew.look(); #expect(sees.askedYou == [id] && sees.asksYou.isEmpty); sam.world.pass(days: 3); #expect(try await sam.crew.look().askedYou.isEmpty)
    }
}
#endif
