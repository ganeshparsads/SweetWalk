import Foundation
import Testing
@testable import SweetWalkCore

/// The last look before a yes to an order, what can be changed there, and the board at the counter. What the yes signs is `YesTests`, and how paying stands is `PayTests` and `SellerTests`.
struct LastLookTests {
    static let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private var words: Words { Self.words }
    private let now = at(9)

    // MARK: The four kinds of shop

    /// One that's paid at the counter, one that's paid at Square, a real restaurant, and practice. Each at the moment there's something to say yes to.
    static func shops() throws -> [(name: String, stall: Stall, now: Date)] {
        var square = offered(site: "https://luckyfold.example/"); square.sendRunner(); PayTests.tell(&square, .none); square.yes(now: at(9), calendar: cal)
        var practice = try PracticeTests.begun(); PracticeTests.tell(&practice, .none)
        return [("counter", AheadTests.plan(cents: 950), at(9)), ("square", square, at(9)), ("theirs", SellerTests.planned(), at(9)), ("practice", practice, at(23, 41))]
    }
    private static func shown(_ s: Stall, of many: Int? = nil, now: Date = at(9)) -> Deal? { if case .open(let deal) = s.lastLook(of: many, now: now) { deal } else { nil } }
    /// What the board says about whatever is on offer.
    private static func board(_ s: Stall, of many: Int? = nil, now: Date = at(9), _ words: Words = words) -> Words.LastLook? {
        shown(s, of: many, now: now).map { words.lastLook($0, s.run!, week: s.rules.week, left: s.left(before: $0), arrive: s.current?.arrive) }
    }
    /// The helper's answer to whatever goes out next, about these things.
    private static func tell(_ s: inout Stall, _ order: RunnerNews.Order.State, _ items: [String], _ cents: Int, why: (String, String)? = nil, number: String? = nil, pay: Bool? = nil) {
        guard let ask = s.toSay else { Issue.record("nothing was said"); return }
        let trip: UUID? = switch ask { case .go(let trip): trip.trip; case .news(let id), .off(let id), .stop(let id): id; default: nil }
        let errands = why.map { [Errand(at: at(12, 30), did: "Order dumplings for $9.50", ok: false, rule: $0.0, why: $0.1)] } ?? []
        s.hear(RunnerNews(trip: trip!, state: .back, errands: errands, order: .init(state: order, items: items, cents: cents, ready: order == .placed ? at(12, 44) : nil, number: number, pay: pay)), to: ask, now: at(12, 30), calendar: cal)
    }

    // MARK: What's on it

