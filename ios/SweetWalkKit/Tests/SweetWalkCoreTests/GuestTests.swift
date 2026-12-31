import Foundation
import Testing
@testable import SweetWalkCore

/// A guest in the app that people get: `guestRules` is on there.
extension Stall { mutating func holdBack() { canSignIn = true; guestRules = true } }

/// Whoever hasn't signed in, in a copy where they could: what they get, what nobody makes of it, and what counts once they do.
@MainActor struct GuestTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), maya = Friend(id: "a1", name: "Maya", picture: 2)
    private func inSpanish<T>(_ check: () throws -> T) rethrows -> T { try Tongue.$pretend.withValue(.spanish, operation: check) }
    private func reopened(_ s: Stall) throws -> Stall { try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)) }
    /// The app says at every start whether anybody can sign in here.
    private func guest(_ s: Stall) -> Stall { var s = s; s.holdBack(); #expect(s.isGuest); return s }
    /// Through the same steps as in the app, with a stand-in for Apple and for our server.
    private func signedIn(_ s: Stall) async -> Stall { let one = PretendKeeper(); one.stall = s; #expect(await one.signIn() == nil && one.isIn); #expect(!one.stall.isGuest); return one.stall }

    /// One day out: up it goes, they say yes, walk there, and say how it was.
    private func walk(_ s: inout Stall, _ day: Int, _ what: Want = dumplings, to place: String = "Lucky Fold", hour: Int = 12, worthIt: Bool? = true, instead: Bool? = nil) {
        let o = Outing(want: what, spot: spot(place, 14), leave: at(hour, 30, day: day), hour: clear().hours[12]), morning = at(9, day: day)
        s.look(now: morning, calendar: cal); s.putUp(o, now: morning); s.yes(now: morning, calendar: cal); s.setOff(now: at(hour, 30, day: day)); s.arrive(now: at(hour, 44, day: day), calendar: cal)
        // The habit is asked about on the same board as the word, and the word is what ends it.
        if let instead { s.tookItsPlace(instead, now: at(hour, 45, day: day)) }; if let worthIt { s.rate(worthIt, now: at(hour, 46, day: day), calendar: cal) }
    }
    private func start(_ now: Date = at(8, day: 1), signsIn: Bool = true) -> Stall {
        var s = Stall(now: now, secret: secret); if signsIn { s.holdBack() }; s.welcome(); s.answerJoys(now: now); for w in [dumplings, bread, want("a pond", .place)] { s.add(w) }
        s.trade([Swap(Swap.orderingIn)], calendar: cal); return s
    }
    /// Ten walks of all kinds, and three nos.
    private func tenWalks(_ s: inout Stall) {
        for day in 1...10 { walk(&s, day, day % 3 == 0 ? bread : dumplings, to: day % 3 == 0 ? "Crumb & Sons" : "Lucky Fold", hour: day % 2 == 0 ? 12 : 17, worthIt: day != 6, instead: day % 2 == 0) }
    }
    private func nos(_ s: inout Stall) {
        for why in [Taste.Reason.tooFar, .badTime, .notInTheMood] { s.look(now: at(9, day: 11), calendar: cal); s.putUp(Outing(want: bread, spot: spot("Crumb & Sons", 14), leave: at(12, 30, day: 11), hour: clear().hours[12]), now: at(9, day: 11)); s.no(why, now: at(9, day: 11), calendar: cal) }
    }

    // MARK: Who's a guest

    /// One property says it, and it takes a copy that can sign somebody in. In every other one, and in practice, nobody is a guest.
    @Test func onlyWhereTheyCouldSignInIsAnybodyAGuest() async throws {
        var s = start(signsIn: false); #expect(!s.isGuest && s.mayGetToKnow, "a copy that can't sign anybody in"); walk(&s, 1); #expect(s.taste != Taste() && s.crate[0].untaught == nil, "and it works the way it did")
        s = guest(s); #expect(!s.mayGetToKnow); s = await signedIn(s); #expect(s.mayGetToKnow && !s.isGuest)
        #expect(!Stall(now: at(9), secret: 1).isGuest)
        s.getHelp(true); var none = s; none.canSignIn = nil; none.purse = nil; #expect(!none.isGuest && none.letsItPick, "the next copy can't, so there's no guest in it")
    }

    /// Until the screens for guests are there, the switch is off. Then a guest can do everything that whoever has a copy without signing in can: it learns, it goes by that, the helper orders and holds, and friends are there. Nobody asks them about the large model, and the switch in the settings is theirs all the same.
    @Test func untilTheRulesAreOnAGuestLosesNothing() async {
        func open(_ s: Stall) -> Stall { var s = s; s.canSignIn = true; #expect(s.isGuest && !s.isHeldBack && s.mayGetToKnow); return s }
        var s = open(start(signsIn: false)), usual = start(signsIn: false); tenWalks(&s); nos(&s); tenWalks(&usual); nos(&usual)
        #expect(s.taste == usual.taste && s.goesBy == s.taste && s.hunches == usual.hunches && !s.hunches.isEmpty && s.crate.allSatisfy { $0.untaught == nil }); #expect(!s.mentionsSigningIn && words.account(s, now: at(9, day: 12)) == "One limit a week for all your devices, if you like" && words.helps(s) == words.helps(s.rules) && words.whoseWeek(s).hasPrefix("This is for this phone alone."))
        let plan = AheadTests.plan(cents: 950, links: [AheadTests.order]); var mine = open(plan); #expect(mine.ahead(now: at(9)) == plan.ahead(now: at(9))); mine.haveItReady(); #expect(mine.run?.isWanted == true)
        let table = AheadTests.plan(want("Maya", .person), with: "Maya", times: AheadTests.times); #expect(open(table).openings(now: at(9)) == table.openings(now: at(9)) && table.openings(now: at(9)) != nil)
        var friends = Friends(); friends.people = [maya]; friends.asksYou = [Invite(friend: maya.id, along: lunch())]; var out = open(start(at(9), signsIn: false)); let o = outing(company: "Maya"); out.phase = .offer(o); #expect(out.asks(on: o, friends, now: at(9)) == [maya] && !out.questions(friends, now: at(9)).isEmpty && out.mayJoin)
        // Signing in changes none of that, and what was learned isn't learned twice.
        let learned = s.taste; s = await signedIn(s); #expect(s.taste == learned)
    }
    @Test func nobodyAsksAGuestAboutTheLargeModel() async {
        var (s, found) = NoteTests.telling(); s.getsHelp = nil; s.canSignIn = nil; #expect(s.isUnasked && s.mayBeAskedOnce); s.canSignIn = true; #expect(!s.isUnasked && !s.mayBeAskedOnce && !s.letsItPick); var r = SplitMix(1); #expect(s.askForHelp(.success(found), now: at(9), calendar: cal, using: &r) == nil)
        var yes = s; yes.getHelp(true); #expect(yes.letsItPick && yes.askForHelp(.success(found), now: at(9), calendar: cal, using: &r) != nil, "they've switched it on themselves"); yes.getHelp(false); #expect(!yes.letsItPick)
        s = await signedIn(s); #expect(s.isUnasked && s.mayBeAskedOnce && !s.letsItPick, "signing in turns nothing on, and then they're asked")
    }

    // MARK: Walks planned for them

    /// In a copy that sells nothing it takes an account and a yes to better picks. Until both are there no board offers it and nothing is planned. Taking either back stops it, what's planned stays, and how often is kept for when both are there again.
    @Test func onlyWhoeverSignedInAndSaidYesHasWalksPlanned() async throws {
        let now = at(9, day: 3); func offers(_ s: Stall) -> Bool { let all = Set([s.mayHavePlanned, s.maySeePlus, s.asksAfterAWalk(hasHealth: false, maySignIn: false, hasPlans: true) == .plus]); #expect(all.count == 1); return all == [true] }
        var s = start(); walk(&s, 1); walk(&s, 2, bread, to: "Crumb & Sons"); #expect(!offers(s)); s.getHelp(true); #expect(!offers(s), "a yes from before doesn't count for a guest"); s.getsHelp = nil
        s = await signedIn(s); #expect(!offers(s), "signing in turns nothing on"); s.getHelp(false); #expect(!offers(s)); s.getHelp(true); #expect(offers(s) && s.hasPlus(now: now))
        s.setRhythm(Rhythm(times: 3), now: now, calendar: cal); #expect(s.isPlannedFor(now: now) && s.mayLookAhead(now: now, calendar: cal) && s.looksUnseen); let on = s
        s.getHelp(false); #expect(!s.isPlannedFor(now: now) && !s.mayLookAhead(now: now, calendar: cal) && !s.looksUnseen && s.rhythm == on.rhythm)
        let one = PretendKeeper(); one.stall = on; _ = await one.signIn(); one.server.people[one.key!] = "sam"; #expect(await one.signOut() == nil && one.stall.isHeldBack && !one.stall.isPlannedFor(now: now) && one.stall.rhythm == on.rhythm)
        #expect(await signedIn(one.stall).isPlannedFor(now: now), "and it goes on where it was")
    }
    /// Where it's sold, Apple doesn't let it depend on that yes. An account is enough to be offered it, and whoever has paid keeps it as a guest.
    @Test func whatIsPaidForTakesNoYesToBetterPicks() async {
        var s = start(); walk(&s, 1); s.sells = true; #expect(!s.maySeePlus); var paid = s; paid.plus = Plus(.on, until: at(9, day: 30), heard: at(9, day: 2)); paid.setRhythm(Rhythm(times: 3), now: at(9, day: 2), calendar: cal)
        #expect(paid.isHeldBack && paid.maySeePlus && paid.isPlannedFor(now: at(9, day: 2))); s = await signedIn(s); s.getHelp(false); #expect(s.maySeePlus && !s.hasPlus(now: at(9, day: 2)))
    }

    // MARK: Nothing is made of what they do

    /// Ten walks and three nos later the same walks come up as on the first day, and nothing about them has been worked out.
    @Test func tenWalksLaterItPicksAsOnTheFirstDay() {
        var s = start(); let before = s; tenWalks(&s); nos(&s)
        #expect(s.crate.count == 10 && s.taste.opinions(wants: s.wants).isEmpty && s.hunches.isEmpty && s.taste == before.taste && s.goesBy == before.goesBy)
        let options = [outing("dumplings", leave: at(12, 30, day: 14)), outing("bread", minutes: 9, leave: at(15, day: 14)), outing("a pond", minutes: 20, leave: at(17, 30, day: 14), kind: .place)]
        for seed in 0..<60 as Range<UInt64> {
            var one = SplitMix(seed), other = SplitMix(seed); #expect(s.choose(from: options, cal, using: &one) == before.choose(from: options, cal, using: &other), "\(seed)")
        }
        // The same ten walks do say something about whoever has signed in.
        var known = start(signsIn: false); tenWalks(&known); #expect(known.taste != before.taste && !known.hunches.isEmpty)
        #expect((0..<60 as Range<UInt64>).contains { seed in var one = SplitMix(seed), other = SplitMix(seed); return known.choose(from: options, cal, using: &one) != before.choose(from: options, cal, using: &other) }, "or this would show nothing")
    }
    /// What they say counts as it always has. A guest is found the very walks that somebody gets on their first day, whatever they ask for, and one more to choose from wherever there is one.
    @Test func whatTheySayFindsTheSameWalks() async {
        let town = Town([("dumplings", "Lucky Fold", 12), ("bakery", "Crumb & Sons", 8), ("pond", "Heron Pond", 15), ("park", "Heron Park", 10)]), pond = want("pond", .place), list = [dumplings, bread, pond]
        let changes: [(String, (inout Stall) -> Void)] = [("nothing", { _ in }), ("instead of", { $0.trade([Swap(Swap.orderingIn)], calendar: cal) }), ("by bike", { $0.rules.pay = .either }), ("a goal", { $0.aim(for: [.orderLess], calendar: cal) }), ("not far", { $0.rules.longestWalk = 10 })]
        var several = 0
        for ask in [.minutes(25, .laterToday), .minutes(15, .tomorrow), .want(dumplings, .laterToday), .want(pond, .tomorrow)] as [Ask] { for (name, change) in changes { for seed in 0..<4 as Range<UInt64> {
            var known = somebody(list, now: at(11), change), other = somebody(list, now: at(11)) { change(&$0); $0.holdBack() }
            await known.ask(ask, Around(town: town, now: at(11)), seed: seed); await other.ask(ask, Around(town: town, now: at(11)), seed: seed)
            #expect(other.isGuest && other.current?.spot == known.current?.spot && other.current?.want.words == known.current?.want.words && other.alternatives?.map(\.spot) == known.alternatives?.map(\.spot), "\(ask), \(name)"); if other.alternatives?.isEmpty == false { several += 1 }
        } } }
        #expect(several > 30, "nearly always there's another one, and it was \(several)")
    }
    /// Nobody asks the large model for a guest, offers it to them, or shows them why it picked something. A yes from before is kept.
    @Test func theLargeModelHearsNothing() throws {
        for answer in [nil, true, false] as [Bool?] {
            var (s, found) = NoteTests.telling(); s.holdBack(); s.getsHelp = answer; if answer == true { s.getHelp(true) }; var r = SplitMix(1)
            #expect(s.askForHelp(.success(found), now: at(9), calendar: cal, using: &r) == nil && s.help?.asked == nil, "\(String(describing: answer))"); #expect(!s.letsItPick && !s.mayRead && !s.getsShortNote && !s.isUnasked && !s.mayBeAskedOnce && s.getsHelp == answer)
            s.canSignIn = nil; #expect((s.askForHelp(.success(found), now: at(9), calendar: cal, using: &r) != nil) == (answer == true), "or this would show nothing")
        }
    }

    // MARK: Signing in

    /// What they did as a guest counts from then on, as if they'd been signed in all along. That's once and no more.
    @Test func whateverTheyWalkedBeforeCountsAfterSigningIn() async throws {
        var s = start(), known = start(signsIn: false); tenWalks(&s); tenWalks(&known); s = try reopened(s)
        #expect(s.crate.allSatisfy { $0.untaught != nil }); let wasThere = (s.crate.map(\.id), s.wants, s.been, s.habits, s.goals); s = await signedIn(s)
        #expect(s.taste == known.taste && s.hunches.map(\.id) == known.hunches.map(\.id) && !s.hunches.isEmpty); #expect(s.crate.allSatisfy { $0.untaught == nil } && s.crate.map(\.id) == wasThere.0 && s.wants == wasThere.1 && s.been == wasThere.2 && s.habits == wasThere.3 && s.goals == wasThere.4)
        #expect(!s.mentionsSigningIn); let once = s.taste
        // Out and in again changes nothing, and neither does the next look at it.
        let one = PretendKeeper(); one.stall = s; one.stall.account = nil; _ = await one.signIn(); #expect(one.stall.taste == once); walk(&one.stall, 11); #expect(one.stall.taste != once)
    }
    /// Said yes as a guest, signed in on the way: the walk counts once they're there, and once.
    @Test func aWalkUnderWayCountsToo() async {
        var s = start(), known = start(signsIn: false); let o = outing(leave: at(12, 30, day: 2))
        for i in 0..<2 { var one = i == 0 ? s : known; one.look(now: at(9, day: 2), calendar: cal); one.putUp(o, now: at(9, day: 2)); one.yes(now: at(9, day: 2), calendar: cal); if i == 0 { s = one } else { known = one } }
        s = await signedIn(s); #expect(s.plan != nil && s.taste != known.taste)
        for i in 0..<2 { var one = i == 0 ? s : known; one.setOff(now: at(12, 30, day: 2)); one.arrive(now: at(12, 44, day: 2), calendar: cal); one.rate(true, now: at(12, 45, day: 2), calendar: cal); if i == 0 { s = one } else { known = one } }
        #expect(s.taste == known.taste)
    }
    /// Signing in turns the large model on for nobody. Whoever hasn't said is asked then, no answer is a no, and what somebody has said before still holds, either way.
    @Test func signingInIsNoAnswerAboutTheLargeModel() async {
        for answer in [nil, true, false] as [Bool?] {
            var s = start(); if let answer { s.getHelp(answer) }; #expect(!s.letsItPick && !s.isUnasked); s = await signedIn(s)
            #expect(s.getsHelp == answer && s.letsItPick == (answer == true) && s.mayRead == (answer == true) && s.isUnasked == (answer == nil) && s.mayBeAskedOnce == (answer == nil)); s.passHelp(); #expect(!s.mayBeAskedOnce && s.letsItPick == (answer == true))
        }
        // Signing in once more, with a key that's new, asks nothing and changes no answer.
        var here = await signedIn(start()); here.getHelp(false); here.account = nil; here = await signedIn(here); #expect(here.getsHelp == false)
    }
    /// Neither the number nor the name goes along with a note, however much this phone knows of either.
    @Test func theNoteSaysNothingOfWhoTheyAre() async throws {
        let one = PretendKeeper(); one.name = "Quillon"; one.person = "001234.zzqx.0905"; one.stall = NoteTests.telling().stall; one.stall.holdBack(); #expect(await one.signIn() == nil && one.stall.letsItPick); var r = SplitMix(1)
        #expect(one.stall.firstName == "Quillon"); let purse = try #require(one.stall.purse), key: String = try #require(one.key), note = try #require(one.stall.askForHelp(.success(NoteTests.telling().found), now: at(9), calendar: cal, using: &r)), sent = String(decoding: try RunnerJSON.encoder.encode(RunnerAsk.choose(note)), as: UTF8.self)
        #expect(!sent.isEmpty); for no: String in ["Quillon", "001234", "zzqx", purse.number.uuidString, key] { #expect(!sent.localizedCaseInsensitiveContains(no), "\(no) in \(sent)") }
    }

    // MARK: Signing out, and a file from before there were guests

    /// What it learned is still there to look at and to rub out, nothing goes by it, and it counts again after signing in.
    @Test func signingOutStopsItAndLosesNothing() async throws {
        var s = await signedIn(start()); s.getHelp(true); tenWalks(&s); let learned = s.taste, seen = s.hunches; #expect(!seen.isEmpty)
        let one = PretendKeeper(); one.stall = s; _ = await one.signIn(); one.server.people[one.key!] = "sam"; #expect(await one.signOut() == nil); s = one.stall; #expect(s.isGuest && s.getsHelp == true && !s.letsItPick)
        #expect(s.taste == learned && s.hunches == seen && s.goesBy.opinions(wants: s.wants).isEmpty); walk(&s, 11, worthIt: false); #expect(s.taste == learned && s.crate.last?.untaught != nil)
        s.forget(seen[0].id); #expect(!s.hunches.contains { $0.id == seen[0].id }); #expect(s.crate.last?.untaught?.features.contains(seen[0].id) != true, "and what's rubbed out doesn't come back from a walk")
        s = await signedIn(s); #expect(s.taste != learned && s.goesBy == s.taste && s.letsItPick)
        s.forgetEverything(); #expect(s.crate.isEmpty && s.hunches.isEmpty)
    }
    /// A file from today's version: walks, hunches, a week's limit, a yes to the large model, a friend who's coming along, and an order that's under way. All of it opens, as a guest none of it is lost, and it's all in use again after signing in.
    @Test(arguments: [nil, true, false] as [Bool?]) func whoeverUpdatesLosesNothing(_ answer: Bool?) async throws {
        var old = start(signsIn: false); tenWalks(&old); old.rules.week = 2500; if let answer { old.getHelp(answer) }; old.save(SavedPlace(spot("Two Scoops", 9), added: at(9, day: 11))); let limit = old.rules.week
        var file = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as? [String: Any]); for new in ["canSignIn", "guestRules", "passedSignIn"] { file[new] = nil }
        #expect(String(decoding: try JSONSerialization.data(withJSONObject: file), as: UTF8.self).contains("\"untaught\":{") == false, "there's nothing of it in there")
        var s = guest(try JSONDecoder().decode(Stall.self, from: JSONSerialization.data(withJSONObject: file)))
        #expect(s.crate == old.crate && s.taste == old.taste && s.hunches == old.hunches && s.wishes == old.wishes && s.rules.week == limit && s.getsHelp == answer && s.goals == old.goals && s.been == old.been); #expect(!s.letsItPick && s.goesBy.opinions(wants: s.wants).isEmpty && s.mentionsSigningIn)
        s = try reopened(s); #expect(s.taste == old.taste); s = await signedIn(s); #expect(s.taste == old.taste && s.hunches == old.hunches && s.letsItPick == (answer == true) && s.rules.week == limit)
    }
    /// The same with what two builds that people have really saved. Whoever was past setup isn't sent back to it, nothing of theirs is different, and whoever has been on a walk reads once what a guest goes without.
    @Test(arguments: ["stall-202612270049", "stall-202612271442"]) func theBuildsPeopleHaveLoseNothing(_ file: String) async throws {
        let all = try JSONDecoder().decode(KeepTests.Left.self, from: Data(contentsOf: repo.appending(path: "ios/SweetWalkKit/Tests/Fixtures/\(file).json"))).stalls; #expect(all.count > 10 && all.contains { !$0.isNew && !$0.crate.isEmpty })
        for was in all {
            let s = try reopened(guest(was)); var same = s; (same.canSignIn, same.guestRules) = (was.canSignIn, was.guestRules); #expect(same == was && s.isNew == was.isNew && s.mentionsSigningIn == (!was.isNew && !was.crate.isEmpty))
            let known = await signedIn(s); #expect(known.crate.map(\.id) == was.crate.map(\.id) && known.wants == was.wants && known.rules == was.rules && known.goals == was.goals && known.plan == was.plan && known.isNew == was.isNew && !known.mentionsSigningIn && known.getsHelp == was.getsHelp)
        }
    }

    // MARK: What takes an account

    /// Where the helper would have offered to order or to hold a table, there's the way to sign in, and the place's own page beside it.
    @Test func theHelperTakesOnNothingNew() async {
        var s = AheadTests.plan(cents: 950, links: [AheadTests.order]); let page = Page(AheadTests.order, for: s.current!.spot)!; #expect(s.ahead(now: at(9)) == .ready(s.deal!, or: page))
        s.holdBack(); #expect(s.ahead(now: at(9)) == .signIn(hold: nil, or: page)); s.haveItReady(); #expect(s.run?.isWanted != true && s.run?.yes == nil, "and a tap that comes too late does nothing")
        let said = words.proposal(s.ahead(now: at(9))!, for: s.current!); #expect(said.text == "Your helper can order ahead for you once you've signed in. It asks you before every order." && said.button == "Sign in"); #expect(inSpanish { words.proposal(s.ahead(now: at(9))!, for: s.current!).button } == "Entrar")
        s = await signedIn(s); #expect(s.ahead(now: at(9)) == .ready(s.deal!, or: page)); s.haveItReady(); #expect(s.run?.isWanted == true)
        // Whoever has turned ordering off isn't asked to sign in for it, and where there's nothing to order there's nothing to say about it.
        var off = AheadTests.plan(cents: 950, links: [AheadTests.order]); off.holdBack(); off.rules.ordersAhead = false; #expect(off.ahead(now: at(9)) == .page(page)); var plain = AheadTests.plan(links: [AheadTests.order]); plain.holdBack(); #expect(plain.ahead(now: at(9)) == .page(page))
        var table = AheadTests.plan(with: "Maya", times: AheadTests.times); #expect(table.openings(now: at(9)) != nil); table.holdBack(); #expect(table.openings(now: at(9)) == nil); guard case .signIn(let hold?, nil)? = table.ahead(now: at(9)) else { Issue.record("\(String(describing: table.ahead(now: at(9))))"); return }
        #expect(!hold.times.isEmpty && words.proposal(table.ahead(now: at(9))!, for: table.current!).text == "Your helper can hold one once you've signed in. It costs nothing.")
    }
    /// An order they've said yes to before is placed, heard about and called off the way it always was.
    @Test func anOrderUnderWayGoesOnToItsEnd() {
        var s = AheadTests.plan(cents: 950); s.haveItReady(); #expect(s.run?.isWanted == true); s.holdBack(); #expect(s.isGuest && s.run?.isWanted == true && s.ahead(now: at(9)) == { var t = s; t.canSignIn = nil; return t.ahead(now: at(9)) }())
        var same = s; same.canSignIn = nil
        s.setOff(now: at(12, 30)); same.setOff(now: at(12, 30)); #expect(s.toSay != nil && s.toSay == same.toSay && s.run == same.run); s.arrive(now: at(12, 44), calendar: cal); same.arrive(now: at(12, 44), calendar: cal); #expect(s.run == same.run)
        var called = AheadTests.plan(cents: 950); called.haveItReady(); called.holdBack(); called.leave(now: at(10)); var usual = AheadTests.plan(cents: 950); usual.haveItReady(); usual.leave(now: at(10)); #expect((called.toSay == nil) == (usual.toSay == nil) && called.run?.isWanted == usual.run?.isWanted)
    }
    /// Nobody is asked along by a guest, and nobody's question makes it onto their board. Their friends are all still there after signing in.
    @Test func friendsTakeAnAccount() async {
        var friends = Friends(); friends.people = [maya]; friends.asksYou = [Invite(friend: maya.id, along: lunch())]; var s = start(at(9)); s.canSignIn = nil; let o = outing(company: "Maya"); s.phase = .offer(o)
        #expect(s.asks(on: o, friends, now: at(9)) == [maya] && !s.questions(friends, now: at(9)).isEmpty && s.mayJoin); let kept = friends
        s.holdBack(); #expect(s.asks(on: o, friends, now: at(9)).isEmpty && s.questions(friends, now: at(9)).isEmpty && !s.mayJoin); s.bring(maya, on: o.id); s.yes(now: at(9), calendar: cal); s.ask(maya, now: at(9), calendar: cal); #expect(s.together.isEmpty && s.toTell(friends, now: at(9)).isEmpty && !s.isCountedOn(at(9)) && friends == kept)
        s = await signedIn(s); #expect(!s.questions(friends, now: at(9)).isEmpty)
    }
    /// Maya was asked before the update, or before they signed out. She's still told when it's off, and until then somebody is counting on them.
    @Test func whoeverIsWaitingForThemStillHearsOfIt() {
        var s = offered(), friends = Friends(); friends.people = [maya]; s.phase = .offer(outing(company: "Maya")); s.yes(now: at(9), calendar: cal); s.ask(maya, now: at(9), calendar: cal); friends.asks = [Invite(friend: maya.id, along: s.plan!.along(s.together[0].id, cal), isIn: true, hasRung: true)]; s.hear(friends, now: at(9), calendar: cal)
        #expect(s.isCountedOn(at(9)) && !s.isCountedOn(at(13)) && !s.isGuest); s.holdBack(); #expect(s.isCountedOn(at(9)) && s.together.count == 1)
        s.tellItsOff(s.together[0].id); s.leave(now: at(10)); #expect(s.toTell(friends, now: at(10)) == { var same = s; same.canSignIn = nil; return same.toTell(friends, now: at(10)) }() && !s.toTell(friends, now: at(10)).isEmpty)
    }

    // MARK: What it says

    /// By itself it comes up once: after the first finished walk, or for somebody who had the app before there were guests. Any answer is the end of it, and signing in is one.
    @Test func itComesUpOnce() async throws {
        var s = Stall(now: at(8, day: 1), secret: secret); s.holdBack(); #expect(!s.mentionsSigningIn, "the first boards say it themselves"); s = start(); #expect(!s.mentionsSigningIn, "nobody has been anywhere yet"); walk(&s, 1); #expect(s.mentionsSigningIn)
        s.passSignIn(); s = try reopened(s); walk(&s, 2); #expect(!s.mentionsSigningIn); var here = start(signsIn: false); walk(&here, 1); #expect(!here.mentionsSigningIn); here = guest(here); here = await signedIn(here); here.account = nil; #expect(here.isGuest && !here.mentionsSigningIn, "whoever signs out has read it")
    }
    @Test func whatIsStoredIsSaidInFactsOnly() {
        let phone = words.stored(friends: true, picks: true), pad = Words(calendar: cal, locale: Locale(identifier: "en_US"), isPad: true).stored(friends: false, picks: true)
        #expect(phone == ["On your iPhone: your walks, places, photo and what the app learns about you.", "On our server: which devices are yours, as a scrambled number. No name, no email address. Deleted when you sign out, or after 180 days without use.", "Orders: 8 days.", "Friends: your messages, sealed so we can't read them. 60 days.", "DeepSeek, an AI at Adaption, gets what you pick, type and like. Never who or where you are. Turn it off in Settings."])
        #expect(pad.count == 4 && pad[0].hasPrefix("On your iPad:") && !pad.contains { $0.hasPrefix("Friends") }); #expect(words.stored(friends: true, picks: false) == Array(phone.dropLast()), "signing in doesn't turn the large model on, so without a yes there's nothing to say about it"); #expect(words.signingInAdds(friends: true).contains("friends in the app") && !words.signingInAdds(friends: false).contains("friends"))
        inSpanish { #expect(words.stored(friends: true, picks: true).count == 5 && words.stored(friends: true, picks: true)[2] == "Pedidos: 8 d\u{ED}as." && words.asGuest.hasPrefix("Sin cuenta")) }
        #expect(words.stored(friends: false, picks: true, coach: true)[3] == "Your coach: what kind of place, which day and how many minutes your walks were, on our server until you turn it off.")
        #expect(words.account(start(), now: at(9)) == "Guest" && words.helps(start()) == "Looks places up. It orders once you've signed in.")
    }
}
