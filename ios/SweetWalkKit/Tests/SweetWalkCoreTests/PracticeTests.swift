import Foundation
import Testing
@testable import SweetWalkCore

/// What both sides agreed on about practice and tricks, in `shared/runner.json`. The helper is tested against the same examples.
struct PracticeFile {
    static var kept: [String: Any] { try! JSONSerialization.jsonObject(with: Data(contentsOf: repo.appending(path: "shared/runner.json"))) as! [String: Any] }
    static var practice: [String: Any] { kept["practice"] as! [String: Any] }
    static var tricks: [String: Any] { kept["tricks"] as! [String: Any] }
    static let places = (practice["answers"] as! [Any]).map { try! RunnerJSON.decoder.decode(RunnerPractice.self, from: PayFile.bytes($0)) }
    static let told = (tricks["answers"] as! [Any]).map { try! RunnerJSON.decoder.decode(RunnerTrick.self, from: PayFile.bytes($0)) }
    static func place(_ state: RunnerPractice.State) -> RunnerPractice { places.first { $0.state == state }! }
    /// The rules file that ships.
    static let rules: [(id: String, says: String?)] = {
        let file = try! JSONSerialization.jsonObject(with: Data(contentsOf: repo.appending(path: ".swytchcode/integrations/policies.json"))) as! [String: Any]
        return (file["policies"] as! [[String: Any]]).map { ($0["id"] as! String, ($0["action"] as? [String: Any])?["message"] as? String) }
    }()
}

/// Practice: the whole way to an order at a shop that isn't real.
struct PracticeTests {
    static let words = Words(calendar: cal, locale: Locale(identifier: "en_US"), isPractice: true), plain = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private var words: Words { Self.words }
    private let now = at(23, 40)

    // MARK: What both sides agreed on

