import Foundation
import Testing
@testable import SweetWalkCore

/// Who can keep them: made-up friends in this app, or real ones who've left letters on the real server. Whatever `Crew` promises, both have to hold.
enum Keeper: CaseIterable, Sendable {
    case standIn
    #if os(macOS)
    case letters
    #endif
    /// Somebody to ask, and a link that somebody there has given you.
    func crew(_ town: StandIn.Town = .all, _ now: Date = at(11)) async throws -> (any Crew, link: URL) {
        switch self {
        case .standIn: return (StandIn(town, now: now, calendar: cal), URL(string: "https://friends.example/friend#sams")!)
        #if os(macOS)
        case .letters: let (phone, link) = try await Phone.town(town, now); return (phone.crew, link)
        #endif
        }
    }
}

/// What friends ever see, and what whoever keeps them has to hold to. Everything about the keeping is asked of the protocol, of the stand-in and the real one alike.
@Suite struct FriendsTests {
    private let me = Me("Jo", picture: 1)!
    private func slice(_ words: String, with: String? = nil, _ when: Date = at(12, 44)) -> Stall.Slice {
        Stall.Slice(id: UUID(), words: words, place: "Lucky Fold", minutes: 14, when: when, insteadOf: "scrolling", with: with, wasNew: true, spot: spot(), tempF: 61)
    }

    // MARK: What they see

