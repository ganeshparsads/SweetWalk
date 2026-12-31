import Foundation
import Testing
@testable import SweetWalkCore

/// "With a friend" and which ones: whom they've ticked, what the yes says about them, and what happens to each once they've been asked. `WalkTogetherTests` has everything about one of them.
@Suite struct PartyTests {
    private static let maya = Friend(id: "a1", name: "Maya", picture: 2), priya = Friend(id: "b2", name: "Priya", picture: 5), jo = Friend(id: "c3", name: "Jo", picture: 4), sam = Friend(id: "d4", name: "Sam", picture: 3)
    private let maya = Self.maya, priya = Self.priya, jo = Self.jo, sam = Self.sam, words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private func all(_ people: [Friend] = [Self.maya, Self.priya, Self.jo, Self.sam]) -> Friends { var all = Friends(); all.people = people; return all }
    /// The switch is on, these are ticked, and a walk is up that leaves at 12:30 and is there at 12:44.
    private func up(_ o: Outing = outing(), beside: [Outing] = [], ticked: [Friend]) -> Stall { var s = offered(); s.go(withFriend: true); for who in ticked { s.tick(who, true) }; s.phase = .offer(o); s.alternatives = beside; return s }
    /// They've said yes to it and asked Maya and Sam, who have heard. What each has said so far comes with it.
    private func asked(_ said: [Friend.ID: Bool] = [:]) -> (stall: Stall, friends: Friends) {
        var s = up(ticked: [maya, sam]), friends = all(); let who = s.asks(on: s.current!, friends, now: at(9)); s.yes(with: friends, now: at(9), calendar: cal); s.ask(who, now: at(9), calendar: cal)
        friends.asks = s.together.map { Invite(friend: $0.friend, along: s.plan!.along($0.id, cal), isIn: said[$0.friend], hasRung: true) }; s.hear(friends, now: at(9), calendar: cal); return (s, friends)
    }
    private func says(_ s: Stall) -> String { s.plan.map { words.together(s.mates(on: $0)).joined(separator: " ") } ?? "" }
    /// Who an invitation goes to, and which one it is.
    private func invited(_ deeds: [Deed]) -> [(who: Friend.ID, along: Along)] { deeds.compactMap { if case .askAlong(let who, let along) = $0 { (who, along) } else { nil } } }

    // MARK: Who's ticked

