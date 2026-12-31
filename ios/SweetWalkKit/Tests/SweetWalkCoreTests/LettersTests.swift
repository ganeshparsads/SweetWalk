#if os(macOS)
import CryptoKit
import Foundation
import Synchronization
import Testing
@testable import SweetWalkCore

/// Friends for real: two phones, and between them the server's own code with everything it keeps. What every keeper of friends promises is in `FriendsTests`, where this one is asked the same as the stand-in.
@Suite struct LettersTests {
    private func pair(_ world: World = World()) async throws -> (sam: Phone, maya: Phone) {
        let sam = try await Phone(world).call("Sam", 3), maya = try await Phone(world).call("Maya", 2); try await sam.befriend(maya); return (sam, maya)
    }
    private func friend(_ phone: Phone) async throws -> Friend { try #require(await phone.crew.known()?.people.first) }
    /// Everything that lies at the server right now, without the letters a link leads to.
    private func lying(_ world: World) async throws -> Int { try await world.kept().count { $0.letter != nil && $0.once == 0 } }
    /// What somebody has of the only other one: the walks, and what's between them.
    private func between(_ all: Friends) -> String {
        "\(all.people.map(\.name)) shows \(all.walks.map { "\($0.seen.day.suffix(2)) \($0.seen.kind)\($0.isSweet ? " sweet" : "")" }) sweets \(all.sweets.map { "\($0.seen.day.suffix(2)) \($0.seen.kind)" }) \(all.askedYou.isEmpty && all.asksYou.isEmpty ? "" : "asks ")\(all.asked.isEmpty ? "" : "asked")"
    }
    /// Which of these words can be found, in the text itself or in what it has wrapped up. In this much noise a short word turns up by itself every few runs, so each of them has to be long, or have something in it that no wrapping has.
    private func told(_ words: [String], by text: String, _ wrapped: [Data]) -> [String] {
        #expect(words.allSatisfy { $0.count > 6 || $0.contains(" ") || $0.contains("\"") }, "one of these could be chance")
        return words.filter { word in text.contains(word) || wrapped.contains { $0.range(of: Data(word.utf8)) != nil } }
    }
    /// The ways somebody could write down a secret.
    private func forms(_ bytes: Data) -> [String] { [bytes.base64url, bytes.base64EncodedString(), bytes.map { String(format: "%02x", $0) }.joined()] }

    // MARK: Becoming friends

    @Test func twoWhoveNeverMetBecomeFriendsWithOneLinkAndOneYes() async throws {
        let world = World(), sam = try await Phone(world).call("Sam", 3), maya = Phone(world), link = try await sam.crew.link(); #expect(try await sam.crew.look().isWaiting)
        #expect(link.absoluteString.hasPrefix("https://friends.example/friend#") && link.fragment?.count == 43)
        // Maya sees who it's from before anything is said, and Sam hears nothing yet.
        let asked = try await maya.crew.open(link), who = try #require(asked.invitations.first); #expect(who.name == "Sam" && who.picture == 3 && asked.people.isEmpty); #expect(try await sam.crew.look().people.isEmpty)
        try await maya.call("Maya", 2); let yes = try await maya.crew.does(.answer(who.id, true)); #expect(yes.people == [who] && yes.invitations.isEmpty && yes.saidYes.isEmpty)
        let sees = try await sam.crew.look(); #expect(sees.people.map(\.name) == ["Maya"] && sees.people.first?.picture == 2 && !sees.isWaiting); #expect(sees.saidYes == sees.people.map(\.id), "Sam hears who it was"); #expect(try await maya.crew.look().people == [who]); #expect(!sees.areSamples && !yes.areSamples, "and no board calls them samples")
        // The next day that's nothing new any more.
        world.pass(days: 1); #expect(try await sam.crew.look().saidYes.isEmpty)
    }
    /// The yes got there, and whatever came after it didn't. It's still somebody with a name, the one they gave.
    @Test func whoeverSaidYesHasTheNameThatCameWithIt() async throws {
        let world = World(), sam = try await Phone(world).call("Sam"), maya = try await Phone(world).call("Maya", 2), id = try await maya.crew.open(sam.crew.link()).invitations[0].id
        maya.wire.fail { $0.does == "write" && !$0.line.hasPrefix("Left a yes") ? .lost : nil }; #expect(try await maya.crew.does(.answer(id, true)).people.map(\.name) == ["Sam"])
        let sees = try await sam.crew.look(); #expect(sees.people.map(\.name) == ["Maya"] && sees.people.first?.picture == 2 && sees.saidYes == sees.people.map(\.id) && sees.walks.isEmpty)
    }
    /// The one that shares no line with this app, on both ends of the link.
    @Test func somebodyWithOtherSoftwareIsAFriendLikeAnybody() async throws {
        for isMaker in [true, false] {
            let world = World(), sam = try await Phone(world).call("Sam", 3)
            if isMaker { #expect(try await world.stranger("Priya", "yes", sam.crew.link().absoluteString) == "Sam") } else { let link = URL(string: try await world.stranger("Priya", "link")!)!; _ = try await sam.crew.does(.answer(sam.crew.open(link).invitations[0].id, true)) }
            #expect(try await sam.crew.look().people.map(\.name) == ["Priya"]); try await sam.show(.food); try await world.stranger("Priya", "show", "2026-05-11 green"); _ = try await sam.crew.does(.askAlong(friend(sam).id, lunch()))
            let there = try await world.strangerSees("Priya"); #expect(there.map(\.name) == ["Sam"] && there[0].picture == 3 && there[0].walks == ["2026-05-12 food"] && there[0].sweet.isEmpty && there[0].asked == "2026-05-12" && there[0].along.map(\.id) == [lunch().id])
            try await world.stranger("Priya", "sweet", "2026-05-12 food"); try await world.stranger("Priya", "along"); #expect(try await between(sam.crew.look()) == #"["Priya"] shows ["11 green"] sweets ["12 food"] asks asked"#)
            _ = try await sam.crew.does(.sweet(sam.crew.look().walks[0].id, true)); #expect(try await world.strangerSees("Priya").first?.sweet == ["2026-05-11 green"])
            _ = try await sam.crew.does(.remove(friend(sam).id)); #expect(try await world.strangerSees("Priya").first?.walks == [])
        }
    }
    @Test func aLinkIsGoodForOneYesAlsoWhenTwoSayItAtOnce() async throws {
        for _ in 0..<6 {
            let world = World(), sam = try await Phone(world).call("Sam"), maya = try await Phone(world).call("Maya"), jo = try await Phone(world).call("Jo"), link = try await sam.crew.link()
            let one = try await maya.crew.open(link).invitations[0].id, other = try await jo.crew.open(link).invitations[0].id
            async let a = try? await maya.crew.does(.answer(one, true)), b = try? await jo.crew.does(.answer(other, true)); let said = await [a, b].map { $0?.people.count ?? 0 }
            #expect(said.sorted() == [0, 1]); let who = try await sam.crew.look().people; #expect(who.map(\.name) == [said[0] == 1 ? "Maya" : "Jo"])
            let late = said[0] == 1 ? jo : maya, sees = try await late.crew.look(); #expect(sees.invitations.isEmpty && sees.people.isEmpty)
            // It's dead, for reading too, and says nothing about who it was from.
            let priya = Phone(world); await #expect(throws: NotDone(.usedUp)) { try await priya.crew.open(link) }; #expect(await priya.crew.known() == nil && priya.ring.made == 0)
        }
    }
    @Test func aLinkLastsSevenDaysAndIsTheSameUntilItsUsed() async throws {
        let world = World(), sam = try await Phone(world).call("Sam"), link = try await sam.crew.link(); world.pass(days: 3); #expect(try await sam.crew.link() == link)
        world.pass(days: 3); #expect(try await sam.crew.link() != link, "one with a day left isn't worth sending"); let maya = Phone(world); #expect(try await maya.crew.open(link).invitations.map(\.name) == ["Sam"], "and the old one is still good for that day")
        world.pass(days: 1.1); let jo = Phone(world); await #expect(throws: NotDone(.usedUp)) { try await jo.crew.open(link) }; #expect(try await sam.crew.look().isWaiting)
        world.pass(days: 6); let kept = try await world.kept(); #expect(try await !sam.crew.look().isWaiting, "\(kept.count)"); try await maya.call("Maya"); let id = try await maya.crew.look().invitations; #expect(id.isEmpty)
    }
    @Test func aLinkOfYourOwnAndOneThatWasCutShortMakeNobodyAFriend() async throws {
        let world = World(), sam = try await Phone(world).call("Sam"), link = try await sam.crew.link(), other = sam.again(); await #expect(throws: NotDone(.yours)) { try await other.crew.open(link) }
        let maya = Phone(world); for text in ["\(link)".dropLast(1), "\(link)=", "https://friends.example/friend", "https://friends.example/friend#", "sweetwalk://friend#hello", "\(link)".dropLast(8) + "%F0%9F%8C%BF"].map({ String($0) }) {
            maya.wire.forget(); await #expect(throws: NotDone(.usedUp), "\(text)") { try await maya.crew.open(URL(string: text)!) }; #expect(maya.wire.asked.isEmpty)
        }
        // By the app's own scheme it's the same link.
        #expect(try await maya.crew.open(URL(string: "sweetwalk://friend#\(link.fragment!)")!).invitations.map(\.name) == ["Sam"])
        #expect(["https://friends.example/friend#abc", "sweetwalk://friend#abc", "SweetWalk://FRIEND"].allSatisfy { Friends.isLink(URL(string: $0)!) }); #expect(!["https://friends.example/friends", "https://friends.example/", "sweetwalk://pay#abc", "mailto:friend", "file:///friend"].contains { Friends.isLink(URL(string: $0)!) })
    }
    /// Both of you had the same idea on the same evening.
    @Test func whenBothSendALinkItsStillOneFriend() async throws {
        let world = World(), sam = try await Phone(world).call("Sam"), maya = try await Phone(world).call("Maya"), one = try await sam.crew.link(), other = try await maya.crew.link()
        let from = try await maya.crew.open(one).invitations[0].id, back = try await sam.crew.open(other).invitations[0].id; _ = try await maya.crew.does(.answer(from, true)); _ = try await sam.crew.does(.answer(back, true))
        for phone in [sam, maya, sam, maya] { #expect(try await phone.crew.look().people.count == 1) }
        try await sam.show(.food); try await maya.show(.green); #expect(try await between(sam.crew.look()) == #"["Maya"] shows ["12 green"] sweets [] "#); #expect(try await between(maya.crew.look()) == #"["Sam"] shows ["12 food"] sweets [] "#)
        _ = try await sam.crew.does(.sweet(sam.crew.look().walks[0].id, true)); #expect(try await maya.crew.look().sweets.count == 1); _ = try await sam.crew.does(.remove(friend(sam).id))
        let left = try await lying(world); #expect(left == 2, "only the two notes to themselves are left"); #expect(try await maya.crew.look().walks.isEmpty)
    }
    /// They removed you, or lost their phone, and come back with another link. The old friendship has nothing in it any more, and it never hides the new one.
    @Test func somebodyWhoComesBackIsOneFriendAgain() async throws {
        // Which of the two friendships comes first is chance. In eight rounds it's each of them once, as good as certain.
        for _ in 0..<8 {
            let (sam, maya) = try await pair(); try await sam.show(.food); _ = try await maya.crew.does(.remove(friend(maya).id)); #expect(try await sam.crew.look().people.map(\.name) == ["Maya"])
            try await sam.befriend(maya); try await maya.show(.green); #expect(try await between(sam.crew.look()) == #"["Maya"] shows ["12 green"] sweets [] "#); #expect(try await between(maya.crew.look()) == #"["Sam"] shows ["12 food"] sweets [] "#)
            // A link from somebody who's a friend already changes nothing.
            #expect(try await maya.crew.open(sam.crew.link()).invitations.isEmpty); #expect(try await maya.crew.look().people.count == 1)
            // What's left of the first time is cleared away after a week: then there's a note to oneself, a box each way and one for the link.
            sam.world.pass(days: 8); _ = try await sam.crew.look(); _ = try await sam.crew.look(); sam.wire.forget(); _ = try await sam.crew.look(); #expect(sam.wire.asked.first?.boxes.count == 3); #expect(try await between(maya.crew.look()) == #"["Sam"] shows ["12 food"] sweets [] "#)
        }
    }

    @Test func thereIsRoomForTwentyFriendsAndAllOfThemHearOfAWalk() async throws {
        let world = World(), sam = try await Phone(world).call("Sam"); for i in 1...Book.friendsAtMost { try await world.stranger("Friend \(i)", "yes", sam.crew.link().absoluteString); _ = try await sam.crew.look() }
        try await sam.show(.food); #expect(try await sam.crew.look().people.count == 20); for i in [1, 7, 20] { #expect(try await world.strangerSees("Friend \(i)")[0].walks == ["2026-05-12 food"]) }
        await #expect(throws: NotDone(.full)) { try await sam.crew.link() }; let priya = try await Phone(world).call("Priya"), link = try await priya.crew.link(), id = try await sam.crew.open(link).invitations[0].id; await #expect(throws: NotDone(.full)) { try await sam.crew.does(.answer(id, true)) }
        // Once somebody's gone there's room again, and Priya's link hasn't been used up by the first try.
        _ = try await sam.crew.does(.remove(sam.crew.look().people[4].id)); #expect(try await sam.crew.does(.answer(id, true)).people.contains { $0.name == "Priya" }); #expect(try await priya.crew.look().people.map(\.name) == ["Sam"])
    }

    // MARK: Walks, sweets and asking along

    @Test func aFinishedWalkIsThereTheNextTimeTheyLookAndNothingMoreThanThat() async throws {
        let (sam, maya) = try await pair(); #expect(try await sam.show(.food).shown == [Glimpse(name: "Sam", picture: 3, kind: .food, day: "2026-05-12")]); try await sam.show(.food)
        let walks = try await maya.crew.look().walks; #expect(walks.map(\.seen) == [Glimpse(name: "Sam", picture: 3, kind: .food, day: "2026-05-12")]); #expect(try await sam.crew.look().shown.count == 1)
        sam.world.pass(days: 1); try await sam.show(.food, "2026-05-13"); try await sam.show(.shows, "2026-05-12"); #expect(try await maya.crew.look().walks.map { "\($0.seen.day) \($0.seen.kind)" } == ["2026-05-13 food", "2026-05-12 shows", "2026-05-12 food"])
        // After five weeks it's gone by itself.
        sam.world.pass(days: 35); #expect(try await maya.crew.look().walks.count == 1); sam.world.pass(days: 1); #expect(try await maya.crew.look().walks.isEmpty)
    }
    @Test func sweetReachesThemAndCanBeTakenBack() async throws {
        let (sam, maya) = try await pair(); try await sam.show(.food); let walk = try await maya.crew.look().walks[0]; _ = try await maya.crew.does(.sweet(walk.id, true)); _ = try await maya.crew.does(.sweet(walk.id, true))
        let sees = try await sam.crew.look(); #expect(sees.sweets.map(\.friend) == sees.people.map(\.id) && sees.sweets.map(\.seen) == sees.shown); #expect(try await maya.again().crew.look().walks[0].isSweet)
        _ = try await maya.crew.does(.sweet(walk.id, false)); #expect(try await sam.crew.look().sweets.isEmpty)
    }
    /// To something it's over with that, which is in `AskingTests`. An older version only says that they asked, and that's over after two days.
    @Test func askingAlongReachesThemAndIsOverAfterTwoDays() async throws {
        let world = World(), sam = try await Phone(world).call("Sam", 3); try await world.stranger("Priya", "yes", sam.crew.link().absoluteString); let id = try #require(try await sam.crew.look().people.first).id
        try await world.stranger("Priya", "claim", #"{"asked":"2026-05-12"}"#); world.pass(days: 2); #expect(try await sam.crew.look().askedYou == [id]); world.pass(days: 1); #expect(try await sam.crew.look().askedYou.isEmpty)
    }
    @Test func anotherNameReachesEverybody() async throws {
        let (sam, maya) = try await pair(); try await sam.show(.food); try await sam.call("Jo", 5); let sees = try await maya.crew.look(); #expect(sees.people.map(\.name) == ["Jo"] && sees.people[0].picture == 5 && sees.walks[0].seen.name == "Jo")
    }
    /// The board counts days, and a day is the one it was where somebody walked.
    @Test func theWeekCountsRealDaysAcrossTheWorld() async throws {
        // Sunday evening in Honolulu is Monday evening on Kiritimati, and a new week.
        let world = World(at(1, day: 18)), far = calendar("Pacific/Kiritimati"), near = calendar("Pacific/Honolulu"); let priya = try await Phone(world, calendar: far).call("Priya"), jo = try await Phone(world, calendar: near).call("Jo"); try await jo.befriend(priya)
        #expect(Stall.key(world.now, far) == "2026-05-18" && Stall.key(world.now, near) == "2026-05-17"); for day in ["2026-05-15", "2026-05-17", "2026-05-18"] { try await priya.show(.food, day); try await priya.show(.green, day) }; for day in ["2026-05-11", "2026-05-16", "2026-05-17"] { try await jo.show(.food, day) }
        let priyaSees = try await priya.crew.look().week(with: 1, now: world.now, calendar: far).map { "\($0.name) \($0.days)" }, joSees = try await jo.crew.look().week(with: 3, now: world.now, calendar: near).map { "\($0.name) \($0.days)" }
        #expect(priyaSees == ["You 1"], "their week has just begun, and Jo hasn't been out in it"); #expect(joSees == ["You 3", "Priya 2"], "for Jo it's still the old one, and Priya's Monday isn't in it")
        world.pass(days: 1); #expect(try await jo.crew.look().week(with: 0, now: world.now, calendar: near).map { "\($0.name) \($0.days)" } == ["Priya 1"])
    }
    /// The app counts years the way the phone does, and not every calendar counts them from the same one.
    @Test func aPhoneWithAnotherCalendarMeansTheSameDay() async throws {
        var thai = Calendar(identifier: .buddhist); thai.timeZone = cal.timeZone; let world = World(), sam = try await Phone(world).call("Sam"), noi = try await Phone(world, calendar: thai).call("Noi"); try await sam.befriend(noi)
        try await noi.show(.food, "2569-05-12"); try await sam.show(.green); #expect(try await sam.crew.look().walks.map(\.seen.day) == ["2026-05-12"]); let sees = try await noi.crew.look(); #expect(sees.walks.map(\.seen.day) == ["2569-05-12"] && sees.shown.map(\.day) == ["2569-05-12"])
        #expect(sees.week(with: 1, now: world.now, calendar: thai).map(\.days) == [1, 1])
    }

    // MARK: When something goes wrong

    /// Every step of everything there is to do, cut off at every ask there is, on the way there and on the way back.
    @Test func whateverBreaksOffHasntHappenedAndWorksTheNextTime() async throws {
        let deeds: [(String, @Sendable (Phone) async throws -> Friends)] = [
            ("show", { try await $0.show(.food) }), ("sweet", { phone in try await phone.crew.does(.sweet(phone.crew.known()!.walks[0].id, true)) }), ("along", { phone in try await phone.crew.does(.askAlong(phone.crew.known()!.people[0].id, lunch())) }),
            ("name", { try await $0.crew.does(.call(Me("Jo", picture: 5)!)) }), ("remove", { phone in try await phone.crew.does(.remove(phone.crew.known()!.people[0].id)) }), ("block", { phone in try await phone.crew.does(.block(phone.crew.known()!.people[0].id, true)) }),
        ]
        for (name, deed) in deeds { for isMute in [true, false] { for step in 0..<8 {
            let (sam, maya) = try await pair(); try await maya.show(.green); let before = try await sam.crew.look(), there = try await maya.crew.look(), count = Count(); sam.wire.forget()
            sam.wire.fail { _ in count.next() >= step ? (isMute ? .mute : .lost) : nil }
            let said = try? await deed(sam); sam.wire.fail(nil)
            guard said == nil else { if step > 1 { break } else { Issue.record("\(name) worked without asking anybody"); break } }
            // It says that it didn't work, so it didn't: not for Sam, and once Sam's phone has looked, not for Maya either.
            #expect(await sam.crew.known() == before, "\(name) \(step)"); #expect(try await sam.crew.look() == before, "\(name) \(step) \(isMute)"); #expect(try await maya.crew.look() == there, "\(name) \(step) \(isMute)")
            // And then it works, once.
            let after = try await deed(sam); #expect(after != before); #expect(try await sam.crew.look() == after, "\(name) \(step)"); let sees = try await maya.crew.look()
            #expect(between(sees) == ["show": #"["Sam"] shows ["12 food"] sweets [] "#, "sweet": #"["Sam"] shows [] sweets ["12 green"] "#, "along": #"["Sam"] shows [] sweets [] asks "#, "name": #"["Jo"] shows [] sweets [] "#][name] ?? #"["Sam"] shows [] sweets [] "#, "\(name) \(step)")
        } } }
    }
    /// Two friendships with one person means two letters for everything. When only one of them gets through, neither counts.
    @Test func whatOnlyGotThroughInPartHasntHappenedEither() async throws {
        for isMute in [true, false] { for step in 0..<6 {
            let world = World(), sam = try await Phone(world).call("Sam"), maya = try await Phone(world).call("Maya"), other = try await maya.crew.link(), back = try await sam.crew.open(other).invitations[0].id
            let from = try await maya.crew.open(sam.crew.link()).invitations[0].id; _ = try await maya.crew.does(.answer(from, true)); _ = try await sam.crew.does(.answer(back, true)); for one in [sam, maya, sam, maya] { _ = try await one.crew.look() }
            try await maya.show(.green); let before = try await sam.crew.look(), there = try await maya.crew.look(), id = before.walks[0].id, count = Count(), writes = Count()
            // One of them goes through, and from then on nothing does.
            sam.wire.fail { ask in if ask.does == "write" { return writes.next() > 0 ? .lost : nil }; return count.next() >= step ? (isMute ? .mute : .lost) : nil }
            #expect((try? await sam.crew.does(.sweet(id, true))) == nil); sam.wire.fail(nil); #expect(await sam.crew.known() == before); #expect(try await sam.again().crew.look() == before, "\(step)"); #expect(try await maya.crew.look() == there, "\(step)")
        } }
    }
    /// Too many knocks, no room, a key that isn't good any more: whatever a server says no with, it isn't a yes. Nobody may hear that somebody is gone while the letters are still there.
    @Test func aServerThatRefusesHasntEmptiedAnything() async throws {
        for status in [429, 404, 500, 503, 401, 302] {
            let (sam, maya) = try await pair(); try await sam.show(.food); try await maya.show(.green); let before = try await sam.crew.look(), id = before.people[0].id; sam.wire.fail { $0.does == "read" ? nil : .refuses(status) }
            // With 404 it may be that somebody else's word is on the box, and then there's nothing of Sam's in it. It isn't so here, but only the server knows.
            for deed in [Deed.remove(id), .block(id, true)] where status != 404 { await #expect(throws: NotDone.self, "\(status)") { try await sam.crew.does(deed) }; #expect(try await sam.crew.look() == before); #expect(try await lying(sam.world) == 4) }
            sam.wire.fail { _ in .refuses(status) }; for deed in [Deed.remove(id), .block(id, true), .askAlong(id, lunch())] { await #expect(throws: NotDone.self, "\(status)") { try await sam.crew.does(deed) } }
            // Forgetting is over on this phone, and what it couldn't empty isn't forgotten about.
            await sam.crew.forget(); #expect(sam.ring.kept.isEmpty); #expect(try await lying(sam.world) == 4, "\(status)"); sam.wire.fail(nil); await sam.again().crew.finish(); let left = try await lying(sam.world); #expect(left == 2, "\(status): Maya's note to herself and the last word"); #expect(try await maya.crew.look().walks.isEmpty)
        }
    }
    /// The one no that can't be told from "this isn't your box": it's tried again when the server is itself again.
    @Test func aRefusalThatPassesLeavesNoLetterBehind() async throws {
        let (sam, maya) = try await pair(); try await sam.show(.food); let id = try await friend(sam).id; sam.wire.fail { $0.does == "empty" ? .refuses(404) : nil }; #expect(try await sam.crew.does(.remove(id)).people.isEmpty); #expect(try await lying(sam.world) == 4)
        sam.wire.fail(nil); _ = try await sam.crew.look(); let left = try await lying(sam.world); #expect(left == 2); #expect(try await maya.crew.look().walks.isEmpty)
        // One knock too many, and the next one is all right.
        let (jo, _) = try await pair(), count = Count(), other = try await friend(jo).id; jo.wire.fail { $0.does == "empty" && count.next() < 2 ? .refuses(404) : nil }; _ = try await jo.crew.does(.remove(other)); #expect(try await lying(jo.world) == 2)
    }
    /// The server throws a letter away 60 days after it was written. Whoever looks now and then stays on their friends' phones, also with nothing new to say, and doesn't write each time for that.
    @Test func lettersAreWrittenAgainBeforeTheirTimeIsUp() async throws {
        let (sam, maya) = try await pair(), world = sam.world; func left() async throws -> Set<Int> { try await world.ring(); return try await Set(world.kept().filter { $0.letter != nil }.map(\.until)) }
        world.pass(days: 29); for one in [sam, maya] { one.wire.forget(); _ = try await one.crew.look(); #expect(one.wire.asked.allSatisfy { $0.does == "read" }) }
        let before = try await left(), day = try #require(before.first), boxes = try await world.kept().count; #expect(before.count == 1 && boxes == 4, "one of their own each, and one for each direction")
        world.pass(days: 2); for one in [sam, maya] { _ = try await one.crew.look() }; #expect(try await left() == [day + 31])
    }
    /// What's left over isn't tried for ever: after 60 days the server has thrown it away by itself.
    @Test func whatCouldNeverBeReachedIsLetGoInTheEnd() async throws {
        let (sam, _) = try await pair(); sam.wire.fail { _ in .lost }; await sam.crew.forget(); let later = sam.again(); later.wire.fail { _ in .lost }; sam.world.pass(days: 60); await later.crew.finish(); #expect(!later.wire.asked.isEmpty && later.desk.bytes != nil)
        sam.world.pass(days: 1); let last = sam.again(); await last.crew.finish(); #expect(last.wire.asked.isEmpty && last.desk.bytes == nil)
    }
    /// One answer that gets lost isn't worth a word: the same letter goes out once more, and twice is once.
    @Test func oneLostAnswerIsNoticedByNobody() async throws {
        for step in 0..<14 { for fault in [Wire.Fault.mute, .lost] {
            let world = World(), sam = Phone(world), maya = Phone(world), count = Count(); for phone in [sam, maya] { phone.wire.fail { _ in count.next() == step ? fault : nil } }
            try await sam.call("Sam"); try await maya.call("Maya"); try await sam.befriend(maya); try await sam.show(.food); #expect(try await between(maya.crew.look()) == #"["Sam"] shows ["12 food"] sweets [] "#, "\(step)")
            _ = try await maya.crew.does(.sweet(maya.crew.known()!.walks[0].id, true)); #expect(try await sam.crew.look().sweets.count == 1)
        } }
    }
    /// The one thing that can't be taken back: a yes that did get there, although nobody could say so. Then it counts, for both.
    @Test func aYesThatWasNeverAnsweredForCountsOnceItsFound() async throws {
        for isMute in [true, false] { for step in 0..<6 {
            let world = World(), sam = try await Phone(world).call("Sam"), maya = try await Phone(world).call("Maya"), id = try await maya.crew.open(sam.crew.link()).invitations[0].id, count = Count(); maya.wire.fail { _ in count.next() >= step ? (isMute ? .mute : .lost) : nil }
            let said = try? await maya.crew.does(.answer(id, true)); maya.wire.fail(nil); if said == nil { #expect(await maya.crew.known()?.people.isEmpty == true) }
            let later = try await maya.crew.look(); if later.people.isEmpty { #expect(said == nil && later.invitations.map(\.id) == [id], "\(step)"); #expect(try await sam.crew.look().people.isEmpty); _ = try await maya.crew.does(.answer(id, true)) }
            _ = try await sam.crew.look(); try await sam.show(.food); #expect(try await between(maya.crew.look()) == #"["Sam"] shows ["12 food"] sweets [] "#, "\(step) \(isMute)"); #expect(try await sam.crew.look().people.map(\.name) == ["Maya"])
        } }
    }
    @Test func aServerThatLostEverythingFillsAgain() async throws {
        let (sam, maya) = try await pair(); try await sam.show(.food); _ = try await maya.crew.does(.sweet(maya.crew.look().walks[0].id, true)); _ = try await sam.crew.look(); try await sam.world.wipe()
        // Whoever looks first puts back what they show, and that's all it takes.
        #expect(try await between(maya.crew.look()) == #"["Sam"] shows [] sweets [] "#); #expect(try await between(sam.crew.look()) == #"["Maya"] shows [] sweets ["12 food"] "#); #expect(try await between(maya.crew.look()) == #"["Sam"] shows ["12 food sweet"] sweets [] "#)
    }
    @Test func lettersThatNobodyWritesAnyMoreAreThrownAwayAndTheOthersStay() async throws {
        let (sam, maya) = try await pair(); try await sam.show(.food); #expect(try await lying(sam.world) == 4)
        // Maya's phone is in a drawer. Sam looks now and then, and that keeps Sam's letters alive.
        for _ in 0..<13 { sam.world.pass(days: 5); try await sam.world.ring(); _ = try await sam.crew.look() }
        #expect(try await lying(sam.world) == 2); #expect(try await sam.crew.look().people.map(\.name) == ["Maya"], "nobody is gone for having been quiet")
        try await sam.show(.green, Stall.key(sam.world.now, cal)); #expect(try await maya.crew.look().walks.count == 1); #expect(try await sam.crew.look().people.count == 1); #expect(try await lying(sam.world) == 4)
    }
    @Test func aClockThatsWrongLosesNothing() async throws {
        for late in [-400.0, -2, 2, 400] {
            let world = World(), sam = try await Phone(world, late: late * 86_400).call("Sam"), maya = try await Phone(world).call("Maya"); try await sam.befriend(maya); try await maya.show(.green)
            #expect(try await sam.crew.look().people.map(\.name) == ["Maya"], "\(late)"); try? await _ = sam.show(.food, Stall.key(world.now - late * 86_400, cal)); #expect(try await maya.crew.look().people.map(\.name) == ["Sam"])
            // The clock is put right, and everything's there.
            let right = sam.again(); #expect(try await right.crew.look().walks.count == 1); #expect(try await right.show(.food).shown.map(\.day).contains("2026-05-12"))
            let days = try await maya.crew.look().walks.map(\.seen.day); #expect(days == (late == 2 ? ["2026-05-12", "2026-05-10"] : ["2026-05-12"]), "\(late): what lies ahead isn't shown, and what's older than five weeks neither")
        }
    }

    // MARK: One person, two devices

    @Test func anIPhoneAndAnIPadKnowTheSame() async throws {
        let (phone, maya) = try await pair(), pad = Phone(phone.world, ring: phone.ring); #expect(await pad.crew.known() == nil); let sees = try await pad.crew.look(); #expect(sees.me?.name == "Sam" && sees.people.map(\.name) == ["Maya"])
        try await pad.show(.food); try await phone.show(.green); #expect(try await maya.crew.look().walks.count == 2); #expect(try await phone.crew.look().shown == pad.crew.look().shown)
        _ = try await pad.crew.does(.askAlong(friend(pad).id, lunch())); #expect(try await phone.crew.look().asked.count == 1); let link = try await pad.crew.link(); #expect(try await phone.crew.link() == link); try await phone.world.stranger("Priya", "yes", link.absoluteString)
        #expect(try await phone.crew.look().people.map(\.name) == ["Maya", "Priya"]); #expect(try await pad.crew.look().people.map(\.name) == ["Maya", "Priya"]); #expect(try await phone.world.strangerSees("Priya")[0].walks.count == 2)
        // What one of them ends is over on the other, and stays that way.
        _ = try await phone.crew.does(.remove(phone.crew.look().people[1].id)); #expect(try await pad.crew.look().people.map(\.name) == ["Maya"]); try await pad.show(.books); #expect(try await phone.crew.look().people.count == 1); #expect(try await phone.world.strangerSees("Priya")[0].walks == [])
        _ = try await pad.crew.does(.block(friend(pad).id, true)); #expect(try await phone.crew.look().blocked.map(\.name) == ["Maya"])
    }
    /// Both at once, again and again: nothing gets lost, whoever is faster.
    @Test func twoDevicesThatWriteAtOnceLoseNothing() async throws {
        for _ in 0..<5 {
            let (phone, maya) = try await pair(), pad = Phone(phone.world, ring: phone.ring); _ = try await pad.crew.look(); try await maya.show(.shows); _ = try await phone.crew.look(); _ = try await pad.crew.look(); let walk = try #require(await pad.crew.known()?.walks.first?.id), id = try await friend(pad).id
            async let a = phone.show(.food), b = pad.show(.green), c = pad.crew.does(.sweet(walk, true)), d = phone.crew.does(.askAlong(id, lunch())); _ = try await (a, b, c, d)
            for one in [phone, pad] { let sees = try await one.crew.look(); #expect(sees.shown.count == 2 && sees.walks[0].isSweet && sees.asked == [id]) }; #expect(try await between(maya.crew.look()) == #"["Sam"] shows ["12 green", "12 food"] sweets ["12 shows"] asks "#)
        }
    }
    /// The same link on both of them, and a yes on each.
    @Test func aYesOnBothDevicesIsOneYes() async throws {
        let world = World(), sam = try await Phone(world).call("Sam"), phone = try await Phone(world).call("Maya"), pad = Phone(world, ring: phone.ring), link = try await sam.crew.link()
        let id = try await phone.crew.open(link).invitations[0].id; #expect(try await pad.crew.open(link).invitations.map(\.id) == [id]); _ = try await phone.crew.does(.answer(id, true)); #expect(try await pad.crew.does(.answer(id, true)).people.map(\.name) == ["Sam"])
        #expect(try await sam.crew.look().people.map(\.name) == ["Maya"]); #expect(await pad.crew.known()?.invitations.isEmpty == true); try await sam.show(.food); for one in [phone, pad] { #expect(try await one.crew.look().walks.count == 1) }
    }
    /// One removes somebody while the other shows a walk. Nobody comes back by that, and nothing of yours stays with them.
    @Test func nobodyComesBackBecauseAnotherDeviceDidntKnow() async throws {
        for _ in 0..<5 {
            let (phone, maya) = try await pair(), pad = Phone(phone.world, ring: phone.ring); _ = try await pad.crew.look(); let id = try await friend(phone).id
            async let gone = phone.crew.does(.remove(id)), shown = try? await pad.show(.food); _ = try await gone; _ = await shown
            for one in [pad, phone, pad] { #expect(try await one.crew.look().people.isEmpty) }; let left = try await lying(phone.world); #expect(left == 2); #expect(try await maya.crew.look().walks.isEmpty)
        }
    }
    /// Without iCloud Keychain the key stays on the phone it was made on. The other one then simply isn't the same person.
    @Test func aPhoneThatKeepsItsKeyToItselfWorksAlone() async throws {
        let (phone, maya) = try await pair(), pad = Phone(phone.world); #expect(try await pad.crew.look() == Friends()); #expect(pad.wire.asked.isEmpty); try await pad.call("Sam"); try await maya.befriend(pad); #expect(try await maya.crew.look().people.map(\.name) == ["Sam", "Sam"])
        // Once it's on, both keys are there, and so are both lists.
        let both = Phone(phone.world, ring: Ring(phone.ring.kept + pad.ring.kept)); #expect(try await both.crew.look().people.map(\.name) == ["Maya"]); try await both.show(.food); #expect(try await maya.crew.look().walks.count == 2)
    }
    @Test func aKeychainThatDoesntAnswerIsNotTheSameAsAnEmptyOne() async throws {
        let (sam, maya) = try await pair(), later = sam.again(); later.ring.isBroken = true; #expect(await later.crew.known() == nil); await #expect(throws: NotDone.self) { try await later.crew.look() }; await #expect(throws: NotDone.self) { try await later.call("Jo") }
        later.ring.isBroken = false; #expect(later.ring.made == 1); #expect(try await later.crew.look().people.map(\.name) == ["Maya"]); #expect(try await maya.crew.look().people.map(\.name) == ["Sam"])
    }

    // MARK: Parting

    @Test func removingEmptiesBothBoxesAndNobodyIsTold() async throws {
        for isBlocked in [false, true] {
            let (sam, maya) = try await pair(); try await sam.show(.food); try await maya.show(.green); _ = try await sam.crew.look(); let id = try await friend(sam).id, before = try await maya.crew.look(); #expect(before.walks.count == 1)
            _ = try await sam.crew.does(isBlocked ? .block(id, true) : .remove(id)); let left = try await lying(sam.world); #expect(left == 2, "both are empty before it returns")
            // For Maya there's just nothing new, and nothing she does comes through.
            let sees = try await maya.crew.look(); #expect(sees.people == before.people && sees.walks.isEmpty && sees.askedYou.isEmpty); try await maya.show(.books); _ = try await maya.crew.does(.askAlong(friend(maya).id, lunch())); #expect(try await between(sam.crew.look()) == "[] shows [] sweets [] ")
            #expect(try await sam.crew.look().blocked.map(\.name) == (isBlocked ? ["Maya"] : []))
        }
    }
    /// Nobody has to say yes to somebody first to be rid of them. They hear nothing of it, and neither does their link get them any further.
    @Test func somebodyWhoHasOnlyAskedCanBeBlockedToo() async throws {
        let world = World(), sam = try await Phone(world).call("Sam"), maya = Phone(world), link = try await sam.crew.link(), who = try #require(try await maya.crew.open(link).invitations.first)
        await #expect(throws: NotDone(), "nobody can be let go who never came in") { try await maya.crew.does(.remove(who.id)) }
        let after = try await maya.crew.does(.block(who.id, true)); #expect(after.blocked == [who] && after.invitations.isEmpty && after.people.isEmpty); #expect(try await maya.crew.look().blocked == [who]); #expect(try await sam.crew.look().people.isEmpty)
        await #expect(throws: NotDone(.usedUp)) { try await maya.crew.open(link) }; await #expect(throws: NotDone.self) { try await maya.crew.does(.answer(who.id, true)) }
        // Changing one's mind makes nobody a friend. Their link is somebody asking again.
        #expect(try await maya.crew.does(.block(who.id, false)).blocked.isEmpty); #expect(try await maya.crew.open(link).invitations == [who])
    }
    /// Sam gave a link to Jo, and Jo passed it on.
    @Test func whoeverIsBlockedCantComeInByALinkForSomebodyElse() async throws {
        let (sam, maya) = try await pair(); let jo = try await Phone(sam.world).call("Jo"); _ = try await sam.crew.does(.block(friend(sam).id, true)); _ = try await maya.crew.does(.remove(friend(maya).id)); let link = try await sam.crew.link()
        let yes = try await maya.crew.does(.answer(maya.crew.open(link).invitations[0].id, true)); #expect(yes.people.map(\.name) == ["Sam"], "nobody tells her"); #expect(try await sam.crew.look().people.isEmpty); try await maya.show(.food)
        #expect(try await sam.crew.look().walks.isEmpty); #expect(try await maya.crew.look().people.map(\.name) == ["Sam"]); await #expect(throws: NotDone(.usedUp), "the link is gone for Jo, too") { try await jo.crew.open(link) }
    }

    // MARK: From a stranger, or a friend with a changed app

    /// The key to both boxes, the way somebody has it who's a friend.
    private func boxes(_ sam: Phone, _ link: URL, _ maya: Phone) throws -> (sams: Box, mayas: Box) {
        let secret = Box.shared(try Box.agreed(maya.ring.kept[0], sam.ring.kept[0].open), link: Friends.secret(in: link)!, maker: sam.ring.kept[0].open, guest: maya.ring.kept[0].open); return (Box(secret, .fromMaker), Box(secret, .fromGuest))
    }
    private func leave(_ text: String, _ n: Int, in box: Box, _ world: World) async throws { _ = try await Post(carrier: Wire(world)).leave(Post.Sent(try box.sealed(Data(text.utf8), n), n, in: box, "a test")) }
    @Test func theWorstLettersThereCanBeAreLeftOutAndNothingBreaks() async throws {
        let world = World(), sam = try await Phone(world).call("Sam"), maya = try await Phone(world).call("Maya"), jo = try await Phone(world).call("Jo"), link = try await sam.crew.link(); let id = try await maya.crew.open(link).invitations[0].id; _ = try await maya.crew.does(.answer(id, true)); _ = try await sam.crew.look(); try await sam.befriend(jo); try await jo.show(.books)
        let mayas = try boxes(sam, link, maya).mayas; var n = 30_000_000_000
        let many = (0..<600).map { "\"2026-05-\(String(format: "%02d", $0 % 28 + 1)) \(["food", "green", "shows"][$0 % 3])\"" }.joined(separator: ",")
        for (text, name, walks) in [("", "Maya", 0), ("{", "Maya", 0), ("null", "Maya", 0), (#"{"v":2,"n":N,"walks":["2026-05-12 food"]}"#, "Maya", 0), (#"{"v":1,"n":7,"walks":["2026-05-12 food"]}"#, "Maya", 0), (#"{"v":1,"n":N}"#, "Maya", 0), (#"{"v":1,"n":N,"walks":{"a":1},"sweet":7,"asked":[],"picture":"x","name":"Maya"}"#, "Maya", 0),
                                    (#"{"v":1,"n":N,"name":"\#(String(repeating: "M", count: 9000))","walks":["2026-05-12 food","2027-01-01 food","2026-05-14 food","1999-01-01 food","2026-05-12 crime","2026-13-45 food","x"]}"#, String(repeating: "M", count: 16), 1), (#"{"v":1,"n":N,"name":"\u202eayaM\u200b\u0007","picture":77,"walks":[\#(many)]}"#, "ayaM", 39), (#"{"v":1,"n":N,"name":"🌿","walks":["2026-05-13 food"],"asked":"2030-01-01","sweet":["2026-05-12 food"]}"#, "Maya", 1)] {
            n += 1; try await leave(text.replacing("N", with: "\(n)", maxReplacements: text.contains("\"n\":N") ? 1 : 0), n, in: mayas, world); let sees = try await sam.crew.look(); let who = try #require(sees.people.first { $0.name != "Jo" }, "\(text.prefix(40))")
            #expect(who.name == name || name == "Maya" && who.name == "ayaM", "\(who.name) for \(text.prefix(60))"); #expect(sees.walks.filter { $0.friend == who.id }.count == walks, "\(text.prefix(60))"); #expect(sees.walks.contains { $0.seen.name == "Jo" }, "and the others are there as ever"); #expect((0..<Me.pictures).contains(who.picture) || who.picture == 77 || who.picture == -1); #expect(sees.sweets.isEmpty && sees.askedYou.isEmpty)
        }
    }
    @Test func nobodyGoesBackToAnOlderLetter() async throws {
        let (sam, maya) = try await pair(); try await sam.show(.food); let old = try await sam.world.ask(#"{"v":1,"do":"read","boxes":\#(boxesAsked(maya))}"#).body; try await sam.show(.green); #expect(try await maya.crew.look().walks.count == 2)
        // Whoever runs the server answers with what was there before. That's older than what Maya has seen, so it's nothing.
        maya.wire.fail { $0.does == "read" ? .says(old) : nil }; #expect(try await maya.crew.look().walks.count == 2); #expect(try await maya.again().crew.look().walks.count == 2, "also after the app was closed"); maya.wire.fail(nil); #expect(try await maya.crew.look().walks.count == 2)
    }
    private func boxesAsked(_ phone: Phone) -> String { let asked = phone.wire.asked.last { $0.does == "read" }!.boxes; return "[\(asked.map { "\"\($0)\"" }.joined(separator: ","))]" }
    /// A friend has the word to both boxes. With it they can keep their own from hearing of you, and nobody else.
    @Test func aFriendWhoMakesTroubleSpoilsOnlyTheirOwn() async throws {
        let world = World(), sam = try await Phone(world).call("Sam"), maya = try await Phone(world).call("Maya"), link = try await sam.crew.link(); _ = try await maya.crew.does(.answer(maya.crew.open(link).invitations[0].id, true)); _ = try await sam.crew.look(); let jo = try await Phone(world).call("Jo"); try await sam.befriend(jo); let sams = try boxes(sam, link, maya).sams
        for n in [40_000_000_000, 1 << 53 - 1] {
            try await leave("not a letter of Sam's", n, in: sams, world); let sees = try await sam.crew.look(); #expect(sees.people.map(\.name) == ["Jo", "Maya"] && sees.shown.count == (n > 1 << 50 ? 1 : 0)); try await sam.show(.food); #expect(try await jo.crew.look().walks.count == 1)
            if n < 1 << 50 { continue }; await #expect(throws: NotDone.self, "what's for Maya alone hasn't happened") { try await sam.crew.does(.askAlong(sees.people[1].id, lunch())) }; _ = try await sam.crew.does(.askAlong(sees.people[0].id, lunch()))
        }
        // And removing them works like with anybody.
        let after = try await sam.crew.does(.remove(sam.crew.look().people[1].id)); #expect(after.people.map(\.name) == ["Jo"])
    }
    /// The server was emptied, and a friend with a changed app was the first to write in both boxes, with a word of their own.
    @Test func aFriendWhoTakesTheBoxesCanStillBeRemoved() async throws {
        let world = World(), sam = try await Phone(world).call("Sam"), maya = try await Phone(world).call("Maya"), link = try await sam.crew.link(); _ = try await maya.crew.does(.answer(maya.crew.open(link).invitations[0].id, true)); _ = try await sam.crew.look(); let (sams, mayas) = try boxes(sam, link, maya); try await world.wipe()
        for box in [sams, mayas] { let ask = #"{"v":1,"do":"write","box":"\#(box.at.base64url)","word":"\#(Data(repeating: 9, count: 32).base64url)","n":5,"letter":"\#(Data(repeating: 9, count: Box.sealed).base64url)","days":60}"#; #expect(try await world.ask(ask).status == 200) }
        let sees = try await sam.crew.look(); #expect(sees.people.map(\.name) == ["Maya"]); #expect(try await sam.crew.does(.remove(sees.people[0].id)).people.isEmpty); _ = try await sam.crew.look(); sam.wire.forget(); _ = try await sam.crew.look(); #expect(sam.wire.asked.count == 1, "and nothing is tried for ever")
    }
    /// Another version may know more. What this one knows still comes through, and the rest is left for whoever understands it.
    @Test func aFriendWithAnotherVersionIsStillAFriend() async throws {
        let world = World(), sam = try await Phone(world).call("Sam"), maya = try await Phone(world).call("Maya"), link = try await sam.crew.link(); _ = try await maya.crew.does(.answer(maya.crew.open(link).invitations[0].id, true)); _ = try await sam.crew.look(); let mayas = try boxes(sam, link, maya).mayas, n = 30_000_000_000
        try await leave(#"{"v":1,"n":\#(n),"name":"Maya","picture":31,"walks":["2026-05-12 swimming","2026-05-11 food"],"sweet":[],"mood":{"new":true}}"#, n, in: mayas, world); let sees = try await sam.crew.look(); #expect(sees.walks.map(\.seen.kind) == [.food] && sees.people[0].picture == 31)
        // A letter that a version of tomorrow has sealed in its own way is none for this one, and Maya stays.
        try await leave(#"{"v":2,"n":\#(n + 1)}"#, n + 1, in: mayas, world); #expect(try await sam.crew.look().people.map(\.name) == ["Maya"])
    }
    /// The server says anything at all, or nothing that makes sense.
    @Test func aServerThatTalksNonsenseChangesNothing() async throws {
        let (sam, maya) = try await pair(); try await maya.show(.food); let before = try await sam.crew.look(), junk = Data(repeating: 65, count: Box.sealed).base64url
        for text in ["", "null", "[]", "{}", #"{"boxes":[]}"#, #"{"boxes":[null]}"#, #"{"boxes":"all"}"#, "<html>", #"{"is":"written"}"#, #"{"is":"newer","n":1}"#] { sam.wire.fail { _ in .says(Data(text.utf8)) }; await #expect(throws: NotDone.self, "\(text)") { try await sam.crew.look() }; await #expect(throws: NotDone.self) { try await sam.show(.green) }; #expect(await sam.crew.known() == before, "\(text)") }
        // Every letter swapped for noise, or for somebody else's.
        for n in [1, 99_000_000_000, 1 << 53 - 1, 1 << 53, .max, .min, -4, 0] { sam.wire.fail { ask in ask.does == "read" ? .says(Data(#"{"boxes":[\#(ask.boxes.map { _ in #"{"n":\#(n),"letter":"\#(junk)"}"# }.joined(separator: ","))]}"#.utf8)) : nil }; let sees = try? await sam.crew.look(); #expect(sees == nil || sees?.people == before.people) }
        sam.wire.fail(nil); #expect(try await sam.crew.look() == before)
    }

    // MARK: What the server and this phone keep

    /// Two friends for a week, and then everything the server has and everything it was ever asked.
    @Test func nothingTheServerHasOrHearsSaysAnythingAboutAnybody() async throws {
        let world = World(), sam = try await Phone(world).call("Sam Exampleson", 3), maya = try await Phone(world).call("Maya of Nowhere", 2).mayShow(), link = try await sam.crew.link(); var rows: [World.Row] = [], days: [String] = []; func hear() async throws { rows += try await world.kept(); try await world.ring() }
        try await maya.crew.open(link); try await hear(); _ = try await maya.crew.does(.answer(maya.crew.known()!.invitations[0].id, true)); _ = try await sam.crew.look()
        for i in 0..<7 { let day = Stall.key(world.now, cal); days.append(day); try await sam.show(Lure.allCases[i % 6], day); try await maya.show(.shows, day); _ = try await maya.crew.does(.sweet(maya.crew.look().walks[0].id, true)); if i == 3 { _ = try await sam.crew.does(.askAlong(friend(sam).id, lunch(world.now + 86_400))); _ = try await sam.crew.link() }; _ = try await sam.crew.look(); try await hear(); world.pass(days: 1) }
        let asked = (sam.wire.asked + maya.wire.asked).map(\.body), asks = try asked.map { try #require(JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any]) }; #expect(asked.count > 40)
        // Whatever a phone sends is one of six things to do, a number, or bytes of just the size of an address, a word, a letter, a phone's name or a knock. There's no room for anything else.
        func isPlain(_ name: String, _ value: Any) -> Bool {
            switch (name, value) {
            case ("v", let n as Int): n == 1
            case ("do", let what as String): ["read", "write", "empty", "bell", "ring", "unbell"].contains(what)
            case ("phone", let phone as String): Data(base64url: phone, count: 32) != nil
            case ("apple", let which as String): ["live", "test"].contains(which)
            case ("about", let about as String): Data(base64url: about, count: 16) != nil
            case ("knock", let knock as String): Data(base64url: knock, count: Box.knocked) != nil
            case ("boxes", let all as [String]): all.allSatisfy { Data(base64url: $0, count: 16) != nil }
            case ("box", let at as String): Data(base64url: at, count: 16) != nil
            case ("word", let word as String): Data(base64url: word, count: 32) != nil
            case ("letter", let letter as String): Data(base64url: letter, count: Box.sealed) != nil
            case ("days", let n as Int): [Post.days.link, Post.days.friends].contains(n)
            // The day, and how often it was written on that day. Nothing finer.
            case ("n", let n as Int): n == 1 || n % 1_000_000 < 100
            default: false
            }
        }
        for ask in asks { for (name, value) in ask { #expect(isPlain(name, value), "\(name)") } }
        // And so is whatever it keeps.
        for row in rows {
            #expect(isPlain("box", row.at) && isPlain("word", row.word) && isPlain("n", row.n) && row.until < 100_000); #expect(row.was.isEmpty || isPlain("word", row.was)); if let letter = row.letter { #expect(isPlain("letter", letter)) }
        }
        // None of that says anything, as it is or with its wrapping off.
        let letters = Set(asks.compactMap { $0["letter"] as? String } + rows.compactMap(\.letter)).compactMap { Data(base64url: $0, count: Box.sealed) }, text = asked.joined() + rows.map { "\($0)" }.joined()
        let keys = [sam, maya].map { $0.ring.kept[0] }, secrets = keys.flatMap { [$0.open, $0.secret.rawRepresentation, SHA256.hash(data: $0.open).withUnsafeBytes { Data($0) }.prefix(16)] } + [Friends.secret(in: link)!, Friends.secret(in: link)!.prefix(8)]
        let words = ["Exampleson", "Nowhere"] + days + Lure.allCases.flatMap { [" \($0)", "\"\($0)"] } + ["name", "picture", "key", "walks", "sweet", "asked", "friends", "blocked"].map { "\"\($0)\"" }
        #expect(letters.count > 20 && days.count == 7); #expect(told(words + secrets.flatMap(forms), by: text, letters) == []); #expect(!letters.contains { letter in secrets.contains { letter.range(of: $0) != nil } })
        // Noise can't be made any shorter. Something that only looks like it can, by its blanks alone.
        for letter in letters { #expect(try (letter as NSData).compressed(using: .zlib).length >= letter.count) }
        // No two boxes are alike in anything.
        let last = try await world.kept(); #expect(Set(last.map(\.at)).count == last.count && Set(last.map(\.word)).count == last.count && Set(last.compactMap(\.letter)).count == last.count { $0.letter != nil })
    }
    /// Somebody finds the phone's backup, or the file itself.
    @Test func theFileOnThisPhoneSaysNothingWithoutTheKey() async throws {
        let (sam, maya) = try await pair(); try await maya.call("Maya of Nowhere"); try await sam.call("Sam Exampleson"); try await sam.show(.food); #expect(try await sam.crew.look().people.map(\.name) == ["Maya of Nowhere"]); let file = try #require(sam.desk.bytes), key = sam.ring.kept[0], secrets = [key.open, key.secret.rawRepresentation]
        let parts = try JSONDecoder().decode(OnFile.self, from: file), wrapped = try [#require(parts.sealed)] + parts.left.flatMap { [$0.at, $0.word] }, text = String(decoding: file, as: UTF8.self)
        #expect(told(["Exampleson", "Nowhere", "2026-05-12", " food", "\"walks\"", "\"print\"", "\"friends\""] + secrets.flatMap(forms), by: text, wrapped) == []); #expect(!wrapped.contains { part in secrets.contains { part.range(of: $0) != nil } })
        let found = Phone(sam.world, desk: sam.desk); #expect(await found.crew.known() == nil); #expect(try await found.crew.look() == Friends()); #expect(found.wire.asked.isEmpty)
        // A file that's broken or from somebody else is no file.
        for bytes in [Data(), Data("{}".utf8), Data(#"{"sealed":"AAAA","left":[]}"#.utf8), file.dropLast(9)] { let desk = Desk(); desk.bytes = bytes; #expect(try await Phone(sam.world, ring: sam.ring, desk: desk).crew.look().people.map(\.name) == ["Maya of Nowhere"]) }
    }
    @Test func whatYourPhoneKnowsItKnowsWithoutAsking() async throws {
        let (sam, maya) = try await pair(); try await maya.show(.food); let sees = try await sam.crew.look(), later = sam.again(); #expect(await later.crew.known() == sees); #expect(later.wire.asked.isEmpty); later.wire.fail { _ in .lost }; await #expect(throws: NotDone.self) { try await later.crew.look() }; #expect(await later.crew.known() == sees)
    }
    /// Nobody needs friends to go for a walk, and nothing here is made or asked before somebody has to do with one.
    @Test func withoutFriendsNothingIsMadeOrAskedOrSaved() async throws {
        let phone = Phone(World()); #expect(await phone.crew.known() == nil); await phone.crew.finish(); #expect(phone.ring.asked == 0, "not even the keychain is"); await phone.crew.forget(); #expect(try await phone.crew.look() == Friends()); await #expect(throws: NotDone.self) { try await phone.crew.link() }
        #expect(phone.ring.made == 0 && phone.wire.asked.isEmpty && phone.desk.bytes == nil)
    }
    /// Whoever never had a friend has none, and the phone is certain of that by itself. It isn't on their other device, where the key is there before anybody has looked, and not while the keychain says nothing.
    @Test func aPhoneKnowsByItselfThatThereIsNobody() async throws {
        let new = Phone(World()); #expect(await new.crew.hasNobody()); #expect(new.wire.asked.isEmpty && new.ring.made == 0 && new.desk.bytes == nil)
        let (sam, _) = try await pair(), pad = Phone(sam.world, ring: sam.ring); #expect(await !sam.crew.hasNobody()); #expect(await !pad.crew.hasNobody(), "the friends are only on the other one so far"); #expect(pad.wire.asked.isEmpty)
        let locked = Phone(World()); locked.ring.isBroken = true; #expect(await !locked.crew.hasNobody())
        await sam.crew.forget(); #expect(await sam.crew.hasNobody())
    }
    /// Every request says in words what it's for, and no word of it is one the server hears.
    @Test func everythingThatGoesOutIsSaidInWords() async throws {
        let (sam, maya) = try await pair(); try await sam.show(.food); _ = try await maya.crew.does(.sweet(maya.crew.look().walks[0].id, true)); _ = try await sam.crew.does(.askAlong(friend(sam).id, lunch())); _ = try await maya.crew.does(.remove(friend(maya).id)); await sam.crew.forget()
        let all = sam.wire.asked + maya.wire.asked; #expect(all.allSatisfy { $0.line.count > 12 && $0.line.first!.isUppercase && !$0.body.contains($0.line) }); let lines = Set(all.map(\.line))
        for line in ["Left a letter for whoever opens your link: your name and your picture", "Looked who a friend's link is from", "Left a yes only Sam can open: your name and your picture", "Left a letter only Maya can open: your name, your picture, 1 walk", "Left a letter only Maya can open: your name, your picture, 1 walk, what you've asked them along to, where and when",
                     "Left a letter only Sam can open: your name, your picture, what you said sweet to", "Emptied the box with your letter to Sam", "Emptied the box with Sam's letter to you", "Looked for letters from your friends", "Left word for your other devices that all of it is forgotten"] { #expect(lines.contains(line), "\(line)") }
    }

    // MARK: Forgetting

    @Test func forgettingEverythingLeavesEmptyBoxesAndNoKey() async throws {
        let (sam, maya) = try await pair(), pad = Phone(sam.world, ring: Ring(sam.ring.kept)); try await sam.show(.food); try await maya.show(.green); _ = try await sam.crew.link(); _ = try await pad.crew.look(); #expect(pad.ring.kept.count == 1); await sam.crew.forget()
        #expect(sam.ring.kept.isEmpty && sam.desk.bytes == nil); #expect(await sam.crew.known() == nil); #expect(try await sam.crew.look() == Friends())
        let left = try await sam.world.kept().count { $0.letter != nil }; #expect(left == 2, "Maya's note to herself, and the last word to Sam's other devices"); #expect(try await maya.crew.look().walks.isEmpty)
        // On the iPad it's over the next time it looks, also when the keychain is slow to say so.
        #expect(try await pad.crew.look() == Friends()); #expect(pad.ring.kept.isEmpty && pad.desk.bytes == nil); #expect(await pad.crew.known() == nil)
        // Whoever starts again is somebody new.
        try await sam.call("Sam"); try await sam.befriend(maya); #expect(try await sam.crew.look().people.map(\.name) == ["Maya"])
    }
    /// Every device that was without a connection the first time has made a key of its own.
    @Test func forgettingLosesEveryKeyThereIs() async throws {
        let world = World(); var keys: [Ring.Key] = []; for name in ["One", "Two", "Three", "Four", "Five", "Six"] { let device = try await Phone(world).call("Sam"); try await world.stranger(name, "yes", device.crew.link().absoluteString); _ = try await device.crew.look(); try await device.show(.food); keys += device.ring.kept }
        let all = Phone(world, ring: Ring(keys)); #expect(try await all.crew.look().people.count == 6); await all.crew.forget(); #expect(all.ring.kept.isEmpty); #expect(try await lying(world) == 6, "only a last word in each"); for name in ["One", "Six"] { #expect(try await world.strangerSees(name)[0].walks == []) }
    }
    /// Without a connection it's over on this phone all the same, and the rest is done the next time the app starts. The keys are gone by then.
    @Test func whatForgettingCouldntReachIsEmptiedLater() async throws {
        let (sam, maya) = try await pair(); try await sam.show(.food); sam.wire.fail { _ in .lost }; await sam.crew.forget(); #expect(sam.ring.kept.isEmpty); #expect(await sam.crew.known() == nil); #expect(try await maya.crew.look().walks.count == 1)
        let left = try JSONDecoder().decode(OnFile.self, from: #require(sam.desk.bytes)); #expect(left.sealed == nil && !left.left.isEmpty, "only boxes to empty, and nothing about anybody"); let later = sam.again(); await later.crew.finish(); #expect(try await maya.crew.look().walks.isEmpty); #expect(later.desk.bytes == nil); later.wire.forget(); await later.again().crew.finish(); await later.crew.finish(); #expect(later.wire.asked.isEmpty)
    }
    /// They erase everything while the phone still waits for an answer, and close the app before there is one.
    @Test func forgettingHoldsWhenTheAppIsClosedMeanwhile() async throws {
        let (sam, maya) = try await pair(); try await sam.show(.food); sam.wire.forget(); sam.wire.fail { _ in .hangs }; let looking = Task { try await sam.crew.look() }; while sam.wire.asked.isEmpty { await Task.yield() }
        let forgetting = Task { await sam.crew.forget() }; while await sam.crew.known() != nil { await Task.yield() }; #expect(!sam.ring.kept.isEmpty, "it's still waiting for its turn")
        let later = sam.again(); #expect(await later.crew.known() == nil); await later.crew.finish(); #expect(later.ring.kept.isEmpty && later.desk.bytes == nil); #expect(try await maya.crew.look().walks.isEmpty)
        sam.wire.fail(nil); _ = try? await looking.value; await forgetting.value
    }
    /// Before a phone is unlocked for the first time its keychain says nothing, so the keys go as soon as it does. Until then nobody comes back either, whether the app was closed in between or not.
    @Test(arguments: [true, false]) func forgettingWaitsForTheKeychain(_ isClosed: Bool) async throws {
        let (sam, maya) = try await pair(); try await sam.show(.food); let later = sam.again(); later.ring.isBroken = true; await later.crew.forget(); #expect(await later.crew.known() == nil); #expect(later.ring.kept.count == 1)
        later.ring.isBroken = false; let last = isClosed ? later.again() : later; #expect(await last.crew.known() == nil); if isClosed { await last.crew.finish() } else { #expect(try await last.crew.look() == Friends()) }
        #expect(last.ring.kept.isEmpty && last.desk.bytes == nil); #expect(try await maya.crew.look().walks.isEmpty)
    }
    @Test func afterForgettingAFriendsLetterLiesNowhere() async throws {
        // One device made a friend the other one never heard of, and that one forgets everything.
        let (phone, _) = try await pair(), pad = Phone(phone.world, ring: phone.ring); try await phone.world.stranger("Priya", "yes", pad.crew.look().people.isEmpty ? "" : pad.crew.link().absoluteString); _ = try await pad.crew.look(); await phone.crew.forget()
        #expect(try await lying(phone.world) == 2, "the last word, and Maya's note to herself"); #expect(try await phone.world.strangerSees("Priya")[0].walks == [])
    }
}
#endif
