import Foundation
import Testing
@testable import SweetWalkCore

/// The examples in `shared/permit.json`, which the helper is tested against too.
struct PermitFile: Decodable {
    struct Bad: Decodable { var why: String, proof: PermitAsk }
    struct Each: Decodable { var least, most, step: Int }
    var key: String, purse: UUID, now: Date, stays: Double, each: Each, answers: [PermitSays], good: [PermitAsk], refused: [Bad]
    static var bytes: Data { try! Data(contentsOf: repo.appending(path: "shared/permit.json")) }
    static let kept = try! RunnerJSON.decoder.decode(PermitFile.self, from: bytes)
}

/// A yes in advance: how it's turned on and off, what goes in under it, and everything that's still asked about.
struct PermitTests {
    private let file = PermitFile.kept
    static let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private var words: Words { Self.words }
    private func reopened(_ s: Stall) throws -> Stall { try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)) }

    /// Somebody who's signed in and lets their helper spend that much a week, and nothing else is on yet.
    private static func member(week: Int = 4000, _ s: Stall? = nil) -> Stall {
        var s = s ?? offered(site: "https://luckyfold.example/"); s.rules.week = week; let pen = try! s.pen(from: FakePens(), now: at(9)); s.account = Account(purse: pen.number, since: at(8), looked: at(9)); return s
    }
    /// The same after their yes, and our server has it.
    private static func on(_ each: Int = 1500, week: Int = 4000, _ s: Stall? = nil) -> Stall {
        var s = member(week: week, s); let ask = try! s.letItOrder(upTo: each, pens: FakePens(), now: at(9))!; s.hears(PermitSays(on: ask.turnsOn), to: ask); return s
    }
    /// A walk that begins right now, with what the helper found on their site standing on its card as they said "Let's go".
    private static func off(_ each: Int = 1500, week: Int = 4000, cents: Int = 950, to order: Int? = nil, items: [String] = ["dumplings"], change: (inout Stall) -> Void = { _ in }) -> Stall {
        var s = on(each, week: week); s.sendRunner(); AheadTests.hear(&s, order: .init(state: .none, items: ["dumplings"], cents: cents)); change(&s); s.yes(now: at(9), calendar: cal)
        if let order { s.run!.news!.order.cents = order }; if items != ["dumplings"] { s.run!.news!.order.items = items }
        s.setOff(now: at(12, 30)); s.ordersByItself(pens: FakePens(), now: at(12, 30), calendar: cal); return s
    }
    private static func sent(_ s: inout Stall) -> RunnerAsk.Trip? { if let ask = s.toSay, case .go(let trip) = s.withPurse(ask, now: at(12, 30)) { trip } else { nil } }
    private static func answer(_ s: inout Stall, _ state: RunnerNews.Order.State, cents: Int = 950, rule: String? = nil, now: Date = at(12, 31)) {
        guard let ask = s.toSay, let id = s.run?.id else { Issue.record("nothing was said"); return }
        s.hear(RunnerNews(trip: id, state: .back, errands: [Errand(at: now, did: "Order dumplings for $9.50 by itself", ok: rule == nil, rule: rule, why: rule == nil ? nil : "Not what you let it do by itself")], order: .init(state: state, items: ["dumplings"], cents: cents, ready: state == .placed ? at(12, 44) : nil)), to: s.withPurse(ask, now: now), now: now, calendar: cal)
    }

    // MARK: What's signed

    /// Character for character what the helper's own examples say. A text that both sides write differently is one that nobody can turn off.
    @Test func bothTextsAreWrittenTheOneWayThereIs() throws {
        struct Only: Pen { var key = Data(), saved = Data(), number = UUID(); func sign(_ text: Data) throws -> Data { Data() } }
        for good in file.good {
            if let on = good.turnsOn { #expect(try PermitAsk.on(on, with: Only(), now: file.now - 2).say == good.say && good.turnsOff == nil) }
            else { let id = try #require(good.turnsOff); #expect(try [file.now - 2, file.now - (3 * 86400 + 11 * 3600 + 600)].contains { try PermitAsk.off(id, with: Only(), now: $0).say == good.say }) }
        }
        #expect(file.good.filter { $0.turnsOn != nil }.count == 3 && Permit.lasts == file.stays && Permit.amounts == Array(stride(from: file.each.least, through: file.each.most, by: file.each.step)))
        // What isn't written that way says nothing, whoever signed it.
        let signatures = ["up to more than what was signed", "turned on more than two minutes ago", "turned on in the future", "turned off in the future", "another phone's key put next to it", "no signature"]
        for bad in file.refused where !signatures.contains(bad.why) { #expect(bad.proof.turnsOn == nil && bad.proof.turnsOff == nil, "\(bad.why)") }
    }
    @Test func itTravelsTheWayBothSidesAgreed() throws {
        let whole = try #require(JSONSerialization.jsonObject(with: PermitFile.bytes) as? [String: Any]), ask = try #require(whole["ask"] as? [String: Any])
        for good in file.good {
            let sent = try #require(JSONSerialization.jsonObject(with: RunnerJSON.encoder.encode(RunnerAsk.permit(good))) as? [String: Any])
            #expect(NSDictionary(dictionary: sent) == NSDictionary(dictionary: ask.merging(["say": good.say, "key": good.key, "sig": good.sig]) { $1 })); #expect(try RunnerJSON.decoder.decode(RunnerAsk.self, from: RunnerJSON.encoder.encode(RunnerAsk.permit(good))) == .permit(good))
        }
        #expect(file.answers.map(\.on?.each) == [1500, nil] && file.answers[0].on == file.good[0].turnsOn); #expect(throws: (any Error).self) { try RunnerJSON.decoder.decode(PermitSays.self, from: Data("{}".utf8)) }
    }

    /// What something that changes it hands back, when it has to be there.
    private static func need<T>(_ s: inout Stall, _ what: (inout Stall) throws -> T?) throws -> T { let it = try what(&s); return try #require(it) }

    // MARK: On, and off

    @Test func itsOffUntilTheyHaveSaidYesAndOurServerHasIt() throws {
        var s = Self.member(); #expect(s.permit(now: at(9)) == nil && s.advance == nil && s.mayLetItOrder)
        let ask = try Self.need(&s) { try $0.letItOrder(upTo: 1500, pens: FakePens(), now: at(9)) }, new = try #require(ask.turnsOn)
        #expect(new.each == 1500 && new.until == at(9) + 30 * 86400); #expect(s.permit(now: at(9)) == nil, "it's only on its way")
        s.hears(PermitSays(on: new), to: ask); #expect(s.permit(now: at(9)) == new); s = try reopened(s); #expect(s.permit(now: at(9)) == new && s.saysItsOff(now: at(9)) == nil)
        #expect(s.permit(now: new.until) == nil && s.ranOut(now: new.until) == new.until, "after thirty days it's off, and it says until when it was on"); #expect(words.lets(s, now: new.until) == "It was on until June 11.")
        // Without an account, or with nothing to spend, there's nothing to turn on. Neither is there an amount that isn't on the slider.
        var guest = offered(); guest.rules.week = 4000; var nothing = Self.member(week: 0); for each in [400, 1550, 2600] { #expect(try s.letItOrder(upTo: each, pens: FakePens(), now: at(9)) == nil) }
        #expect(try guest.letItOrder(upTo: 1500, pens: FakePens(), now: at(9)) == nil && nothing.letItOrder(upTo: 1500, pens: FakePens(), now: at(9)) == nil && !guest.mayLetItOrder && !nothing.mayLetItOrder)
    }
    /// No answer, or another one than what they signed. Nobody knows what's on over there, so here it's off, and that's what is said next.
    @Test func whateverIsntExactlyWhatTheySignedIsOff() throws {
        for said in [nil, PermitSays(on: nil), PermitSays(on: Permit(id: UUID(), each: 1500, until: at(9) + Permit.lasts))] {
            var s = Self.member(); let ask = try Self.need(&s) { try $0.letItOrder(upTo: 1500, pens: FakePens(), now: at(9)) }; s.hears(said, to: ask); #expect(s.permit(now: at(9)) == nil)
            let off = try Self.need(&s) { try $0.saysItsOff(now: at(9)) }; #expect(off.turnsOff == ask.turnsOn?.id); s.hears(nil, to: off); #expect(s.saysItsOff(now: at(9)) == off, "and again, until somebody has heard it"); s.hears(PermitSays(on: nil), to: off); #expect(s.advance == nil)
        }
        // The app was closed while their yes was on its way.
        var s = Self.member(); let ask = try Self.need(&s) { try $0.letItOrder(upTo: 1500, pens: FakePens(), now: at(9)) }; s = try reopened(s); #expect(s.permit(now: at(9)) == nil && s.saysItsOff(now: at(9))?.turnsOff == ask.turnsOn?.id)
    }
    @Test func anotherAmountTakesThePlaceOfTheOneBefore() throws {
        var s = Self.on(1500); let was = try #require(s.permit(now: at(9))), ask = try Self.need(&s) { try $0.letItOrder(upTo: 700, pens: FakePens(), now: at(10)) }; #expect(s.permit(now: at(10)) == nil)
        s.hears(PermitSays(on: ask.turnsOn), to: ask); #expect(s.permit(now: at(10))?.each == 700 && s.permit(now: at(10))?.id != was.id && s.saysItsOff(now: at(10)) == nil)
    }
    /// All the ways it ends. Our server hears of each, also once the key is gone that it was signed with.
    @Test func itEndsWithWhateverItHangsOn() throws {
        let ends: [(String, (inout Stall) -> Void)] = [("the switch", { $0.takesBackTheYes() }), ("nothing for the week", { $0.rules.week = 0 }), ("signed out at Apple", { $0.stopsAtApple() }), ("everything erased", { $0.forgetEverything() })]
        for (why, end) in ends {
            var s = Self.off(); let id = try #require(s.permit(now: at(12, 30))?.id); Self.answer(&s, .waiting); end(&s)
            #expect(s.permit(now: at(12, 30)) == nil, "\(why)"); s = try reopened(s); #expect(s.saysItsOff(now: at(12, 30))?.turnsOff == id, "\(why)"); #expect(why == "everything erased" || s.run?.isOff == true, "\(why): what hadn't gone in is called off")
            // Once everything is erased the phone knows of no trip any more, and the word that it's off is what stops the order at our server.
            if why == "everything erased" { #expect(s.toSay == nil) } else if case .stop = s.toSay {} else { Issue.record("\(why): \(String(describing: s.toSay))") }
        }
        // What has gone in already stays. It's called off by hand, like any other.
        var placed = Self.off(); Self.answer(&placed, .placed); placed.takesBackTheYes(); #expect(placed.run?.isOff == false && placed.toSay == nil)
    }

    // MARK: What goes in

    @Test func whatStoodOnTheCardGoesInOnceTheyveSetOff() throws {
        var s = Self.on(); s.sendRunner(); AheadTests.hear(&s, order: .init(state: .none, items: ["dumplings"], cents: 950)); let o = try #require(s.current)
        #expect(s.byItself(on: o, now: at(9)).map { words.byItself($0, on: o) } == "Ordered when you leave: dumplings, $9.50"); s.yes(now: at(9), calendar: cal)
        guard case .byItself(let deal)? = s.ahead(now: at(9), calendar: cal) else { Issue.record("\(String(describing: s.ahead(now: at(9), calendar: cal)))"); return }
        let says = words.proposal(.byItself(deal), for: s.plan!, s.run); #expect(says.heading == "Your helper orders this when you leave" && says.text == "Dumplings, $9.50. You pay there." && says.button == nil)
        let went1 = s.ordersByItself(pens: FakePens(), now: at(9), calendar: cal); #expect(!went1 && s.run?.isWanted == false, "they haven't left yet"); s.setOff(now: at(12, 30)); let went2 = s.ordersByItself(pens: FakePens(), now: at(12, 30), calendar: cal); #expect(went2)
        // A yes like any other: this trip, this shop, these things, this price. And it says that nobody tapped for it.
        let trip = try #require(Self.sent(&s)), yes = try #require(trip.yes), id = try #require(s.permit(now: at(12, 30))?.id); #expect(yes.deal == deal && yes.under == id && deal.items == ["dumplings"] && deal.cents == 950 && trip.week == 4000)
        let went3 = s.ordersByItself(pens: FakePens(), now: at(12, 31), calendar: cal); #expect(!went3, "once"); Self.answer(&s, .placed)
        #expect(words.did(s.errands.last!) == "Order dumplings for $9.50 by itself, up to $15"); let run = try Self.need(&s) { try $0.toldOnce(now: at(12, 32)) }, note = words.ordered(run)
        #expect(note.title == "Ordered at Lucky Fold" && note.body == "Dumplings, $9.50. Ready at 12:44. Your helper ordered it by itself, up to $15."); #expect(s.toldOnce(now: at(12, 33)) == nil)
        #expect(words.heading(run) == "Ordered at Lucky Fold" && words.runner(run) == "Dumplings, $9.50, by itself, up to $15. Ready at 12:44. You pay when you get there.")
        #expect(s.mayCallItOff); s.callsItOff(); #expect(s.toSay == .stop(trip.trip)); Self.answer(&s, .cancelled); #expect(s.run?.order == .cancelled)
        if case .walking = s.phase {} else { Issue.record("the walk goes on") }
    }
    /// A tap is still a tap, and nothing about it says that it wasn't one.
    @Test func whatTheyTapForIsTheirsAlone() throws {
        var s = Self.on(500); s.sendRunner(); AheadTests.hear(&s, order: .init(state: .none, items: ["dumplings"], cents: 950)); #expect(s.byItself(on: s.current!, now: at(9)) == nil, "it's more than they let it"); s.yes(now: at(9), calendar: cal)
        s.haveItReady(); #expect(s.run?.yes?.under == nil && s.run?.alone == nil && s.run?.yes?.deal?.cents == 950); Self.answer(&s, .waiting); s.setOff(now: at(12, 30)); let went4 = s.ordersByItself(pens: FakePens(), now: at(12, 30), calendar: cal); #expect(!went4); #expect(!s.mayCallItOff)
    }
    /// All that makes it ask. Nothing goes in by itself, and as long as there's still something to say yes to, it's on offer with a tap.
    @Test func everythingElseIsAskedAbout() throws {
        #expect(Self.off().run?.isWanted == true && Self.off(to: 900).run?.yes?.deal?.cents == 900, "cheaper is fine")
        let asks: [(String, Stall)] = [("a higher price", Self.off(to: 951)), ("something else", Self.off(items: ["noodles"])), ("two of them", Self.off(items: ["dumplings", "dumplings"])), ("more than the week has room for", Self.off(week: 500)),
            ("they asked to be asked", { var s = Self.off(); s = Self.on(1500); s.sendRunner(); AheadTests.hear(&s, order: .init(state: .none, items: ["dumplings"], cents: 950)); s.yes(now: at(9), calendar: cal); s.asksThisTime(); s.setOff(now: at(12, 30)); s.ordersByItself(pens: FakePens(), now: at(12, 30), calendar: cal); return s }()),
            ("past fifty dollars", Self.off(week: 20_000) { $0.spend(cents: 4100, at: at(8)) }), ("it isn't on", Self.off() { $0.takesBackTheYes() }), ("nobody knew a price on the card", Self.off(cents: 0, to: 950))]
        for (why, s) in asks { #expect(s.run?.isWanted == false && s.run?.yes == nil && s.toSay == nil, "\(why)") }
        for why in ["a higher price", "something else", "they asked to be asked"] { let s = asks.first { $0.0 == why }!.1; if case .ready? = s.ahead(now: at(12, 31), calendar: cal) {} else { Issue.record("\(why): \(String(describing: s.ahead(now: at(12, 31), calendar: cal)))") } }
        // Nor does the card promise anything that takes the week past fifty dollars, however much they let it spend.
        var near = Self.on(week: 20_000); near.sendRunner(); AheadTests.hear(&near, order: .init(state: .none, items: ["dumplings"], cents: 950)); near.spend(cents: 4000, at: at(8)); #expect(near.byItself(on: near.current!, now: at(9)) != nil); near.spend(cents: 100, at: at(8)); #expect(near.byItself(on: near.current!, now: at(9)) == nil)
        // Rain, somebody else along, and a place that's shut by then.
        var wet = Self.on(); wet.sendRunner(); AheadTests.hear(&wet, order: .init(state: .none, items: ["dumplings"], cents: 950)); var o = try #require(wet.current); #expect(wet.byItself(on: o, now: at(9)) != nil)
        o.outlook = .init(asked: at(9), mayOrder: false); #expect(wet.byItself(on: o, now: at(9)) == nil); o.outlook = nil; #expect(wet.byItself(on: o, now: at(9)) == nil); o = try #require(wet.current); o.company = "Sam"; #expect(wet.byItself(on: o, now: at(9)) == nil || o.friend == nil)
        wet.yes(now: at(9), calendar: cal); if case .going(var plan) = wet.phase { plan.outlook = .init(asked: at(12), mayOrder: false); wet.phase = .going(plan) }; wet.setOff(now: at(12, 30)); let wentOut = wet.ordersByItself(pens: FakePens(), now: at(12, 30), calendar: cal); #expect(!wentOut)
    }
    /// Our server or the rules don't let it. Nothing was ordered, the same thing is one tap away, and when it's because the yes in advance doesn't count any more, it's off here too.
    @Test func whatTheRulesStopIsAskedAboutInstead() throws {
        for (rule, stays) in [("r9-permit-in-force", false), ("r9-exactly-that-permit", true), ("r9-permit-asked-once", true)] {
            var s = Self.off(); Self.answer(&s, .refused, rule: rule); #expect((s.permit(now: at(12, 32)) != nil) == stays, "\(rule)")
            guard case .ready(let deal, _)? = s.ahead(now: at(12, 32), calendar: cal) else { Issue.record("\(rule): \(String(describing: s.ahead(now: at(12, 32), calendar: cal)))"); continue }
            let went5 = s.ordersByItself(pens: FakePens(), now: at(12, 32), calendar: cal); #expect(!went5, "it doesn't try again"); s.haveItReady(deal, pens: FakePens(), now: at(12, 32)); let trip = try #require(Self.sent(&s)); #expect(trip.yes?.under == nil && trip.yes?.deal == deal)
        }
        // The price has gone up in the meantime, and the helper says so. That's a question, as it always was.
        var dear = Self.off(); Self.answer(&dear, .changed, cents: 1050); #expect(dear.run?.snag(isSilent: false) == .changed && !dear.ordersByItself(pens: FakePens(), now: at(12, 32), calendar: cal))
        #expect(words.trouble(.changed, dear.run!, dear.deal).text == "It was $9.50 when you said you'd go, so your helper didn't order it.")
    }

    /// At a real restaurant the cart is ready and the page to pay on is a tap away. Nobody tells us what comes of that, so until then nothing says ordered, bought or paid.
    @Test func atARealRestaurantItGoesAsFarAsTheirPage() throws {
        var s = Self.on(1500, week: 4000, SellerTests.offer()); let o = try #require(s.current); #expect(o.sale != nil && s.byItself(on: o, now: at(9)).map { words.byItself($0, on: o) }?.hasPrefix("Cart ready when you leave: ") == true, "their own menu has the price already")
        SellerTests.tell(&s, .none); s.yes(now: at(9), calendar: cal); #expect(words.proposal(s.ahead(now: at(9), calendar: cal)!, for: s.plan!, s.run).text.contains("It gets your cart ready, and you pay on their page at Square."))
        s.setOff(now: at(12, 30)); let went6 = s.ordersByItself(pens: FakePens(), now: at(12, 30), calendar: cal); #expect(went6); #expect(s.toldOnce(now: at(12, 30)) == nil); SellerTests.tell(&s, .unpaid); #expect(s.waitsForItsPage && s.toldOnce(now: at(12, 31)) == nil, "without the page there's nothing to tell")
        s.hear(SellerTests.said(.unpaid, s)); let run = try Self.need(&s) { try $0.toldOnce(now: at(12, 31)) }, note = words.ordered(run), board = words.paying(.unpaid, run, now: at(12, 31)); #expect(run.checkout(now: at(12, 31)) != nil && note.title == "Your cart at Lucky Fold is ready" && words.heading(run) == note.title)
        for said in [note.title, note.body, board.spoken, board.text, board.note ?? "", words.heading(run) ?? "", words.runner(run) ?? ""] { for claim in ["ordered", "bought", "paid"] { #expect(!said.localizedCaseInsensitiveContains(claim), "\(said)") } }
        #expect(note.body.contains("Pay on their page") && note.body.hasSuffix("by itself, up to $15.") && board.note?.contains("by itself, up to $15.") == true); #expect(s.mayCallItOff)
        // Once they've seen the page it's between the two of them.
        s.opens(run.checkout(now: at(12, 31))!); #expect(!s.mayCallItOff)
    }

    // MARK: Walks that begin right now

    /// "Let's go" is off at once, and the price often comes in after that. It used to be offered to nobody.
    @Test func aWalkThatBeginsRightNowCanHaveSomethingReadyToo() throws {
        for lets in [false, true] {
            var s = lets ? Self.on() : Self.member(); guard case .offer(var o) = s.phase else { Issue.record("no offer"); return }; o.leave = at(9); o.isNow = true; s.phase = .offer(o); s.sendRunner(); s.yes(now: at(9), calendar: cal); s.setOff(now: at(9))
            guard case .walking = s.phase else { Issue.record("\(s.phase)"); return }
            #expect(s.ahead(now: at(9), calendar: cal) == nil, "nobody has answered yet"); AheadTests.hear(&s, order: .init(state: .none, items: ["dumplings"], cents: 950))
            let went7 = s.ordersByItself(pens: FakePens(), now: at(9, 1), calendar: cal); #expect(!went7, "no price stood on the card, so it asks, whatever they let it")
            guard case .ready(let deal, _)? = s.ahead(now: at(9, 1), calendar: cal) else { Issue.record("\(String(describing: s.ahead(now: at(9, 1), calendar: cal)))"); return }
            #expect(s.ahead(now: at(9, 13), calendar: cal) == nil, "a minute before they're there nobody has to order ahead")
            s.haveItReady(deal, pens: FakePens(), now: at(9, 1)); let trip = try #require(Self.sent(&s)); #expect(trip.yes?.deal == deal && trip.yes?.under == nil)
        }
    }
    /// They've said "I'll go" to it for later, didn't tap for the order, and left. That was a no, and it stays one.
    @Test func whoeverLeftWithoutATapIsntAskedAgain() {
        var s = Self.member(); s.sendRunner(); AheadTests.hear(&s, order: .init(state: .none, items: ["dumplings"], cents: 950)); s.yes(now: at(9), calendar: cal); s.setOff(now: at(12, 20)); #expect(s.ahead(now: at(12, 21), calendar: cal) == nil && s.deal == nil)
    }

    /// In practice it's the same yes, with a key of its own and no account, at the one shop that's made up.
    @Test func inPracticeItCanBeTriedWithTestMoney() throws {
        let there = PracticeFile.place(.open), words = PracticeTests.words; var s = try #require(Stall(practising: there, now: at(9), byItself: true)); #expect(s.mayLetItOrder && s.signedIn == nil && s.permit(now: at(9)) == nil)
        AheadTests.hear(&s, order: .init(state: .none, items: [there.item], cents: there.cents)); if case .ready? = s.ahead(now: at(9), calendar: cal) {} else { Issue.record("without that yes it asks") }
        let ask = try Self.need(&s) { try $0.letItOrder(upTo: 1500, pens: FakePens(), now: at(9)) }; s.hears(PermitSays(on: ask.turnsOn), to: ask); guard case .byItself? = s.ahead(now: at(9), calendar: cal) else { Issue.record("\(String(describing: s.ahead(now: at(9), calendar: cal)))"); return }
        s.setOff(now: at(9)); let went8 = s.ordersByItself(pens: FakePens(), now: at(9), calendar: cal); #expect(went8 && s.run?.yes?.under == ask.turnsOn?.id); #expect(words.lettingItOrder(upTo: 1500, week: Rules.practiceWeek).contains { $0.name == "Nobody is charged" && $0.text.contains("test card") })
        s.leavesPractice(now: at(9, 1)); s.takesBackTheYes(); #expect(s.saysItsOff(now: at(9, 1))?.turnsOff == ask.turnsOn?.id)
        // The other way in is as it always was.
        var tapped = try #require(Stall(practising: there, now: at(9))); #expect(tapped.current?.stood == nil); AheadTests.hear(&tapped, order: .init(state: .none, items: [there.item], cents: there.cents)); if case .ready? = tapped.ahead(now: at(9), calendar: cal) {} else { Issue.record("it asks") }
    }

    // MARK: Beside a call

    /// A call that somebody tapped for, and the shop has taken the order for that much.
    private static func phoned(_ cents: Int, trip: UUID = UUID()) throws -> Phoning {
        let number = PlaceCard.Call(by: .site, number: Number(["503", "555", "0142"])!), call = try #require(Call(trip: trip, shop: "luckyfold.example", number: number.number, items: ["dumplings"], most: 2500, starts: at(9, 30), name: "Sam", now: at(9)))
        var it = try #require(Phoning(call, at: number, with: FakePens().new(), now: at(9))); it.hear(CallNews(trip: trip, state: .ordered, cents: cents, ready: at(9, 20)), now: at(9, 1)); return it
    }
    /// There's one week, and what was ordered by phone is in it. An order that doesn't fit beside that isn't made by itself. The other way round our server says what's left of the week (`Call.Week`).
    @Test func aCallAndAnOrderByItselfShareTheWeek() throws {
        for (cents, goes) in [(1050, true), (1051, false)] { let one = try Self.phoned(cents), s = Self.off(week: 2000) { $0.spent(on: one) }; #expect((s.run?.yes?.under != nil) == goes, "$9.50 beside \(cents)") }
        // And past $50 it asks, whatever they let it spend.
        for (cents, goes) in [(2050, true), (2051, false)] { let two = try [Self.phoned(cents), Self.phoned(2000)], s = Self.off(week: 20_000) { for one in two { $0.spent(on: one) } }; #expect((s.run?.yes?.under != nil) == goes, "\(cents)") }
    }
    /// It's to orders and to nothing else: what's signed under it is no yes to a call. And one trip has a call or an order, so after a call nothing is ordered by itself there.
    @Test func itHasNobodyPhonedAndOrdersNothingBesideACall() throws {
        let there = PracticeFile.place(.open); var s = try #require(Stall(practising: there, now: at(9), byItself: true)); AheadTests.hear(&s, order: .init(state: .none, items: [there.item], cents: there.cents))
        let ask = try Self.need(&s) { try $0.letItOrder(upTo: 1500, pens: FakePens(), now: at(9)) }; s.hears(PermitSays(on: ask.turnsOn), to: ask); var called = s; called.phoned(try Self.phoned(165, trip: try #require(s.run?.id)))
        s.setOff(now: at(9)); let went = s.ordersByItself(pens: FakePens(), now: at(9), calendar: cal), yes = try #require(s.run?.yes); #expect(went && yes.under == ask.turnsOn?.id && yes.call == nil)
        #expect(called.permit(now: at(9)) != nil); if case .ready? = called.ahead(now: at(9), calendar: cal) {} else { Issue.record("it takes a tap from here on") }
        called.setOff(now: at(9)); let wentToo = called.ordersByItself(pens: FakePens(), now: at(9), calendar: cal); #expect(!wentToo && called.run?.yes == nil)
    }
    /// At the shop for test money Square's test card pays. There's no page and no board, it says so wherever it says that it's ordered, and called off the money goes back like any other.
    @Test func atTheShopForTestMoneyTheTestCardPays() throws {
        func answer(_ s: inout Stall, _ state: RunnerNews.Order.State) { let ask = s.toSay!; s.hear(RunnerNews(trip: s.run!.id, state: .back, order: .init(state: state, items: ["dumplings"], cents: 950, pay: true)), to: s.withPurse(ask, now: at(12, 31)), now: at(12, 31), calendar: cal) }
        func says(_ state: RunnerPay.State, _ s: Stall) throws -> RunnerPay { var pay = try #require(PayFile.pay.first { $0.state == state && $0.test == true }); pay.trip = s.run!.id; if pay.ready != nil { pay.ready = at(12, 44) }; return pay }
        for state in [RunnerNews.Order.State.placed, .unpaid] {
            var s = Self.off(); answer(&s, state); let id = s.run!.id, early = s.toldOnce(now: at(12, 31)); #expect(early == nil && s.toSay == .pay(id) && s.waitsForItsPage, "what it's paid with is asked first"); #expect(s.run?.due(now: at(12, 31)) == nil)
            s.hear(try says(.asking, s)); #expect(s.run?.due(now: at(12, 31)) == nil && s.toSay == .pay(id) && s.waitsForItsPage && words.runner(s.run!) == "Paying with Square's test card.")
            s.hear(try says(.paid, s)); s = try reopened(s); let run = try #require(s.run); #expect(run.due(now: at(12, 31)) == nil && s.toSay == nil && run.isTest == true && run.order == .placed && run.checkout(now: at(12, 31)) == nil)
            #expect(words.runner(run) == "Dumplings, $9.50, by itself, up to $15. Ready at 12:44. Paid with Square's test card.\(Words.newLine)Say 4207 at the counter."); #expect(words.pickUp(run)?.hasPrefix("Dumplings, $9.50. Paid with Square's test card.") == true && words.counter(run, now: at(12, 31))?.note.hasSuffix("Paid with Square's test card.") == true)
            let told = try Self.need(&s) { try $0.toldOnce(now: at(12, 32)) }; #expect(words.ordered(told).title == "Ordered at Lucky Fold" && words.ordered(told).body.contains("Paid with Square's test card.") && !s.waitsForItsPage)
            #expect(s.mayCallItOff); s.callsItOff(); #expect(s.toSay == .stop(id)); answer(&s, .cancelled); s.hear(PayTests.said(.back, on: s)); #expect(s.run?.ending == .cancelled && words.runner(s.run!)?.contains("Square is sending all of your money back") == true)
        }
        // Somebody taps for it: the page and the boards are what they always were. And at a real shop nobody believes in test money.
        var tapped = PayTests.left(); tapped.hear(PayTests.said(.paid, on: tapped)); #expect(tapped.run?.due(now: at(12, 31)) == .paid && words.runner(tapped.run!)?.contains("test card") == false)
        var real = PayTests.offeredAtARealShop(); real.hear(try says(.paid, real)); #expect(real.run?.order == .unsure && real.run?.pay?.number == nil && real.run?.pay?.test == nil && real.run?.isTest != true)
    }

    // MARK: In words

    /// All of it stands on the board before the yes, in both languages.
    @Test func theBoardSaysAllOfIt() {
        let all = (words.lettingItOrder(upTo: 1500, week: 20_000).flatMap { [$0.name, $0.text] } + [words.letIt(upTo: 1500)]).joined(separator: " "); for part in ["when you set off", "when you said you'd go", "One order a walk", "$15", "$50 in seven days", "new price", "another item", "rain", "a friend", "At the counter", "their Square page", "stop it any time", "30 days"] { #expect(all.contains(part), "\(part)") }
        #expect(words.letIt(upTo: 700) == "Yes, up to $7 an order")
        Tongue.$pretend.withValue(.spanish) { let es = Words(calendar: cal, locale: Locale(identifier: "es_US")); #expect(es.letIt(upTo: 700) == "Sí, hasta $7 por pedido" && es.lettingItOrder(upTo: 1500, week: 4000)[0].text == "Lo que había cuando dijiste que ibas. Un pedido por paseo, como mucho $40 en siete días.") }
    }
    @Test func itNeverSaysThatItAsksWhenItDoesnt() {
        let off = Self.member(), on = Self.on(); #expect(words.asks(off, now: at(9)) == words.asksFirst && words.helps(off, now: at(9)).contains(words.asksFirst))
        for said in [words.asks(on, now: at(9)), words.helps(on, now: at(9))] { #expect(!said.contains(words.asksFirst) && said.contains("$15"), "\(said)") }
    }
}
