import Foundation
import Testing
@testable import SweetWalkCore

/// What both sides agreed on about paying at Square: `paying` in `shared/runner.json`. The helper is tested against the same examples.
struct PayFile {
    static var kept: [String: Any] { (try! JSONSerialization.jsonObject(with: Data(contentsOf: repo.appending(path: "shared/runner.json"))) as! [String: Any])["paying"] as! [String: Any] }
    static func all(_ name: String) -> [[String: Any]] { kept[name] as! [[String: Any]] }
    static func bytes(_ message: Any) -> Data { try! JSONSerialization.data(withJSONObject: message, options: [.sortedKeys, .withoutEscapingSlashes]) }
    /// The examples of how it can stand, the way the app reads them.
    static let pay = all("pay").map { try! RunnerJSON.decoder.decode(RunnerPay.self, from: bytes($0)) }
}

/// Paying for an order on Square's own page: what's said, what's opened, how it stands, and the words for that.
struct PayTests {
    private func reads<T: Codable>(_ type: T.Type, _ message: [String: Any]) throws -> String { String(decoding: try RunnerJSON.encoder.encode(RunnerJSON.decoder.decode(type, from: PayFile.bytes(message))), as: UTF8.self) }

    // MARK: What both sides agreed on

    @Test func everythingIsWrittenTheWayBothSidesAgreed() throws {
        let asks = PayFile.all("asks"), news = PayFile.all("news"), pay = PayFile.all("pay"); #expect(asks.count == 4 && news.count == 7 && pay.count == 14)
        for ask in asks { #expect(try reads(RunnerAsk.self, ask) == String(decoding: PayFile.bytes(ask), as: UTF8.self)) }
        for said in news { #expect(try reads(RunnerNews.self, said) == String(decoding: PayFile.bytes(said), as: UTF8.self)) }
        for said in pay { #expect(try reads(RunnerPay.self, said) == String(decoding: PayFile.bytes(said), as: UTF8.self)) }
        #expect(Set(PayFile.pay.map(\.state)) == Set(RunnerPay.State.allCases).subtracting([.theirs]), "there's an example of everything it can be at the shop to practice at")
        #expect(PayFile.kept["every"] as? Double == RunnerPay.every && PayFile.kept["hosts"] as? [String] == Checkout.hosts)
    }
    @Test func whatNobodyMaySayIsRefused() throws {
        let all = PayFile.all("refused"); #expect(all.count == 7)
        for bad in all { #expect(throws: (any Error).self, "\(bad["why"]!)") { try RunnerJSON.decoder.decode(RunnerAsk.self, from: PayFile.bytes(bad["ask"]!)) } }
    }
    /// It can open that page, and says so where the price is asked for and where they set off, and nowhere else.
    @Test func itSaysThatItCanPayWhereThatMatters() throws {
        let id = UUID(), trip = RunnerAsk.Trip(trip: id, want: "dumplings", items: [], place: .init(name: "Lucky Fold", site: "https://luckyfold.example/", area: "45.52,-122.68"), leave: at(12, 30), minutes: 14)
        func says(_ ask: RunnerAsk) throws -> Bool? { try #require(JSONSerialization.jsonObject(with: RunnerJSON.encoder.encode(ask)) as? [String: Any])["pays"] as? Bool }
        #expect(try says(.go(trip)) == true && says(.off(id)) == true)
        for ask in [RunnerAsk.news(id), .pay(id), .stop(id), .rules] { #expect(try says(ask) == nil, "\(ask)") }
        #expect(RunnerAsk.pay(id).isJustAsking && !RunnerAsk.off(id).isJustAsking)
    }

    // MARK: What may be opened

    @Test func onlySquaresOwnPageIsEverOpened() throws {
        let links = PayFile.kept["links"] as! [String: [String]], good = links["good"]!, bad = links["refused"]!; #expect(good.count == 2 && bad.count == 12)
        #expect(good.map { Checkout($0)?.url.absoluteString } == good && good.map { Checkout($0)?.isTest } == [false, true], "and it's known which money it's for")
        for link in bad { #expect(Checkout(link) == nil, "\(link)") }
    }
    /// Others that somebody could think of. The first thing after https:// has to be one of the two names, whole, and then a slash.
    @Test(arguments: [
        "https://squarę.link/u/x", "https://sq\u{0075}\u{0430}re.link/u/x", "https://square.link.evil.example/u/x", "https://square-link.example/u/x", "https://square.link%2eevil.example/u/x", "https://square%2Elink/u/x",
        "https://square.link:443/u/x", "https://square.link:/u/x", "https://:@square.link/u/x", "https://square.link%40evil.example/u/x", "https://square.link\\@evil.example/u/x", "https://evil.example\\square.link/u/x", "https:\\\\square.link\\u\\x",
        "https:///square.link/u/x", "https:square.link/u/x", "https://square.link", "https://square.link?to=/u/x", "https://square.link#/u/x", "https://square.link//", "https://square.link/?u=x", "https://square.link/#x", "https://square.link./u/x", "https://.square.link/u/x",
        " https://square.link/u/x", "https://square.link/u/x\n", "https://square.link/u/x\u{202E}", "https://square.link/u/ x", "https://sandbox.square.link.example/u/x", "https://live.square.link/u/x", "https://xsandbox.square.link/u/x", "https://squarelink/u/x", "https://192.168.1.1/square.link/u/x",
        "square.link/u/x", "//square.link/u/x", "ftp://square.link/u/x", "https+x://square.link/u/x", "data:text/html,https://square.link/u/x", "file:///square.link/u/x", "sweetwalk://square.link/u/x", "https://square.link/u/\(String(repeating: "x", count: 600))",
    ]) func nothingThatOnlyLooksLikeIt(_ link: String) { #expect(Checkout(link) == nil, "\(link)") }

    // MARK: How it stands

    static let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private var words: Words { Self.words }
    /// One of the examples, about this trip and today.
    static func said(_ state: RunnerPay.State, on s: Stall, page: Bool = true) -> RunnerPay {
        var pay = PayFile.pay.last { $0.state == state && $0.test == nil }!; pay.trip = s.run!.id; if !page { pay.link = nil; pay.until = nil }
        if pay.until != nil { pay.until = at(12, 40) }; if pay.ready != nil { pay.ready = at(12, 44) }; return pay
    }
    /// The helper's answer to whatever it's told next, for a shop that's paid at Square.
    static func tell(_ s: inout Stall, _ order: RunnerNews.Order.State, file: SourceLocation = #_sourceLocation) {
        guard let ask = s.toSay else { Issue.record("nothing was said", sourceLocation: file); return }
        let trip: UUID? = switch ask { case .go(let trip): trip.trip; case .news(let id), .off(let id), .stop(let id): id; default: nil }
        guard let trip else { Issue.record("\(ask)", sourceLocation: file); return }
        s.hear(RunnerNews(trip: trip, state: .back, order: .init(state: order, items: ["dumplings"], cents: 950, number: order == .placed ? "4207" : nil, pay: true)), to: ask, now: at(12, 30), calendar: cal)
    }
    /// Said yes to, before they've left.
    static func agreed() -> Stall { var s = offered(site: "https://luckyfold.example/"); s.sendRunner(); tell(&s, .none); s.yes(now: at(9), calendar: cal); s.haveItReady(); tell(&s, .waiting); return s }
    /// Out of the door, and the helper says that it isn't paid.
    static func left() -> Stall { var s = agreed(); s.setOff(now: at(12, 30)); tell(&s, .unpaid); return s }
    static func stands(_ state: RunnerPay.State, page: Bool = true) -> Stall { var s = left(); s.hear(said(state, on: s, page: page)); return s }
    /// At a real shop somebody would read that it's paid, and nobody would make their food.
    @Test func atARealShopThereIsNoPageForTestMoney() {
        for (site, isMadeUp) in [("https://luckyfold.example/", true), ("https://luckyfold.madeup/", false)] {
            var s = offered(site: site); s.sendRunner(); Self.tell(&s, .none); s.yes(now: at(9), calendar: cal); s.haveItReady(); Self.tell(&s, .waiting); s.setOff(now: at(12, 30)); Self.tell(&s, .unpaid)
            var pay = Self.said(.unpaid, on: s); s.hear(pay); #expect((s.run?.checkout(now: now)?.isTest == true) == isMadeUp, "\(site)"); #expect(s.run?.due(now: now) == (isMadeUp ? .unpaid : .asking), "and no button leads there")
            pay.link = "https://square.link/u/EXAMPLE"; s.hear(pay); #expect(s.run?.checkout(now: now)?.isTest == false, "for real money it's open at both")
        }
    }
    /// The same at a shop that somebody could walk into.
    static func offeredAtARealShop() -> Stall { var s = offered(site: "https://luckyfold.madeup/"); s.sendRunner(); tell(&s, .none); s.yes(now: at(9), calendar: cal); s.haveItReady(); tell(&s, .waiting); s.setOff(now: at(12, 30)); tell(&s, .unpaid); return s }
    /// Closed, and opened again.
    static func reopened(_ s: Stall) throws -> Stall { try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)) }
    private func file(_ s: Stall) -> String { String(decoding: try! JSONEncoder().encode(s), as: UTF8.self) }
    private let now = at(12, 31)

    /// What each answer means here. A new state has to be on this list, or this doesn't compile.
    private func meaning(_ state: RunnerPay.State) -> (due: RunnerPay.State, order: RunnerNews.Order.State, asksOn: Bool) {
        switch state {
        case .nothing: (.refused, .refused, false)
        case .asking: (.asking, .unpaid, true)
        case .unpaid: (.unpaid, .unpaid, false)
        case .paid: (.paid, .placed, false)
        case .late: (.late, .refused, false)
        case .refused: (.refused, .refused, false)
        case .off: (.off, .refused, false)
        case .back: (.back, .cancelled, false)
        case .kept: (.kept, .placed, false)
        case .owed: (.owed, .cancelled, false)
        case .unsure: (.unsure, .unsure, true)
        // That's for real restaurants. See `SellerTests`.
        case .theirs: (.unsure, .unsure, true)
        }
    }
    @Test(arguments: PayFile.pay) func itStandsTheWaySquareSays(_ example: RunnerPay) throws {
        var s = Self.left(); #expect(s.run?.isAtSquare == true && s.run?.due(now: now) == .asking && s.toSay == .pay(s.run!.id), "asked for as soon as they've left")
        s.hear(Self.said(example.state, on: s, page: example.link != nil)); s = try Self.reopened(s)
        let run = try #require(s.run), means = meaning(example.state), hasPage = example.link != nil
        #expect(run.due(now: now) == means.due && run.order == means.order && (s.toSay == .pay(run.id)) == means.asksOn)
        #expect((run.checkout(now: now) != nil) == hasPage && (file(s).contains("square.link")) == hasPage, "a page is kept for as long as it may be paid on, and no longer")
        #expect((run.news?.order.number == "4207") == [.paid, .kept].contains(example.state))
        // It isn't asked for again, and there's no other order to say yes to on the way there.
        #expect(s.deal == nil); if case .go? = s.toSay { Issue.record("asked for twice") }
        // Something to pay stays up. Everything else is read once.
        s.goOn(after: means.due); s = try Self.reopened(s); #expect((s.run?.due(now: now) != nil) == [.asking, .unpaid].contains(means.due))
    }
    /// Whoever has the link can open it. So once it's settled it isn't written down any more, even if the answer still has it.
    @Test func thePageIsForgottenOnceItsSettled() {
        for state in RunnerPay.State.allCases where ![.nothing, .unpaid, .unsure, .theirs].contains(state) {
            var s = Self.stands(.unpaid), pay = Self.said(state, on: s); #expect(file(s).contains("square.link")); pay.link = "https://square.link/u/EXAMPLE"; s.hear(pay)
            #expect(!file(s).contains("square.link") && s.run?.checkout(now: now) == nil, "\(state)")
        }
    }
    /// Closed and opened again at every step, it goes on where it was. There's one yes, and it goes out once.
    @Test func closedAtAnyMomentItGoesOn() throws {
        var s = offered(site: "https://luckyfold.example/"), yeses = 0
        func next(_ answer: (inout Stall) -> Void) throws { s = try Self.reopened(s); s.wake(now: now, calendar: cal); if case .go(let trip)? = s.toSay, trip.yes != nil { yeses += 1 }; answer(&s); s = try Self.reopened(s); s.wake(now: now, calendar: cal) }
        s.sendRunner(); try next { Self.tell(&$0, .none) }; s.yes(now: at(9), calendar: cal); s.haveItReady(); try next { Self.tell(&$0, .waiting) }
        s.setOff(now: at(12, 30)); try next { Self.tell(&$0, .unpaid) }; let id = try #require(s.run?.id)
        #expect(s.toSay == .pay(id)); try next { $0.hear(Self.said(.asking, on: $0)) }; #expect(s.toSay == .pay(id) && s.run?.due(now: now) == .asking)
        try next { $0.hear(Self.said(.unpaid, on: $0)) }; #expect(s.toSay == .pay(id) && s.run?.due(now: now) == .unpaid && s.run?.checkout(now: now) != nil, "it may have been paid while the app was closed, so that's the first thing it asks")
        try next { $0.hear(Self.said(.unsure, on: $0, page: false)) }; #expect(s.toSay == .pay(id) && s.run?.due(now: now) == .unsure)
        try next { $0.hear(Self.said(.paid, on: $0)) }; #expect(s.toSay == nil && s.run?.due(now: now) == .paid && yeses == 1)
    }
    /// Closing the page proves nothing: it's asked once more, and until there's an answer the board is what it was. Once the time is up it's asked again, and nobody says that they didn't pay.
    @Test func comingBackFromThePageProvesNothing() throws {
        var s = Self.stands(.unpaid); let was = s.run?.due(now: now); #expect(was == .unpaid && s.toSay == nil)
        #expect(s.looksAtPaying(now: now) && s.toSay == .pay(s.run!.id) && s.run?.due(now: now) == was && s.run?.checkout(now: now) != nil)
        s.hear(Self.said(.unpaid, on: s)); #expect(s.toSay == nil && words.paying(.unpaid, s.run!, now: now).note == "You have until 12:40. Test money, nothing is charged.")
        let up = at(12, 40); #expect(s.run?.checkout(now: up) == nil && s.run?.due(now: up) == .unpaid && s.run?.due(now: up + 10) == .unsure)
        s.looksAtPaying(now: up); #expect(s.toSay == .pay(s.run!.id) && !file(s).contains("square.link"), "nobody can pay there any more")
        s.hear(Self.said(.late, on: s)); #expect(s.toSay == nil && s.run?.due(now: up) == .late && !s.looksAtPaying(now: up))
        for state in [RunnerPay.State.paid, .late, .refused, .off, .kept, .owed] { var s = Self.stands(state); #expect(!s.looksAtPaying(now: now) && s.toSay == nil, "\(state): nothing can come of it any more") }
    }
    /// The helper never looks at Square. So its news doesn't undo what Square has said, and when the two differ it's Square that's asked.
    @Test func theHelpersNewsDoesntUndoWhatSquareSaid() {
        for state in RunnerPay.State.allCases where state != .theirs {
            var s = Self.stands(state, page: false); let id = s.run!.id, was = s.run!.order
            s.hear(RunnerNews(trip: id, state: .back, order: .init(state: .unpaid, items: ["dumplings"], cents: 950, pay: true)), to: .news(id), now: now, calendar: cal); #expect(s.run?.order == was, "\(state)")
        }
        var s = Self.stands(.unpaid); let id = s.run!.id; s.hear(RunnerNews(trip: id, state: .back, order: .init(state: .placed, items: ["dumplings"], cents: 950, number: "4207", pay: true)), to: .news(id), now: now, calendar: cal)
        #expect(s.run?.due(now: now) == .unpaid && s.toSay == .pay(id))
    }
    /// It had a page and has been forgotten there. Somebody may have paid on it, so nobody says that nothing was bought.
    @Test func aPageThatsForgottenMayHaveBeenPaid() {
        var s = Self.stands(.unpaid); s.looksAtPaying(now: now); for _ in 0..<2 { s.hear(Self.said(.nothing, on: s)); #expect(s.run?.due(now: now) == .unsure && s.run?.order == .unsure) }
        #expect(Self.stands(.nothing).run?.due(now: now) == .refused, "and without one nobody can have")
    }
    /// The page has to be for what they said yes to. Any other is as good as none.
    @Test func aPageForAnotherAmountIsntOpened() {
        var s = Self.left(), pay = Self.said(.unpaid, on: s); pay.cents = 1250; s.hear(pay); #expect(s.run?.checkout(now: now) == nil && s.run?.due(now: now) == .asking && s.toSay == .pay(s.run!.id))
        pay.cents = 950; pay.link = "https://square.link.example/u/EXAMPLE"; s.hear(pay); #expect(s.run?.checkout(now: now) == nil && s.run?.due(now: now) == .asking)
        pay.link = "https://square.link/u/EXAMPLE"; s.hear(pay); #expect(s.run?.checkout(now: now)?.isTest == false && s.run?.isTest == false && s.run?.due(now: now) == .unpaid)
    }

    // MARK: Going without it

    /// Nobody has to pay to leave. Whoever goes without it calls the order off, and what came of that is asked for.
    @Test func goingWithoutItCallsItOff() throws {
        for state in [RunnerPay.State.asking, .unpaid] {
            var s = Self.stands(state); let id = s.run!.id; #expect(s.run?.mayBeOrdered == false, "nothing was bought, so nobody is asked twice"); s.goWithout(); s = try Self.reopened(s)
            guard case .walking = s.phase else { Issue.record("the walk goes on"); return }
            #expect(s.run?.isOff == true && s.run?.due(now: now) == nil && s.toSay == .stop(id) && !file(s).contains("square.link"))
            Self.tell(&s, .refused); #expect(s.toSay == .pay(id) && words.order(s) == "Calling off the order.", "until Square has been asked nobody says that it's done")
            s.hear(Self.said(.off, on: s)); s = try Self.reopened(s); #expect(s.toSay == nil && s.deal == nil && words.order(s) == "Called off. Nothing was bought.")
        }
        for state in [RunnerPay.State.paid, .kept, .unsure, .late] { var s = Self.stands(state); let was = s; s.goWithout(); #expect(s == was, "\(state): there's nothing to go without") }
    }
    /// Calling off is for everything there is, so with a table held only the page is let go of. If it was paid after all, they hear it.
    @Test func goingWithoutItLeavesTheirTableAlone() throws {
        var s = Self.stands(.unpaid); s.run!.seat = s.run!.yes; s.run!.isOut = true; s.run!.news!.booking = .init(state: .booked, what: "Lucky Fold", times: [], starts: at(13), party: 2); let id = s.run!.id
        s.goWithout(); s = try Self.reopened(s); #expect(s.run?.isOff == false && s.run?.due(now: now) == nil && s.run?.checkout(now: now) == nil && s.toSay == nil && words.order(s) == nil && s.run?.isStillOn == false)
        s.looksAtPaying(now: at(12, 40)); #expect(s.toSay == .pay(id)); var paid = s; s.hear(Self.said(.late, on: s)); #expect(s.toSay == nil && s.run?.due(now: at(12, 41)) == nil)
        paid.hear(Self.said(.paid, on: paid)); #expect(paid.run?.due(now: at(12, 41)) == .paid)
    }
    /// Money on its way back, too late, stuck, or nobody can tell: each is said, and only once Square has.
    @Test func whatCameOfCallingItOffIsSaid() throws {
        let ends: [(RunnerPay.State, RunnerNews.Order.State, Run.Ending, String)] = [
            (.back, .cancelled, .cancelled, "Called off. Square is sending all of your money back. That can take a few days."),
            (.kept, .placed, .tooLate, "It's too late to call it off. It's still yours: say 4207."),
            (.owed, .cancelled, .owed, "Called off, but Square couldn't send your money back yet. We've been told."),
            (.unsure, .unsure, .unsure, "We can't tell yet if it's called off. We'll keep asking."),
            (.off, .refused, .nothing, "Called off. Nothing was bought."),
        ]
        for (state, order, ending, text) in ends {
            var s = Self.stands(.paid); let id = s.run!.id; #expect(s.run?.mayBeOrdered == true, "it's paid, so that's asked first"); s.changeOfPlan(now: now); s = try Self.reopened(s)
            #expect(words.ending(s) == .calling && s.toSay == .stop(id)); Self.tell(&s, order); s = try Self.reopened(s)
            #expect(words.ending(s) == .calling && words.closing(s) == "Calling off the order." && s.toSay == .pay(id), "\(state)")
            s.hear(Self.said(state, on: s, page: false)); s = try Self.reopened(s); #expect(words.ending(s) == ending && words.closing(s) == text && (s.toSay != nil) == (state == .unsure), "\(state)")
            // Back brings the plan back, and what became of their money is still what there is to know.
            s.back(now: now); #expect(words.order(s) == text, "\(state)")
        }
        // Money that got stuck on its way is found out about when the app is opened again.
        var s = Self.stands(.paid); s.changeOfPlan(now: now); Self.tell(&s, .cancelled); s.hear(Self.said(.back, on: s)); s.wake(now: at(12, 50), calendar: cal); #expect(s.toSay == .pay(s.run!.id)); s.hear(Self.said(.owed, on: s)); #expect(words.ending(s) == .owed && s.toSay == nil)
    }
    /// At the counter it's too late to pay on a page. But they may have paid a moment ago, so Square is asked before anything is called off.
    @Test func arrivingAsksBeforeItCallsOff() {
        var s = Self.stands(.unpaid); let id = s.run!.id; s.arrive(now: now, calendar: cal); #expect(s.run?.isOff == false && s.toSay == .pay(id) && words.atTheCounter(s.run) == nil)
        var paid = s; paid.hear(Self.said(.paid, on: paid)); #expect(paid.run?.isOff == false && paid.toSay == nil && words.atTheCounter(paid.run) == .init(heading: "There's an order waiting", text: "Dumplings, $9.50. It's paid.\u{2028}Say 4207 at the counter."))
        s.hear(Self.said(.unpaid, on: s)); #expect(s.run?.isOff == true && s.toSay == .stop(id)); Self.tell(&s, .refused); #expect(s.toSay == .pay(id)); s.hear(Self.said(.kept, on: s))
        #expect(words.atTheCounter(s.run) == .init(heading: "There's an order waiting", text: "It's too late to call it off. It's still yours: say 4207."), "paid in between, and too late to call off")
        var unsure = Self.stands(.unsure); unsure.arrive(now: now, calendar: cal); #expect(words.atTheCounter(unsure.run)?.text == "We can't tell right now whether it's paid. We'll keep asking." && unsure.toSay == .pay(unsure.run!.id))
    }

    // MARK: What's said

    /// Before their yes: what it costs, who pays, where and when.
    @Test func whoPaysAndWhereStandsBeforeTheYes() throws {
        var s = offered(site: "https://luckyfold.example/"); s.sendRunner(); Self.tell(&s, .none); s.yes(now: at(9), calendar: cal)
        let said = words.proposal(try #require(s.ahead(now: at(9))), for: s.current!, s.run); #expect(said.text == "Dumplings, $9.50. You pay for it yourself at Square, once you've set off." && said.button == "Have it ready, $9.50")
        #expect(said.parts == ["Dumplings, $9.50.", "You pay for it yourself at Square, once you've set off."] && !said.parts.contains { $0.contains("when you get there") })
        s = Self.agreed(); #expect(words.heading(s.run!) == "Dumplings, $9.50" && words.order(s) == "When you set off, you pay for it at Square.")
        #expect(words.cancelling(Self.stands(.paid).run!).note == "If it isn't ready yet, you get all of your money back. It still counts toward this week's spending.")
    }
    /// One true sentence for every state, in both languages. Nobody but Square says that something is paid or bought.
    @Test func onlySquareSaysThatItsPaid() throws {
        let truths: [(Tongue, Regex<Substring>, Regex<Substring>)] = [
            (.english, /(?i)nothing (?:was )?bought|whether it's paid|to pay on/, /(?i)\b(?:paid|bought|ordered|say 4207|ready (?:at|12))\b/),
            (.spanish, /(?i)no se compró nada|nada comprado|si está pagado/, /(?i)pagado|compr(?:ó|ado)|pedido hecho|ya pedido|di 4207|listo a/),
        ]
        for (tongue, denials, claims) in truths { try Tongue.$pretend.withValue(tongue) {
            var seen: Set<String> = []
            for example in PayFile.pay {
                let hasPage = example.link != nil, s = Self.stands(example.state, page: hasPage), run = try #require(s.run), due = try #require(run.due(now: now)), board = words.paying(due, run, now: now), isBought = [.paid, .kept].contains(example.state)
                let all = [board.lines.joined(separator: " "), board.spoken, board.text, board.note ?? "", words.runner(run) ?? "", words.inPocket(run) ?? ""]
                for text in all { #expect(isBought || !text.replacing(denials, with: "").contains(claims), "\(example.state): \(text)") }
                #expect(all.contains { $0.contains("4207") } == isBought && !all.contains { $0.contains("square.link") || $0.contains("\u{2014}") }, "\(example.state)")
                #expect(!board.text.isEmpty && board.lines.count == 2 && board.text != words.trouble(.refused, run).text); seen.insert(board.text + (board.note ?? ""))
                #expect((board.note ?? "").contains(say("Test money, nothing is charged.")) == (hasPage || false), "\(example.state)")
            }
            // `none` and `refused` come down to the same thing for them.
            #expect(seen.count == PayFile.pay.filter { $0.test == nil }.count - 1)
        } }
        #expect("It's paid".contains(truths[0].2) && "Ya está pagado".contains(truths[1].2) && !"Nothing was bought".replacing(truths[0].1, with: "").contains(truths[0].2))
    }
    /// The way it reads on the boards somebody sees most.
    @Test func whatTheBoardsSay() {
        func board(_ state: RunnerPay.State, page: Bool = true) -> Words.Trouble { let s = Self.stands(state, page: page); return words.paying(s.run!.due(now: now)!, s.run!, now: now) }
        #expect(board(.asking) == .init(lines: ["ONE", "MOMENT"], spoken: "One moment", text: "Getting Square's page to pay on.", note: "Dumplings, $9.50."))
        #expect(board(.unpaid) == .init(lines: ["$9.50", "AT SQUARE"], spoken: "$9.50 at Square", text: "Dumplings. Pay at Square and it'll be ready when you're there.", note: "You have until 12:40. Test money, nothing is charged."))
        #expect(board(.paid) == .init(lines: ["ALL", "PAID"], spoken: "All paid", text: "Say 4207 at the counter. Ready at 12:44.", note: "Dumplings, $9.50."))
        #expect(board(.late) == .init(lines: ["NOTHING", "BOUGHT"], spoken: "Nothing bought", text: "Time's up, so nothing was bought.", note: "You can still get it there."))
        #expect(board(.unsure).note == "Your page is still open. Test money, nothing is charged." && board(.unsure, page: false).note == nil)
    }
    /// It's known from the page which money it is, and that stays known once the page is gone.
    @Test func testMoneyIsCalledThat() throws {
        var s = Self.stands(.unpaid); #expect(s.run?.isTest == true); s.hear(Self.said(.paid, on: s)); s = try Self.reopened(s)
        #expect(s.run?.isTest == true && words.paying(.paid, s.run!, now: now).note == "Dumplings, $9.50. Test money, nothing is charged.")
        var real = Self.left(), pay = Self.said(.unpaid, on: real); pay.link = "https://square.link/u/EXAMPLE"; real.hear(pay); #expect(words.paying(.unpaid, real.run!, now: now).note == "You have until 12:40.")
    }
    /// The number is on the walk, on the lock screen and at the counter, and only once it's paid.
    @Test func theNumberIsSaidOnceItsPaid() {
        for state in RunnerPay.State.allCases where state != .theirs { let s = Self.stands(state); #expect(words.inPocket(s.run) == ([.paid, .kept].contains(state) ? "Say 4207 at the counter." : nil), "\(state)") }
        #expect(words.order(Self.stands(.paid)) == "Dumplings, $9.50. It's paid.\u{2028}Say 4207 at the counter." && words.heading(Self.stands(.paid).run!) == "Ready at 12:44" && words.heading(Self.stands(.unpaid).run!) == nil)
    }
    /// A shop that's paid at the counter knows nothing of all this.
    @Test func aShopWithoutATillIsAsItWas() throws {
        var plan = offered(site: "https://luckyfold.example/"); plan.sendRunner(); OrderTests.tell(&plan); plan.yes(now: at(9), calendar: cal)
        let said = words.proposal(try #require(plan.ahead(now: at(9))), for: plan.current!, plan.run); #expect(said.text == "Dumplings, $9.50. Your helper orders it when you set off, and you pay there." && !said.parts.joined().contains("Square"))
        for order in [RunnerNews.Order.State.none, .waiting, .placed, .refused, .unsure, .cancelled, .changed] {
            var s = OrderTests.ordered(); s.setOff(now: at(12, 30)); if order != .none { OrderTests.tell(&s, order) }; let run = s.run!
            #expect(run.paying(now: now) == nil && run.due(now: now) == nil && run.checkout(now: now) == nil && run.isAtSquare == nil && words.inPocket(run) == nil); if case .pay? = s.toSay { Issue.record("\(order)") }
            var off = s; off.changeOfPlan(now: now)
            for text in [words.order(s), words.pickUp(run), words.closing(off), words.cancelling(run).note, words.trouble(.changed, run).note] { #expect(text?.contains("Square") != true, "\(order)") }
        }
    }
}