    @Test func aFriendSeesFourThingsAndNothingElse() throws {
        let seen = Stall(now: at(9), secret: secret).glimpse(of: slice("dumplings", with: "Priya"), as: me, calendar: cal), sent = try JSONEncoder().encode(seen), all = try #require(JSONSerialization.jsonObject(with: sent) as? [String: Any])
        #expect(Set(all.keys) == ["name", "picture", "kind", "day"])
        #expect(all["name"] as? String == "Jo"); #expect(all["picture"] as? Int == 1); #expect(all["kind"] as? String == "food"); #expect(all["day"] as? String == "2026-05-12")
        // The words themselves too, in case one of the four ever carries more than it says.
        let text = String(decoding: sent, as: UTF8.self).lowercased()
        for word in ["lucky", "fold", "dumpling", "priya", "scroll", "14", "44", ":4", "40.7", "-74", "61"] { #expect(!text.contains(word), "\(word) is in \(text)") }
        #expect(try JSONDecoder().decode(Glimpse.self, from: sent) == seen)
        // Nothing in the type itself that isn't sent, either.
        #expect(Mirror(reflecting: seen).children.compactMap(\.label) == ["name", "picture", "kind", "day"])
    }
    /// The order of the tiles is the app's own business. Another one there mustn't turn an old walk for food into something else.
    @Test func aKindGoesByItsName() throws {
        let words = try Lure.allCases.map { String(decoding: try JSONEncoder().encode([$0]), as: UTF8.self) }
        #expect(words == [#"["food"]"#, #"["green"]"#, #"["friend"]"#, #"["shows"]"#, #"["books"]"#, #"["games"]"#])
        #expect(throws: DecodingError.self) { try JSONDecoder().decode([Lure].self, from: Data(#"["shopping"]"#.utf8)) }
    }
    @Test func everyWalkHasAKind() {
        var s = Stall(now: at(9), secret: secret); s.add(Want("the old mill", .place)!); s.add(Want("Pottery", .place)!)
        func kind(_ words: String, with: String? = nil) -> Lure { s.kind(of: slice(words, with: with)) }
        #expect(kind("dumplings") == .food); #expect(kind("dumplings", with: "Priya") == .food, "who came along isn't what it was for"); #expect(kind("Priya", with: "Priya") == .friend)
        #expect(kind("the old mill") == .green); #expect(kind("Live music") == .shows); #expect(kind("Museums") == .books); #expect(kind("Climbing") == .games)
        // Somebody who takes "Good food" off their list has still been out for it.
        for lure in Lure.allCases { for chip in lure.allChoices { #expect(kind(chip.words) == lure, "\(chip.words) is on the \(lure) tile") } }
    }
    @Test func aNameIsShortAndHasALetterInIt() {
        #expect(Me("  Jo \n Q ", picture: 0)?.name == "Jo Q"); #expect(Me("   ", picture: 0) == nil); #expect(Me("12!", picture: 0) == nil)
        #expect(Me(String(repeating: "a", count: 80), picture: 0)?.name.count == Me.longest); #expect(Me("Jo", picture: Me.pictures) == nil); #expect(Me("Jo", picture: -1) == nil)
    }
    @Test func aDayIsSaidTheWayPeopleDo() {
        let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), now = at(0, 5)
        #expect(words.day("2026-05-12", now: now) == "Today"); #expect(words.day("2026-05-11", now: now) == "Yesterday"); #expect(words.day("2026-05-08", now: now) == "Friday")
        #expect(words.day("2026-05-05", now: now) != "Tuesday", "a week ago it's a date"); #expect(words.day("2026-05-13", now: now) == "Today", "their phone may be a day ahead"); #expect(words.day("soon", now: now) == "")
    }

    // MARK: Nobody is ranked by failing

    private func walks(_ who: String, _ days: Int...) -> [FriendWalk] { days.map { FriendWalk(id: "\(who)\($0)\(UUID())", friend: who, seen: Glimpse(name: who, picture: 0, kind: .food, day: String(format: "2026-05-%02d", $0))) } }
    private func friends(_ walks: [FriendWalk]...) -> Friends {
        var f = Friends(); f.people = ["Jo", "Maya", "Sam"].map { Friend(id: $0, name: $0, picture: 0) }; f.walks = walks.flatMap { $0 }; return f
    }
    /// Thursday May 14. The week began on the 11th.
    private let thursday = at(11, day: 14)

    @Test func theWeekCountsDaysOutAndStartsOnMonday() {
        let f = friends(walks("Maya", 14, 13, 13, 12), walks("Jo", 14, 10), walks("Sam", 10, 9))
        #expect(f.week(with: 2, now: thursday, calendar: cal).map { "\($0.name) \($0.days)" } == ["Maya 3", "You 2", "Jo 1"])
    }
    /// Zero would only say who stayed in. That goes for you too.
    @Test func nobodyIsShownWithNone() {
        #expect(friends(walks("Sam", 10)).week(with: 0, now: thursday, calendar: cal).isEmpty)
        #expect(friends(walks("Maya", 12)).week(with: 0, now: thursday, calendar: cal).map(\.name) == ["Maya"])
    }
    @Test func youComeFirstWhenItsATie() {
        #expect(friends(walks("Jo", 12), walks("Maya", 13)).week(with: 1, now: thursday, calendar: cal).map(\.name) == ["You", "Jo", "Maya"])
    }
    @Test func latestHasEverybodyOnceAndTheNewestFirst() {
        let f = friends(walks("Sam", 9), walks("Maya", 13, 14), walks("Jo", 12), walks("Nobody", 14))
        #expect(f.latest.map { "\($0.friend) \($0.seen.day.suffix(2))" } == ["Maya 14", "Jo 12", "Sam 09"])
    }

    // MARK: Whoever keeps them

    @Test(arguments: Keeper.allCases) func sweetStaysUntilItsTakenBack(_ keeper: Keeper) async throws {
        let (crew, _) = try await keeper.crew(), walk = try #require(try await crew.look().latest.first); #expect(!walk.isSweet)
        #expect(try await crew.does(.sweet(walk.id, true)).walks.first { $0.id == walk.id }?.isSweet == true)
        #expect(try await crew.look().walks.first { $0.id == walk.id }?.isSweet == true, "it's still there after closing the page")
        #expect(try await crew.does(.sweet(walk.id, false)).walks.allSatisfy { !$0.isSweet })
        await #expect(throws: NotDone.self) { try await crew.does(.sweet("nobody's", true)) }
    }
    @Test(arguments: Keeper.allCases) func askingAlongIsForSomebodyWhosThere(_ keeper: Keeper) async throws {
        let (crew, _) = try await keeper.crew(), who = try #require(try await crew.look().people.last)
        #expect(try await crew.does(.askAlong(who.id, lunch())).asked == [who.id]); #expect(try await crew.look().asked == [who.id])
        await #expect(throws: NotDone.self) { try await crew.does(.askAlong("nobody", lunch())) }
    }
    @Test(arguments: Keeper.allCases) func whoeverAsksYouAlongIsThere(_ keeper: Keeper) async throws {
        let all = try await keeper.crew(.asked).0.look(); #expect(all.askedYou.compactMap(all.friend).map(\.name) == ["Priya"], "with an older version, which says no more than that")
        let one = try #require(all.asksYou.first); #expect(all.asksYou.count == 1 && all.friend(one.friend)?.name == "Maya" && one.along.isSame(as: lunch()) && one.isIn == nil)
    }
    @Test(arguments: Keeper.allCases) func aYesMakesAFriendAndANoMakesNothing(_ keeper: Keeper) async throws {
        for yes in [true, false] {
            let (crew, _) = try await keeper.crew(.invited), before = try await crew.look(), who = try #require(before.invitations.first); #expect(before.friend(who.id) == nil && who.name == "Sam")
            let after = try await crew.does(.answer(who.id, yes)); #expect(after.invitations.isEmpty); #expect((after.friend(who.id) != nil) == yes)
            await #expect(throws: NotDone.self, "once is enough") { try await crew.does(.answer(who.id, true)) }
        }
    }
    @Test(arguments: Keeper.allCases) func somebodysLinkComesFirstAndMakesNobodyAFriendByItself(_ keeper: Keeper) async throws {
        let (crew, link) = try await keeper.crew(.nobody), all = try await crew.open(link), who = try #require(all.invitations.first); #expect(who.name == "Sam" && all.people.isEmpty && all.from == who.id)
        #expect(try await crew.open(link).invitations == [who], "twice is once"); #expect(try await crew.look().people.isEmpty)
        // A friend's own link leads to that friend, and nothing is asked again.
        let (full, again) = try await keeper.crew(), same = try await full.open(again); #expect(same.invitations.isEmpty && same.from.flatMap(same.friend)?.name == "Sam"); #expect(try await full.look().from == nil)
        let mine = try await full.link(); await #expect(throws: NotDone(.yours), "your own is nobody's") { try await full.open(mine) }
        let (used, old) = try await keeper.crew(.used); await #expect(throws: NotDone(.usedUp)) { try await used.open(old) }; #expect(try await used.look().invitations.isEmpty)
        let (away, their) = try await keeper.crew(.away); await #expect(throws: NotDone(.away)) { try await away.open(their) }
    }
    @Test(arguments: Keeper.allCases) func whoSaidYesTodayAndWhoSaidSweetToYouIsThere(_ keeper: Keeper) async throws {
        let all = try await keeper.crew(.joined).0.look(), maya = try #require(all.people.first { $0.name == "Maya" }); #expect(all.saidYes.contains(maya.id))
        #expect(all.sweets.map(\.friend) == [maya.id] && all.sweets.first?.seen == all.shown.first)
    }
    @Test(arguments: Keeper.allCases) func whoeverIsGoneTakesTheirWalksAlong(_ keeper: Keeper) async throws {
        let (crew, _) = try await keeper.crew(.asked), all = try await crew.look(), old = try #require(all.askedYou.first), new = try #require(all.asksYou.first?.friend)
        for who in [old, new] {
            _ = try await crew.does(.askAlong(who, lunch(id: "AAAAAAAAAAAAAAAAAAAAAA")))
            for after in [try await crew.does(.remove(who)), try await crew.look()] {
                #expect(after.friend(who) == nil && !after.walks.contains { $0.friend == who } && !after.askedYou.contains(who) && !after.asksYou.contains { $0.friend == who } && after.asks.isEmpty && after.asked.isEmpty && after.blocked.isEmpty)
            }
        }
    }
    @Test(arguments: Keeper.allCases) func unblockingMakesNobodyAFriendAgain(_ keeper: Keeper) async throws {
        let (crew, _) = try await keeper.crew(), who = try #require(try await crew.look().people.first)
        let blocked = try await crew.does(.block(who.id, true)); #expect(blocked.blocked == [who] && blocked.friend(who.id) == nil && !blocked.walks.contains { $0.friend == who.id })
        let after = try await crew.does(.block(who.id, false)); #expect(after.blocked.isEmpty && after.friend(who.id) == nil)
    }
    /// Also before they've become a friend.
    @Test func somebodyWhoAsksCanBeBlockedRightAway() async throws {
        let crew = StandIn(.invited, now: at(9), calendar: cal), sam = try #require(try await crew.look().invitations.first), after = try await crew.does(.block(sam.id, true)); #expect(after.blocked == [sam] && after.invitations.isEmpty && after.friend(sam.id) == nil && after.people.count == 3)
        await #expect(throws: NotDone.self) { try await crew.does(.block("nobody", true)) }
    }
    /// They aren't told that they're blocked, and you aren't asked about them again.
    @Test(arguments: Keeper.allCases) func whoeverIsBlockedCantComeBackWithAnotherLink(_ keeper: Keeper) async throws {
        let (crew, link) = try await keeper.crew(), sam = try #require(try await crew.look().people.first { $0.name == "Sam" }); _ = try await crew.does(.block(sam.id, true))
        await #expect(throws: NotDone(.usedUp)) { try await crew.open(link) }; let all = try await crew.look(); #expect(all.invitations.isEmpty && all.friend(sam.id) == nil && all.blocked == [sam])
        // Once they aren't blocked any more, the same link is somebody asking.
        _ = try await crew.does(.block(sam.id, false)); #expect(try await crew.open(link).invitations == [sam])
    }
    @Test(arguments: Keeper.allCases) func aWalkIsShownOnceAndOnlyToSomebody(_ keeper: Keeper) async throws {
        let (crew, _) = try await keeper.crew(), seen = Glimpse(name: me.name, picture: me.picture, kind: .green, day: "2026-05-12")
        #expect(try await crew.does(.call(me)).me == me); _ = try await crew.does(.show(seen)); #expect(try await crew.does(.show(seen)).shown == [seen]); #expect(try await crew.look().shown == [seen])
        let (alone, _) = try await keeper.crew(.nobody); _ = try await alone.does(.call(me)); await #expect(throws: NotDone.self, "nobody's there to see it") { try await alone.does(.show(seen)) }
    }
    @Test(arguments: Keeper.allCases) func theLinkSaysNothingAboutYou(_ keeper: Keeper) async throws {
        // A long name, because two or three letters turn up by themselves in a link that's made of chance.
        let (crew, _) = try await keeper.crew(); _ = try await crew.does(.call(Me("Jo of Nowhere", picture: 1)!)); let link = try await crew.link(); #expect(try await crew.link() == link); #expect(try await crew.look().isWaiting)
        #expect(!link.absoluteString.localizedCaseInsensitiveContains("nowhere")); #expect(link.host()?.hasSuffix(".example") == true, "it leads nowhere")
        // Whoever opens the old one would read the old name.
        _ = try await crew.does(.call(Me("Sam", picture: 1)!)); #expect(try await crew.link() != link)
    }
    @Test(arguments: Keeper.allCases) func whatDoesntGetThroughChangesNothing(_ keeper: Keeper) async throws {
        let (away, _) = try await keeper.crew(.away); await #expect(throws: NotDone(.away)) { try await away.look() }
        let (crew, _) = try await keeper.crew(.drops), before = try await crew.look(), who = try #require(before.people.first), walk = try #require(before.walks.first)
        for deed in [Deed.call(me), .show(walk.seen), .sweet(walk.id, true), .askAlong(who.id, lunch()), .answer(who.id, true), .remove(who.id), .block(who.id, true)] { await #expect(throws: NotDone.self, "\(deed)") { try await crew.does(deed) } }
        await #expect(throws: NotDone.self) { try await crew.link() }; #expect(try await crew.look() == before); #expect(await crew.known() == before)
    }
    @Test(arguments: Keeper.allCases) func forgettingLeavesNobody(_ keeper: Keeper) async throws {
        let (crew, _) = try await keeper.crew(), before = try await crew.look(); #expect(await crew.known() == before && !before.people.isEmpty)
        await crew.forget(); #expect(await crew.known() == nil); let after = try await crew.look(); #expect(after.me == nil && after.people.isEmpty && after.walks.isEmpty && after.shown.isEmpty && after.invitations.isEmpty && after.blocked.isEmpty)
    }
    @Test(arguments: Keeper.allCases) func somebodyWithoutFriendsHasNothingToKnow(_ keeper: Keeper) async throws {
        let (crew, _) = try await keeper.crew(.nobody); #expect(await crew.known() == nil); #expect(await crew.hasNobody()); await crew.finish(); await crew.forget(); #expect(await crew.known() == nil); #expect(await crew.hasNobody())
        let (full, _) = try await keeper.crew(); #expect(await !full.hasNobody()); await full.forget(); #expect(await full.hasNobody(), "and once they're forgotten there are none")
    }
    /// Nobody made up has been out on a day that hasn't come, or before Monday, whatever day it is.
    @Test func whoLetsAFriendGoReadsWhoAndWhatItMeans() {
        let it = Words(calendar: cal, locale: Locale(identifier: "en_US")).lettingGo(of: Friend(id: "a1", name: "Maya", picture: 2)); #expect(it.lines == ["REMOVE", "MAYA?"] && it.spoken == "Remove Maya?")
        #expect(it.text == "You won't see each other's walks. Maya isn't told, and either of you can send a new invitation." && it.note == nil)
    }
    @Test func madeUpFriendsHaveAWeekOnAnyDay() async throws {
        for day in 11...17 {
            let now = at(11, day: day), all = try await StandIn(.all, now: now, calendar: cal).look(); #expect(all.areSamples)
            #expect(all.walks.allSatisfy { ("2026-05-11"..."2026-05-\(day)").contains($0.seen.day) }, "May \(day): \(all.walks.map(\.seen.day))"); #expect(all.week(with: 1, now: now, calendar: cal).count == 5); #expect(all.latest.count == 4)
        }
    }

    // MARK: Released

    /// The answer itself, for the copies people get. Everything about friends hangs on it: the button at the top, the pages, the door on You and the way there from a finished walk.
    @Test func aReleaseHasFriendsWhenItWasGivenAServiceAndOtherwiseNoTraceOfThem() async {
        #expect(Friends.crew(in: .released) == nil); #expect(Friends.crew(in: .tried) is StandIn)
        let service = StandIn(.used); for build in Friends.Build.allCases { #expect(Friends.crew(in: build, service) as? StandIn === service, "\(build): with a real one there's nobody made up") }
        #if DEBUG
        #expect(Friends.Build.this == .tried)
        #else
        #expect(Friends.Build.this == .released); #expect(Friends.crew() == nil)
        #endif
    }
    /// Made-up people live in one file that a release leaves out. Nothing the screens are made of knows any of them.
    @Test func onlyTheStandInKnowsAnybody() throws {
        let roots = ["ios/SweetWalk", "ios/Shared", "ios/SweetWalkWidgets", "ios/SweetWalkKit/Sources/SweetWalkCore", "ios/SweetWalkKit/Sources/SweetWalkDesign"].map { repo.appending(path: $0) }
        let files = roots.flatMap { FileManager.default.enumerator(at: $0, includingPropertiesForKeys: nil)!.compactMap { $0 as? URL } }.filter { $0.pathExtension == "swift" }
        let names = /"[^"]*\b(Maya|Priya|Sam|Jo)\b[^"]*"/
        let knows = try files.filter { file in try String(contentsOf: file, encoding: .utf8).split(separator: "\n").contains { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") && $0.contains(names) } }.map(\.lastPathComponent)
        #expect(Set(knows).isSubset(of: ["StandIn.swift", "Staged.swift", "StagedPractice.swift"]) && knows.contains("StandIn.swift"), "\(knows)")
        for file in files where ["StandIn.swift", "Staged.swift", "StagedPractice.swift"].contains(file.lastPathComponent) { #expect(try String(contentsOf: file, encoding: .utf8).hasPrefix("#if DEBUG\n")) }
    }
}
