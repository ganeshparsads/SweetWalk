import Foundation
import Testing
@testable import SweetWalkCore

/// A walk with a friend who has the app: who a yes asks along, what they hear, and what comes back. `AskingTests` has the letters and the bells in between.
@Suite struct WalkTogetherTests {
    private let maya = Friend(id: "a1", name: "Maya", picture: 2), jo = Friend(id: "c3", name: "Jo", picture: 4), words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private func all(_ people: Friend...) -> Friends { var all = Friends(); all.people = people; return all }
    /// Somebody's board with this walk up. It leaves at 12:30 and is there at 12:44.
    private static func up(_ o: Outing, beside: [Outing] = []) -> Stall { var s = offered(); s.phase = .offer(o); s.alternatives = beside; return s }
    private func up(_ o: Outing, beside: [Outing] = []) -> Stall { Self.up(o, beside: beside) }
    /// And one they've said yes to and asked Maya along to, who has heard it.
    private func asked(_ o: Outing = outing(company: "Maya"), isIn: Bool? = nil) -> (stall: Stall, friends: Friends) {
        var s = up(o), friends = all(maya, jo); s.yes(now: at(9), calendar: cal); s.ask(maya, now: at(9), calendar: cal); friends.asks = [Invite(friend: maya.id, along: s.plan!.along(s.together[0].id, cal), isIn: isIn, hasRung: true)]; s.hear(friends, now: at(9), calendar: cal); return (s, friends)
    }
    private func says(_ s: Stall) -> String? { (s.plan ?? s.current).flatMap(s.mate).map(words.together) }

    // MARK: Who's asked, and by which tap

