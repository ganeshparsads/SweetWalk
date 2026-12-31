@testable import SweetWalkCore
import Foundation
import Testing
@testable import SweetWalk

/// Asking a friend along, hearing back, and being asked. The rules have their own tests in the kit. This is what the app does about them: what a tap says and to whom, what nothing says by itself, and when iOS is asked for anything.
@Suite @MainActor struct WithFriendsTests {
    /// Eleven today, for the app and for whoever keeps their friends. So it's the same whenever these run.
    private nonisolated static let morning = Calendar.current.startOfDay(for: .now) + 11 * 3600
    private func town(_ town: StandIn.Town) -> CountedTown { CountedTown(town, now: Self.morning) }
    private let maya = Friend(id: "a1", name: "Maya", picture: 2), sam = Friend(id: "d4", name: "Sam", picture: 3)
    /// Every place a friend picks is this far for them.
    private var near: FakeWorld { var it = FakeWorld(); it.leads = { Spot(name: $0.name, latitude: $0.at.latitude, longitude: $0.at.longitude, minutes: 14) }; return it }

    /// Somebody with a park on their list, and whoever is in this town. A park has no door, so none of this depends on what day it is.
    private func model(_ crew: any Crew, _ world: FakeWorld = FakeWorld(), _ phone: StandInPhone? = nil, _ stall: Stall? = nil) async -> StallModel {
        let m = StallModel(stall: stall, crew: crew, clock: { Self.morning }) { _ in world }; if let phone { (m.agenda, m.bell) = (phone, phone) }
        if stall == nil { _ = m.add("a park", .place) }; m.change { $0.afterDark = true; $0.latestHour = 23 }; await m.wake(); await m.friends!.look(); return m
    }
    /// Somebody who has a plan already, for half past one.
    private func going(with company: String? = nil) -> Stall {
        let want = Want("a park", .place)!; var s = Stall(now: Self.morning, secret: 7); s.add(want)
        s.phase = .going(Outing(want: want, company: company, spot: Spot(name: "Heron Park", latitude: 40.72, longitude: -74, minutes: 14), leave: Self.morning + 9000, hour: nil)); return s
    }
    private func plan(_ m: StallModel) throws -> Outing { try #require(m.stall.plan) }
    /// How often anything was taken to a friend.
    private func said(_ crew: CountedTown) async -> Int { await crew.asked.count { $0 == "does" } }

    // MARK: Asking

    @Test func theYesSaysWhomItAsksAndAsksThem() async throws {
        let crew = town(.all), m = await model(crew); await m.look(for: .minutes(25, .laterToday)); let lead = try #require(m.stall.current)
        #expect(m.asks(on: lead).isEmpty && m.maybe(on: lead).map(\.name) == ["Maya", "Priya", "Jo", "Sam"], "with nobody in it, any of them can be picked")
        m.bring(maya); let with = try #require(m.stall.current); #expect(m.asks(on: with) == [maya] && m.words.yes(with, asking: [maya]) == "I'm in, ask Maya"); #expect(await said(crew) == 0, "picking her tells her nothing")
        await m.yes(asking: [maya]); try await until { m.alongside(m.stall.plan ?? with) == "Asked Maya." }; #expect(await said(crew) == 1); #expect(try m.asks(on: plan(m)).isEmpty && m.maybe(on: plan(m)).isEmpty, "she's asked once")
    }
    /// Two of them, ticked on the start board. They're on the suggestion and on its button, and nothing goes out before that. Then one yes asks both, one plan says how it stands, and one tap calls it off for both.
    @Test func oneYesAsksEverybodyWhosTicked() async throws {
        let crew = town(.all), m = await model(crew); #expect(m.company.map(\.name) == ["Maya", "Priya", "Jo", "Sam"] && !m.hasNoFriendsYet); m.go(withFriend: true); m.tick(sam, true); m.tick(maya, true); #expect(m.ticked == [maya, sam], "in the order they're listed")
        await m.look(for: .minutes(25, .laterToday)); let lead = try m.named(#require(m.stall.current)), who = m.asks(on: lead); #expect(lead.friend == "Maya and Sam" && who == [maya, sam] && m.words.yes(lead, asking: who) == "I'm in, ask Maya and Sam"); #expect(await said(crew) == 0)
        await m.yes(asking: who); try await until { m.alongside(m.stall.plan ?? lead) == "Asked Maya and Sam." }; #expect(await said(crew) == 2 && m.ticked.isEmpty)
        m.changeOfPlan(); guard case .tells(let ids)? = m.matter else { Issue.record("nobody asks about it"); return }; #expect(ids.count == 2 && m.stall.plan != nil); #expect(await said(crew) == 2)
        m.agree(to: .tells(ids)); try await until { m.without == "Maya and Sam know it's off." }; #expect(await said(crew) == 4 && m.stall.plan == nil)
    }
    /// The other yes tells nobody, whoever is ticked, and the plan can still ask them.
    @Test func aYesWithoutTheirNamesAsksNoneOfThem() async throws {
        let crew = town(.all), m = await model(crew); m.go(withFriend: true); m.tick(maya, true); m.tick(sam, true); await m.look(for: .minutes(25, .laterToday)); await m.yes(); let o = try plan(m); #expect(o.friend == "Maya and Sam" && m.asks(on: o) == [maya, sam]); #expect(await said(crew) == 0)
        m.askAlong(m.asks(on: o)); try await until { m.stall.together.allSatisfy { $0.state == .told } }; #expect(await said(crew) == 2)
    }
    /// Somebody who's removed while a suggestion is up isn't asked, and it's said.
    @Test func whoeverWasRemovedIsntAsked() async throws {
        let crew = town(.all), m = await model(crew); m.go(withFriend: true); m.tick(maya, true); m.tick(sam, true); await m.look(for: .minutes(25, .laterToday)); let lead = try #require(m.stall.current); await m.friends!.does(.remove(sam.id)); let had = await said(crew)
        try await until { m.asks(on: lead) == [maya] }; #expect(m.company.count == 3 && Words.leftOut(m.stall.leftOut) == "Sam isn't a friend in here any more, so nobody asks them."); await m.yes(asking: m.asks(on: lead)); try await until { m.alongside(m.stall.plan ?? lead) == "Asked Maya." }; #expect(await said(crew) == had + 1)
    }
    /// Walking right away says so too, and only once they're really on their way. Whoever is only thought of out there is asked by the tap that picks them, and it says so.
    @Test(arguments: [true, false]) func soDoesLetsGo(_ isFirst: Bool) async throws {
        let crew = town(.all), m = await model(crew); await m.look(for: .minutes(25, .now)); let lead = try #require(m.stall.current); #expect(lead.goesNow && !m.bringingAsks)
        if isFirst { m.bring(maya); #expect(m.words.yes(lead, asking: [maya]) == "Let's go, ask Maya") }; m.letsGo(asking: isFirst ? [maya] : []); #expect(await said(crew) == 0)
        try await until { if case .walking = m.stall.phase { true } else { false } }; if !isFirst { #expect(m.bringingAsks && m.stall.together.isEmpty); #expect(await said(crew) == 0); m.bring(maya) }
        try await until { m.stall.together.first?.state == .told }; #expect(await said(crew) == 1)
    }
    /// All the other buttons, with Maya on the sign. None of them tells her anything, and neither does the app by itself.
    @Test func nothingElseTellsAnybodyAnything() async throws {
        let crew = town(.asked), m = await model(crew); await m.look(for: .minutes(25, .laterToday)); m.bring(maya)
        await m.yes(); await m.checkPlan(); await m.calendarHasChanged(); await m.lookByItself(); m.rang(); await m.wake()
        m.decideLater(.asked(try #require(m.questions.first?.id))); m.changeOfPlan(); #expect(m.stall.plan == nil && m.matter == nil, "she never heard of it, so there's nothing to say to her")
        await m.look(for: .minutes(25, .now)); m.letsGo(); try await until { if case .walking = m.stall.phase { true } else { false } }
        #expect(await said(crew) == 0); #expect(m.without == nil)
    }
    /// Somebody who isn't a friend in here can't be told by the app, and it doesn't look as if.
    @Test func whoIsntHereIsAskedWithTheSign() async throws {
        let m = await model(town(.all), FakeWorld(), nil, going(with: "Alex")), o = try plan(m)
        #expect(m.asks(on: o).isEmpty && m.maybe(on: o).isEmpty); #expect(m.alongside(o) == "You ask Alex yourself, with the sign.")
        // Any of them would do for "a friend", so it asks which, and until then nobody is asked.
        let other = await model(town(.all), FakeWorld(), nil, going(with: "a friend")), walk = try plan(other); #expect(other.asks(on: walk).isEmpty && other.isUnclear(walk) && other.maybe(on: walk).count == 4 && other.alongside(walk) == nil)
    }

    // MARK: Hearing back, and changes

    @Test(arguments: [(StandIn.Town.eager, "Maya's in."), (.busy, "Maya can't.")]) func thePlanSaysWhatSheSaid(_ town: StandIn.Town, _ words: String) async throws {
        let m = await model(self.town(town)); await m.look(for: .minutes(25, .laterToday)); m.bring(maya); await m.yes(asking: [maya])
        try await until { m.stall.plan.flatMap(m.alongside) == words }; #expect(try m.maybe(on: plan(m)).isEmpty == (town == .eager), "whoever can't leaves room for somebody else")
    }
    @Test func withoutANetItSaysSoAndSheHearsLater() async throws {
        let crew = town(.all), m = await model(crew); await m.look(for: .minutes(25, .laterToday)); m.bring(maya); await crew.say(no: .away); await m.yes(asking: [maya])
        try await until { m.friends?.underWay.isEmpty == true && m.stall.plan.flatMap(m.alongside) == "Maya doesn't know yet. That goes out once there's a connection." }
        await crew.say(no: nil); await m.friends?.look(); try await until { m.stall.plan.flatMap(m.alongside) == "Asked Maya." }
    }
    /// She goes by it by now. So the board says that she'd hear, the same tap does both, and keeping the plan tells her nothing.
    @Test func droppingItSaysSoToHer() async throws {
        let crew = town(.eager), m = await model(crew); await m.look(for: .minutes(25, .laterToday)); m.bring(maya); await m.yes(asking: [maya]); try await until { m.stall.together.first?.state == .isIn }
        let id = m.stall.together[0].id; m.changeOfPlan(); #expect(m.matter == .tells([id]) && m.stall.plan != nil); m.keepThePlan(); #expect(m.matter == nil); #expect(await said(crew) == 1)
        m.changeOfPlan(); m.agree(to: .tells([id])); #expect(m.stall.plan == nil); try await until { m.without == "Maya knows it's off." }; #expect(await said(crew) == 2)
    }
    /// The plan moves by a tap that didn't name her, so that gets a board of its own. It can wait, and then the plan has it.
    @Test func whenItMovesThereIsAButtonForIt() async throws {
        let crew = town(.eager), all = try await crew.look(); var s = going(); s.ask(maya, now: Self.morning, calendar: .current)
        for deed in s.toTell(all, now: Self.morning) { s.hear(try await crew.does(deed), now: Self.morning, calendar: .current) }; #expect(s.together.first?.state == .isIn)
        var later = try #require(s.plan); later.leave += 7200; s.phase = .going(later); let m = await model(crew, FakeWorld(), nil, s)
        guard case .untold(let loose)? = m.between else { Issue.record("nothing says that she goes by the old time"); return }
        #expect(m.words.loose(loose, now: m.now).button.hasPrefix("Tell Maya it's ")); m.decideLater(.untold(loose)); #expect(m.between == nil); #expect(try m.untold(on: plan(m)) == loose); #expect(await said(crew) == 1)
        let says = try #require(try m.alongside(plan(m))); #expect(says.hasPrefix("Maya still thinks it's ") && says == m.words.loose(loose, now: m.now).text, "she's in, but for the old time")
        m.setRight(loose); #expect(try m.untold(on: plan(m)) == nil); try await until { m.stall.together.first?.state == .isIn }; #expect(await said(crew) == 2); #expect(try m.alongside(plan(m)) == "Maya's in.")
    }

    // MARK: Being asked

    @Test func aYesIsAPlanOfTheirOwn() async throws {
        let crew = town(.asked), m = await model(crew, near), invite = try #require(m.questions.first); #expect(m.between == .asked(invite.id) && m.trip(to: invite) == nil)
        await m.findTheWay(to: invite); let trip = try #require(m.trip(to: invite)); #expect(trip.leave == invite.along.meet - 14 * 60 && trip.spot.name == "Lucky Fold" && trip.company == "Maya"); #expect(await said(crew) == 0, "looking for the way says nothing")
        await m.join(invite); #expect(try plan(m).leave == trip.leave && m.between == nil && m.questions.isEmpty && m.coming.isEmpty); try await until { m.stall.plan.flatMap(m.alongside) == "Maya knows you're in." }; #expect(await said(crew) == 1)
    }
    /// It's too far, or nobody may know where they are. She hears that they're in all the same, and it's no plan here.
    @Test(arguments: [nil, Trouble.noLocation]) func tooFarIsStillAYes(_ trouble: Trouble?) async throws {
        var world = FakeWorld(); world.trouble = trouble; let crew = town(.asked), m = await model(crew, world), invite = try #require(m.questions.first); await m.findTheWay(to: invite)
        guard case .tooFar(let meters)? = m.ways[invite.along] else { Issue.record("it says nothing about how far that is"); return }; #expect((meters == nil) == (trouble != nil))
        await m.join(invite); #expect(m.stall.plan == nil && m.questions.isEmpty && m.between == nil); try await until { m.stall.together.first.map { m.how([$0]) } == "Maya knows you're in." }; #expect(m.coming.map(\.id) == [invite.id])
        m.decline(invite); #expect(m.coming.isEmpty); try await until { m.stall.together.first.map { m.how([$0]) } == "Maya knows you can't." }; #expect(await said(crew) == 2)
    }
    /// Where they are is iOS's to ask about, and only once they've said that they're in.
    @Test func nobodyIsAskedWhereTheyAreBeforeTheySayYes() async throws {
        var world = near; world.knowsWhere = false; let m = await model(town(.asked), world), invite = try #require(m.questions.first)
        await m.findTheWay(to: invite); #expect(m.ways[invite.along] == nil); await m.join(invite); #expect(m.stall.plan?.spot.name == "Lucky Fold")
    }
    /// Maya asks for when they'd be out with Jo. So they're asked which one it is, and then about Jo, who counts on theirs. Nobody hears anything until it's clear.
    @Test func whoeverCountsOnTheirPlanComesFirst() async throws {
        let crew = CountedTown(.today, now: Self.morning, meet: Self.morning + 9000 + 14 * 60), m = await model(crew, near, nil, going()), had = try plan(m); m.bring(Friend(id: "c3", name: "Jo", picture: 4)); try await until { m.stall.together.first?.state == .told }
        let invite = try #require(m.questions.first), jos = m.stall.together[0].id; await m.join(invite); let new = try #require(m.torn?.new); #expect(m.matter == .either(new.id) && m.torn?.over.map(\.id) == [had.id]); #expect(await said(crew) == 1)
        m.choose(new.id); #expect(m.matter == .tells([jos]) && m.stall.plan?.id == had.id); #expect(await said(crew) == 1)
        m.agree(to: .tells([jos])); try await until { m.stall.plan?.spot.name == "Lucky Fold" && m.stall.plan.flatMap(m.alongside) == "Maya knows you're in." }; #expect(await said(crew) == 3)
    }

    // MARK: On the notification

    /// With real letters on two phones, everything but the server and the keychain. The app was closed: the knock says who asked and for when, and all the rest comes out of the letter.
    @Test(arguments: Heard.Reply.allCases) func anAnswerBelowTheNotificationGetsThere(_ reply: Heard.Reply) async throws {
        let shelf = Shelf(), folder = URL.temporaryDirectory.appending(path: "with friends \(UUID())"); defer { try? FileManager.default.removeItem(at: folder) }
        func phone(_ name: String) -> Letters { let safe = MadeUpSafe(); return Letters(page: URL(string: "https://walk.example.com/friend")!, ring: PhoneKeys(safe: safe.safe) { _ in }, carrier: shelf, drawer: FriendFile(url: folder.appending(path: "\(name).sealed"))) }
        let (yours, hers) = (phone("yours"), phone("hers")), theirs = FriendBook(hers), mine = FriendBook(yours)
        await theirs.does(.call(Me("Maya", picture: 2)!)); await theirs.getLink(); await mine.open(try #require(theirs.link)); await mine.does(.call(Me("Jo", picture: 1)!)); await mine.does(.answer(try #require(mine.friends?.invitations.first?.id), true)); await theirs.look()
        let along = Along(what: "dumplings", place: "Lucky Fold", at: Dot(40.7323, -73.9874), meet: Self.morning + 86_400, zone: nil), jo = try #require(theirs.friends?.people.first); #expect(await theirs.does(.askAlong(jo.id, along)))
        let sent = await shelf.asked.compactMap { try? JSONSerialization.jsonObject(with: $0.body) as? [String: Any] }.last { $0["knock"] != nil }, ring = Ring(about: try #require(sent?["about"] as? String), knock: try #require(sent?["knock"] as? String))

        // A tap on the notification itself only shows what she asks.
        let looks = StallModel(crew: yours, clock: { Self.morning }) { _ in FakeWorld() }; await looks.opened(by: ring); #expect(looks.opens == along.id && looks.stall.together.isEmpty)
        // A guest signs in first, and then it's that very question that's up.
        let guest = StallModel(crew: yours, clock: { Self.morning }) { _ in Registrar() }; await guest.opened(by: ring); #expect(guest.stall.isGuest && guest.asksToSignIn && guest.opens == nil); await guest.account?.does(.join); try await until { guest.opens == along.id }; #expect(!guest.stall.isGuest && guest.stall.together.isEmpty)
        let m = StallModel(crew: yours, clock: { Self.morning }) { [near] _ in near }; await m.answer(reply, to: ring)
        #expect(m.stall.together.first?.state == (reply == .isIn ? .isIn : .cant)); #expect(m.stall.plan?.spot.name == (reply == .isIn ? "Lucky Fold" : nil)); #expect(m.opens == (reply == .isIn ? along.id : nil), "only a yes has something to show")
        await theirs.look(); #expect(theirs.friends?.asks.first?.isIn == (reply == .isIn))
        // Somebody else's knock says nothing here, and neither does this one once there's nobody it could be from.
        await m.answer(reply == .isIn ? .cant : .isIn, to: Ring(about: ring.about, knock: String(ring.knock.reversed()))); await theirs.look(); #expect(theirs.friends?.asks.map(\.isIn) == [reply == .isIn])
        await mine.does(.remove(try #require(mine.friends?.people.first?.id))); let gone = StallModel(crew: yours, clock: { Self.morning }) { _ in FakeWorld() }; await gone.answer(.isIn, to: ring); #expect(gone.stall.together.isEmpty && gone.stall.plan == nil)
        // Your letters to her are empty since you removed her, so what you said is gone as well, and the late yes never gets there.
        await theirs.look(); #expect(theirs.friends?.asks.map(\.isIn) == [nil])
    }

    // MARK: What iOS is asked for

    /// Nobody is asked anything for having friends. The plan says what it would be for, and the question comes from there.
    @Test func iOSIsAskedOnceItsClearWhatFor() async throws {
        let phone = StandInPhone(Lets(), agrees: true), crew = town(.all), m = await model(crew, FakeWorld(), phone); #expect(phone.asked.isEmpty && phone.bells == 0)
        await m.look(for: .minutes(25, .laterToday)); m.bring(maya); await m.yes(asking: [maya]); try await until { m.stall.plan.flatMap(m.alongside) == "Asked Maya. Your \(m.words.device) can say so when Maya answers." }; #expect(phone.asked.isEmpty && phone.bells == 0)
        await m.askToRemind(); #expect(phone.asked == ["notices"] && phone.bells == 1); #expect(try m.alongside(plan(m)) == "Asked Maya."); #expect(m.stall.receipt.contains { $0.to == "Apple" && $0.sent.hasPrefix("Asked what it calls this \(m.words.device),") }, "\(m.stall.receipt.map(\.sent))")
        // Once is enough for as long as the app is up, however often it's opened.
        await m.wake(); try await Task.sleep(for: .milliseconds(50)); #expect(phone.bells == 1)
    }
    /// Whoever has said yes to a friend reads what it would be for as well.
    @Test func soItIsForAYesToAFriend() async throws {
        let phone = StandInPhone(Lets(), agrees: true), m = await model(town(.asked), near, phone); await m.join(try #require(m.questions.first))
        try await until { m.stall.plan.flatMap(m.alongside) == "Maya knows you're in. Your \(m.words.device) can say so if Maya moves it." }; #expect(phone.asked.isEmpty && phone.bells == 0); await m.askToRemind(); #expect(phone.bells == 1); #expect(try m.alongside(plan(m)) == "Maya knows you're in.")
    }
    /// After a no nobody is told that this phone would ring, and the plan says where the answer will be.
    @Test func aNoIsANo() async throws {
        let phone = StandInPhone(Lets(notices: .no)), m = await model(town(.all), FakeWorld(), phone); await m.look(for: .minutes(25, .laterToday)); m.bring(maya); await m.yes(asking: [maya])
        try await until { m.stall.plan.flatMap(m.alongside) == "Asked Maya. Notifications are off, so there's no reminder, and you'll see the answer here." }; #expect(try m.unreminded(plan(m)) == nil, "it isn't said twice"); #expect(phone.asked.isEmpty && phone.bells == 0 && m.hearsFriends == .no)
        // And whoever has no friends in here never hears of any of it.
        let alone = await model(town(.nobody), FakeWorld(), StandInPhone()); #expect(alone.hearsFriends == nil && !alone.stall.receipt.contains { $0.to == "Apple" })
    }
}

/// What lies beside the bells for whatever opens a knock, and nothing else.
@Suite struct NameplatesTests {
    private let safe = MadeUpSafe(), all = [Knocker(name: "Maya", key: Data(repeating: 7, count: 32)), Knocker(name: "Sam", key: Data(repeating: 8, count: 32))]
    @Test func aNameAndABellForEachFriendAndNothingElse() throws {
        let plates = Nameplates(safe: safe.safe, place: "TEAM.app.sweetwalk.ios.knock"); plates.put(all); #expect(safe.kept.count == 1)
        let bytes = try #require(safe.kept.values.first), there = try #require(JSONSerialization.jsonObject(with: bytes) as? [[String: Any]]); #expect(there.allSatisfy { Set($0.keys) == ["name", "key"] } && there.count == 2); #expect(try JSONDecoder().decode([Knocker].self, from: bytes) == all)
        // In the place it shares and on this phone alone, for as soon as somebody has unlocked it once. Nothing about it goes to another device.
        let added = try #require(safe.asked.last { $0.what == "add" }?.how); #expect(added["svce"] == Knocker.place && added["agrp"] == "TEAM.app.sweetwalk.ios.knock" && added["pdmn"] == "cku" && added["sync"] == nil)
        // The ones from before are gone first, and with nobody left there's nothing.
        plates.put([all[1]]); #expect(try safe.kept.values.map { try JSONDecoder().decode([Knocker].self, from: $0) } == [[all[1]]]); plates.put([]); #expect(safe.kept.isEmpty && safe.asked.map(\.what) == ["lose", "add", "lose", "add", "lose"])
    }
    /// Somebody with one friend, who takes a while to forget about her.
    private actor Few: Crew {
        private var all = [Knocker(name: "Maya", key: Data(repeating: 7, count: 32))], isFree = false, waits: CheckedContinuation<Void, Never>?
        func known() -> Friends? { nil }; func hasNobody() -> Bool { all.isEmpty }; func look() throws -> Friends { Friends() }; func does(_ deed: Deed) throws -> Friends { Friends() }; func link() throws -> URL { throw NotDone() }; func open(_ link: URL) throws -> Friends { Friends() }
        func knockers() -> [Knocker]? { all }
        func rename() { all[0] = Knocker(name: "Maya L", key: all[0].key) }
        func forget() async { if !isFree { await withCheckedContinuation { waits = $0 } }; all = [] }
        func letGo() { isFree = true; waits?.resume(); waits = nil }
    }
    /// They're written when they change, and gone the moment everything is erased, however long the rest of that takes.
    @MainActor @Test func theyFollowYourFriends() async throws {
        let crew = Few(), book = FriendBook(crew, plates: Nameplates(safe: safe.safe, place: "x")); func adds() -> Int { safe.asked.count { $0.what == "add" } }
        await book.look(); try await until { adds() == 1 }; await book.look(); await book.look(); #expect(adds() == 1, "nothing has changed"); await crew.rename(); await book.look(); try await until { adds() == 2 }
        let erasing = Task { await book.forget() }; try await until { safe.kept.isEmpty }; await crew.letGo(); await erasing.value; #expect(safe.kept.isEmpty && adds() == 2)
    }
}