    @Test func theLineSaysWhosTicked() {
        for (names, line) in [([], "Anyone"), (["Maya"], "Maya"), (["Maya", "Sam"], "Maya and Sam"), (["Maya", "Jo", "Sam"], "Maya and 2 more"), (["Maya", "Priya", "Jo", "Sam"], "Maya and 3 more")] { #expect(Words.ticked(names) == line) }
        Tongue.$pretend.withValue(.spanish) { #expect(Words.ticked([]) == "Cualquiera" && Words.ticked(["Maya", "Sam"]) == "Maya y Sam" && Words.ticked(["Maya", "Jo", "Sam"]) == "Maya y 2 más") }
    }
    /// It's for one walk. A yes to something new uses it up, and so does joining somebody else's. Everything before that leaves it alone, the way it does with the words they've typed.
    @Test func itsForThisWalkOnly() throws {
        var s = up(ticked: [maya, sam]); #expect(s.ticks.map(\.name) == ["Maya", "Sam"]); s.tick(maya, true); #expect(s.ticks.count == 2, "ticked twice is ticked once"); s.tick(maya, false); #expect(s.ticks.map(\.name) == ["Sam"]); s.tick(maya, true)
        s.no(nil, now: at(9), calendar: cal); s.look(for: .want(bread), now: at(9), calendar: cal); s.leave(now: at(9)); #expect(s.ticks.count == 2, "nothing has been settled yet")
        let kept = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(kept == s && kept.ticks == s.ticks)
        var yes = up(ticked: [maya, sam]); yes.yes(with: all(), now: at(9), calendar: cal); #expect(yes.plan != nil && yes.ticks.isEmpty)
        var joins = s; let isOn = joins.join(Invite(friend: jo.id, along: lunch()), of: jo, at: spot("Lucky Fold", 14), now: at(9), calendar: cal); #expect(isOn && joins.ticks.isEmpty)
        // Off is just them. Whoever turns it on again begins with anyone.
        var off = s; off.go(withFriend: false); #expect(off.ticks.isEmpty); off.tick(maya, true); off.go(withFriend: true); #expect(off.ticks.isEmpty); off.tick(jo, true); off.go(withFriend: true); #expect(off.ticks.count == 1, "saying it twice changes nothing")
        // The words are gone once the app has been closed, and so are these. With a suggestion up they're on its button, so there they stay.
        var again = s; again.startsAnew(); #expect(again.ticks.isEmpty && again.isWithFriend); var still = up(ticked: [maya]); still.startsAnew(); #expect(still.ticks.count == 1)
    }
    /// Nobody ticked is anyone, and then every board is the way it was before there was a list.
    @Test func withNobodyTickedNothingIsDifferent() {
        for o in [outing(), outing(company: "a friend"), outing(company: "Maya")] {
            var s = offered(); s.phase = .offer(o); s.go(withFriend: true); var other = s; other.tick(sam, true); other.tick(sam, false); #expect(other == s)
            #expect(s.named(o, all(), now: at(9)) == o && s.offersToAsk(on: o) && s.hasRoom(on: o, now: at(9))); #expect(s.asks(on: o, all(), now: at(9)) == (o.company == "Maya" ? [maya] : [])); s.yes(with: all(), now: at(9), calendar: cal); #expect(s.plan == o && s.together.isEmpty)
        }
    }

    // MARK: On the suggestion

    /// Everybody who's ticked is on the sign and on the button, in the order they're listed. What was found stays as it is until there's a yes.
    @Test func whoeverIsTickedIsOnTheSuggestion() {
        for (who, title, yes) in [([sam], "dumplings with Sam", "I'm in, ask Sam"), ([sam, maya], "dumplings with Maya and Sam", "I'm in, ask Maya and Sam"), ([jo, sam, maya], "dumplings with Maya and 2 more", "I'm in, ask Maya, Jo and Sam"), ([jo, sam, maya, priya], "dumplings with Maya and 3 more", "I'm in, ask Maya, Priya, Jo and Sam")] {
            for o in [outing(), outing(company: "a friend"), outing(company: "Priya")] {
                let s = up(o, ticked: who), shown = s.named(o, all(), now: at(9)), asks = s.asks(on: shown, all(), now: at(9)); #expect(s.current == o); #expect(words.title(shown) == title); #expect(words.yes(shown, asking: asks) == yes); #expect(s.toTell(all(), now: at(9)).isEmpty)
            }
        }
        var soon = outing().toAnOpenDoor; soon.isNow = true; #expect(words.yes(soon, asking: [maya, sam]) == "Let's go, ask Maya and Sam" && words.yes(soon, notAsking: [maya, sam]) == "Let's go, they know" && words.yes(outing(), notAsking: [maya, sam]) == "I'm in, they know")
        Tongue.$pretend.withValue(.spanish) { #expect(words.yes(soon, asking: [maya, sam]) == "Vamos, invita a Maya y Sam" && words.yes(outing(), notAsking: [maya, sam]) == "Me apunto, ya lo saben") }
        // Somebody they've typed comes along with those.
        var s = up(outing(company: "Maya"), ticked: [sam]); s.ask = .want(want("dumplings with Maya")); #expect(s.asks(on: s.current!, all(), now: at(9)) == [maya, sam])
        // It's the same for each that's up. Whoever is picked for one of them is for that one, and a tick after that is for all of them again.
        let other = outing("bread", minutes: 10, leave: at(13)); s = up(beside: [other], ticked: [maya, sam]); #expect(s.asks(on: other, all(), now: at(9)) == [maya, sam]); s.bring(jo, on: s.current!.id); #expect(s.asks(on: s.current!, all(), now: at(9)) == [jo] && s.asks(on: other, all(), now: at(9)) == [maya, sam])
        s.tick(priya, true); #expect(s.asks(on: s.current!, all(), now: at(9)) == [maya, priya, sam] && s.together.isEmpty)
        // In practice nobody's asked, and it doesn't look like it.
        s.isPractice = true; #expect(s.asks(on: s.current!, all(), now: at(9)).isEmpty && s.named(s.current!, all(), now: at(9)) == s.current)
    }
    /// The pick changes nothing about what's asked of anybody: not the map, not the weather, not the calendar, and not the note to the helper. It's the same byte for byte, and no name is in it. So what comes up is the same as well, and only the names on it are different.
    @Test func nobodyHearsWhoIsTicked() async throws {
        func look(_ who: [Friend], _ ask: Ask) async throws -> (asked: [String], notes: [String], stall: Stall) {
            let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys; let town = Town([("dumplings", "Lucky Fold", 14), ("bakery", "Crumb & Sons", 9), ("coffee", "Slow Pour", 8)]), helper = Helper(); var around = Around(town: town, now: at(9)); around.helper = helper
            var s = somebody([dumplings, bread]) { $0.getHelp(true); $0.go(withFriend: true); for one in who { $0.tick(one, true) } }, notes: [String] = []
            await s.ask(ask, around) { note in notes.append(String(decoding: (try? encoder.encode(note)) ?? Data(), as: UTF8.self)); return Advice(order: []) }
            // Some of it is asked at the same time, so which of those comes first is chance, and with nobody ticked as well.
            let cards = helper.asks.map { String(decoding: (try? encoder.encode($0)) ?? Data(), as: UTF8.self) }; return ((town.questions + town.lines.map { "\($0)" } + around.spans.map { "\($0)" } + cards).sorted(), notes, s)
        }
        for ask in [Ask.minutes(25, .soon), .minutes(25, .now), .want(dumplings, .soon), .want(want("coffee with somebody"), .soon)] {
            let anyone = try await look([], ask), two = try await look([maya, sam], ask); #expect(!anyone.asked.isEmpty && anyone.asked == two.asked, "\(ask): \(two.asked.difference(from: anyone.asked))"); #expect(anyone.notes == two.notes, "\(ask)"); #expect(two.stall.ticks.count == 2)
            func found(_ s: Stall) -> [String] { ([s.current].compactMap(\.self) + s.others).map(Stall.name).sorted() }; #expect(!found(anyone.stall).isEmpty && found(anyone.stall) == found(two.stall), "\(ask): \(found(two.stall))")
            for text in two.asked + two.notes { #expect(!text.contains("Maya") && !text.contains("Sam"), "\(text)") }
        }
        #expect(try await !look([maya, sam], .minutes(25, .soon)).notes.isEmpty, "there was a note to look at")
    }

    // MARK: The yes

    /// One yes, and one invitation for each. Until the tap with their names on it there's none, and in none of them is who else was asked.
    @Test func oneYesAsksEachOfThem() throws {
        let friends = all(); var s = up(ticked: [sam, maya]); let who = s.asks(on: s.current!, friends, now: at(9)); s.yes(with: friends, now: at(9), calendar: cal); #expect(s.plan?.company == "Maya and Sam" && s.toTell(friends, now: at(9)).isEmpty && says(s) == "Maya and Sam haven't been asked yet.")
        // Said yes without asking them, and the plan still can.
        #expect(s.asks(on: s.plan!, friends, now: at(9)) == [maya, sam]); s.ask(who, now: at(9), calendar: cal); let out = invited(s.toTell(friends, now: at(9))); #expect(out.map(\.who) == [maya.id, sam.id] && s.toTell(friends, now: at(9)).count == 2); #expect(Set(out.map(\.along.id)).count == 2)
        #expect(out.allSatisfy { $0.along.place == "Lucky Fold" && $0.along.what == "dumplings" && $0.along.meet == at(12, 44) }); #expect(says(s) == "Maya and Sam don't know yet. That goes out once there's a connection."); #expect(!s.hasRoom(on: s.plan!, now: at(9)) && s.asks(on: s.plan!, friends, now: at(9)).isEmpty, "they're asked once")
        for one in out { let text = String(decoding: try JSONEncoder().encode(one.along), as: UTF8.self); #expect(!text.contains("Maya") && !text.contains("Sam")) }
        // The same with "Let's go", where the walk is on right away.
        var soon = outing().toAnOpenDoor; soon.isNow = true; var now = up(soon, ticked: [maya, sam]); now.goNow(clear(), with: friends, busy: [], now: at(12, 30), calendar: cal); guard case .walking(let o, _) = now.phase else { Issue.record("they aren't on their way: \(now.phase)"); return }; #expect(o.company == "Maya and Sam" && now.ticks.isEmpty && now.toTell(friends, now: at(12, 30)).isEmpty); now.ask([maya, sam], now: at(12, 30), calendar: cal); #expect(now.toTell(friends, now: at(12, 30)).count == 2)
        // A table is for all of them.
        #expect(s.party(for: s.plan!) == 3 && up(ticked: []).party(for: outing()) == 1 && up(ticked: []).party(for: outing(company: "Maya")) == 2 && asked([sam.id: false]).stall.party(for: s.plan!) == 2)
    }
    /// What it says about them: one sentence for all it's the same with. Whoever can't isn't on the sign, and once nobody can there's room for somebody else.
    @Test func thePlanSaysHowItStandsWithEach() {
        func plan(_ said: [Friend.ID: Bool]) -> (says: String, with: String?) { let s = asked(said).stall; return (says(s), s.plan?.company) }
        #expect(plan([:]) == ("Asked Maya and Sam.", "Maya and Sam")); #expect(plan([maya.id: true]) == ("Maya's in. Asked Sam.", "Maya and Sam")); #expect(plan([maya.id: true, sam.id: true]) == ("Maya and Sam are in.", "Maya and Sam"))
        #expect(plan([sam.id: true, maya.id: false]) == ("Sam's in. Maya can't.", "Sam")); #expect(plan([maya.id: false, sam.id: false]) == ("Maya and Sam can't come.", nil))
        // Nobody else is asked while one of them may still come.
        #expect(!asked([maya.id: false]).stall.hasRoom(on: asked([maya.id: false]).stall.plan!, now: at(9)) || asked([maya.id: false]).stall.mates(on: asked([maya.id: false]).stall.plan!).isEmpty)
        var (s, friends) = asked([maya.id: false, sam.id: false]); #expect(s.hasRoom(on: s.plan!, now: at(9))); s.ask([jo], now: at(9), calendar: cal); #expect(says(s) == "Jo doesn't know yet. That goes out once there's a connection." && s.plan?.company == "Jo", "it's about whoever was asked last"); #expect(invited(s.toTell(friends, now: at(9))).map(\.who) == [jo.id])
        // What's kept about the walk is who was there.
        for (said, with) in [([maya.id: true, sam.id: true], "Maya and Sam"), ([maya.id: true, sam.id: false], "Maya"), ([maya.id: false, sam.id: false], nil)] as [([Friend.ID: Bool], String?)] { (s, friends) = asked(said); s.setOff(now: at(12, 30)); s.arrive(now: at(12, 44), calendar: cal); #expect(s.crate.last?.with == with) }
        inSpanish { #expect(says(asked([maya.id: true, sam.id: true]).stall) == "Maya y Sam se apuntan." && says(asked([maya.id: false, sam.id: false]).stall) == "Maya y Sam no pueden.") }
    }
    private func inSpanish(_ check: () -> Void) { Tongue.$pretend.withValue(.spanish, operation: check) }

    // MARK: Off, moved, and gone

    /// Dropping it is asked about once, with everybody's name, and tells each who goes by it. When it's back on, the same ones are asked.
    @Test func callingItOffTellsEachOfThem() {
        var (s, friends) = asked([maya.id: true]); let all = s.counts(on: s.plan!, now: at(9)); #expect(all.map(\.friend) == [maya.id, sam.id]); #expect(words.drops(all) == ("Maya and Sam hear that it's off.", "Drop it, tell Maya and Sam")); #expect(s.toTell(friends, now: at(9)).isEmpty)
        for one in all { s.tellItsOff(one.id) }; s.changeOfPlan(now: at(9)); #expect(Set(s.toTell(friends, now: at(9))) == Set(all.map { .callOff($0.friend, $0.id) }) && s.toTell(friends, now: at(9)).count == 2); #expect(words.together(s.without(now: at(9))) == ["Maya and Sam don't know yet. That goes out once there's a connection."])
        friends.asks = []; s.hear(friends, now: at(9), calendar: cal); #expect(words.together(s.without(now: at(9))) == ["Maya and Sam know it's off."] && s.loose(now: at(9), calendar: cal).isEmpty)
        s.back(now: at(9)); #expect(s.plan?.company == "Maya and Sam" && s.asks(on: s.plan!, friends, now: at(9)) == [maya, sam])
        // Whoever can't has nothing to hear.
        let one = asked([maya.id: false]).stall; #expect(one.counts(on: one.plan!, now: at(9)).map(\.friend) == [sam.id])
    }
    /// Moved by a step that didn't name them, they go by the old time together, and one button tells them all. With one of them told by other means the other still is.
    @Test func whoeverGoesByTheOldTimeIsToldTogether() throws {
        let (s, friends) = asked(); var late = s; late.phase = .going(s.plan!.moved(to: s.plan!.leave + 660, cal)); let loose = late.loose(now: at(9), calendar: cal); #expect(loose.count == 1 && loose[0].all.map(\.friend) == [maya.id, sam.id])
        let said = words.loose(try #require(loose.first), now: at(9)); #expect(said == ("Maya and Sam still think it's at 12:44.", "Tell Maya and Sam it's at 12:55")); #expect(late.toTell(friends, now: at(9)).isEmpty)
        var half = late; half.tell(loose[0].id, now: at(9), calendar: cal); #expect(half.loose(now: at(9), calendar: cal).map { words.loose($0, now: at(9)).button } == ["Tell Sam it's at 12:55"], "a tap tells the one it's for")
        for one in loose[0].all { late.tell(one.id, now: at(9), calendar: cal) }; let out = invited(late.toTell(friends, now: at(9))); #expect(out.map(\.who) == [maya.id, sam.id] && out.allSatisfy { $0.along.meet == at(12, 55) } && out.map(\.along.id) == s.together.map(\.id), "the same two invitations")
        var off = s; off.changeOfPlan(now: at(9)); #expect(off.loose(now: at(9), calendar: cal).map { let (text, button) = words.loose($0, now: at(9)); return "\(text) \(button)" } == ["Maya and Sam still think it's on, at 12:44. Tell Maya and Sam it's off"])
    }
    /// Somebody who isn't a friend any more is off the list. On a suggestion that's up it's said, because their name was on the button a moment ago, and on a plan it's said that the app asks them no more.
    @Test func whoeverIsntAFriendAnyMoreIsntAsked() {
        let without = all([maya, priya, jo]); var s = offered(); s.go(withFriend: true); for who in [maya, sam] { s.tick(who, true) }; s.look(for: .want(dumplings), now: at(9), calendar: cal); s.leave(now: at(9)); s.hear(without, now: at(9), calendar: cal); #expect(s.ticks.map(\.name) == ["Maya"] && s.leftOut.isEmpty)
        s = up(ticked: [maya, sam]); s.hear(without, now: at(9), calendar: cal); #expect(s.asks(on: s.current!, without, now: at(9)) == [maya] && s.leftOut == ["Sam"]); #expect(Words.leftOut(s.leftOut) == "Sam isn't a friend in here any more, so nobody asks them."); #expect(Words.leftOut([]) == nil && Words.leftOut(["Maya", "Sam"]) == "Maya and Sam aren't friends in here any more, so nobody asks them.")
        s.yes(with: without, now: at(9), calendar: cal); #expect(s.plan?.company == "Maya" && s.leftOut.isEmpty); s.ask([maya], now: at(9), calendar: cal); #expect(s.toTell(without, now: at(9)).count == 1)
        // After they were asked, too. The one who's left counts on the plan as before.
        var (plan, friends) = asked([maya.id: true]); friends.people = without.people; plan.hear(friends, now: at(9), calendar: cal); #expect(says(plan) == "Maya's in. You ask Sam yourself, with the sign." && plan.plan?.company == "Maya and Sam"); #expect(plan.toTell(friends, now: at(9)).isEmpty && plan.counts(on: plan.plan!, now: at(9)).map(\.friend) == [maya.id]); let was = plan; plan.hear(friends, now: at(9), calendar: cal); #expect(plan == was)
    }
    /// Another name is the same friend.
    @Test func aNewNameIsEverywhere() {
        let may = Friend(id: maya.id, name: "May", picture: 2); var (s, friends) = asked(); friends.people = [may, sam]; s.hear(friends, now: at(9), calendar: cal); #expect(s.plan?.company == "May and Sam" && says(s) == "Asked May and Sam.")
        var ticked = up(ticked: [maya, sam]); ticked.hear(friends, now: at(9), calendar: cal); #expect(ticked.ticks.map(\.name) == ["May", "Sam"] && words.title(ticked.named(ticked.current!, friends, now: at(9))) == "dumplings with May and Sam")
    }

    // MARK: Names

    @Test func namesGoTogetherAndApart() {
        for names in [["Maya"], ["Maya", "Sam"], ["Maya", "Jo", "Sam"], ["Maya", "Irene"], ["Maya", "Hiroto"], ["Maya", "Hielo"]] { for tongue in [Tongue.english, .spanish] { Tongue.$pretend.withValue(tongue) { #expect(Words.apart(Words.names(names)) == names) } } }
        Tongue.$pretend.withValue(.spanish) { #expect(Words.names(["Maya", "Irene"]) == "Maya e Irene" && Words.names(["Maya", "Hiroto"]) == "Maya e Hiroto" && Words.names(["pan", "hielo"]) == "pan y hielo" && Words.names(["Irene", "Maya"]) == "Irene y Maya") }
        #expect(Words.isAll(["Sam", "Maya"], in: "Maya y Sam") && !Words.isAll(["Maya"], in: "Maya and Sam") && !Words.isAll(["Maya"], in: nil))
        // A sticker for the two of them has both names on it.
        let friends = asked([maya.id: true, sam.id: true]).friends; var s = asked([maya.id: true, sam.id: true]).stall; s.setOff(now: at(12, 30)); s.arrive(now: at(12, 44), calendar: cal); s.hear(friends, now: at(12, 45), calendar: cal); #expect(s.stickers(calendar: cal, degrees: .fahrenheit).contains { $0.label == "ONE FOR ALL" && $0.story == "You, Maya and Sam, at Lucky Fold." })
    }
}