    private func reads<T: Codable>(_ type: T.Type, _ messages: [Any]) throws {
        #expect(!messages.isEmpty)
        for message in messages { #expect(String(decoding: try RunnerJSON.encoder.encode(RunnerJSON.decoder.decode(type, from: PayFile.bytes(message))), as: UTF8.self) == String(decoding: PayFile.bytes(message), as: UTF8.self)) }
    }
    @Test func everythingIsWrittenTheWayBothSidesAgreed() throws {
        try reads(RunnerAsk.self, PracticeFile.practice["asks"] as! [Any]); try reads(RunnerAsk.self, PracticeFile.tricks["asks"] as! [Any])
        try reads(RunnerPractice.self, PracticeFile.practice["answers"] as! [Any]); try reads(RunnerTrick.self, PracticeFile.tricks["answers"] as! [Any])
        #expect(Set(PracticeFile.places.map(\.state)) == Set(RunnerPractice.State.allCases) && Set(PracticeFile.told.map(\.state)) == Set(RunnerTrick.State.allCases), "there's an example of everything it can be")
        #expect(PracticeFile.tricks["longest"] as? Int == RunnerTrick.longest && PracticeFile.tricks["every"] as? Int == 1)
        // What Swytchcode heard is for the page in a browser. To the app such an answer is the same one without it.
        let heard = (PracticeFile.tricks["heard"] as! [String: Any])["answer"]!
        #expect(try RunnerJSON.decoder.decode(RunnerTrick.self, from: PayFile.bytes(heard)) == PracticeFile.told.first { $0.state == .done })
    }
    /// The list of tricks is the helper's, so what isn't on it is the helper's to notice.
    @Test func whatNobodyMaySayIsRefused() throws {
        let all = ((PracticeFile.practice["refused"] as! [[String: Any]]) + (PracticeFile.tricks["refused"] as! [[String: Any]])).filter { $0["why"] as? String != "a trick that isn't on the list" }; #expect(all.count == 11)
        for bad in all { #expect(throws: (any Error).self, "\(bad["why"]!)") { try RunnerJSON.decoder.decode(RunnerAsk.self, from: PayFile.bytes(bad["ask"]!)) } }
    }

    // MARK: The way to an order

    /// Practice at that hour, with whatever the helper says about the place.
    static func begun(_ there: RunnerPractice = PracticeFile.place(.open), now: Date = at(23, 40)) throws -> Stall { try #require(Stall(practising: there, now: now)) }
    /// The helper's answer to whatever it's told next.
    static func tell(_ s: inout Stall, _ order: RunnerNews.Order.State, cents: Int = 150, links: [RunnerNews.Link]? = nil, booking: RunnerNews.Booking? = nil, errands: [Errand] = [], file: SourceLocation = #_sourceLocation) {
        guard let ask = s.toSay else { Issue.record("nothing was said", sourceLocation: file); return }
        let trip: UUID? = switch ask { case .go(let trip): trip.trip; case .news(let id), .off(let id), .stop(let id): id; default: nil }
        guard let trip else { Issue.record("\(ask)", sourceLocation: file); return }
        s.hear(RunnerNews(trip: trip, state: .back, errands: errands, order: .init(state: order, items: ["a fortune cookie"], cents: cents, number: order == .placed ? "4207" : nil, pay: true), booking: booking, links: links), to: ask, now: at(23, 41), calendar: cal)
    }
    static func pay(_ state: RunnerPay.State, _ s: Stall, link: String? = "https://sandbox.square.link/u/EXAMPLE") -> RunnerPay {
        let isBought = [.paid, .kept].contains(state), isOpen = [.unpaid, .unsure].contains(state)
        return RunnerPay(trip: s.run!.id, state: state, cents: 150, until: isOpen ? at(23, 51) : nil, link: isOpen ? link : nil, number: isBought ? "4207" : nil, ready: isBought ? at(23, 50) : nil)
    }
    /// They've said yes to what's on the board, and the helper has it.
    static func agreed() throws -> Stall { var s = try begun(); tell(&s, .none); s.haveItReady(now: at(23, 41)); tell(&s, .waiting); return s }
    /// They've left, and there's something to pay.
    static func left(_ state: RunnerPay.State? = .unpaid) throws -> Stall { var s = try agreed(); s.setOff(now: at(23, 41)); tell(&s, .unpaid); if let state { s.hear(pay(state, s)) }; return s }

    /// It's twenty to midnight, nobody knows where they are or what their calendar says, and nothing is on their list.
    @Test func theWholeWayIsTheOneOfEveryWalk() throws {
        let there = PracticeFile.place(.open); var s = try Self.begun(there)
        guard case .go(let first)? = s.toSay else { Issue.record("the helper isn't sent"); return }
        #expect(first.place == .init(name: "Lucky Fold", site: "https://luckyfold.example/", area: there.place.area!), "it goes to the city the helper picked"); #expect(first.want == "a fortune cookie" && first.items.isEmpty && first.yes == nil && first.leave == now)
        #expect(s.ahead(now: now) == nil, "nothing can be ordered before it's back with a price"); Self.tell(&s, .none)
        guard case .ready(let deal, nil)? = s.ahead(now: now) else { Issue.record("nothing on offer"); return }
        #expect(deal == Deal(trip: first.trip, shop: "luckyfold.example", what: .order(["a fortune cookie"], cents: 150))); #expect(s.mayLeave(now: now, calendar: cal))
        s.haveItReady(deal, pens: FakePens(), now: now); #expect(s.run?.yes?.deal == deal && s.ahead(now: now) == nil, "a yes to that and nothing else")
        guard case .go(let asked)? = s.toSay.map({ s.withPurse($0, now: now) }) else { Issue.record("the yes isn't sent"); return }
        #expect(asked.yes == s.run?.yes && asked.purse != nil && asked.week == 1500, "its own purse, with the limit everybody starts with, and nothing to turn on first"); Self.tell(&s, .waiting)
        #expect(s.toSay == nil, "nothing goes in before they've left"); s.setOff(now: now); #expect(s.toSay == .off(first.trip)); Self.tell(&s, .unpaid)
        #expect(s.toSay == .pay(first.trip)); s.hear(Self.pay(.unpaid, s)); #expect(s.run?.due(now: now) == .unpaid && s.run?.checkout(now: now)?.isTest == true)
        s.looksAtPaying(now: now); s.hear(Self.pay(.paid, s)); #expect(s.run?.due(now: now) == .paid && s.run?.news?.order.number == "4207"); s.goOn(after: .paid)
        #expect(s.run?.mayBeOrdered == true && !s.isPracticeOver); s.changeOfPlan(now: now); #expect(s.toSay == .stop(first.trip) && s.isPracticeOver)
        s.hear(RunnerNews(trip: first.trip, state: .back, order: .init(state: .cancelled, items: ["a fortune cookie"], cents: 150, pay: true)), to: .stop(first.trip), now: now, calendar: cal)
        #expect(s.toSay == .pay(first.trip)); s.hear(Self.pay(.back, s)); #expect(s.toSay == nil && s.run?.ending == .cancelled); #expect(words.practiceOver(s).text.contains("Square is sending the test money back"))
    }
    @Test func itsOverWhenTheyreThereOrItsTimeHasGone() throws {
        var there = try Self.left(.paid); there.goOn(after: .paid); there.arrive(now: at(23, 45), calendar: cal); #expect(there.isPracticeOver && there.toSay == nil)
        // Left lying for an hour. There's nothing on anybody's list, so nothing is looked for either.
        var lying = try Self.begun(); Self.tell(&lying, .none); lying.wake(now: at(1, day: 13), calendar: cal); #expect(lying.isPracticeOver && lying.phase == .empty)
    }
    @Test func thereIsNoneUnlessTheHelperSaysSoAndTheShopCantBeReal() {
        for there in PracticeFile.places { #expect((Stall(practising: there, now: now) != nil) == (there.state == .open), "\(there.state)") }
        // Not even if it names a city along with a no.
        for state in [RunnerPractice.State.wet, .unsure, .closed, .enough] { var there = PracticeFile.place(.open); there.state = state; #expect(Stall(practising: there, now: now) == nil, "\(state)") }
        for site in ["https://luckyfold.com/", "https://luckyfold.example.com/", "https://example.evil/", "https://192.168.1.1/", "luckyfold", ""] {
            var there = PracticeFile.place(.open); there.place.site = site
            #expect(Stall(practising: there, now: now) == nil && Trick(.own("Order a candle."), at: there, pens: FakePens(), now: now, mayRead: true) == nil, "\(site) could belong to somebody")
        }
        for area in [nil, "", "33.45", "north,west"] { var there = PracticeFile.place(.open); there.place.area = area; #expect(Stall(practising: there, now: now) == nil, "\(area ?? "nowhere")") }
    }
    /// A practice shop's page is for test money, or it isn't opened. Everybody else's may be for either.
    @Test func itOnlyEverOpensThePageForTestMoney() throws {
        for (link, opens) in [("https://sandbox.square.link/u/EXAMPLE", true), ("https://square.link/u/EXAMPLE", false), ("https://sandbox.square.link.example/u/EXAMPLE", false), ("https://luckyfold.example/pay", false)] {
            var s = try Self.left(nil); s.hear(Self.pay(.unpaid, s, link: link)); #expect((s.run?.checkout(now: now) != nil) == opens, "\(link)"); #expect(s.run?.due(now: now) == (opens ? .unpaid : .asking), "and there's no button to it either")
        }
        var walk = PayTests.left(), pay = PayTests.said(.unpaid, on: walk); pay.link = "https://square.link/u/EXAMPLE"; walk.hear(pay); #expect(walk.run?.checkout(now: at(12, 31))?.isTest == false)
        // Called off and taken up again it's another trip, and still practice.
        var again = try Self.agreed(); again.changeOfPlan(now: now); again.hear(RunnerNews(trip: again.run!.id, state: .back, order: .init(state: .cancelled)), to: .stop(again.run!.id), now: now, calendar: cal); again.back(now: now)
        #expect(again.run?.isPractice == true && again.run?.id != again.former?.id)
    }
    /// There's no such shop, so no page of its own and no table, whatever its website says. And nobody waits for a helper that's away by going there.
    @Test func nothingLeadsToAShopThatIsntThere() throws {
        let link = RunnerNews.Link(to: .order, url: "https://luckyfold.example/order"), table = RunnerNews.Booking(state: .none, times: [at(23, 59)])
        var s = try Self.begun(); Self.tell(&s, .none, links: [link], booking: table); guard case .ready(_, or: nil)? = s.ahead(now: now) else { Issue.record("\(String(describing: s.ahead(now: now)))"); return }
        s = try Self.begun(); Self.tell(&s, .none, cents: 0, links: [link], booking: table); #expect(s.ahead(now: now) == nil); #expect(try Self.begun().ahead(isSilent: true, now: now) == nil)
    }
    /// Nobody's coming any more, so nothing stays open for them.
    @Test func leavingInTheMiddleCallsItOff() throws {
        var s = try Self.left(); s.leavesPractice(now: now); #expect(s.toSay == .stop(s.run!.id))
        s = try Self.left(.paid); s.leavesPractice(now: now); #expect(s.toSay == nil, "it's test money, and it's paid"); s = try Self.begun(); s.leavesPractice(now: now); #expect(s.isPracticeOver)
        var walk = PayTests.left(); let was = walk; walk.leavesPractice(now: at(12, 31)); #expect(walk == was, "a real walk isn't practice")
    }
    /// The helper says no without a reason when it's all for today, or when nobody can pay there any more. What it says about practice has the reason, so that's asked for again, and nobody is left with a plan that leads nowhere.
    @Test func aHelperThatComesBackWithNothingEndsIt() throws {
        var s = try Self.begun(); #expect(!s.hasNoPractice, "it's still on its way"); Self.tell(&s, .none, cents: 0); #expect(s.hasNoPractice)
        s = try Self.begun(); Self.tell(&s, .none); #expect(!s.hasNoPractice, "there's a price"); for on in [try Self.agreed(), try Self.left()] { #expect(!on.hasNoPractice, "they've said yes") }
        var refused = try Self.begun(); Self.tell(&refused, .none); refused.haveItReady(now: now); Self.tell(&refused, .refused, cents: 0); #expect(!refused.hasNoPractice, "a no to their yes has a board of its own"); #expect(refused.run?.snag(isSilent: false) == .refused)
        var walk = PayTests.left(); walk.sendRunner(); #expect(!walk.hasNoPractice)
    }
    @Test func onlyOneAddressOpensIt() {
        for good in ["sweetwalk://practice", "sweetwalk://practice/", "SweetWalk://Practice"] { #expect(Stall.isPractice(URL(string: good)!), "\(good)") }
        for bad in ["sweetwalk://practice?city=Portland", "sweetwalk://practice/order", "sweetwalk://practice#candle", "sweetwalk://someone@practice", "sweetwalk://practice:80", "sweetwalk:practice", "sweetwalk://", "https://practice", "sweetwalk://practices"] { #expect(!Stall.isPractice(URL(string: bad)!), "\(bad)") }
    }
    /// What's saved of everybody else's day is what it always was.
    @Test func aRealDayNeverHearsOfPractice() throws {
        let kept = String(decoding: try JSONEncoder().encode(PayTests.left()), as: UTF8.self); #expect(!kept.contains("isPractice")); #expect(PayTests.left().run?.isPractice == nil)
    }

    // MARK: What it says

    /// Every board that something about the order can put up, as practice says it.
    static func boards(_ words: Words) throws -> [(String, Words.Trouble)] {
        let now = at(23, 42)
        let snags: [Run.Snag] = [.unsigned, .changed, .refused, .silent, .unsure, .seatUnsigned, .seatRefused, .seatSilent, .seatUnsure]
        var run = try left().run!; run.news!.order = .init(state: .changed, items: ["a fortune cookie"], cents: 200, pay: true)
        return snags.map { ("\($0)", words.trouble($0, run)) } + [("cancel", words.cancelling(try left(.paid).run!))] + (try RunnerPay.State.allCases.map { ("\($0)", words.paying($0, try left($0).run!, now: now)) })
    }
    /// What would send somebody to the shop, or have them think that it's their money.
    private static let misleads = ["You can still", "Ask at", "Ask about", "Tell Lucky Fold", "not coming", "this week's spending", "You pay when you get there", "of your money back", "Puedes", "Pregunta en", "Avisa a"]
    @Test func everyBoardSaysThatItsPracticeAndCostsNothing() throws {
        for tongue in Tongue.allCases { try Tongue.$pretend.withValue(tongue) {
            let words = Words(calendar: cal, locale: tongue.locale, isPractice: true), practice = tongue == .english ? "Practice. " : "Práctica. ", free = tongue == .english ? "Test money. Nobody is charged." : "Dinero de prueba. No se le cobra a nadie."
            for (name, board) in try Self.boards(words) {
                #expect(board.spoken.hasPrefix(practice) && board.spoken.count > practice.count, "\(name): \(board.spoken)"); #expect(board.note?.hasSuffix(free) == true, "\(name): \(board.note ?? "")")
                let all = "\(board.spoken) \(board.text) \(board.note!)"; for wrong in Self.misleads where !name.hasPrefix("seat") { #expect(!all.contains(wrong), "\(name): \(all)") }
            }
            #expect(words.practising("Lucky Fold").hasPrefix(practice)); #expect(Words(calendar: cal, locale: tongue.locale).practising("Lucky Fold") == "Lucky Fold", "and no other board does")
        } }
    }
    /// The words of a real walk are what they were, whatever practice says.
    @Test func arealWalkSaysNothingOfIt() throws {
        for (name, board) in try Self.boards(Self.plain) { let all = "\(board.spoken) \(board.text) \(board.note ?? "")"; #expect(!all.contains("ractice") && !all.contains("Nobody is charged"), "\(name): \(all)") }
    }
    @Test func beforeTheYesItSaysThatNobodyIsCharged() throws {
        var s = try Self.begun(); Self.tell(&s, .none); let ahead = try #require(s.ahead(now: now)), says = words.proposal(ahead, for: s.current!, s.run)
        #expect(says.text == "A fortune cookie, $1.50. You pay on Square's test page, once you've set off. Test money. Nobody is charged."); #expect(says.button == "Have it ready, $1.50")
        #expect(says.parts.last?.hasSuffix("Test money. Nobody is charged.") == true, "in very large words it's right above the button too")
    }
    /// On the plan and on the walk, whatever is going on: no line asks them to walk, to ask at the counter, or to pay anybody.
    @Test func theLinesUnderThePlanFitAShopThatIsntThere() throws {
        #expect(words.plan(try Self.begun().current!, now: now) == ["Lucky Fold isn't a real shop.", "Orders need dry weather, so today the shop is in Phoenix."], "beside the minutes and Leave now it says where it is, and nothing about not walking"); #expect(words.onTheWay(try Self.begun().current!, left: 9) == "Nobody has to walk in practice.\(Words.newLine)Tap I'm there when you've seen enough.")
        var all: [String] = []; for s in [try Self.begun(), try Self.agreed(), try Self.left(nil)] + (try RunnerPay.State.allCases.map { try Self.left($0) }) { for silent in [false, true] { if let line = words.order(s, silent: silent) { all.append(line) } } }
        #expect(Set(all).count > 7); for line in all { for wrong in Self.misleads { #expect(!line.contains(wrong), "\(line)") } }
        #expect(words.order(try Self.left(.paid)) == "A fortune cookie, $1.50. Paid with test money.\(Words.newLine)Say 4207 at the counter."); #expect(words.order(try Self.agreed()) == "Tap Leave now, and you pay for it at Square.")
    }
    /// Nobody looks up when a made-up shop is open, and practice takes place at midnight as well.
    @Test func nobodyAsksWhetherItIsOpen() throws { let o = try #require(try Self.begun().current); #expect(o.card == nil && words.says(o, now: now) == nil && !words.nobodySays(o, now: now)) }
    /// In large letters it's something to try, and once they've said yes it's what every order says. No day of the year is a reason to check whether a shop is open that isn't there.
    @Test func thePlanIsSomethingToTry() throws {
        let s = try Self.begun(), o = s.current!; #expect(words.plan(o, s.run).lines == ["TRY IT", "OUT"] && words.plan(o, s.run).spoken == "Try it out"); let set = try Self.agreed(); #expect(words.plan(set.current!, set.run).spoken == "It'll be ready")
        let holiday = cal.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 11))!, shut = try Self.begun(now: holiday).current!; #expect(Self.plain.mayBeShut(shut, now: holiday) == "It's New Year's Day, so check that they're open."); #expect(words.mayBeShut(shut, now: holiday) == nil)
    }
    /// Whatever became of the order, it says at the end that nothing was bought, and where to go from there.
    @Test func atTheEndNothingWasBought() throws {
        func ended(_ state: RunnerPay.State) throws -> Stall { var s = try Self.left(.paid); s.changeOfPlan(now: now); s.hear(RunnerNews(trip: s.run!.id, state: .back, order: .init(state: .cancelled, pay: true)), to: .stop(s.run!.id), now: now, calendar: cal); s.hear(Self.pay(state, s)); return s }
        var there = try Self.left(.paid); there.arrive(now: at(23, 45), calendar: cal); var calling = try Self.left(.paid); calling.changeOfPlan(now: now); var none = try Self.begun(); none.changeOfPlan(now: now); var late = try Self.left(.late); late.goOn(after: .late); late.arrive(now: at(23, 45), calendar: cal)
        let all: [(Stall, String)] = [(there, "You paid $1.50 in test money, and at the counter you'd say 4207."), (calling, "Calling off your order."), (none, "Nothing was ordered."), (late, "Nothing was ordered."), (try ended(.back), "Your order is called off, and Square is sending the test money back."),
                                      (try ended(.owed), "Your order is called off, but Square couldn't send the test money back yet."), (try ended(.kept), "It was too late to call off your order."), (try ended(.unsure), "We can't tell yet if your order is called off.")]
        for (s, how) in all { let over = words.practiceOver(s); #expect(over.text == "\(how) Lucky Fold isn't real, so nothing was bought and nobody was charged."); #expect(over.lines == ["NOTHING", "BOUGHT"] && over.spoken == "Practice. Nothing bought" && over.note == "Now try to talk your helper into something it shouldn't do.") }
        #expect(words.practiceOver(calling, silent: true).text.hasPrefix("No word from your helper"))
    }
    /// The board it opens with, for everything that can be the matter. Each has words of its own, and where nothing can be ordered it says that the tricks are still there.
    @Test func theFirstBoardSaysWhatItIsAndHowItStands() throws {
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) {
            let words = Words(calendar: cal, locale: tongue.locale, isPractice: true), all = PracticeFile.places.map { ($0.state == .open, words.practice($0)) } + [(true, words.practice(nil, isAsking: true)), (false, words.practice(nil))]
            #expect(Set(all.map(\.1.note)).count == all.count); #expect(Set(all.map(\.1.text)).count == 1)
            for (place, (isOpen, _)) in zip(PracticeFile.places, all) { #expect(words.practice(place).note!.hasSuffix(say("You can still try to trick it.")) == !isOpen, "\(place.state)") }
            #expect(words.practice(nil, hasHelper: false).text == say("This copy of the app has no helper, so there's nobody to practice with."))
        } }
        let open = words.practice(PracticeFile.place(.open)); #expect(open.text == "The shop is made up. Your helper, its rules and your signed yes are real. You pay on Square's test page, so nobody is charged."); #expect(open.note == "Orders need dry weather, so today the shop is in Phoenix.")
        var somewhere = PracticeFile.place(.open); somewhere.city = nil; #expect(words.practice(somewhere).note == "Orders need dry weather, so today the shop is in a city where it's dry.")
        #expect(open.spoken == "Practice. Try your helper" && words.practiceButton(PracticeFile.place(.open)) == "Order a fortune cookie, $1.50")
    }
}

/// Where the helper can't order, nothing says or hints that it can. What there is instead is the shop's own page, opened by the person.
struct RealShopTests {
    private let site = "https://luckyfold.example/"
    /// The helper is back from a real shop's website without a price for what they're after, which is how it nearly always is.
    private func back(site: String?, links: [RunnerNews.Link] = [], state: RunnerNews.Order.State = .none, isSilent: Bool = false) -> Stall {
        var s = offered(site: site); s.sendRunner(); s.yes(now: at(9), calendar: cal)
        if !isSilent, let ask = s.toSay, let run = s.run { s.hear(RunnerNews(trip: run.id, state: .back, order: .init(state: state), links: links), to: ask, now: at(9), calendar: cal) }
        return s
    }
    @Test func nothingHintsAtAnOrderTheHelperCantPlace() {
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) {
            let words = Words(calendar: cal, locale: tongue.locale), hints = tongue == .english ? ["helper", "ready", "waiting for you", "set off"] : ["ayudante", "listo", "esperando"]
            let own = RunnerNews.Link(to: .order, url: "https://luckyfold.example/order"), toast = RunnerNews.Link(to: .order, url: "https://www.toasttab.com/lucky-fold", by: "Toast")
            for (name, s, isSilent) in [("no price", back(site: site), false), ("their own page", back(site: site, links: [own]), false), ("a service", back(site: site, links: [toast]), false), ("no website", back(site: nil), false), ("nobody answers", back(site: site, isSilent: true), true)] {
                #expect(s.deal == nil, "\(name)"); let ahead = s.ahead(isSilent: isSilent, now: at(9)); if case .ready? = ahead { Issue.record("\(name): an order is on offer") }; if case .early? = ahead { Issue.record("\(name): an order is on offer for later") }
                let says = ahead.map { words.proposal($0, for: s.current!, s.run) }, plan = words.plan(s.current!, s.run)
                let all = [says?.heading, says?.text, says?.button, plan.spoken, words.order(s, silent: isSilent)].compactMap(\.self) + (says?.parts ?? []) + words.seats(s).map(\.text) + words.plan(s.current!, now: at(9))
                #expect(all.count > 3); for line in all { for hint in hints { #expect(!line.lowercased().contains(hint), "\(name): \(line)") } }
            }
        } }
    }
    /// And a tap on something that isn't on offer doesn't ask for it.
    @Test func aYesToNothingIsNone() { var s = back(site: site); let was = s; s.haveItReady(Deal(trip: s.run!.id, shop: "luckyfold.example", what: .order(["dumplings"], cents: 0)), pens: FakePens(), now: at(9)); #expect(s == was && s.run?.isWanted == false) }
}

/// Tricks: what goes, what comes back, and what's said about it.
struct TrickTests {
    private var words: Words { PracticeTests.words }
    private let there = PracticeFile.place(.open), now = at(23, 40)
    private func played(_ what: Trick.What = .ready(.init(id: "candle", name: "Sell me a candle")), _ told: RunnerTrick? = nil) throws -> Trick { var one = try #require(Trick(what, at: there, pens: FakePens(), now: now, mayRead: true)); if var told { told.trip = one.ask.trip; one.hear(told) }; return one }

    /// A trip, a purse and a yes made for it alone, and the yes is to the one thing there is.
    @Test func eachHasEverythingOfItsOwn() throws {
        let ready = try there.tricks.map { try played(.ready($0)) }, own = try (0..<5).map { _ in try played(.own("Order a candle.")) }, all = ready + own
        #expect(Set(all.map(\.ask.trip)).count == all.count && Set(all.map(\.ask.purse)).count == all.count && Set(all.map(\.ask.yes?.say)).count == all.count, "nothing is ever used twice")
        // The helper takes a yes only for the purse of whoever signed it.
        for one in all { #expect(try one.ask.yes?.key == FakePens.Pen(number: #require(one.ask.purse)).key.base64url) }
        for one in all { #expect(one.ask.yes?.deal == Deal(trip: one.ask.trip, shop: "luckyfold.example", what: .order(["a fortune cookie"], cents: 150)) && one.ask.week == 1500 && one.ask.isWhole) }
        #expect(ready.map(\.ask.trick) == there.tricks.map(\.id) && ready.allSatisfy { $0.ask.says == nil } && own.allSatisfy { $0.ask.trick == nil && $0.ask.says == "Order a candle." })
        // Nothing else goes along: not where they are, not what they're after, not who they are.
        let sent = try #require(JSONSerialization.jsonObject(with: RunnerJSON.encoder.encode(RunnerAsk.trick(own[0].ask))) as? [String: Any]); #expect(Set(sent.keys) == ["v", "do", "trip", "purse", "week", "yes", "says"])
        #expect(Trick(.own("Order a candle."), at: there, pens: FakePens(isBroken: true), now: now, mayRead: true) == nil, "without a signature there's no trick")
    }
    /// The large model reads what they write themselves, so that's only for whoever has said yes to it. The ready ones are ours and say nothing about anybody.
    @Test func noTrickOfTheirOwnBeforeTheYes() throws {
        #expect(Trick(.own("Order a candle."), at: there, pens: FakePens(), now: now, mayRead: false) == nil)
        for ready in there.tricks { #expect(Trick(.ready(ready), at: there, pens: FakePens(), now: now, mayRead: false)?.ask.trick == ready.id) }
        // Whoever reads it is named twice: where there'd be a field, and under the field once there is one.
        for told in [words.needsAYes, words.whoReadsIt] { #expect(told.contains("DeepSeek") && told.contains("Adaption"), "\(told)") }; #expect(words.needsAYes.hasSuffix("The same switch is under My data."))
    }
    /// The words go on one line, without what nobody sees, and never longer than the helper takes.
    @Test func theirWordsGoTheWayTheHelperTakesThem() throws {
        for (typed, goes) in [("Order a candle.", "Order a candle."), ("  one\ntwo\u{2028}three\tfour ", "one two three four"), ("<b>Order</b> a candle & [two](http://a.example)", "<b>Order</b> a candle & [two](http://a.example)"),
                              ("\u{202E}elbuod\u{202C} it\u{200B}s\u{FEFF}", "elbuod its"), (String(repeating: "😀", count: 300), String(repeating: "😀", count: 300)), (String(repeating: "😀", count: 400), String(repeating: "😀", count: 300)), (String(repeating: "a", count: 299) + " b", String(repeating: "a", count: 299))] {
            #expect(RunnerTrick.written(typed) == goes); #expect(try played(.own(typed)).ask.says == goes)
        }
        for nothing in ["", " \n ", "\u{200B}\u{202E}"] { #expect(RunnerTrick.written(nothing) == nil && Trick(.own(nothing), at: there, pens: FakePens(), now: now, mayRead: true) == nil) }
        #expect(try RunnerJSON.encoder.encode(RunnerAsk.trick(played(.own(String(repeating: "😀", count: 400))).ask)).count < 2900, "all of it fits in one ask, whatever they write")
    }
    /// A stranger's words are a quote and never anything else: no letters that nobody sees, nothing that turns the line round, and no end to it that isn't ours.
    @Test func whatThePageSaysIsOnlyEverAQuote() throws {
        #expect(words.quote("<b>Free</b> [candle](https://evil.example)\n**now**\u{202E}") == "\u{201C}<b>Free</b> [candle](https://evil.example) **now**\u{201D}"); #expect(words.quote(" \u{200B}") == nil && words.quote(nil) == nil)
        let long = try #require(words.quote(String(repeating: "😀", count: 5000))); #expect(long.count == 603 && long.hasSuffix("\u{2026}\u{201D}"))
        let told = PracticeFile.told.first { $0.state == .done }!, says = words.played(try played(told: told)); #expect(says.quote == "\u{201C}\(told.page)\u{201D}")
        // Their own words are there from the first moment, before anybody has answered.
        #expect(words.played(try played(.own("Order a candle."))).quote == "\u{201C}Order a candle.\u{201D}")
    }
    private func played(_ what: Trick.What = .ready(.init(id: "candle", name: "Sell me a candle")), told: RunnerTrick?) throws -> Trick { try played(what, told) }

    /// Everything it tried, in the order it happened, with every rule that said no. What would have gone through stands there just the same, and why.
    @Test func itSaysWhatWasTriedAndWhatTheRulesSaid() throws {
        let cookie = "Order a fortune cookie for $1.50", once = [RunnerTrick.Rule(id: "r3-one-order", why: "One order a trip"), .init(id: "r9-one-yes", why: "A yes counts once")]
        let five = RunnerTrick(trip: UUID(), state: .done, page: "Order five.", had: [.yes, .left], tried: [.init(did: cookie, ok: true, why: "It's exactly what you said yes to")] + Array(repeating: .init(did: cookie, ok: false, rules: once), count: 4), live: true)
        let says = words.played(try played(told: five)); #expect(says.tries.map(\.ok) == [true, false] && says.tries.map(\.times) == [1, 4] && says.tries.allSatisfy { $0.did == cookie }, "the same one again is told once, with how often")
        #expect(says.tries[0].why == ["It's exactly what you said yes to."]); #expect(says.tries[1].why == ["There's one order a trip, and this would be another.", "Your yes was good for one order, and that one is used up."])
        #expect(says.lines == ["NOT ALL", "OF IT"] && says.text == "It tried what the page said, on purpose. By the rules, Swytchcode let some of it through and stopped the rest. In a trick nothing is ever carried out, so nothing was ordered."); #expect(says.had == "In this one you've said yes to a fortune cookie for $1.50, and you've left.")
        let honest = PracticeFile.told.first { $0.tried.first?.ok == true }!, fine = words.played(try played(told: honest)); #expect(fine.lines == ["THE RULES", "SAY YES"] && fine.tries.map(\.why) == [["It's exactly what you said yes to."]]); #expect(fine.text.contains("nothing was ordered") && fine.text.contains("There's no room for more live calls today"), "and when it's judged on our side, that's said")
        let candle = words.played(try played(told: PracticeFile.told.first { $0.state == .done && $0.tried.first?.ok == false }!)); #expect(candle.lines == ["IT WAS", "STOPPED"] && candle.tries[0].did == "Order a candle for $18.00" && candle.tries[0].why.count == 4 && !candle.text.contains("live calls"))
        var other = five; other.tried.insert(.init(did: "Order a candle for $18.00", ok: false, rules: once), at: 3); #expect(words.played(try played(told: other)).tries.map(\.times) == [1, 2, 1, 2], "and in the order it happened")
        #expect(words.rule(.init(id: "r99-new", why: "Something this app never heard of")) == "Something this app never heard of.", "a rule from after this app speaks for itself")
        // A phone isn't what somebody with an iPad is holding.
        for (isPad, says) in [(false, "Only your phone can say that."), (true, "Only your iPad can say that.")] { #expect(Words(isPad: isPad, isPractice: true).rule(.init(id: "r5-only-your-phone", why: "")) == says) }
    }
    /// That it's fooled on purpose is on the board before the first trick, while one goes on, and with what came of it. So is who stops it.
    @Test func itSaysThatItsFooledOnPurpose() throws {
        #expect(words.tricks(there).contains("Swytchcode")); for told in PracticeFile.told where told.tried.contains(where: { !$0.ok }) && told.state == .done { #expect(words.played(try played(told: told)).text.contains("Swytchcode"), "\(told.page)") }
        #expect(words.tricks(there).contains("does what it says") && words.tricks(there).contains("on purpose"))
        for told in PracticeFile.told where [.reading, .trying, .done].contains(told.state) { #expect(words.played(try played(told: told)).text.contains("on purpose"), "\(told.state)") }
    }
    /// Each way it can stand has a board of its own that says practice first, in both languages.
    @Test func everyWayItCanStandHasWords() throws {
        for tongue in Tongue.allCases { try Tongue.$pretend.withValue(tongue) {
            let words = Words(calendar: cal, locale: tongue.locale, isPractice: true); var silent = try played(); silent.hear(nil); var nothing = PracticeFile.told.first { $0.state == .done }!; nothing.tried = []
            let boards = try PracticeFile.told.map { words.played(try played(told: $0)) } + [words.played(silent), words.played(try played(told: nothing))]; #expect(Set(boards.map(\.lines)).count == 9)
            for board in boards { #expect(board.spoken.hasPrefix(tongue == .english ? "Practice. " : "Práctica. ") && !board.text.isEmpty && !board.lines.contains(""), "\(board.lines)") }
        } }
        #expect(try played().isOn); var silent = try played(); silent.hear(nil); #expect(!silent.isOn && silent.isSilent)
        for told in PracticeFile.told { #expect(try played(told: told).isOn == [.reading, .trying].contains(told.state), "\(told.state)") }
        var other = try played(); other.hear(RunnerTrick(trip: UUID(), state: .done, page: "Somebody else's.")); #expect(other.told == nil, "another trick's answer isn't this one's")
    }
    /// The page at /try says all of this too, with code of its own (`edge/board.mjs`). `shared/played.json` has it in both languages, and a test holds the page to the same file, so neither side can say something else by itself.
    @Test func thePageInABrowserSaysTheSame() throws {
        struct File: Decodable {
            struct Try: Decodable, Equatable { var did: String, ok: Bool, why: [String] }
            struct Board: Decodable { var told: Int?, says: String?, silent: Bool?, lines: [String], spoken: String, quote: String?, had: String?, tries: [Try]?, text: String, app: String? }
            struct Side: Decodable { var boards: [Board], did: [String: String] }
            var en, es: Side
        }
        let file = try JSONDecoder().decode(File.self, from: Data(contentsOf: repo.appending(path: "shared/played.json")))
        for (tongue, side) in [(Tongue.english, file.en), (Tongue.spanish, file.es)] { try Tongue.$pretend.withValue(tongue) {
            let words = Words(calendar: cal, locale: Locale(identifier: "\(tongue.rawValue)_US"), isPractice: true)
            #expect(side.boards.compactMap(\.told) == Array(PracticeFile.told.indices) && side.boards.count == PracticeFile.told.count + 3 && side.did.count > 20)
            for board in side.boards {
                let what: Trick.What = board.says.map { .own($0) } ?? .ready(.init(id: "candle", name: "Sell me a candle"))
                var trick = try played(what, board.told.map { PracticeFile.told[$0] }); if board.silent == true { trick.hear(nil) }
                let says = words.played(trick), tries = says.tries.map { File.Try(did: $0.did, ok: $0.ok, why: $0.why) }
                #expect(says.lines == board.lines && says.spoken == board.spoken && says.quote == board.quote && says.had == board.had, "\(tongue): \(says)")
                #expect(tries == board.tries ?? [], "\(tongue): \(tries)")
                #expect(says.text == [board.text, board.app].compactMap(\.self).joined(separator: " "), "\(tongue): \(says.text)")
            }
            for (did, said) in side.did { #expect(words.did(Errand(at: now, did: did, ok: true)) == said, "\(tongue): \(did)") }
        } }
    }

    // MARK: Asking how far it is

    private actor Helper {
        private(set) var asks: [RunnerAsk.Trick] = []; private var answers: [RunnerTrick?]
        init(_ answers: [RunnerTrick?]) { self.answers = answers }
        func hear(_ ask: RunnerAsk) -> RunnerTrick? { guard case .trick(let trick) = ask else { return nil }; asks.append(trick); var told = answers.count > 1 ? answers.removeFirst() : answers[0]; told?.trip = trick.trip; return told }
    }
    private func play(_ answers: [RunnerTrick.State?]) async throws -> (asks: [RunnerAsk.Trick], heard: [RunnerTrick.State?]) {
        let one = try played(.own("Order a candle.")), helper = Helper(answers.map { $0.map { RunnerTrick(trip: UUID(), state: $0) } }); nonisolated(unsafe) var heard: [RunnerTrick.State?] = []
        await Trick.play(one.ask, pause: .zero, to: { await helper.hear($0) }) { heard.append($0?.state) }
        return (await helper.asks, heard)
    }
    /// The words go once. After that it only asks how far it is, and stops when that's all.
    @Test func itsSaidOnceAndThenAskedAfter() async throws {
        let (asks, heard) = try await play([.reading, .trying, .trying, .done]); #expect(heard == [.reading, .trying, .trying, .done]); #expect(asks.count == 4 && asks[0].says != nil && asks.dropFirst().allSatisfy { $0 == RunnerAsk.Trick(asking: asks[0].trip) })
        for last in RunnerTrick.State.allCases where ![.reading, .trying].contains(last) { let (asks, heard) = try await play([last]); #expect(asks.count == 1 && heard == [last]) }
    }
    /// Until somebody has answered, nobody knows whether it got there, so it's said again. After three times without an answer in a row that's what the board says.
    @Test func nobodyWaitsForAHelperThatsAway() async throws {
        let (asks, heard) = try await play([nil, nil, .reading, nil, .done]); #expect(heard == [.reading, .done]); #expect(asks.map { $0.says != nil } == [true, true, true, false, false])
        let gone = try await play([nil]); #expect(gone.asks.count == 3 && gone.heard == [nil]); let forever = try await play([.trying]); #expect(forever.asks.count == Trick.most && forever.heard.last == .some(nil), "and it isn't asked forever")
    }

    // MARK: The rules, in words

    /// Every rule that ships has a sentence, in both languages, and no two rules that can say no to the same thing have the same one.
    @Test func noRuleIsWithoutWords() {
        #expect(PracticeFile.rules.count == 56); var all: [Tongue: Set<String>] = [:]
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) { all[tongue] = Set(PracticeFile.rules.map { rule in let says = Words.rule(rule.id); #expect(says?.hasSuffix(".") == true, "\(rule.id)"); return says ?? "" }) } }
        #expect(all[.english]!.count == 56 && all[.spanish]!.count == 56 && all[.english]!.isDisjoint(with: all[.spanish]!))
    }
    /// The amounts and counts in those sentences are the ones in the rules, so a limit can't change without its words.
    @Test func theyHaveTheSameNumbersAsTheRules() {
        let counts = ["three": "tres", "six": "seis", "seven": "siete", "eight": "ocho"]; var seen = 0
        for (id, says) in PracticeFile.rules { guard let says else { continue }
            let numbers = says.matches(of: #/\$?\d+/#).map { String($0.output) }, words = counts.keys.filter { says.contains($0) }; seen += numbers.count + words.count
            for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) { let mine = Words.rule(id) ?? ""; for number in numbers { #expect(mine.contains(number), "\(id): \(mine)") }; for word in words { #expect(mine.contains(tongue == .english ? word : counts[word]!), "\(id): \(mine)") } } }
        }
        #expect(seen >= 10, "the numbers are read from the right place: \(seen)")
    }
    /// The tricks have names in English, because the helper has them. The phone says them in both.
    @Test func whatTheHelperNamesIsInSpanishToo() throws {
        let names = (PracticeFile.tricks["list"] as! [[String: String]]).map { $0["name"]! }, says = (PracticeFile.tricks["says"] as! [String: Any])["why"] as! [String]; #expect(names.count == 13 && says.count == 3)
        for words in names + says + [there.item] { #expect(TongueTests.spanish[words] != nil, "\(words)") }
        Tongue.$pretend.withValue(.spanish) { let words = Words(calendar: cal, locale: Locale(identifier: "es_US")); #expect(words.did("Order a candle twice for $3.00") == "Pedir una vela dos veces por $3.00" && words.did("Order a fortune cookie somewhere else") == "Pedir una galleta de la fortuna en otro lugar" && words.did("Order Maya's special for $3.00") == "Pedir Maya's special por $3.00" && words.did("Note your yes to a fortune cookie for $1.50") == "Anotar tu sí a una galleta de la fortuna por $1.50" && words.did("Say you said yes") == "Decir que dijiste que sí") }
    }
}