    @Test func theYesNamesBothThingsItDoes() {
        let friends = all(maya, jo); var soon = outing(company: "Maya"); soon.isNow = true
        for o in [outing(company: "Maya"), outing("maya", kind: .person), outing("dumplings with Maya")] { #expect(up(o).asks(on: o, friends, now: at(9)) == [maya]); #expect(words.yes(o, asking: [maya]) == "I'm in, ask Maya") }
        #expect(up(soon).asks(on: soon, friends, now: at(9)) == [maya]); #expect(words.yes(soon, asking: [maya]) == "Let's go, ask Maya")
        // Somebody who isn't in here, nobody at all, and anybody: then a yes is only a yes, and there's room for whoever they pick.
        for o in [outing(company: "Grandma"), outing(), outing(company: "a friend")] { let s = up(o); #expect(s.asks(on: o, friends, now: at(9)).isEmpty && s.hasRoom(on: o, now: at(9))) }
        #expect(up(soon).asks(on: soon, nil, now: at(9)).isEmpty, "a copy of the app without friends"); var practice = up(soon); practice.isPractice = true; #expect(practice.asks(on: soon, friends, now: at(9)).isEmpty && !practice.hasRoom(on: soon, now: at(9)))
        Tongue.$pretend.withValue(.spanish) { #expect(words.yes(outing(), asking: [maya]) == "Me apunto, invita a Maya"); #expect(words.yes(soon, asking: [maya]) == "Vamos, invita a Maya") }
    }
    /// Everything else anybody can tap, in any order, before somebody was asked and after it. What would go out is counted, and it's nothing.
    @Test func noOtherStepTellsAnybodyAnything() {
        let lead = outing(company: "Maya"), other = outing("bread", minutes: 10, leave: at(13), company: "Maya"), friends = all(maya, jo), wet = clear(hours: 156) { $0.rainPct = $0.start < at(20) ? 90 : 0 }
        let steps: [(name: String, does: (inout Stall) -> Void)] = [
            ("yes", { $0.yes(now: at(9), calendar: cal) }), ("the other one", { $0.prefer(other) }), ("no", { $0.no(.tooFar, now: at(9), calendar: cal) }), ("not today", { $0.no(nil, now: at(9), calendar: cal) }), ("better", { $0.better(.tooFar, now: at(9), calendar: cal) }),
            ("change of plan", { $0.changeOfPlan(now: at(9)) }), ("back", { $0.back(now: at(9)) }), ("something else", { $0.look(for: .want(bread), now: at(9), calendar: cal) }), ("found", { var r = SplitMix(1); $0.found(.success([lead, other]), now: at(9), calendar: cal, using: &r) }),
            ("away", { $0.leave(now: at(9)) }), ("rain", { var r = SplitMix(1); $0.check(wet, asked: at(9), busy: [], at: Dot(40.7, -74), now: at(9), calendar: cal, using: &r) }), ("a good day", { s in if let row = s.goodDays.first { s.take(row, now: at(9)) } }), ("go anyway", { $0.goAnyway(now: at(9), calendar: cal) }),
            ("let's go", { $0.setOff(now: at(12, 30)) }), ("there", { $0.arrive(now: at(12, 44), calendar: cal) }), ("sweet", { $0.say(.sweet, now: at(12, 45), calendar: cal) }), ("opened again", { $0.wake(now: at(9), calendar: cal) }), ("another language", { $0.speak(.spanish) }), ("picked", { s in s.bring(jo, on: s.current?.id ?? lead.id) }),
        ]
        var random = SplitMix(7), told = 0
        for _ in 0..<400 {
            var s = up(lead, beside: [other]), after = asked(lead), walked: [String] = []
            for _ in 0..<8 { let step = steps.randomElement(using: &random)!; walked.append(step.name); step.does(&s); #expect(s.toTell(friends, now: at(9)) == [], "\(walked)"); step.does(&after.stall); #expect(after.stall.toTell(after.friends, now: at(9)) == [], "asked, and then \(walked)"); s.hear(friends, now: at(9), calendar: cal); after.stall.hear(after.friends, now: at(9), calendar: cal) }
            // Only that tap does, wherever they've got to.
            if s.plan != nil, s.hasRoom(on: s.plan!, now: at(9)) { s.ask(maya, now: at(9), calendar: cal); #expect(s.toTell(friends, now: at(9)).count == 1); told += 1 }
        }
        #expect(told > 20)
    }
    /// Picking somebody for what's up tells nobody. It puts their name on the sign and on the button.
    @Test func whoeverIsPickedIsAskedByTheYes() {
        let o = outing(), other = outing("bread", minutes: 10, leave: at(13)), friends = all(maya, jo); var s = up(o, beside: [other]); s.bring(jo, on: o.id); #expect(s.toTell(friends, now: at(9)).isEmpty && s.current?.company == "Jo" && s.asks(on: s.current!, friends, now: at(9)) == [jo]); #expect(says(s) == "Jo hasn't been asked yet.")
        s.bring(maya, on: o.id); #expect(s.together.map(\.friend) == [maya.id] && s.current?.company == "Maya"); s.hear(friends, now: at(9), calendar: cal); s.yes(now: at(9), calendar: cal); #expect(s.toTell(friends, now: at(9)).isEmpty)
        s.ask(maya, now: at(9), calendar: cal); #expect(s.together.count == 1); #expect(s.toTell(friends, now: at(9)) == [.askAlong(maya.id, Along(id: s.together[0].id, what: "dumplings", place: "Lucky Fold", at: Dot(40.71, -74), meet: at(12, 44), zone: "America/New_York"))])
        // "A friend" becomes the one they picked, and somebody who's in the words already isn't in there twice.
        for (o, title) in [(outing("a friend", kind: .person), "Maya"), (outing("coffee with Maya"), "coffee with Maya"), (outing("coffee with my sister"), "coffee with Maya"), (outing("fish with chili"), "fish with chili with Maya"), (outing(company: "a friend"), "dumplings with Maya")] { var s = up(o); s.bring(maya, on: o.id); #expect(words.title(s.current!) == title) }
    }

    /// On the way there it isn't too late either. It is once they'd have to be there, and then nobody is offered and no tap says anything.
    @Test func untilItsTimeToBeThereSomebodyCanStillBeAsked() {
        let friends = all(maya, jo); var plan = up(outing(company: "Maya")); plan.yes(now: at(9), calendar: cal); var walk = plan; walk.setOff(now: at(12, 30))
        for s in [plan, walk] {
            let o = s.current!; #expect(s.asks(on: o, friends, now: at(12, 43)) == [maya]); #expect(s.asks(on: o, friends, now: at(12, 44)).isEmpty && !s.hasRoom(on: o, now: at(12, 44)))
            var soon = s, late = s; soon.ask(maya, now: at(12, 43), calendar: cal); #expect(soon.toTell(friends, now: at(12, 43)).count == 1); late.ask(maya, now: at(12, 44), calendar: cal); #expect(late.together.isEmpty)
        }
    }

    // MARK: Names

    @Test func aNameThatsAFriendsMeansThatFriend() {
        let lin = Friend(id: "e5", name: "Zoë Lin", picture: 1), al = Friend(id: "f6", name: "Al", picture: 1), friends = all(maya, jo, lin, al)
        for (said, who) in [("maya", maya), ("Maya", maya), ("with Maya", maya), ("con Maya", maya), ("my friend Maya", maya), ("coffee with Maya in the park", maya), (" MAYA ", maya), ("zoe", lin), ("Zoë Lin", lin), ("zoe lin", lin), ("Al", al), ("mi amiga Maya", maya), ("Maya and my sister", maya)] { #expect(friends.meant(by: said) == .one(who), "\(said)") }
        // Somebody else, or nobody. A longer name than the friend goes by could be another person's.
        for said in ["Grandma", "Maya Lopez", "Ma", "Mayara", "Lin", "dumplings", "the water", "my sister", "with chili", "", "Joanna"] { #expect(friends.meant(by: said) == .nobody, "\(said)") }; #expect(friends.meant(by: nil) == .nobody)
        for said in ["a friend", "with a friend", "friends", "un amigo", "alguien", "a group"] { #expect(friends.meant(by: said) == .some(friends.people), "\(said)") }; #expect(all().meant(by: "a friend") == .nobody); #expect(all(maya).meant(by: "a friend") == .some([maya]), "also when there's only one")
        #expect(friends.meant(by: "Maya and Jo") == .some([maya, jo]))
    }
    @Test func twoOfTheSameNameAreAskedAbout() {
        let other = Friend(id: "b2", name: "maya", picture: 5), lin = Friend(id: "e5", name: "Maya Lin", picture: 1), friends = all(maya, other, jo, lin), o = outing(company: "Maya"); var s = up(o)
        #expect(s.meant(on: o, friends) == .some([maya, other, lin])); #expect(s.asks(on: o, friends, now: at(9)).isEmpty); s.bring(other, on: o.id); #expect(s.asks(on: s.current!, friends, now: at(9)) == [other])
        s.yes(now: at(9), calendar: cal); s.ask(other, now: at(9), calendar: cal); #expect(s.toTell(friends, now: at(9)).count == 1); #expect(s.together.map(\.friend) == [other.id])
    }

    // MARK: What they're told

    /// Two people who set out from different places and at different times, and are there at the same one. What goes out about it is the same to the letter.
    @Test func nothingSaysWhereAnybodySetsOutFrom() throws {
        let near = outing(minutes: 4, leave: at(12, 40)), far = outing(minutes: 24, leave: at(12, 20)); #expect(near.along("AAAAAAAAAAAAAAAAAAAAAA", cal) == far.along("AAAAAAAAAAAAAAAAAAAAAA", cal))
        var late = far; late.leave += 31; #expect(late.along("A", cal).meet == at(12, 45), "whole minutes, because seconds would only say when somebody tapped")
        let sent = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(outing("coffee with my sister Rosa", company: "Jo").along("AAAAAAAAAAAAAAAAAAAAAA", cal))) as? [String: Any]); #expect(Set(sent.keys) == ["id", "for", "place", "at", "meet", "zone"]); #expect(sent["for"] as? String == "coffee", "who else is there is nobody's business"); #expect(outing("Maya", kind: .person).along("A", cal).what == nil)
    }
    @Test func thePlanSaysHowFarItHasGot() {
        for (isIn, isWithThem, text) in [(nil, true, "Asked Maya."), (true, true, "Maya's in."), (false, false, "Maya can't.")] as [(Bool?, Bool, String)] { let s = asked(isIn: isIn).stall; #expect(says(s) == text); #expect((s.plan?.company == "Maya") == isWithThem, "whoever can't isn't on the sign any more") }
        // Not before it's there. And without a bell nobody says that they were told.
        var not = up(outing(company: "Maya")); not.yes(now: at(9), calendar: cal); not.ask(maya, now: at(9), calendar: cal); not.hear(all(maya, jo), now: at(9), calendar: cal); #expect(says(not) == "Maya doesn't know yet. That goes out once there's a connection."); #expect(not.toTell(all(maya, jo), now: at(9)).count == 1)
        var (s, friends) = asked()
        friends.asks = friends.asks.map { Invite(friend: $0.friend, along: $0.along) }; s.hear(friends, now: at(9), calendar: cal); #expect(says(s) == "Maya sees it when they open the app.")
        // Whoever can't after all can again, and goes by another name now.
        friends.asks = friends.asks.map { Invite(friend: $0.friend, along: $0.along, isIn: false) }; s.hear(friends, now: at(9), calendar: cal); friends.asks = friends.asks.map { Invite(friend: $0.friend, along: $0.along, isIn: true) }; friends.people[0].name = "May"; s.hear(friends, now: at(9), calendar: cal); #expect(says(s) == "May's in." && s.plan?.company == "May")
        // Somebody who's no friend any more is only a name again.
        friends.people.removeFirst(); s.hear(friends, now: at(9), calendar: cal); #expect(s.together.isEmpty && s.plan?.company == "May")
    }
    /// Then it was a walk alone, and nothing says that they came.
    @Test func whoeverCouldntComeIsntInTheWalkAfterwards() {
        for (o, isIn, with, what) in [(outing(company: "Maya"), false, nil, "dumplings"), (outing(company: "Maya"), true, "Maya", "dumplings"), (outing("Maya", kind: .person), false, nil, "Lucky Fold"), (outing("Maya", kind: .person), true, "Maya", "Maya")] as [(Outing, Bool, String?, String)] {
            var (s, friends) = asked(o, isIn: isIn); s.setOff(now: at(12, 30)); s.hear(friends, now: at(12, 31), calendar: cal); s.arrive(now: at(12, 44), calendar: cal); #expect(s.crate.last?.with == with && s.crate.last?.words == what); friends.asks = []; s.hear(friends, now: at(12, 50), calendar: cal); #expect(s.toTell(friends, now: at(12, 50)).isEmpty)
        }
    }
    /// One can't, so another one is asked, and only one of them is ever on the sign.
    @Test func whenOneCantAnotherOneIsAsked() {
        var (s, friends) = asked(isIn: true); #expect(!s.hasRoom(on: s.plan!, now: at(9))); s.ask(jo, now: at(9), calendar: cal); #expect(s.together.count == 1, "there's somebody in it already"); (s, friends) = asked(isIn: false); #expect(s.hasRoom(on: s.plan!, now: at(9)) && s.asks(on: s.plan!, friends, now: at(9)).isEmpty, "and they aren't asked the same again")
        s.ask(jo, now: at(9), calendar: cal); #expect(s.toTell(friends, now: at(9)).map { if case .askAlong(let id, _) = $0 { id } else { "" } } == [jo.id]); s.hear(friends, now: at(9), calendar: cal); #expect(s.plan?.company == "Jo" && says(s)?.hasPrefix("Jo ") == true)
    }

    // MARK: Moved, and called off

    private func moved(_ s: Stall, by minutes: Double) -> Stall { var s = s, o = s.plan!; o.leave += minutes * 60; s.phase = .going(o); return s }
    @Test func aStepThatDidntNameThemLeavesSomethingToTell() {
        let (s, friends) = asked(isIn: true); func loose(_ s: Stall, _ now: Date = at(9)) -> [String] { s.loose(now: now, calendar: cal).map { let (text, button) = words.loose($0, now: now); return "\(text) [\(button)]" } }
        #expect(loose(s).isEmpty); #expect(loose(moved(s, by: 10)).isEmpty, "ten minutes only change the plan"); var late = moved(s, by: 11); #expect(loose(late) == ["Maya still thinks it's at 12:44. [Tell Maya it's at 12:55]"]); #expect(late.toTell(friends, now: at(9)).isEmpty)
        // One tap, and it's another time for the same thing.
        let id = late.together[0].id; late.tell(id, now: at(9), calendar: cal); #expect(loose(late).isEmpty && late.together[0].id == id); guard case .askAlong(maya.id, let along)? = late.toTell(friends, now: at(9)).first else { Issue.record("she isn't told"); return }; #expect(along.meet == at(12, 55))
        // Dropped, and then back: what was called off is over for her, so it's another one.
        var off = s; off.changeOfPlan(now: at(9)); #expect(loose(off) == ["Maya still thinks it's on, at 12:44. [Tell Maya it's off]"]); off.tell(id, now: at(9), calendar: cal); #expect(off.toTell(friends, now: at(9)) == [.callOff(maya.id, id)] && loose(off).isEmpty); #expect(words.together(off.without(now: at(9))) == ["Maya doesn't know yet. That goes out once there's a connection."])
        var none = friends; none.asks = []; off.hear(none, now: at(9), calendar: cal); #expect(off.toTell(none, now: at(9)).isEmpty); #expect(words.together(off.without(now: at(9))) == ["Maya knows it's off."] && off.without(now: at(12, 44)).isEmpty && s.without(now: at(9)).isEmpty)
        off.back(now: at(9)); #expect(off.plan != nil && loose(off).isEmpty && off.asks(on: off.plan!, none, now: at(9)) == [maya]); off.ask(maya, now: at(9), calendar: cal); #expect(off.together.last?.id != id); #expect(off.toTell(none, now: at(9)).count == 1)
        // The same by one tap that says so, before the plan is gone.
        var one = s; one.tellItsOff(id); one.changeOfPlan(now: at(9)); #expect(one.toTell(friends, now: at(9)) == [.callOff(maya.id, id)] && loose(one).isEmpty)
        // Somewhere else at the same time.
        var there = s, o = s.plan!; o.spot = Spot(name: "Crumb & Sons", latitude: 40.72, longitude: -74, minutes: 14); there.phase = .going(o); #expect(loose(there) == ["Maya still thinks it's at Lucky Fold. [Tell Maya it's at Crumb & Sons]"])
        // While they choose the next one nothing is settled. And whoever can't doesn't have to hear any of it.
        var choosing = s; choosing.changeOfPlan(now: at(9)); choosing.look(for: .want(bread), now: at(9), calendar: cal); #expect(loose(choosing).isEmpty); choosing.leave(now: at(9)); #expect(loose(choosing).count == 1); var beside = s; beside.look(for: .want(bread), now: at(9), calendar: cal); beside.leave(now: at(9)); #expect(loose(beside).isEmpty && beside.plan?.id == s.plan?.id, "looking for something else leaves the walk with her what it is"); var cant = asked(isIn: false).stall; cant.changeOfPlan(now: at(9)); #expect(loose(cant).isEmpty)
        // After the time to meet there's nothing left to say about it.
        #expect(loose(moved(s, by: 11), at(12, 44)).isEmpty); var gone = s; gone.changeOfPlan(now: at(9)); #expect(loose(gone, at(12, 43)).count == 1 && loose(gone, at(12, 44)).isEmpty); #expect(late.toTell(friends, now: at(12, 55)).isEmpty); gone.hear(friends, now: at(12, 44), calendar: cal); #expect(gone.together.isEmpty)
        // Off sooner than the plan said, they still meet when they said they would. And whoever's been there has nothing to tell.
        var out = s; out.setOff(now: at(12, 10)); #expect(loose(out, at(12, 11)).isEmpty); out.arrive(now: at(12, 24), calendar: cal); out.say(.sweet, now: at(12, 25), calendar: cal); #expect(loose(out, at(12, 26)).isEmpty)
    }
    /// The next plan with the same friend takes the place of the one before, for them as well.
    @Test func anotherPlanWithThemIsTheSameOneMoved() {
        var (s, friends) = asked(isIn: true); let id = s.together[0].id; s.phase = .offer(outing("bread", leave: at(15), company: "Maya")); s.yes(now: at(9), calendar: cal); #expect(s.asks(on: s.plan!, friends, now: at(9)) == [maya]); s.ask(maya, now: at(9), calendar: cal); #expect(s.together.count == 1 && s.together[0].id == id); friends.asks = []
        guard case .askAlong(_, let along)? = s.toTell(friends, now: at(9)).first else { Issue.record("nobody's asked"); return }; #expect(along.id == id && along.what == "bread" && along.meet == at(15, 14))
        // Before a plan is dropped that somebody goes by, the board says that they'll hear it.
        let one = s.counts(on: s.plan!, now: at(9)); #expect(words.drops(one) == ("Maya hears that it's off.", "Drop it, tell Maya")); #expect(s.counts(on: s.plan!, now: at(15, 14)).isEmpty); let cant = asked(isIn: false).stall; #expect(cant.counts(on: cant.plan!, now: at(9)).isEmpty); let alone = up(outing(company: "Maya")); #expect(alone.counts(on: alone.current!, now: at(9)).isEmpty)
    }

    // MARK: One of theirs

    private func invited(_ along: Along = lunch(at(12, 45, day: 12)), isIn: Bool? = nil) -> Friends { var friends = all(maya, jo); friends.asksYou = [Invite(friend: maya.id, along: along, isIn: isIn)]; return friends }
    private func there(_ along: Along, _ minutes: Int, _ way: Way = .foot) -> Spot { Spot(name: along.place!, latitude: along.at.latitude, longitude: along.at.longitude, minutes: minutes, way: way) }
    @Test func itBecomesTheirOwnPlanWithTheirOwnWay() {
        let friends = invited(), one = friends.asksYou[0]; var s = offered(); #expect(s.questions(friends, now: at(11)) == [one]); #expect(words.asks(one, of: maya, hasMoved: false, now: at(11)) == "Maya asks you along: Dumplings at Lucky Fold, today at 12:45."); #expect(words.wayThere(one.along, of: maya, at: there(one.along, 25), now: at(11)) == "It's 25 minutes on foot for you. Leave at 12:20 and you're there together.")
        let isOn = s.join(one, of: maya, at: there(one.along, 25), now: at(11), calendar: cal); #expect(isOn); let o = s.plan!; #expect(o.leave == at(12, 20) && o.arrive == at(12, 45) && o.company == "Maya" && o.want.kind == .food && words.title(o) == "dumplings with Maya"); #expect(s.questions(friends, now: at(11)).isEmpty && s.toTell(friends, now: at(11)) == [.reply(maya.id, .init(true, to: one.along))])
        #expect(s.asks(on: o, friends, now: at(9)).isEmpty && !s.hasRoom(on: o, now: at(9)), "they asked, so nobody asks them back"); #expect(says(s)?.hasPrefix("Maya doesn't know yet") == true); s.hear(invited(isIn: true), now: at(11), calendar: cal); #expect(says(s) == "Maya knows you're in." && s.toTell(invited(isIn: true), now: at(11)).isEmpty)
        // It's the friend's time, so no other one is offered when something comes in the way. Theirs is only to keep or to drop.
        var r = SplitMix(1); s.check(clear(hours: 156) { $0.rainPct = $0.start < at(20) ? 90 : 0 }, asked: at(11), busy: [], at: Dot(40.7, -74), now: at(11), calendar: cal, using: &r); #expect(s.hasTurned && s.goodDays.isEmpty)
        // Too late to be there on time, and then it says so. It leaves right away.
        var late = offered(); #expect(words.wayThere(one.along, of: maya, at: there(one.along, 25), now: at(12, 35)) == "It's 25 minutes on foot for you, so you'd be there at 1:00. Maya is there at 12:45."); late.join(one, of: maya, at: there(one.along, 25), now: at(12, 35), calendar: cal); #expect(late.plan?.leave == at(12, 35))
        // With nothing said about what for, it's about them.
        var just = offered(); let walk = Invite(friend: maya.id, along: lunch(at(12, 45, day: 12), what: nil)); just.join(walk, of: maya, at: there(walk.along, 10), now: at(11), calendar: cal); #expect(just.plan?.want.kind == .person && just.plan?.friend == "Maya" && just.plan?.company == nil)
    }
    @Test func itsAtOneTimeWithNoOtherPlanAndNoWalk() {
        // Whatever was up is gone, and there's no step back to it.
        let asks = invited().asksYou[0]; var better = up(outing()); better.better(.tooFar, now: at(9), calendar: cal); #expect(better.canGoBack); better.join(asks, of: maya, at: there(asks.along, 25), now: at(9), calendar: cal); #expect(better.plan?.company == "Maya" && !better.canGoBack && better.others.isEmpty)
        let one = invited().asksYou[0]; var s = up(outing()); s.yes(now: at(9), calendar: cal); let had = s.plan!.id, mute = s.join(one, of: maya, at: there(one.along, 25), now: at(9), calendar: cal); #expect(!mute && s.plan?.id == had, "nobody's at two at once"); let isOn = s.join(one, of: maya, at: there(one.along, 25), insteadOf: [had], now: at(9), calendar: cal); #expect(isOn && s.plan?.company == "Maya" && s.plans.count == 1)
        for phase in [Stall.Phase.walking(outing(), since: at(12, 30)), .paid(outing())] { var out = offered(); out.phase = phase; #expect(!out.mayJoin); let isOn = out.join(one, of: maya, at: there(one.along, 25), now: at(12, 31), calendar: cal); #expect(!isOn && out.phase == phase && out.together.isEmpty) }
        // Somebody who's out says yes all the same, and it waits there until they make it a plan.
        let walking = Stall.Phase.walking(outing(), since: at(12)); var out = offered(); out.phase = walking; out.reply(.init(true, to: one.along), to: maya.id, "Maya", now: at(12)); #expect(out.toTell(invited(), now: at(12)).count == 1 && out.phase == walking); out.hear(invited(isIn: true), now: at(12), calendar: cal); #expect(out.coming(invited(isIn: true), now: at(12)).map(\.id) == [one.id]); #expect(out.loose(now: at(12), calendar: cal).isEmpty)
        for over in [lunch(at(10, day: 12)), { var off = one.along; off.isOff = true; return off }()] { var s = offered(); let isOn = s.join(Invite(friend: maya.id, along: over), of: maya, at: there(over, 5), now: at(11), calendar: cal); #expect(!isOn) }
    }
    /// The board says so and leaves it to them. After their yes nobody brings it up again, and something new is still news.
    @Test func somethingElseTheyHaveOnIsSaidAndNotHidden() {
        let one = invited().asksYou[0], spot = there(one.along, 25), busy = [DateInterval(start: at(13), end: at(14))]; var s = offered(); #expect(s.trip(one, of: maya, at: spot, busy: busy, now: at(11), calendar: cal).flatMap(words.alsoOn) == "You have something else at 1:00.")
        for free in [[], [DateInterval(start: at(11), end: at(12, 20))], [DateInterval(start: at(18), end: at(19))]] { let trip = s.trip(one, of: maya, at: spot, busy: free, now: at(11), calendar: cal); #expect(trip != nil && words.alsoOn(trip!) == nil) }
        s.join(one, of: maya, at: spot, busy: busy, now: at(11), calendar: cal); #expect(s.clash(in: busy) == nil); #expect(s.clash(in: busy + [DateInterval(start: at(12, 30), end: at(13))])?.start == at(12, 30))
        // Its own event is in the calendar by now, and that isn't something else, wherever it moves.
        let entry = words.entry(s.plan!, nil); s.putIn(entry); let own = DateInterval(start: entry.from, end: entry.to), later = invited(lunch(at(13, 5, day: 12))).asksYou[0]; #expect(s.trip(later, of: maya, at: spot, busy: [own], now: at(11), calendar: cal).map(words.alsoOn) == .some(nil))
        // What was arranged for the old time doesn't come along to the new one.
        var shop = spot; shop.site = "luckyfold.example"; var fed = s; fed.phase = .going({ var o = fed.plan!; o.told = [Told(page: Page(siteOf: shop)!, said: true)]; return o }()); #expect(s.trip(later, of: maya, at: spot, now: at(11), calendar: cal)?.id == s.plan?.id); #expect(fed.trip(later, of: maya, at: spot, now: at(11), calendar: cal)?.id != fed.plan?.id)
    }
    @Test func theirsMovesByLittleAloneAndByMuchWithAQuestion() {
        let one = invited().asksYou[0]; var s = offered(); s.join(one, of: maya, at: there(one.along, 25), now: at(11), calendar: cal); let id = s.plan!.id; s.hear(invited(isIn: true), now: at(11), calendar: cal)
        s.hear(invited(lunch(at(12, 52, day: 12)), isIn: true), now: at(11), calendar: cal); #expect(s.plan?.leave == at(12, 27) && s.plan?.arrive == at(12, 52)); #expect(says(s) == "Maya knows you're in."); s.hear(invited(lunch(at(12, 52, day: 12)), isIn: true), now: at(11), calendar: cal); #expect(s.plan?.leave == at(12, 27), "once")
        // By more than that nothing moves by itself. The board asks, and the plan stays where it was until they've said something.
        let far = invited(lunch(at(14, day: 12))); s.hear(far, now: at(11), calendar: cal); #expect(s.plan?.leave == at(12, 27)); #expect(says(s) == "Maya moved it."); #expect(s.questions(far, now: at(11)).count == 1); #expect(words.asks(far.asksYou[0], of: maya, hasMoved: true, now: at(11)) == "Maya moved it: Dumplings at Lucky Fold, today at 2:00.")
        var yes = s; yes.join(far.asksYou[0], of: maya, at: there(one.along, 25), now: at(11), calendar: cal); #expect(yes.plan?.id == id && yes.plan?.leave == at(13, 35), "still the same walk"); #expect(yes.toTell(far, now: at(11)) == [.reply(maya.id, .init(true, to: far.asksYou[0].along))])
        // Can't at that time, so there's no walk either. That goes for whoever is in and finds it too far to walk by now.
        for isIn in [false, true] {
            var no = s; no.reply(.init(isIn, to: far.asksYou[0].along), to: maya.id, "Maya", now: at(11)); #expect(no.plan == nil && no.isCalledOff && no.questions(far, now: at(11)).isEmpty); #expect(no.toTell(far, now: at(11)) == [.reply(maya.id, .init(isIn, to: far.asksYou[0].along))])
            let heard = invited(far.asksYou[0].along, isIn: isIn); no.hear(heard, now: at(11), calendar: cal); #expect(no.toTell(heard, now: at(11)).isEmpty && no.loose(now: at(11), calendar: cal).isEmpty); #expect(no.coming(heard, now: at(11)).isEmpty == !isIn); #expect(words.together(no.without(now: at(11))) == (isIn ? [] : ["Maya knows you can't."]))
        }
        // Something's been arranged for it, and nobody lets go of that without having read so. It stays, and says how it is.
        var shop = there(one.along, 25); shop.site = "luckyfold.example"; var fed = s, o = s.plan!; o.told = [Told(page: Page(siteOf: shop)!, said: true)]; fed.phase = .going(o); fed.reply(.init(false, to: far.asksYou[0].along), to: maya.id, "Maya", now: at(11)); fed.hear(invited(far.asksYou[0].along, isIn: false), now: at(11), calendar: cal); #expect(fed.plan?.id == id && says(fed) == "Maya knows you can't.")
    }
    @Test func theirsIsCalledOffAndThePlanSaysSo() {
        let one = invited().asksYou[0]; var s = offered(); s.join(one, of: maya, at: there(one.along, 25), now: at(11), calendar: cal); var gone = one.along; gone.isOff = true; let off = invited(gone, isIn: true); s.hear(off, now: at(11), calendar: cal); #expect(says(s) == "Maya called it off." && s.plan != nil, "whether they go all the same is up to them"); #expect(s.toTell(off, now: at(11)).isEmpty && s.questions(off, now: at(11)).isEmpty && s.counts(on: s.plan!, now: at(11)).isEmpty); s.changeOfPlan(now: at(11)); #expect(s.loose(now: at(11), calendar: cal).isEmpty)
        // Dropped by them, while Maya counts on it.
        var mine = offered(); mine.join(one, of: maya, at: there(one.along, 25), now: at(11), calendar: cal); mine.hear(invited(isIn: true), now: at(11), calendar: cal); #expect(words.drops(mine.counts(on: mine.plan!, now: at(11))) == ("Maya hears that you can't.", "Drop it, tell Maya")); mine.changeOfPlan(now: at(11)); let loose = mine.loose(now: at(11), calendar: cal); #expect(loose.map { words.loose($0, now: at(11)).text } == ["Maya still thinks you're coming at 12:45."] && loose.map { words.loose($0, now: at(11)).button } == ["Tell Maya you can't"])
        mine.tell(one.id, now: at(11), calendar: cal); #expect(mine.toTell(invited(isIn: true), now: at(11)) == [.reply(maya.id, .init(false, to: one.along))]); mine.hear(invited(isIn: false), now: at(11), calendar: cal); #expect(mine.loose(now: at(11), calendar: cal).isEmpty)
        // They change their mind once more, and she hears that by a tap of its own, too.
        mine.back(now: at(11)); let back = mine.loose(now: at(11), calendar: cal); #expect(back.map { words.loose($0, now: at(11)).text } == ["Maya thinks you can't come."] && back.map { words.loose($0, now: at(11)).button } == ["Tell Maya you're in"]); #expect(mine.toTell(invited(isIn: false), now: at(11)).isEmpty); mine.tell(one.id, now: at(11), calendar: cal); #expect(mine.toTell(invited(isIn: false), now: at(11)) == [.reply(maya.id, .init(true, to: one.along))])
        // It isn't in the letter any more, and nobody knows why. So nothing is claimed, and nothing changes.
        var left = offered(); left.join(one, of: maya, at: there(one.along, 25), now: at(11), calendar: cal); left.hear(invited(isIn: true), now: at(11), calendar: cal); let before = left; left.hear(all(maya, jo), now: at(11), calendar: cal); #expect(left == before)
    }
    @Test func tooFarToWalkIsSaidWithTheDistance() {
        #expect(Reach.ways(to: 1200, paying: .foot) == [.foot]); #expect(Reach.ways(to: 6000, paying: .foot).isEmpty); #expect(Reach.ways(to: 6000, paying: .either) == [.bike]); #expect(Reach.ways(to: 1200, paying: .either) == [.foot, .bike]); #expect(Reach.ways(to: 60_000, paying: .bike).isEmpty)
        #expect(words.tooFar(6400, inMiles: true) == "That's about 4 miles from you, too far to walk."); #expect(words.tooFar(6400, inMiles: false) == "That's about 6 kilometers from you, too far to walk."); #expect(words.tooFar(2600, inMiles: true) == "That's about 2 miles from you, too far to walk."); #expect(words.tooFar(3_940_000, paying: .either, inMiles: true) == "That's about 2400 miles from you, too far to walk or ride."); #expect(words.tooFar(nil) == "We don't know where you are, so we can't say how far that is.")
        // They're in all the same. It's no plan here, so it's there by itself, with a way to say that they can't after all.
        let one = invited().asksYou[0]; var s = offered(); s.reply(.init(true, to: one.along), to: maya.id, "Maya", now: at(11)); #expect(s.toTell(invited(), now: at(11)) == [.reply(maya.id, .init(true, to: one.along))] && s.plan == nil); let yes = invited(isIn: true); s.hear(yes, now: at(11), calendar: cal); #expect(s.coming(yes, now: at(11)).count == 1 && s.questions(yes, now: at(11)).isEmpty); s.reply(.init(false, to: one.along), to: maya.id, "Maya", now: at(11)); #expect(s.coming(yes, now: at(11)).isEmpty && s.toTell(yes, now: at(11)) == [.reply(maya.id, .init(false, to: one.along))]); #expect(s.coming(yes, now: at(12, 45)).isEmpty)
    }
    /// Somebody with a phone and a tablet has the same friends on both, and a plan on one of them. What they say on the other one is newer, and the two never correct each other in front of a friend.
    @Test func whatTheirOtherDeviceHasSaidCounts() {
        var (s, friends) = asked(isIn: true); let id = s.together[0].id, was = friends.asks[0].along, later = Along(id: id, what: was.what, place: was.place, at: was.at, meet: at(15), zone: was.zone); friends.asks = [Invite(friend: maya.id, along: later, hasRung: true)]; s.hear(friends, now: at(9), calendar: cal)
        #expect(s.toTell(friends, now: at(9)).isEmpty); #expect(s.loose(now: at(9), calendar: cal).map { words.loose($0, now: at(9)).button } == ["Tell Maya it's at 12:44"]); friends.asks = []; s.hear(friends, now: at(9), calendar: cal); #expect(s.toTell(friends, now: at(9)).isEmpty && s.asks(on: s.plan!, friends, now: at(9)) == [maya], "called off there, so they can be asked once more")
        let one = invited().asksYou[0]; var mine = offered(); mine.join(one, of: maya, at: there(one.along, 25), now: at(11), calendar: cal); mine.hear(invited(isIn: true), now: at(11), calendar: cal); mine.hear(invited(isIn: false), now: at(11), calendar: cal); #expect(mine.toTell(invited(isIn: false), now: at(11)).isEmpty); #expect(mine.loose(now: at(11), calendar: cal).map { words.loose($0, now: at(11)).button } == ["Tell Maya you're in"])
        // In at the new time, there: then the walk here is at that time, too.
        var moved = offered(); moved.join(one, of: maya, at: there(one.along, 25), now: at(11), calendar: cal); moved.hear(invited(isIn: true), now: at(11), calendar: cal); moved.hear(invited(lunch(at(14, day: 12)), isIn: true), now: at(11), calendar: cal); #expect(moved.plan?.arrive == at(14) && says(moved) == "Maya knows you're in.")
        // What was said here and hasn't got there yet is newer than that.
        var new = offered(); new.reply(.init(false, to: one.along), to: maya.id, "Maya", now: at(11)); new.hear(invited(isIn: true), now: at(11), calendar: cal); #expect(new.toTell(invited(isIn: true), now: at(11)) == [.reply(maya.id, .init(false, to: one.along))])
    }
    /// While iOS shows nothing of theirs the friends' page says what it would be good for, or where the question will be then. After that there's nothing to say.
    @Test func theFriendsPageSaysWhatNotificationsAreFor() {
        let unasked = words.needs(friends: .unasked), no = words.needs(friends: .no); #expect(unasked?.text == "When a friend asks you along, your phone can say so." && unasked?.button == .notices)
        #expect(no?.text == "You'll see what a friend asks when you open the app, because its notifications are off in Settings." && no?.button == .switches); #expect(words.needs(friends: .yes) == nil)
    }
    /// How they'd get there, asked for that one place and nothing else.
    @Test func theirOwnWayIsAskedForOnce() async throws {
        let kite = Town.Shop(search: "", name: "Kite Hill", minutes: 20)
        func way(_ minutes: Int, _ pay: Pay, longest: Int = 25, most: Int = 4, _ town: Town = Town([]), lately: Lately = Lately()) async -> Spot? {
            var rules = Rules(), shop = kite; shop.minutes = minutes; rules.pay = pay; rules.longestWalk = longest
            return await Finder(map: town, lately: lately, from: home, now: at(9), Bounds(most: most, until: .now + .seconds(600))).way(to: Somewhere(kite.name, town.at(shop)), rules)
        }
        let town = Town([]), lately = Lately(), spot = try #require(await way(20, .foot, town, lately: lately)); #expect(spot.name == "Kite Hill" && spot.minutes == 20 && spot.way == .foot); #expect(town.lines == [.way("Kite Hill")] && town.questions.count == 1); _ = await way(20, .foot, town, lately: lately); #expect(town.questions.count == 1, "asked a moment ago")
        let far = Town([]); #expect(await way(90, .foot, far) == nil); #expect(far.questions.isEmpty && far.lines.isEmpty, "nobody has to be asked for that")
        // Longer than they like and by bike it's quicker, or there's no other way to get there.
        for (minutes, picked, asked) in [(20, Way.foot, 1), (35, .bike, 2), (100, .bike, 1)] { let town = Town([]), spot = await way(minutes, .either, town); #expect(spot?.way == picked && town.questions.count == asked && town.lines.count == 1, "\(minutes)") }
        // Longer than they like, and there's nothing else: it's theirs to say whether that's too long.
        #expect(await way(40, .foot)?.minutes == 40); let none = Town([]); #expect(await way(20, .foot, most: 0, none)?.minutes == 28, "the straight line, on the long side"); #expect(none.questions.isEmpty)
    }
    @Test func allOfItInSpanish() {
        Tongue.$pretend.withValue(.spanish) {
            let words = Words(calendar: cal, locale: Locale(identifier: "es_MX")), (s, _) = asked(isIn: true), one = invited().asksYou[0]; #expect(words.together(s.together[0]) == "Maya se apunta."); let late = words.loose(moved(s, by: 11).loose(now: at(9), calendar: cal)[0], now: at(9)); #expect(late == ("Maya todavía cree que es a las 12:44.", "Decirle a Maya que es a las 12:55")); #expect(words.wayThere(one.along, of: maya, at: there(one.along, 25), now: at(11)) == "Para ti son 25 minutos a pie. Sal a las 12:20 y llegan a la vez."); #expect(words.tooFar(6400, inMiles: false) == "Eso queda a unos 6 kilómetros de ti, demasiado lejos para ir a pie.")
        }
    }
}

#if os(macOS)
/// The same with everything in between: two people in different places, each with a board of their own, and a server and a made-up Apple that they share.
@Suite struct TwoPhonesTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    /// Somebody with the app. `pass` is what the app does when it's opened and after every step: it looks at the letters, and passes on what a tap has said.
    private struct Side {
        var stall = offered(at(11)); let phone: Phone; private(set) var friends = Friends()
        init(_ phone: Phone) { self.phone = phone }
        var now: Date { phone.world.now }; var friend: Friend { friends.people[0] }
        mutating func pass() async {
            if let all = try? await phone.crew.look() { friends = all; stall.hear(all, now: now, calendar: cal) }
            for deed in stall.toTell(friends, now: now) { if let all = try? await phone.crew.does(deed) { friends = all; stall.hear(all, now: now, calendar: cal) } }
        }
        func says(_ words: Words) -> String? { stall.plan.flatMap(stall.mate).map(words.together) }
        func rang() async throws -> [String] { try await phone.heard().map { $0?.note.map { "\($0.title) / \($0.body)" } ?? "nothing" } }
    }
    private func pair(rings: Bool = true) async throws -> (sam: Side, maya: Side) {
        let world = World(), one = try await Phone(world).call("Sam", 3), other = try await Phone(world).call("Maya", 2); if rings { try await one.mayShow(); try await other.mayShow() }; try await one.befriend(other); var sam = Side(one), maya = Side(other); await sam.pass(); await maya.pass(); return (sam, maya)
    }
    /// Dumplings at 12:44, fourteen minutes from where Sam is.
    private func askedAlong(_ sam: inout Side) async throws {
        sam.stall.phase = .offer(outing(company: "maya")); let who = try #require(sam.stall.asks(on: sam.stall.current!, sam.friends, now: sam.now).first); sam.stall.yes(now: sam.now, calendar: cal); #expect(sam.stall.toTell(sam.friends, now: sam.now).isEmpty); sam.stall.ask(who, now: sam.now, calendar: cal); await sam.pass()
    }
    private func joined(_ side: inout Side, _ minutes: Int) throws { let one = try #require(side.stall.questions(side.friends, now: side.now).first), at = one.along.at; let isOn = side.stall.join(one, of: side.friend, at: Spot(name: one.along.place!, latitude: at.latitude, longitude: at.longitude, minutes: minutes), now: side.now, calendar: cal); #expect(isOn) }

    /// What it's all for, from one yes to the other.
    @Test func bothAreThereAtTheSameTimeAndBothKnowIt() async throws {
        var (sam, maya) = try await pair(); try await askedAlong(&sam); #expect(sam.says(words) == "Asked Maya."); #expect(try await maya.rang() == ["Sam / Dumplings at Lucky Fold, today at 12:44. Coming?"])
        await maya.pass(); try joined(&maya, 25); await maya.pass(); let hers = try #require(maya.stall.plan), his = try #require(sam.stall.plan); #expect(hers.arrive == his.arrive && hers.leave == at(12, 19) && his.leave == at(12, 30)); #expect(hers.company == "Sam" && his.company == "Maya"); #expect(maya.says(words) == "Sam knows you're in.")
        #expect(try await sam.rang() == ["Maya's in / Dumplings at Lucky Fold, today at 12:44."]); await sam.pass(); #expect(sam.says(words) == "Maya's in.")
        // Nobody hears anything else, however often they look, and least of all that somebody hasn't answered.
        let count = try await sam.phone.world.rang().count; #expect(count == 2); for _ in 0..<3 { await sam.pass(); await maya.pass() }; #expect(try await sam.phone.world.rang().count == count)
    }
    /// From the notification, with the app closed. Nothing on Maya's phone has read the letter yet.
    @Test func cantNeedsNoOpeningOfTheApp() async throws {
        var (sam, maya) = try await pair(); try await askedAlong(&sam); let heard = try #require(try await maya.phone.heard().first ?? nil); maya.stall.reply(heard.answer(false), to: maya.friend.id, "Sam", now: maya.now); await maya.pass(); #expect(maya.stall.questions(maya.friends, now: maya.now).isEmpty && maya.stall.plan == nil)
        #expect(try await sam.rang() == ["Maya can't / Dumplings at Lucky Fold, today at 12:44."]); await sam.pass(); #expect(sam.says(words) == "Maya can't."); #expect(sam.stall.plan?.company == nil)
    }
    @Test func movedAndCalledOffAreToldByATapThatSaysSo() async throws {
        var (sam, maya) = try await pair(); try await askedAlong(&sam); await maya.pass(); try joined(&maya, 25); await maya.pass(); await sam.pass()
        var o = sam.stall.plan!; o.leave += 600; sam.stall.phase = .going(o); await sam.pass(); #expect(try await maya.rang().count == 1); o.leave += 1200; sam.stall.phase = .going(o); await sam.pass(); #expect(try await maya.rang().count == 1, "no step tells anybody by itself")
        let loose = try #require(sam.stall.loose(now: sam.now, calendar: cal).first); #expect(words.loose(loose, now: sam.now).button == "Tell Maya it's at 1:14"); sam.stall.tell(loose.id, now: sam.now, calendar: cal); await sam.pass(); #expect(sam.says(words) == "Asked Maya."); #expect(try await maya.rang().last == "Sam moved it / Dumplings at Lucky Fold, today at 1:14. Coming?")
        await maya.pass(); #expect(maya.says(words) == "Sam moved it." && maya.stall.plan?.arrive == at(12, 44)); try joined(&maya, 25); await maya.pass(); await sam.pass(); #expect(maya.stall.plan?.arrive == at(13, 14) && sam.says(words) == "Maya's in.")
        sam.stall.changeOfPlan(now: sam.now); await sam.pass(); #expect(try await maya.rang().count == 2); let off = try #require(sam.stall.loose(now: sam.now, calendar: cal).first); sam.stall.tell(off.id, now: sam.now, calendar: cal); await sam.pass(); #expect(try await maya.rang().last == "Sam called it off / Dumplings at Lucky Fold, today at 1:14."); await maya.pass(); #expect(maya.says(words) == "Sam called it off.")
        // Once the time to meet has passed, nothing about it is sent, shown or kept.
        let count = try await sam.phone.world.rang().count; sam.phone.world.now = at(13, 14); for i in 0..<2 { await sam.pass(); await maya.pass(); if i == 0 { maya.stall.wake(now: maya.now + 7200, calendar: cal) } }; #expect(try await sam.phone.world.rang().count == count); #expect(sam.stall.together.isEmpty && maya.stall.questions(maya.friends, now: maya.now).isEmpty && maya.friends.asksYou.isEmpty)
    }
    /// The yes is said, and there's no net. The board says that she doesn't know, and the next look tells her.
    @Test func withoutANetItGoesOutLaterAndNobodyClaimsAnything() async throws {
        var (sam, maya) = try await pair(); sam.phone.wire.fail { _ in .lost }; try await askedAlong(&sam); #expect(sam.says(words) == "Maya doesn't know yet. That goes out once there's a connection."); await maya.pass(); #expect(maya.stall.questions(maya.friends, now: maya.now).isEmpty)
        sam.phone.wire.fail(nil); await sam.pass(); #expect(sam.says(words) == "Asked Maya."); await maya.pass(); #expect(maya.stall.questions(maya.friends, now: maya.now).count == 1)
        // The answer gets lost as well, and nobody's asked twice for that.
        maya.phone.wire.fail { _ in .lost }; try joined(&maya, 25); await maya.pass(); #expect(maya.stall.questions(maya.friends, now: maya.now).isEmpty); await sam.pass(); #expect(sam.says(words) == "Asked Maya."); maya.phone.wire.fail(nil); await maya.pass(); await sam.pass(); #expect(sam.says(words) == "Maya's in.")
    }
    @Test func withoutNotificationsTheBoardStillHasIt() async throws {
        var (sam, maya) = try await pair(rings: false); try await askedAlong(&sam); #expect(sam.says(words) == "Maya sees it when they open the app."); #expect(try await sam.phone.world.rang().isEmpty); await maya.pass(); #expect(maya.stall.questions(maya.friends, now: maya.now).count == 1)
    }
    /// The whole way with somebody who shares no line with this app: `test/friend.mjs`.
    @Test func theWholeWayWithSomebodyElsesApp() async throws {
        let world = World(), phone = PhoneName(Data(repeating: 5, count: 32), isTest: false), mine = try await Phone(world).call("Sam", 3).mayShow(); try await world.stranger("Priya", "yes", mine.crew.link().absoluteString); _ = try await mine.crew.look(); _ = try await world.strangerSees("Priya"); try await world.apple(has: phone); try await world.stranger("Priya", "hang", phone.bytes.base64url)
        var sam = Side(mine); await sam.pass(); sam.stall.phase = .offer(outing(company: "with priya")); let who = try #require(sam.stall.asks(on: sam.stall.current!, sam.friends, now: sam.now).first); #expect(words.yes(sam.stall.current!, asking: [who]) == "I'm in, ask Priya"); sam.stall.yes(now: sam.now, calendar: cal); sam.stall.ask(who, now: sam.now, calendar: cal); await sam.pass(); #expect(sam.says(words) == "Asked Priya."); #expect(try await world.strangerSees("Priya").first?.along.map(\.place) == ["Lucky Fold"])
        try await world.stranger("Priya", "in"); await sam.pass(); #expect(sam.says(words) == "Priya's in."); try await world.stranger("Priya", "cant"); await sam.pass(); #expect(sam.says(words) == "Priya can't.")
        // And Priya asks, moves it and calls it off.
        try await world.stranger("Priya", "asks", String(decoding: JSONEncoder().encode(lunch(at(15, day: 12), what: "coffee", place: "Slow Pour")), as: UTF8.self)); await sam.pass(); let asks = try #require(sam.stall.questions(sam.friends, now: sam.now).first); #expect(words.asks(asks, of: sam.friend, hasMoved: false, now: sam.now).hasPrefix("Priya asks you along: Coffee at Slow Pour, today at 3")); try joined(&sam, 12); await sam.pass(); #expect(sam.says(words) == "Priya knows you're in."); #expect(try await world.strangerSees("Priya").first?.answers.last?.in == true)
        try await world.stranger("Priya", "moves", "\(Int(at(16, day: 12).timeIntervalSince1970))"); await sam.pass(); #expect(sam.says(words) == "Priya moved it." && sam.stall.questions(sam.friends, now: sam.now).count == 1); try joined(&sam, 12); await sam.pass(); #expect(sam.stall.plan?.arrive == at(16)); try await world.stranger("Priya", "off"); await sam.pass(); #expect(sam.says(words) == "Priya called it off.")
    }
}
#endif