    @Test func itSaysWhatItIsWhatItComesToAndHowItGoes() throws {
        let boards = try Self.shops().map { ($0.name, try #require(Self.board($0.stall, now: $0.now, $0.name == "practice" ? Words(calendar: cal, locale: Locale(identifier: "en_US"), isPractice: true) : words))) }, all = Dictionary(uniqueKeysWithValues: boards)
        for (name, it) in boards where name != "practice" {
            #expect(it.total == "$9.50" && it.spoken == "$9.50 at Lucky Fold" && it.place == "Lucky Fold" && it.button == "Have it ready, $9.50" && it.news == nil && it.things.map(\.text) == ["$9.50"] && it.things[0].more == nil, "\(name)")
            #expect(it.terms.map(\.name) == ["Ready", ["counter": "You pay there", "square": "You pay at Square", "theirs": "You pay on their page at Square"][name], "Can be called off"], "\(name)")
        }
        #expect(all["counter"]?.terms.map(\.text) == ["When you get there, at 12:44", "When you pick it up", "Until you set off. After that your helper can only try."])
        #expect(all["square"]?.terms.map(\.text) == ["When you get there, at 12:44", "Once you've set off", "Until it's ready. You get all of your money back."])
        // Nobody here knows when a real restaurant has it ready, nor what the tax is. Both are said that way.
        #expect(all["theirs"]?.terms.map(\.text) == ["Lucky Fold tells you when", "Once you've set off", "Until you pay there. After that only Lucky Fold can."])
        #expect(all["theirs"]?.notes.first == "Tax and any fees are added on their page." && all["square"]?.notes.contains { $0.contains("Tax") } == false && all["counter"]?.notes.contains { $0.contains("Tax") } == false && all["theirs"]?.things[0].name == "Pork dumplings")
        let practice = try #require(all["practice"]); #expect(practice.total == "$1.50" && practice.button == "Have it ready, $1.50" && practice.spoken.hasPrefix("Practice") && practice.notes == [Words(calendar: cal, locale: Locale(identifier: "en_US"), isPractice: true).testMoney])
        #expect(practice.terms.map(\.text).last == "Until it's ready. You get the test money back." && practice.terms[1] == .init(name: "You pay on Square's test page", text: "Once you've set off"))
    }
    /// The price in the letters, the one beside the thing and the one on the button are the price that's signed, for any number of it.
    @Test func thePriceIsTheSameEverywhere() throws {
        for (name, s, now) in try Self.shops() where name != "practice" {
            var s = s; s.rules.week = 20_000
            for many in s.howMany { let deal = try #require(Self.shown(s, of: many, now: now)), it = try #require(Self.board(s, of: many, now: now)), price = words.price(deal.cents); #expect(deal.items.count == many && deal.cents == 950 * many && it.total == price && it.things.map(\.text) == [price] && it.button == "Have it ready, \(price)" && it.things[0].more == (many > 1 ? "$9.50 each" : nil), "\(name) \(many)") }
        }
    }
    @Test func dollarsAreWrittenTheWayTheyDoThere() throws {
        let s = try Self.shops()[2].stall
        for place in ["en_US", "en_CA", "en_GB", "de_DE", "ja_JP", "es_MX"] { let its = Words(calendar: cal, locale: Locale(identifier: place)), it = try #require(Self.board(s, its)); #expect(it.total == its.price(950) && it.button?.hasSuffix(it.total) == true && (it.total.contains("$") || it.total.contains("USD")), "\(place)") }
        let german = Words(calendar: cal, locale: Locale(identifier: "de_DE")), it = try #require(Self.board(try Self.shops()[0].stall, german)); #expect(it.total.hasPrefix("9,50") && it.terms[0].text.hasSuffix("12:44"), "and it's a quarter to one the way they'd write it")
    }
    /// A little number of something with a word of its own before it.
    @Test func severalOfAThingAreSaidOnce() {
        #expect(words.list(["dumplings", "dumplings"]) == "2 \u{00D7} dumplings" && words.list(["a fortune cookie", "a fortune cookie", "a fortune cookie"]) == "3 \u{00D7} fortune cookie" && words.list(["dumplings", "a milk bun"]) == "dumplings and a milk bun" && words.list(["dumplings"]) == "dumplings")
    }

    // MARK: The yes

    /// What's signed is what stood there. A second tap, a number that isn't on offer and a price of somebody else's sign nothing.
    @Test func theYesIsToExactlyWhatStoodThere() throws {
        var s = SellerTests.planned(); s.rules.week = 5000; let two = try #require(s.deal(of: 2)); #expect(two.items == ["Pork dumplings", "Pork dumplings"] && two.cents == 1900 && two.trip == s.deal?.trip && two.shop == s.deal?.shop)
        var cheap = two; cheap.what = .order(two.items, cents: 950); s.haveItReady(cheap, pens: FakePens(), now: now); #expect(s.run?.yes == nil, "two for the price of one")
        var mixed = two; mixed.what = .order(["Pork dumplings", "Fried rice"], cents: 1900); s.haveItReady(mixed, pens: FakePens(), now: now); #expect(s.run?.yes == nil, "something nobody has a price for")
        s.haveItReady(two, pens: FakePens(), now: now); let yes = try #require(s.run?.yes); #expect(yes.deal == two); guard case .go(let trip)? = s.toSay else { Issue.record("no order"); return }
        #expect(trip.items == two.items && trip.yes?.deal == two)
        for again in [two, s.deal(of: 1), s.deal(of: 3)] { if let again { s.haveItReady(again, pens: FakePens(), now: now) } }; #expect(s.run?.yes == yes && s.toSay == .go(trip), "a second tap orders nothing more")
        var quiet = s; quiet.run!.news = nil; #expect(quiet.lastLook(now: now) == .gone, "with a yes behind them and no word from the helper yet, nothing asks them again")
        Self.tell(&s, .waiting, two.items, 1900); s.haveItReady(two, pens: FakePens(), now: now); #expect(s.run?.yes == yes && s.toSay == nil && s.lastLook(now: now) == .gone)
    }
    /// One order comes to $25 at most, and their week has the last word before that.
    @Test func onlyAsManyAsTheRulesAllow() throws {
        func most(_ cents: Int, week: Int, spent: Int = 0) -> Int { var s = AheadTests.plan(cents: cents); s.rules.week = week; if spent > 0 { _ = try? s.pen(from: FakePens(), now: at(9)); s.spend(cents: spent, at: at(8)) }; return s.howMany.upperBound }
        #expect(most(950, week: 20_000) == 2 && most(150, week: 20_000) == 5 && most(500, week: 20_000) == 5 && most(501, week: 20_000) == 4 && most(2400, week: 20_000) == 1, "a cent over is too much")
        #expect(most(500, week: 1500) == 3 && most(500, week: 1500, spent: 600) == 1 && most(950, week: 1500) == 1)
        let s = AheadTests.plan(cents: 950), one = try #require(s.deal); #expect(s.deal(of: 1) == one && s.deal(of: 2) == nil && s.deal(of: 0) == nil && s.lastLook(of: 2, now: now) == .open(one), "what isn't on offer is never on the board")
    }
    /// Opening it, going back and time going by sign nothing, and neither does another number.
    @Test func nothingButAYesIsAYes() throws {
        for (name, before, now) in try Self.shops() {
            var s = before; for many in [nil, 1, 2, 3] as [Int?] { _ = s.lastLook(of: many, now: now); _ = many.flatMap(s.deal(of:)) }; #expect(s == before, "\(name)")
            s.wake(now: now + 60, calendar: cal); #expect(s.run?.yes == nil && s.run?.isWanted == false && s.toSay.map { if case .go(let trip) = $0 { trip.yes == nil } else { true } } ?? true, "\(name)")
        }
    }

    // MARK: Something else from the menu

    private static func dish(_ name: String, _ cents: Int?, _ part: String? = nil, choose: Bool? = nil) -> PlaceCard.Dish { .init(name: name, section: part, cents: cents, choose: choose) }
    /// What the place has said lately, with all of its menu.
    private static func menu(_ s: Stall, by: PlaceCard.Source? = .square, takes: Bool = true, _ all: [PlaceCard.Dish]? = nil) -> [String: PlaceCard] {
        let o = s.current!; var card = o.card!; card.takes = takes ? true : nil
        card.menu = .init(isWhole: true, all: all ?? [dish("Fried rice", 1100, "Rice"), dish("Pork dumplings", 950, "Dumplings"), dish("Chili crisp wontons", 1050, "Dumplings"), dish("Whole duck", 4800, "Mains"), dish("Dan dan noodles", 1300, "Noodles", choose: true), dish("Soup of the day", nil, "Soups")], by: by); return [o.spot.key: card]
    }
    @Test func onlyWhatOneTapCanOrderIsOffered() {
        let s = SellerTests.planned(); #expect(s.others(on: Self.menu(s)).map(\.name) == ["Chili crisp wontons", "Fried rice"], "what's in the same part of the menu first. Something to choose, something without a price and what's more than one order may come to aren't there")
        #expect(s.others(on: [:]).isEmpty && s.others(on: Self.menu(s, by: .site)).isEmpty && s.others(on: Self.menu(s, takes: false)).isEmpty, "and only from the menu that's ordered from")
        var small = s; small.rules.week = 1050; #expect(small.others(on: Self.menu(s)).map(\.name) == ["Chili crisp wontons"])
        #expect(s.others(on: Self.menu(s, (0..<30).map { Self.dish("Number \($0)", 500) })).count == 8)
        let agreed = SellerTests.agreed(); #expect(agreed.others(on: Self.menu(agreed)).isEmpty, "nothing is changed behind a yes"); let plain = AheadTests.plan(cents: 950); #expect(plain.others(on: ["x": s.current!.card!]).isEmpty)
    }
    /// The plan goes on with that dish. Its price is asked for before anybody can say yes to it, and an answer that was still on its way about the first one counts for nothing.
    @Test func somethingElseIsAskedForBeforeThereIsAYes() throws {
        var s = SellerTests.planned(); let was = try #require(s.deal), plan = try #require(s.current); s.rather(Self.dish("Fried rice", 1100))
        guard case .go(let look)? = s.toSay else { Issue.record("nobody asked"); return }; #expect(look.place.dish == "Fried rice" && look.items.isEmpty && look.yes == nil && look.trip == plan.id && s.current?.leave == plan.leave, "the walk is as it was")
        guard case .asking(let coming)? = Optional(s.lastLook(now: now)) else { Issue.record("a yes too early"); return }; #expect(coming?.cents == 1100 && coming?.items == ["Fried rice"]); if let coming { s.haveItReady(coming, pens: FakePens(), now: now) }; s.haveItReady(was, pens: FakePens(), now: now); #expect(s.run?.yes == nil)
        var late = s; Self.tell(&late, .none, ["Pork dumplings"], 950, pay: true); #expect(late.deal == nil && late.run?.news?.order.items != ["Pork dumplings"])
        Self.tell(&s, .none, ["Fried rice"], 1150, pay: true); let deal = try #require(Self.shown(s)); #expect(deal.items == ["Fried rice"] && deal.cents == 1150, "it costs what the shop says today, whatever the menu said"); s.haveItReady(deal, pens: FakePens(), now: now); #expect(s.run?.yes?.deal == deal)
        var gone = s; gone.rather(Self.dish("Pork dumplings", 950)); #expect(gone == s, "after the yes there's nothing to pick")
        s = try PayTests.reopened(s); #expect(s.current?.rather == "Fried rice" && s.current?.sale?.dish == "Fried rice")
    }

    /// What they picked instead has sold out. What they had before is one tap away again, and with weather the shop won't make anything in nothing is.
    @Test func whatHasSoldOutLeadsBackToTheRest() throws {
        var s = SellerTests.planned(); let cards = Self.menu(s); s.rather(Self.dish("Fried rice", 1100)); Self.tell(&s, .none, [], 0, pay: true)
        #expect(s.lastLook(now: now) == .gone && s.others(on: cards).map(\.name).contains("Pork dumplings")); s.rather(Self.dish("Pork dumplings", 950)); Self.tell(&s, .none, ["Pork dumplings"], 950, pay: true); #expect(Self.shown(s)?.items == ["Pork dumplings"])
        var o = s.current!; o.outlook?.mayOrder = false; s.phase = s.phase.with(o); #expect(s.lastLook(now: now) == .gone && s.others(on: cards).isEmpty)
    }
    /// The place is asked again before they leave, and the plan is still for what they picked. If it isn't on the menu any more, it's for what they were after.
    @Test func whatTheyPickedStaysThat() {
        func again(_ all: [PlaceCard.Dish]?) -> Stall {
            var s = SellerTests.planned(), r = SplitMix(4); let menu = Self.menu(s, all); s.rather(Self.dish("Fried rice", 1100)); Self.tell(&s, .none, ["Fried rice"], 1100, pay: true)
            s.check(clear(), asked: at(10), cards: menu, busy: [], at: s.current!.spot.at, now: at(10), calendar: cal, using: &r); return s
        }
        let still = again(nil); #expect(still.current?.sale?.dish == "Fried rice" && still.current?.rather == "Fried rice" && still.deal?.items == ["Fried rice"])
        let gone = again([Self.dish("Pork dumplings", 950, "Dumplings")]); #expect(gone.current?.sale?.dish == "Pork dumplings" && gone.current?.rather == nil)
    }

    // MARK: What they agreed to is what they see

    /// The same thing for the same price on the plan, on the way, at the counter and in the month.
    @Test func theSameThingForTheSamePriceEverywhere() throws {
        var s = AheadTests.plan(cents: 950); s.rules.week = 5000; let two = try #require(s.deal(of: 2)); s.haveItReady(two, pens: FakePens(), now: now); #expect(words.agreed(s.run) == nil, "not before the helper has it")
        Self.tell(&s, .waiting, two.items, 1900); let thing = "2 \u{00D7} dumplings, $19"; #expect(words.agreed(s.run) == thing && words.heading(s.run!) == thing)
        s.setOff(now: at(12, 30)); Self.tell(&s, .placed, two.items, 1900, number: "D42"); #expect(words.order(s)?.hasPrefix(thing) == true, "\(words.order(s) ?? "")")
        s.arrive(now: at(12, 44), calendar: cal); let there = try #require(words.counter(s.run!, now: at(12, 44))); #expect(there.things.map(\.name) == ["2 \u{00D7} dumplings"] && there.things.map(\.text) == ["$19"])
        s.hasIt(true, now: at(12, 45), calendar: cal); let walk = try #require(s.crate.last); #expect(walk.bought == .init(items: two.items, cents: 1900) && words.had(walk) == "2 \u{00D7} dumplings, $19.")
    }
    /// Asked again, with the new price in the letters and why above it. Nothing was ordered, and only another yes orders anything.
    @Test func aNewPriceIsTheLastLookOnceMore() throws {
        var s = AheadTests.plan(cents: 950); s.haveItReady(now: now); Self.tell(&s, .waiting, ["dumplings"], 950); s.setOff(now: at(12, 30)); Self.tell(&s, .changed, ["dumplings"], 1050)
        #expect(s.run?.asksAgain == true && s.run?.snag(isSilent: false) == .changed); let it = try #require(Self.board(s, now: at(12, 31))); #expect(it.total == "$10.50" && it.lines == ["IT'S NOW", "$10.50"] && it.spoken == "It's now $10.50 at Lucky Fold" && it.button == "Yes, $10.50 is fine" && it.news == .init(text: "You said yes to $9.50, so nothing was ordered."))
        #expect(it.things == [.init(name: "Dumplings", text: "$10.50", more: nil, was: "$9.50")], "the old one is crossed out"); let first = try #require(Self.board(AheadTests.plan(cents: 950), now: now)); #expect(first.lines == ["$9.50"] && first.things.allSatisfy { $0.was == nil } && first.news == nil, "the first time nothing cost anything else")
        // No room for it in their week: it's still what it costs now, and there's no yes.
        let full = words.lastLook(try #require(s.deal), s.run!, week: 1500, left: 500, arrive: nil); #expect(full.lines == it.lines && full.button == nil && full.things == it.things)
        // Asked again for the same price, because of the week. Nothing costs anything else, so no board says so.
        var week = s; week.run!.news!.order.cents = 950; week.run!.news!.order.week = 5950; let same = words.lastLook(try #require(week.deal), week.run!, week: 9000, left: 4000, arrive: nil); #expect(same.lines == ["$9.50"] && same.things.allSatisfy { $0.was == nil } && same.button == "Have it ready, $9.50" && same.news?.heading == "Past $50 this week")
        let old = try #require(s.run?.yes); s.haveItReady(try #require(old.deal), pens: FakePens(), now: at(12, 31)); #expect(s.run?.yes == old, "the old price is off"); s.haveItReady(try #require(s.deal), pens: FakePens(), now: at(12, 31)); #expect(s.run?.yes?.deal?.cents == 1050)
        // More than they let it spend. Then there's no yes to it at all.
        var dear = AheadTests.plan(cents: 950); dear.haveItReady(now: now); Self.tell(&dear, .waiting, ["dumplings"], 950); dear.setOff(now: at(12, 30)); Self.tell(&dear, .changed, ["dumplings"], 1950); #expect(dear.run?.asksAgain == false && dear.deal == nil && dear.lastLook(now: at(12, 31)) == .gone)
    }
    @Test func soldOutEndsWithOneSentence() throws {
        // Before the yes: there's no price for it any more.
        var before = SellerTests.offer(); Self.tell(&before, .none, [], 0); before.yes(now: now, calendar: cal); #expect(before.lastLook(now: now) == .gone); let board = words.gone(before); #expect(board.lines == ["NOTHING", "ORDERED"] && board.text == "Lucky Fold has no price for it any more. It may be sold out.")
        // And after it, when the helper looks once more.
        var after = SellerTests.agreed(); after.setOff(now: at(12, 30)); Self.tell(&after, .refused, ["Pork dumplings"], 950, why: ("r3-known-price", "No order without a price"), pay: true)
        #expect(after.run?.snag(isSilent: false) == .refused && after.deal == nil); let said = words.trouble(.refused, after.run!); #expect(said.lines == ["NOTHING", "ORDERED"] && said.text == board.text)
    }
    /// They stopped taking orders between the yes and the page, or the time to pay ran out.
    @Test(arguments: [RunnerPay.State.refused, .late]) func aShopThatHasShutEndsWithOneSentence(_ state: RunnerPay.State) throws {
        for (s, said) in [(PayTests.left(), PayTests.said(state, on: PayTests.left())), (SellerTests.left(), SellerTests.said(state, SellerTests.left()))] as [(Stall, RunnerPay)] {
            var s = s, said = said; said.trip = s.run!.id; s.hear(said); let board = words.paying(state, s.run!, now: at(12, 31)); #expect(s.run?.due(now: at(12, 31)) == state && board.spoken == "Nothing bought" && board.text.hasSuffix("so nothing was bought.") && s.deal == nil && s.run?.checkout(now: at(12, 31)) == nil)
            #expect(words.counter(s.run!, now: at(12, 31)) == nil && s.lastLook(now: at(12, 31)) == .gone)
        }
    }
    /// Too late for a yes, a helper that doesn't answer, and weather the shop won't make anything in.
    @Test func whateverElseIsInTheWayIsSaidToo() throws {
        let s = AheadTests.plan(cents: 950); #expect(Self.shown(s, now: now) != nil)
        var off = s; off.changeOfPlan(now: at(10)); #expect(off.lastLook(now: at(10)) == .gone); var out = s; out.setOff(now: at(12, 31)); #expect(out.lastLook(now: at(12, 31)) == .gone, "once they've left there's nothing to have ready")
        #expect(words.gone(s, silent: true).text == "Your helper isn't answering, so it can't order anything.")
        var wet = s, o = wet.current!; o.outlook?.mayOrder = false; wet.phase = wet.phase.with(o); #expect(wet.lastLook(now: now) == .gone && words.gone(wet).text == "The shop won't make it ready in this weather. Get it there.")
        // The day before it's too soon, and a yes wouldn't last.
        #expect(Self.shown(AheadTests.plan(cents: 950), now: at(20, day: 11)) == nil)
    }

    // MARK: Paying

    /// However that ends, and whether or not the app was closed meanwhile: the board that comes up is the one for it, and at the counter there's something to say only once the shop has it.
    @Test(arguments: RunnerPay.State.allCases.filter { $0 != .theirs }) func whateverSquareSaysThereIsOneBoardForIt(_ state: RunnerPay.State) throws {
        let s = try PayTests.reopened(PayTests.stands(state)), due = s.run?.due(now: at(12, 31)); #expect(due != nil, "\(state)")
        #expect((words.counter(s.run!, now: at(12, 31)) != nil) == [.paid, .kept].contains(state)); var there = s; there.goOn(after: due!); there.arrive(now: at(12, 44), calendar: cal); #expect(there.isAtTheCounter(now: at(12, 44)) == [.paid, .kept].contains(state))
        // At a real restaurant nobody here knows, so there's no number and nothing to say, whatever anybody claims.
        var theirs = SellerTests.opened(); theirs.tells(.order, nil); theirs.hear(SellerTests.said(state, theirs)); theirs = try PayTests.reopened(theirs); theirs.arrive(now: at(12, 44), calendar: cal)
        #expect(!theirs.isAtTheCounter(now: at(12, 44)) && words.counter(theirs.run!, now: at(12, 44)) == nil && theirs.crate.last?.bought == nil, "\(state)")
    }

    // MARK: At the counter

    private static func placed(number: String? = "D42") -> Stall { var s = AheadTests.plan(cents: 950); s.haveItReady(now: at(9)); tell(&s, .waiting, ["dumplings"], 950); s.setOff(now: at(12, 30)); tell(&s, .placed, ["dumplings"], 950, number: number); return s }
    @Test func itComesUpRightBeforeTheyreThere() throws {
        var s = Self.placed(); #expect(!s.isAtTheCounter(now: at(12, 41)) && s.isAtTheCounter(now: at(12, 42)) && s.isAtTheCounter(now: at(13)))
        s.isNotThere(); s = try PayTests.reopened(s); #expect(!s.isAtTheCounter(now: at(12, 43)), "they've said so, and the way there goes on"); s.arrive(now: at(12, 46), calendar: cal); #expect(s.isAtTheCounter(now: at(12, 46)))
        // Having it is being there.
        var early = Self.placed(); early.hasIt(true, now: at(12, 35), calendar: cal); #expect(early == Self.placed() || early.run?.hasIt == nil, "nobody asked yet"); early.hasIt(true, now: at(12, 43), calendar: cal)
        guard case .paid = early.phase else { Issue.record("not there"); return }; #expect(!early.isAtTheCounter(now: at(12, 44)) && early.crate.last?.bought == .init(items: ["dumplings"], cents: 950) && words.atTheCounter(early.run) == nil, "and it isn't said twice")
    }
    @Test func whoeverDidntGetItHasBoughtNothing() throws {
        var s = Self.placed(); s.arrive(now: at(12, 44), calendar: cal); s.hasIt(false, now: at(12, 45), calendar: cal); #expect(!s.isAtTheCounter(now: at(12, 45)) && s.crate.last?.bought == nil && s.run?.hasIt == false); #expect(words.had(try #require(s.crate.last)) == nil && words.atTheCounter(s.run) == nil, "nothing was paid, so there's nothing left to say about it")
        // Paid at Square, it's still theirs, and the number for it stays on the board.
        var paid = PayTests.stands(.paid); paid.arrive(now: at(12, 44), calendar: cal); paid.hasIt(false, now: at(12, 45), calendar: cal); let left = try #require(words.atTheCounter(paid.run)); #expect(left.heading == "Still yours" && left.text.contains("It's paid.") && left.text.contains("4207") && paid.crate.last?.bought == nil)
        paid = PayTests.stands(.paid); paid.arrive(now: at(12, 44), calendar: cal); paid.hasIt(true, now: at(12, 45), calendar: cal); #expect(words.atTheCounter(paid.run) == nil)
        for make in [{ AheadTests.plan(cents: 950) }, { var t = AheadTests.plan(cents: 950); t.haveItReady(now: at(9)); Self.tell(&t, .waiting, ["dumplings"], 950); return t }] as [() -> Stall] { var t = make(); t.setOff(now: at(12, 30)); t.arrive(now: at(12, 44), calendar: cal); #expect(!t.isAtTheCounter(now: at(12, 44)), "nothing is waiting there") }
        var off = Self.placed(); off.changeOfPlan(now: at(12, 43)); #expect(!off.isAtTheCounter(now: at(12, 43)))
    }
    @Test func itSaysWhatToSay() throws {
        let it = try #require(words.counter(Self.placed().run!, now: at(12, 43))); #expect(it.lines == ["SAY", "D42"] && it.spoken == "Say D42 at the counter." && it.place == "Lucky Fold" && it.things == [.init(name: "Dumplings", text: "$9.50", more: nil)] && it.note == "Ready at 12:44. You pay here.")
        let bare = try #require(words.counter(Self.placed(number: nil).run!, now: at(12, 45))); #expect(bare.lines == ["ASK FOR", "DUMPLINGS"] && bare.spoken == "Ask for dumplings at the counter." && bare.note == "You pay here.", "without a number it's by what they ordered")
        let paid = PayTests.stands(.paid); #expect(words.counter(paid.run!, now: at(12, 45))?.note == "It's paid." && words.counter(paid.run!, now: at(12, 45))?.lines.last == "4207")
        let test = Words(calendar: cal, locale: Locale(identifier: "en_US"), isPractice: true), practice = try PracticeTests.left(.paid); #expect(test.counter(practice.run!, now: at(23, 55))?.note == "Paid with test money." && test.counter(practice.run!, now: at(23, 55))?.spoken.hasPrefix("Practice") == true)
    }
    /// Whoever didn't get it has something to hold out to the people there. That nothing was paid is only said where that's so.
    @Test func whatToShowThemIsWhatTheShopKnowsItBy() throws {
        let it = try #require(words.showThem(Self.placed().run!, now: at(12, 43)))
        #expect(it.lines == ["SHOW THEM", "THIS"] && it.spoken == "Show them this" && it.place == "Lucky Fold" && it.things == [.init(name: "Dumplings", text: "$9.50", more: nil)] && it.order == "Order D42 for Sweet Walk, ready at 12:44.")
        #expect(it.note == "You haven't paid anything. If they don't have it, you owe nothing." && it.no == "No luck, I'll order here"); #expect(words.showThem(Self.placed().run!, now: at(13))?.order == it.order, "also once it was to be ready")
        // Whatever the shop didn't say isn't there.
        for (number, isTimed, says) in [("D42", false, "Order D42 for Sweet Walk."), (nil, true, "An order for Sweet Walk, ready at 12:44."), (nil, false, "An order for Sweet Walk.")] as [(String?, Bool, String)] {
            var run = Self.placed(number: number).run!; if !isTimed { run.news!.order.ready = nil }; #expect(words.showThem(run, now: at(12, 43))?.order == says)
        }
        // Paid at Square, or with test money. Neither may read that nothing was paid.
        let paid = try #require(words.showThem(PayTests.stands(.paid).run!, now: at(12, 45))); #expect(paid.note == "It's paid." && paid.no == "No luck" && paid.order.contains("4207"))
        let test = Words(calendar: cal, locale: Locale(identifier: "en_US"), isPractice: true), practice = try #require(test.showThem(try PracticeTests.left(.paid).run!, now: at(23, 55))); #expect(practice.note == "Paid with test money." && practice.no == "No luck" && practice.spoken.hasPrefix("Practice"))
        // With nothing to say at the counter there's nothing to show either.
        var off = Self.placed(); off.changeOfPlan(now: at(12, 43)); #expect(words.showThem(off.run!, now: at(12, 43)) == nil && words.showThem(PayTests.stands(.late).run!, now: at(12, 45)) == nil)
    }

    // MARK: Their week

    /// What's left is on it when that changes something, and not before.
    @Test func theirLimitIsSaidWhereItMatters() throws {
        func notes(_ cents: Int, week: Int, spent: Int = 0) throws -> [String] { try #require(Self.board(Self.week(cents, week, spent))).notes }
        #expect(try notes(950, week: 5000) == [], "there's room for four more"); #expect(try notes(950, week: 1500) == ["That leaves $5.50 of your $15 this week."]); #expect(try notes(950, week: 1900) == [] && notes(950, week: 1899) == ["That leaves $9.49 of your $19 this week."], "one more would be too much")
        #expect(try notes(950, week: 20_000, spent: 4500) == ["That makes $54.50 this week."] && notes(950, week: 20_000, spent: 4050) == [], "past fifty dollars, and not at fifty")
        #expect(try notes(950, week: 6000, spent: 4500) == ["That makes $54.50 this week."], "one sentence about it is enough")
    }
    private static func week(_ cents: Int, _ week: Int, _ spent: Int) -> Stall { var s = AheadTests.plan(cents: cents); s.rules.week = week; if spent > 0 { _ = try? s.pen(from: FakePens(), now: at(9)); s.spend(cents: spent, at: at(8)) }; return s }
    /// The rules would stop it on the way, so nobody is asked for a yes that comes to nothing.
    @Test func whatTheirWeekHasNoRoomForGetsNoYes() throws {
        let s = Self.week(950, 1500, 1000), it = try #require(Self.board(s)); #expect(s.isTooMuch(try #require(s.deal)) && it.button == nil && it.notes == ["There's $5 left of your $15 this week, so your helper can't order it."])
        #expect(try #require(Self.board(Self.week(950, 1500, 1500))).notes == ["Nothing is left of your $15 this week, so your helper can't order it."]); #expect(!Self.week(950, 1500, 550).isTooMuch(try #require(s.deal)), "what's left is exactly enough")
    }

    // MARK: The words

    /// Everything either board can say, in both languages.
    private static func said(_ tongue: Tongue) throws -> [(isMoney: Bool, text: String)] {
        try Tongue.$pretend.withValue(tongue) {
            let locale = Locale(identifier: tongue == .spanish ? "es_US" : "en_US"); var all: [(Bool, String)] = []
            for (name, s, now) in try shops() {
                let words = Words(calendar: cal, locale: locale, isPractice: name == "practice")
                for (week, isOut) in [(5000, false), (1500, false), (900, false), (5000, true)] {
                    var s = s; s.rules.week = week; if name == "practice", week != 5000 { continue }
                    guard let deal = s.deal ?? shown(s, now: now) else { continue }; var run = s.run!; if isOut { run.isOut = true }
                    let it = words.lastLook(deal, run, week: week, left: s.left(before: deal), arrive: isOut ? nil : s.current?.arrive)
                    all += [it.spoken, it.place, it.button, it.news?.heading, it.news?.text].compactMap(\.self).map { (false, $0) } + it.things.flatMap { [$0.name, $0.text, $0.more].compactMap(\.self) }.map { (false, $0) } + it.terms.flatMap { [(true, $0.name), (true, $0.text)] } + it.notes.map { (true, $0) }
                }
                all += [words.asksThePrice, words.gone(s).text, words.gone(s, silent: true).text, words.gone(s).spoken, words.asksForIt.text, words.asksForIt.spoken].map { (false, $0) }
            }
            var dearer = AheadTests.plan(cents: 950); dearer.haveItReady(now: at(9)); tell(&dearer, .waiting, ["dumplings"], 950); dearer.setOff(now: at(12, 30)); tell(&dearer, .changed, ["dumplings"], 1050)
            let again = Words(calendar: cal, locale: locale).lastLook(try #require(dearer.deal), dearer.run!, week: 5000, left: 5000, arrive: nil); all += ([again.spoken, again.lines[0], again.button, again.news?.text].compactMap(\.self)).map { (false, $0) }
            for (s, isPractice) in [(placed(), false), (placed(number: nil), false), (PayTests.stands(.paid), false), (try PracticeTests.left(.paid), true)] {
                let words = Words(calendar: cal, locale: locale, isPractice: isPractice), it = try #require(words.counter(s.run!, now: at(12, 43))); all += [(false, it.spoken), (false, it.lines.joined(separator: " ")), (true, it.note)]
                let shows = try #require(words.showThem(s.run!, now: at(12, 43))); all += [shows.spoken, shows.lines.joined(separator: " "), shows.order, shows.no].map { (false, $0) } + [(true, shows.note)]
            }
            return all.map { (isMoney: $0.0, text: $0.1) }
        }
    }
    @Test(arguments: [Tongue.english, .spanish]) func theWordsAreFactsAndNothingElse(_ tongue: Tongue) throws {
        let all = try Self.said(tongue); #expect(all.count > 60)
        let pushy = /(?i)\b(hurry|only today|last chance|now or|don't miss|deal|offer|save|free|best|just|simply|easy|don't worry|no worries|sorry|please|date prisa|solo hoy|no te pierdas|oferta|gratis|tranquil\w*|lo sentimos|por favor)\b/, pays = /(?i)\b(pay|pays|paid|pagas|pagues|pagado|pago)\b/
        for (isMoney, text) in all { #expect(!text.contains("\u{2014}") && !text.contains("\u{2013}") && !text.contains("!") && text.firstMatch(of: pushy) == nil && !text.contains("%"), "\(text)"); if !isMoney { #expect(text.firstMatch(of: pays) == nil, "money moves nowhere there: \(text)") } }
    }
    @Test func everyWordIsInSpanishToo() throws {
        let english = Set(try Self.said(.english).map(\.text)), same = try Self.said(.spanish).map(\.text).filter(english.contains)
        #expect(Set(same.filter { $0.firstMatch(of: /[a-z]{3}/) != nil }).isSubset(of: ["Lucky Fold", "Dumplings", "Pork dumplings", "Corner Market"]), "only names are the same in both: \(Set(same))")
    }
}
