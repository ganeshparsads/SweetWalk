import Foundation
import Testing
@testable import SweetWalkCore

typealias News = RunnerNews

/// What there is to do ahead for a plan: the helper's part, and what they do by themselves on a page nobody here can see into.
struct AheadTests {
    static let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), site = "https://luckyfold.example/"
    static let order = News.Link(to: .order, url: "https://luckyfold.example/order"), resy = News.Link(to: .table, url: "https://resy.com/cities/anywhere/venues/lucky-fold", by: "Resy"), luma = News.Link(to: .spot, url: "https://luma.com/folding-night", by: "Luma")
    static let times = [at(12, 45), at(13, 15), at(14, 15)]

    /// A plan for half past twelve, and a helper that's back from their website with this.
    static func plan(_ want: Want = dumplings, site: String? = site, with company: String? = nil, cents: Int = 0, times: [Date] = [], what: String = News.Booking.aTable, links: [News.Link] = [], isBack: Bool = true) -> Stall {
        var s = Stall(now: at(9), secret: secret), r = SplitMix(3); s.rules.week = 1500
        s.answerJoys(now: at(9)); s.add(want); s.look(now: at(9), calendar: cal)
        var o = Outing(want: want, company: company, spot: spot(site: site), leave: at(12, 30), hour: clear().hours[12]).toAnOpenDoor; o.outlook = .init(asked: at(9), mayOrder: true)
        s.found(.success([o]), now: at(9), calendar: cal, using: &r)
        if isBack { s.sendRunner(); hear(&s, order: .init(state: .none, items: cents > 0 ? ["dumplings"] : [], cents: cents), booking: times.isEmpty ? nil : .init(state: .none, what: what, times: times), links: links) }
        s.yes(now: at(9), calendar: cal); return s
    }
    /// The helper answers whatever is said to it next.
    static func hear(_ s: inout Stall, _ state: News.State = .back, order: News.Order = .init(state: .none), booking: News.Booking? = nil, links: [News.Link] = [], errands: [Errand] = [], file: SourceLocation = #_sourceLocation) {
        guard let ask = s.toSay else { if s.run != nil { Issue.record("nothing was said", sourceLocation: file) }; return }
        let trip: UUID? = switch ask { case .go(let trip): trip.trip; case .news(let id), .off(let id), .stop(let id): id; default: nil }
        s.hear(News(trip: trip!, state: state, errands: errands, order: order, booking: booking, links: links.isEmpty ? nil : links), to: ask, now: at(10), calendar: cal)
    }
    private static let page = Page(order, for: spot(site: site))!, table = Page(resy, for: spot(site: site))!, event = Page(luma, for: spot(site: site))!
    private func reopened(_ s: Stall) throws -> Stall { try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)) }

    // MARK: Links

    @Test func aLinkOnlyOpensWhenItGoesWhereItSays() {
        let place = spot(site: "http://www.luckyfold.example/menu")
        func page(_ url: String, _ to: News.Link.To = .order, by: String? = nil) -> Page? { Page(News.Link(to: to, url: url, by: by), for: place) }
        #expect(page("https://luckyfold.example/order")?.url.absoluteString == "https://luckyfold.example/order" && page("https://www.luckyfold.example/order?for=pickup")?.by == nil)
        #expect(page("https://www.toasttab.com/lucky-fold", by: "Their own kitchen")?.by == "Toast", "by the name we have for it, whatever anybody else calls it")
        #expect(page("https://tables.toasttab.com/restaurants/1/reserve", .table)?.by == "Toast Tables" && page("https://lu.ma/folding-night", .spot)?.by == "Luma")
        let hostile = ["http://luckyfold.example/order", "https://luckyfold.example:8443/order", "https://lucky@luckyfold.example/order", "https://lucky:fold@luckyfold.example/order", "https://luckyfold.example@candles.example/order", "https://candles.example/order", "https://luckyfold.example.candles.example/order",
                       "https://shop.luckyfold.example/order", "https://toasttab.com.candles.example/x", "https://mytoasttab.com/x", "https://t\u{43E}asttab.com/x", "https://192.0.2.7/order", "https://[2001:db8::1]/order", "https://luckyfold.example\\@candles.example/", "https://luckyfold.example /order", "https://luckyfold/order",
                       "javascript:alert(1)", "data:text/html,Order", "tel:+15035550142", "toast://lucky-fold", "//luckyfold.example/order", "", "https://", "https://luckyfold.example/" + String(repeating: "a", count: 500)]
        for url in hostile { #expect(page(url) == nil, "\(url)") }
        #expect(page("https://resy.com/lucky-fold", .order) == nil && page("https://www.toasttab.com/lucky-fold", .table) == nil, "a service that does something else")
        #expect(Page(Self.order, for: spot("Two Scoops", site: "https://twoscoops.example/")) == nil && Page(Self.order, for: spot(site: nil)) == nil, "only for the place the plan is for")
        for name in ["Resy", "OpenTable", "Luma", "Eventbrite"] { #expect(Service.all.contains { $0.by == name }, "\(name)") }
        #expect(Self.table.hasApp && Self.event.hasApp && !Self.page.hasApp && page("https://www.toasttab.com/lucky-fold")?.hasApp == false)
    }
    @Test func theirWebsiteFromTheMapOpensSafelyToo() {
        func url(_ site: String?) -> String? { Page(siteOf: spot(site: site))?.url.absoluteString }
        #expect(url("https://luckyfold.example/") == "https://luckyfold.example/" && url("http://www.luckyfold.example/menu") == "https://www.luckyfold.example/menu" && url("luckyfold.example") == "https://luckyfold.example")
        for site in [nil, "", "luckyfold", "ftp://luckyfold.example/", "https://luckyfold.example:8080/", "https://me@luckyfold.example/", "javascript:alert(1)", "not a website"] { #expect(url(site) == nil, "\(site ?? "none")") }
    }

    // MARK: What there is to offer

    @Test func whatTheHelperCanHaveReadyComesFirst() {
        let s = Self.plan(cents: 950, times: Self.times, links: [Self.order, Self.resy])
        #expect(s.ahead(now: at(9)) == .ready(s.deal!, or: Self.page), "and their own page is the second choice")
        let plain = Self.plan(cents: 950); #expect(plain.ahead(now: at(9)) == .ready(plain.deal!, or: nil))
    }
    @Test func anOrderingPageIsForOrdering() {
        let s = Self.plan(links: [Self.resy, Self.order]); #expect(s.ahead(now: at(9)) == .page(Self.page))
        let said = Self.words.proposal(s.ahead(now: at(9))!, for: s.current!); #expect(said.heading == "Order ahead?" && said.text == "You order and pay on their site, then come back here." && said.button == "Order on their site")
        let toast = Self.plan(links: [.init(to: .order, url: "https://www.toasttab.com/lucky-fold", by: "Toast")]); #expect(Self.words.proposal(toast.ahead(now: at(9))!, for: toast.current!).button == "Order on Toast")
        // Dearer than they let it spend, so the helper stays out of it, and they can still order themselves.
        var dear = Self.plan(cents: 950, links: [Self.order]); dear.rules.week = 0; #expect(dear.ahead(now: at(9)) == .page(Self.page))
    }
    /// Called off, but the shop may have it all the same. Then nobody is sent to the shop's own page to order it a second time.
    @Test func theirPageIsNoWayToOrderTwice() {
        for ending in [News.Order.State.placed, .unsure, .cancelled] {
            var s = Self.plan(cents: 950, links: [Self.order]); s.haveItReady(s.deal!, pens: FakePens(), now: at(9)); Self.hear(&s, order: .init(state: .waiting, items: ["dumplings"], cents: 950), links: [Self.order])
            s.changeOfPlan(now: at(10)); s.back(now: at(10)); Self.hear(&s, order: .init(state: ending, items: ["dumplings"], cents: 950)); Self.hear(&s, order: .init(state: .none, items: ["dumplings"], cents: 950), links: [Self.order])
            #expect(s.run?.news?.links == [Self.order] && s.former?.order == ending)
            #expect(s.ahead(now: at(10)) == (ending == .cancelled ? .ready(s.deal!, or: Self.page) : nil), "\(ending)")
        }
    }
    @Test func withOnlyAWebsiteNobodyClaimsToKnow() {
        for s in [Self.plan(), Self.plan(isBack: false), Self.plan(site: "luckyfold.example", isBack: false), Self.plan(links: [.init(to: .order, url: "https://candles.example/order")])] {
            guard case .maybe(let page)? = s.ahead(now: at(9)) else { Issue.record("\(String(describing: s.ahead(now: at(9))))"); continue }
            let said = Self.words.proposal(.maybe(page), for: s.current!); #expect(page.url.host() == "luckyfold.example" && said.text == "If Lucky Fold takes orders online, you order and pay on their site, then come back here." && said.button == "Order on their site")
        }
    }
    /// Whoever wants to order lands on the menu, and not on the front page, as long as the menu is on the place's own website. A table isn't on a menu.
    @Test func whatNobodyKnowsAnOrderPageForOpensAtTheMenu() throws {
        for (menu, opens) in [("https://luckyfold.example/menu", "https://luckyfold.example/menu"), ("https://candles.example/menu", "https://luckyfold.example/"), ("http://luckyfold.example/menu", "https://luckyfold.example/"), ("javascript:alert(1)", "https://luckyfold.example/")] {
            var s = Self.plan(site: "https://luckyfold.example/"), o = try #require(s.current); var card = o.card ?? PlaceCard(day: PlaceCard.Day(of: at(9), cal.timeZone)); card.pages = .init(menu: menu, shows: nil); o.card = card; s.phase = .going(o)
            guard case .maybe(let page)? = s.ahead(now: at(9)) else { Issue.record("\(menu)"); continue }; #expect(page.url.absoluteString == opens, "\(menu)")
            #expect(Page(siteOf: o.spot, card: card, for: .table)?.url.absoluteString == "https://luckyfold.example/")
        }
    }
    @Test func withoutAWebsiteThereIsNoButton() {
        let s = Self.plan(site: nil); #expect(s.ahead(now: at(9)) == .there); let said = Self.words.proposal(.there, for: s.current!)
        #expect(said.heading == "Buy it there" && said.text == "We couldn't find a website for Lucky Fold, so there's no ordering ahead." && said.button == nil)
        #expect(Self.plan(site: "https://luckyfold.example:8080/").ahead(now: at(9)) == nil, "one we won't open isn't none")
    }
    /// What the helper answers once the month's calls are used up, as `shared/runner.json` has it. It isn't the place that said no, so nobody is left thinking that.
    @Test func whenTheMonthIsUsedUpItSaysSoInPlainWords() throws {
        struct File: Decodable { var news: [News] }
        let all = try RunnerJSON.decoder.decode(File.self, from: Data(contentsOf: repo.appending(path: "shared/runner.json"))).news.filter { $0.errands.contains { $0.rule == "month-used-up" } }
        let order = try #require(all.first { $0.order.state == .refused }), table = try #require(all.first { $0.booking != nil }), look = try #require(all.first { $0.order.state == .none && $0.booking == nil }); #expect(all.count == 3)
        // A yes that comes too late has a board of its own, before anybody has left.
        var s = Self.plan(cents: 950); s.haveItReady(s.deal!, pens: FakePens(), now: at(9)); Self.hear(&s, order: order.order, errands: order.errands)
        #expect(s.run?.snag(isSilent: false) == .refused); let board = Self.words.trouble(.refused, s.run!); #expect(board.lines == ["NOTHING", "ORDERED"] && board.text == "Ordering is off until next month." && board.note == "You can still go and buy it there.")
        var t = Self.plan(times: Self.times); t.hold(try #require(t.openings(now: at(9))).deal(at: Self.times[0], for: 2), pens: FakePens(), now: at(9)); Self.hear(&t, booking: table.booking, errands: table.errands)
        #expect(t.run?.snag(isSilent: false) == .seatRefused && Self.words.trouble(.seatRefused, t.run!).text == "Booking is off until next month.")
        // A look that never began has no price, and then the plan says why there's nothing to say yes to.
        var p = Self.plan(isBack: false); p.sendRunner(); Self.hear(&p, order: look.order, errands: look.errands); let ahead = try #require(p.ahead(now: at(9))), off = "Your helper can't order until next month."
        #expect(p.run?.snag(isSilent: false) == nil && Self.words.proposal(ahead, for: p.current!, p.run).text == "\(off) If Lucky Fold takes orders online, you order and pay on their site, then come back here."); #expect(Self.words.proposal(.there, for: p.current!, p.run).text == off)
        // Without a website nobody was sent anywhere, so that's still the reason.
        var none = Self.plan(site: nil, isBack: false); none.sendRunner(); #expect(none.run == nil && none.ahead(now: at(9)) == .there && Self.words.proposal(.there, for: none.current!).text == "We couldn't find a website for Lucky Fold, so there's no ordering ahead.")
        Tongue.$pretend.withValue(.spanish) { #expect(Words(calendar: cal, locale: Locale(identifier: "es")).trouble(.refused, s.run!).text == "No se puede pedir hasta el próximo mes.") }
    }
    @Test func nobodyIsAskedAboutWhatHasNothingToOrder() {
        #expect(Self.plan(want("the pond", .place)).ahead(now: at(9)) == nil && Self.plan(want("the pond", .place), site: nil).ahead(now: at(9)) == nil && Self.plan(want("Maya", .person), links: [Self.order]).ahead(now: at(9)) == nil)
        #expect(Self.plan(with: "a friend", links: [Self.order]).ahead(now: at(9)) == nil, "somebody to go with comes first, as long as nobody knows who")
    }
    /// It's still reading, and may find something better to ask. Nobody waits for one that doesn't answer.
    @Test func itWaitsForAHelperThatsReading() {
        var s = Self.plan(isBack: false); s.sendRunner(); #expect(s.ahead(now: at(9)) == nil && s.ahead(isSilent: true, now: at(9)) != nil)
        Self.hear(&s, .out); #expect(s.ahead(now: at(9)) == nil); Self.hear(&s, links: [Self.order]); #expect(s.ahead(now: at(9)) == .page(Self.page))
    }
    /// Whoever goes alone takes it along. Whoever has company sits down, and once there's a table the food can be ready too.
    @Test func aloneTheyOrderAndTogetherTheySitDown() {
        let both = [Self.order, Self.resy]
        #expect(Self.plan(links: both).ahead(now: at(9)) == .page(Self.page) && Self.plan(links: [Self.resy]).ahead(now: at(9)) == .page(Self.table), "alone there's a table where nothing can be ordered")
        var two = Self.plan(with: "Maya", links: both); #expect(two.ahead(now: at(9)) == .page(Self.table))
        two.opens(Self.table); two.tells(.table, true); #expect(two.ahead(now: at(9)) == .page(Self.page), "one question after the other")
        two.opens(Self.page); two.tells(.order, false); #expect(two.ahead(now: at(9)) == nil, "and none twice")
        var one = Self.plan(links: both); one.opens(Self.page); one.tells(.order, true); #expect(one.ahead(now: at(9)) == nil)
        var held = Self.plan(with: "Maya", cents: 950, times: Self.times, links: both)
        guard case .hold(let open)? = held.ahead(now: at(9)) else { Issue.record("no table"); return }; #expect(open.times == Self.times && open.isTable)
        held.hold(open.deal(at: at(12, 45), for: 2), pens: FakePens(), now: at(9)); Self.hear(&held, order: .init(state: .none, items: ["dumplings"], cents: 950), booking: .init(state: .booked, starts: at(12, 45), party: 2), links: both)
        #expect(held.ahead(now: at(9)) == .ready(held.deal!, or: Self.page))
    }
    @Test func whereNobodyEatsItsASpot() {
        let music = want("live music", .place), s = Self.plan(music, links: [Self.resy, Self.luma]); #expect(s.ahead(now: at(9)) == .page(Self.event) && Self.plan(music, links: [Self.resy]).ahead(now: at(9)) == .page(Self.table))
        let said = Self.words.proposal(s.ahead(now: at(9))!, for: s.current!); #expect(said.button == "Sign up on Luma" && said.text == "You sign up on Luma, and that page has the price. Then come back here.")
        let night = Self.plan(music, times: [at(18, 30)], what: "Folding night"), held = Self.words.proposal(night.ahead(now: at(9))!, for: night.current!)
        #expect(held.heading == "Folding night at 6:30" && held.button == "Hold my spot" && held.text == "Your helper can hold your spot. It costs nothing.")
    }

    // MARK: On their page

    /// Having had their page open proves nothing. Until they say so nobody claims there's an order, and it's asked again however long the app was closed.
    @Test func openingAPageProvesNothing() throws {
        var s = Self.plan(links: [Self.order]); s.opens(Self.page); s = try reopened(s)
        #expect(s.current?.unsaid?.page == Self.page && s.current?.did(.order) == nil && s.current?.done == [], "nobody knows yet")
        func claims(_ s: Stall) -> [String] { Self.words.plan(s.current!, s.run).lines + Self.words.seats(s).flatMap { [$0.heading, $0.text].compactMap(\.self) } + [Self.words.costs(s), Self.words.order(s)].compactMap(\.self) }
        #expect(claims(s) == ["SEE YOU", "OUT THERE"])
        s.setOff(now: at(12, 30)); #expect(claims(s).allSatisfy { !$0.localizedCaseInsensitiveContains("order") }); s.arrive(now: at(12, 44), calendar: cal); #expect(Self.words.seats(s).isEmpty && s.run?.isWanted == false)
    }
    /// What they answer stays with the plan: closed and opened again, called off and brought back under another number, and on the way there.
    @Test func whatTheySayStaysWithThePlan() throws {
        var s = Self.plan(links: [Self.order]); s.opens(Self.page); s.tells(.order, true); s = try reopened(s)
        #expect(s.current?.did(.order) == Self.page && s.current?.unsaid == nil && Self.words.plan(s.current!, s.run).lines == ["ALL", "ORDERED"])
        #expect(Self.words.seats(s) == [.init(heading: "Dumplings", text: "Ordered from Lucky Fold. They have your receipt and pickup time.")])
        #expect(Self.words.costs(s) == "What you arranged on their site stays on until you cancel it there.")
        s.changeOfPlan(now: at(10)); #expect(Self.words.closing(s) == "What you arranged on their site stays on until you cancel it there." && Self.words.ending(s) == nil && Self.words.seats(s) == [])
        s.back(now: at(10)); #expect(s.current?.did(.order) == Self.page)
        s.setOff(now: at(12, 30)); #expect(Self.words.seats(s) == [.init(heading: "Pick up your order", text: "Dumplings, ordered on their site.")])
        s.arrive(now: at(12, 44), calendar: cal); #expect(Self.words.seats(s).map(\.heading) == ["Pick up your order"])
        // Back can send the helper out again under another number. The answer comes along.
        var two = Self.plan(with: "Maya", cents: 950, links: [Self.resy]); two.opens(Self.table); two.tells(.table, true); two.haveItReady(); let id = two.current!.id
        Self.hear(&two, order: .init(state: .waiting, items: ["dumplings"], cents: 950)); two.changeOfPlan(now: at(10)); Self.hear(&two, order: .init(state: .cancelled, items: ["dumplings"], cents: 950)); two.back(now: at(10))
        #expect(two.current!.id != id && two.current?.did(.table) == Self.table)
    }
    @Test func anAnswerCanBeNoOrNone() {
        var no = Self.plan(links: [Self.order]); no.opens(Self.page); no.tells(.order, false); #expect(no.ahead(now: at(9)) == nil && Self.words.seats(no).isEmpty && Self.words.plan(no.current!, no.run).lines == ["SEE YOU", "OUT THERE"])
        var none = Self.plan(links: [Self.order]); let before = none; none.opens(Self.page); none.tells(.order, nil); #expect(none == before, "as if it had never been opened")
        none.tells(.order, true); #expect(none == before, "and there's no answer without a question")
        var offer = offered(site: Self.site); let still = offer; offer.opens(Self.page); #expect(offer == still, "only a plan has pages")
        // Opened once more, it's asked once more.
        no.opens(Self.page); #expect(no.current?.unsaid?.page == Self.page && no.current?.told?.count == 1)
    }
    @Test func aTableAndASpotAreAskedAboutInTheirOwnWords() {
        let o = Self.plan().current!
        #expect(Self.words.asking(Self.page, o).lines == ["DID YOU", "ORDER?"] && Self.words.asking(Self.page, o).text == "We can't see what you do on Lucky Fold's site, so tell us.")
        #expect(Self.words.asking(Self.table, o).lines == ["GOT A", "TABLE?"] && Self.words.asking(Self.event, o).lines == ["GOT A", "SPOT?"] && Self.words.answers(Self.event) == ("Yes, I'm in", "No, show me other plans"))
        #expect(Self.words.dropping(Self.page, o).lines == ["CANCEL", "THE ORDER?"] && Self.words.dropping(Self.page, o).text == "You ordered from Lucky Fold, so only they can cancel it. Check there before you drop the plan.")
        #expect(Self.words.dropping(Self.table, o).text == "You booked on Resy, so only they can cancel it. Check there before you drop the plan." && Self.words.dropping(Self.event, o).lines == ["GIVE UP", "YOUR SPOT?"])
        var s = Self.plan(with: "Maya", links: [Self.resy]); s.opens(Self.table); s.tells(.table, true)
        #expect(Self.words.plan(s.current!, s.run).lines == ["ALL", "BOOKED"] && Self.words.seats(s) == [.init(heading: "They have your table", text: "Booked on Resy.")])
        var e = Self.plan(want("live music", .place), links: [Self.luma]); e.opens(Self.event); e.tells(.spot, true); #expect(Self.words.plan(e.current!, e.run).lines == ["YOU'RE", "IN"] && Self.words.seats(e) == [.init(heading: "They have your spot", text: "You signed up on Luma.")])
    }

    // MARK: A table the helper holds

    /// A plan with Maya, a yes to a table for two at a quarter to one, and the helper's answer to it.
    private func held(_ state: News.Booking.State? = .booked, left: [Date]? = nil, rule: String? = nil, cents: Int = 0) -> Stall {
        var s = Self.plan(with: "Maya", cents: cents, times: Self.times); s.hold(s.openings(now: at(9))!.deal(at: at(12, 45), for: 2), pens: FakePens(), now: at(9))
        if let state { answer(&s, state, left: left, rule: rule, cents: cents) }
        // The plan goes by the table from then on, and the helper hears that too.
        if state == .booked { answer(&s, .booked, cents: cents) }
        return s
    }
    private func answer(_ s: inout Stall, _ state: News.Booking.State, left: [Date]? = nil, rule: String? = nil, cents: Int = 0, order: News.Order.State = .none) {
        Self.hear(&s, order: .init(state: order, items: ["dumplings"], cents: cents, ready: order == .placed ? at(12, 44) : nil), booking: .init(state: state, times: left, starts: at(12, 45), party: 2, number: state == .booked ? "T7" : nil), errands: rule.map { [Errand(at: at(9), did: "Hold a table for 2", ok: false, rule: $0, why: "That time is taken")] } ?? [])
    }
    @Test func theTapIsTheYesToThatTableAndNoOther() throws {
        var s = Self.plan(with: "Maya", times: Self.times); let open = s.openings(now: at(9))!
        #expect(Self.words.holding(open, at: at(12, 45), for: 2) == .init(heading: "A table at 12:45", text: "It costs nothing. Dropping the plan gives it back.", button: "Hold it for 2 at 12:45") && Self.words.holdingSign(open, at: at(12, 45)) == ["A TABLE", "AT 12:45"])
        #expect(s.toSay == nil, "nothing is asked for before that")
        for wrong in [open.deal(at: at(12, 50), for: 2), open.deal(at: at(12, 45), for: 9), open.deal(at: at(12, 45), for: 0), Deal(trip: open.trip, shop: "candles.example", what: .book("a table", starts: at(12, 45), party: 2)), Deal(trip: open.trip, shop: open.shop, what: .book("a candle", starts: at(12, 45), party: 2)), Deal(trip: UUID(), shop: open.shop, what: .book("a table", starts: at(12, 45), party: 2))] {
            var t = s; t.hold(wrong, pens: FakePens(), now: at(9)); #expect(t == s, "\(wrong)")
        }
        s.hold(open.deal(at: at(12, 45), for: 2), pens: FakePens(), now: at(9)); guard case .go(let trip)? = s.toSay, let yes = trip.yes else { Issue.record("not asked for"); return }
        #expect(yes.deal == open.deal(at: at(12, 45), for: 2) && trip.items == [] && yes.say.contains(#""cents":0,"party":2,"shop":"luckyfold.example","starts":"2026-05-12T16:45:00Z","to":"book""#))
        guard case .go(let purse) = s.withPurse(.go(trip), now: at(9)) else { return }; #expect(purse.purse != nil, "a purse holds three a day at most, so it's needed here too")
        #expect(Self.words.seats(s) == [.init(text: "Asking them for your table.")] && s.openings(now: at(9)) == nil, "and nobody asks twice"); let saved = try reopened(s); #expect(saved.toSay == s.toSay && saved == s, "with the same yes after the app was closed")
        answer(&s, .booked); answer(&s, .booked); #expect(s.toSay == nil && Self.words.plan(s.current!, s.run).lines == ["SEE YOU", "AT 12:45"] && Self.words.seats(s) == [.init(heading: "They have your table", text: "For 2 at 12:45. Your number is T7.")])
    }
    /// Times that have gone by aren't offered.
    @Test func onlyTimesStillToComeAreOffered() {
        let s = Self.plan(with: "Maya", times: Self.times); #expect(s.openings(now: at(13))?.times == [at(13, 15), at(14, 15)] && s.openings(now: at(15)) == nil)
    }
    /// It's told once that they've set off, also when a table is all there is. Without either it's told nothing.
    @Test func theHelperHearsOnceThatTheyreOff() {
        var s = held(); s.setOff(now: at(12, 30)); #expect(s.toSay == .off(s.run!.id)); answer(&s, .booked); #expect(s.toSay == nil)
        var none = Self.plan(with: "Maya", times: Self.times); none.setOff(now: at(12, 30)); #expect(none.toSay == nil)
    }
    @Test func aTimeThatsGoneSaysWhatsLeft() {
        var s = held(.refused, left: [at(13, 15)], rule: "r3-still-free"); let board = Self.words.trouble(.seatRefused, s.run!)
        #expect(s.run!.snag(isSilent: false) == .seatRefused && board.lines == ["THAT TIME'S", "GONE"] && board.text == "Somebody else has 12:45 now, so nothing is held for you." && board.note == nil && s.openings(now: at(9))?.times == [at(13, 15)])
        // One tap takes another, and if that's gone too it's said again.
        s.hold(s.openings(now: at(9))!.deal(at: at(13, 15), for: 2), pens: FakePens(), now: at(9)); #expect(s.run!.snag(isSilent: false) == nil && s.toSay != nil)
        answer(&s, .refused, left: [], rule: "r3-still-free"); #expect(s.run!.snag(isSilent: false) == .seatRefused && Self.words.trouble(.seatRefused, s.run!).note == "There's no other time either." && s.openings(now: at(9)) == nil)
        s.goOn(after: .seatRefused); #expect(s.run!.snag(isSilent: false) == nil && Self.words.seats(s).isEmpty, "once is enough")
        let other = held(.refused, left: [at(13, 15)], rule: "r3-few-bookings"); #expect(Self.words.trouble(.seatRefused, other.run!).lines == ["NOTHING", "HELD"], "a no for another reason doesn't blame the time")
    }
    @Test func whatNobodyKnowsIsSaidThatWay() {
        let s = held(.unsure), board = Self.words.trouble(.seatUnsure, s.run!); #expect(s.run!.snag(isSilent: false) == .seatUnsure && board.lines == ["ASK THEM", "FIRST"] && board.note == "Ask Lucky Fold before you count on it.")
        #expect(Self.words.seats(s) == [.init(text: "Ask Lucky Fold if they have a table for you.")] && s.openings(now: at(9)) == nil && Self.words.plan(s.current!, s.run).lines == ["SEE YOU", "OUT THERE"])
        let quiet = held(nil); #expect(quiet.run!.snag(isSilent: true) == .seatSilent && quiet.run!.snag(isSilent: false) == nil && Self.words.seats(quiet, silent: true) == [.init(text: "No word from your helper, so don't count on it being held.")])
        var broken = Self.plan(with: "Maya", times: Self.times); broken.hold(broken.openings(now: at(9))!.deal(at: at(12, 45), for: 2), pens: FakePens(isBroken: true), now: at(9))
        #expect(broken.run!.snag(isSilent: false) == .seatUnsigned && broken.toSay == nil && broken.openings(now: at(9)) != nil); broken.goOn(after: .seatUnsigned); #expect(broken.run!.snag(isSilent: false) == nil)
    }
    @Test func droppingThePlanGivesItBackAndSaysHowThatWent() {
        func title(_ s: Stall) -> String { Self.words.calledOff(s).joined(separator: " ") }
        func text(_ s: Stall, silent: Bool = false) -> [String] { [Self.words.closing(s, silent: silent)].compactMap(\.self) }
        for isOut in [false, true] {
            var s = held(); if isOut { s.setOff(now: at(12, 30)); answer(&s, .booked) }
            #expect(!s.run!.mayBeOrdered, "nothing to ask first"); let id = s.run!.id; s.changeOfPlan(now: at(12, 31))
            #expect(s.toSay == .stop(id) && title(s) == "GIVING IT BACK" && text(s) == ["Giving it back."] && Self.words.order(s) == nil && Self.words.ending(s) == .calling); #expect(text(s, silent: true)[0].hasPrefix("No word from your helper, so they may still hold it."))
            var late = s, lost = s, forgot = s, away = s
            answer(&s, .cancelled); #expect(s.toSay == nil && title(s) == "TABLE GIVEN BACK" && text(s) == ["Lucky Fold knows you're not coming."])
            answer(&late, .booked); #expect(late.toSay == nil && title(late) == "COULDN'T GIVE IT BACK" && text(late) == ["Your table couldn't be given back. Tell Lucky Fold if you're not coming."] && Self.words.ending(late) == .tooLate)
            answer(&lost, .unsure); #expect(title(lost) == "STILL HELD?" && text(lost) == ["No telling if they still hold it. Tell Lucky Fold if you're not coming."])
            // One that was started again doesn't know of any table, and that doesn't mean there is none.
            Self.hear(&forgot, .none); #expect(title(forgot) == "COULDN'T GIVE IT BACK"); Self.hear(&away); #expect(title(away) == "COULDN'T GIVE IT BACK")
        }
        var never = held(nil); never.changeOfPlan(now: at(10)); #expect(title(never) == "GIVING IT BACK", "it may have heard"); Self.hear(&never); #expect(title(never) == "CALLED OFF" && text(never) == ["Nothing was held."])
    }
    /// An order and a table are two yeses, and calling off is for both.
    @Test func anOrderAndATableGoTogether() {
        var s = held(cents: 950); s.haveItReady(); guard case .go(let trip)? = s.toSay else { Issue.record("not asked for"); return }; #expect(trip.items == ["dumplings"] && trip.yes?.deal?.cents == 950)
        answer(&s, .booked, cents: 950, order: .waiting); #expect(s.toSay == nil && s.run!.isSet && Self.words.plan(s.current!, s.run).lines == ["IT'LL BE", "READY"] && Self.words.seats(s).map(\.heading) == ["They have your table"])
        #expect(Self.words.costs(s) == "Without it your order at Lucky Fold gets called off. So is your table.")
        s.setOff(now: at(12, 30)); answer(&s, .booked, cents: 950, order: .placed); #expect(s.toSay == nil && s.run!.mayBeOrdered); s.changeOfPlan(now: at(12, 31))
        var one = s; answer(&one, .booked, cents: 950, order: .cancelled); #expect(Self.words.calledOff(one) == ["COULDN'T", "GIVE IT BACK"] && Self.words.closing(one) == "Your table couldn't be given back. Tell Lucky Fold if you're not coming. Your order is cancelled." && Self.words.ending(one) == .tooLate, "the bigger news has the board")
        var two = s; answer(&two, .cancelled, cents: 950, order: .placed); #expect(Self.words.calledOff(two) == ["COULDN'T", "CANCEL"] && Self.words.closing(two)?.hasSuffix(" Your table is given back.") == true)
        answer(&s, .cancelled, cents: 950, order: .cancelled); #expect(Self.words.calledOff(s) == ["ORDER", "CANCELLED"] && Self.words.closing(s) == "Lucky Fold knows you're not coming. Your table is given back.")
    }
    /// Calling something off is for everything, so what only concerns the order leaves the table alone.
    @Test func nothingElseGivesTheTableBack() {
        func set() -> Stall { var s = held(cents: 950); s.haveItReady(); answer(&s, .booked, cents: 950, order: .waiting); return s }
        var dearer = set(); dearer.setOff(now: at(12, 30)); answer(&dearer, .booked, cents: 1050, order: .changed); #expect(dearer.run!.hasNewPrice); dearer.goWithout()
        #expect(dearer.toSay == nil && !dearer.run!.isOff && dearer.run!.snag(isSilent: false) == nil && Self.words.order(dearer) == nil && Self.words.seats(dearer).map(\.heading) == ["They have your table"] && dearer.deal == nil)
        var there = set(); there.setOff(now: at(12, 30)); there.arrive(now: at(12, 44), calendar: cal); #expect(there.toSay == nil && Self.words.seats(there).map(\.heading) == ["They have your table"] && Self.words.pickUp(there.run) == nil)
        var r = SplitMix(1), rain = set(); let wet = clear { $0.rainPct = 90 }; rain.check(wet, asked: at(10), busy: [], at: Dot(40.71, -74), now: at(10), calendar: cal, using: &r); #expect(rain.reasonToStay != nil); rain.goAnyway(now: at(10), calendar: cal)
        #expect(rain.toSay == nil && rain.run!.mayHaveSeat && !rain.run!.isOff, "the rule about the weather says no to the order by itself")
    }
    /// Back brings back the plan, and only the plan. If the table may still be theirs, nobody asks for a second one.
    @Test func backDoesntBringTheTableBack() {
        var s = held(); s.changeOfPlan(now: at(10)); answer(&s, .cancelled); s.back(now: at(10)); #expect(Self.words.seats(s) == [.init(text: "They don't hold it for you any more.")] && s.run?.seat == nil)
        Self.hear(&s, booking: .init(state: .none, times: Self.times)); #expect(s.openings(now: at(10)) != nil && s.ahead(now: at(10)) != nil, "so it can be asked for again")
        s.hold(s.openings(now: at(10))!.deal(at: at(12, 45), for: 2), pens: FakePens(), now: at(10)); answer(&s, .booked); #expect(Self.words.seats(s).map(\.heading) == ["They have your table"])
        var late = held(); late.changeOfPlan(now: at(10)); answer(&late, .booked); late.back(now: at(10)); Self.hear(&late, booking: .init(state: .none, times: Self.times)); #expect(late.openings(now: at(10)) == nil && Self.words.seats(late) == [.init(text: "It couldn't be given back, so Lucky Fold may still hold it for you.")])
        // Something else is up already, and the table before it still has to go back.
        var next = held(); let id = next.run!.id; next.changeOfPlan(now: at(10)); next.look(now: at(10), calendar: cal); var r = SplitMix(2); next.found(.success([Outing(want: dumplings, spot: spot("Two Scoops", site: "https://twoscoops.example/"), leave: at(15), hour: clear().hours[15])]), now: at(10), calendar: cal, using: &r); next.sendRunner(); #expect(next.toSay == .stop(id))
    }
    // MARK: The plan goes by it

    /// It's fourteen minutes away, so for a quarter past one they leave at a minute past.
    @Test func aTableThatsHeldMovesThePlan() throws {
        var s = Self.plan(with: "Maya", times: Self.times); let open = s.openings(now: at(9))!, was = s.plan!
        s.hold(open.deal(at: at(13, 15), for: 2), pens: FakePens(), now: at(9)); #expect(s.plan == was, "a tap isn't a table")
        for (state, why) in [(News.Booking.State.none, "no answer to it"), (.refused, "it's gone"), (.unsure, "nobody knows")] { var t = s; answer(&t, state); #expect(t.plan == was, "\(why)") }
        func book(_ s: inout Stall, _ starts: Date = at(13, 15)) { Self.hear(&s, booking: .init(state: .booked, starts: starts, party: 2, number: "T7")) }
        var other = s; book(&other, at(14, 15)); #expect(other.plan?.leave == at(14, 1), "whoever holds it says what for")
        // Under STAY IN it's the plan that comes back when the weather does.
        var r = SplitMix(4), under = s; under.check(clear { $0.rainPct = 90 }, asked: at(9), busy: [], at: home, now: at(9), calendar: cal, using: &r); #expect(under.hasTurned); let ask = s.toSay!; under.hear(News(trip: under.run!.id, state: .back, order: .init(state: .none), booking: .init(state: .booked, starts: at(13, 15), party: 2)), to: ask, now: at(9), calendar: cal); #expect(under.storm?.plan?.leave == at(13, 1))
        var out = s; out.setOff(now: at(12, 30)); book(&out); #expect(out.current?.leave == at(12, 30), "nobody who's on their way is told to have left later")
        book(&s); let o = s.plan!
        #expect(o.leave == at(13, 1) && o.home == at(13, 49) && o.id == was.id && Self.words.plan(o, now: at(9)).first == "Leave at 1:01." && Self.words.homeBy(o.home) == "home by 1:49")
        let entry = Self.words.entry(o, s.run); #expect(entry.from == at(13, 15) && entry.note.contains("Leave at 1:01."))
        // What the forecast said was about another hour.
        #expect(o.hour == nil && s.isStale(now: at(9)) && s.deal == nil); s.check(clear(), asked: at(10), busy: [], at: home, now: at(10), calendar: cal, using: &r); #expect(s.plan?.hour?.start == at(13) && !s.isStale(now: at(10)) && s.plan?.leave == at(13, 1))
        // And the helper goes by it like by any plan.
        guard case .go(let trip)? = s.toSay else { Issue.record("the helper isn't told"); return }
        #expect(trip.leave == at(13, 1) && trip.minutes == 14 && trip.yes == nil); let saved = try reopened(s); #expect(saved.toSay == s.toSay && saved == s)
        book(&s); #expect(s.toSay == nil && s.plan?.leave == at(13, 1), "once")
        // A plan from before it did that.
        var old = s; old.phase = .going(was); old.run!.heardLeave = nil; old.wake(now: at(10), calendar: cal); #expect(old.plan?.leave == at(13, 1)); guard case .go? = old.toSay else { Issue.record("nor is it told then"); return }
    }
    /// What they did on somebody else's page is theirs, and nobody here can see for when.
    @Test func whatTheyGotThemselvesMovesNothing() {
        var s = Self.plan(links: [Self.resy]); let was = s.plan!.leave; s.opens(Self.table); s.tells(.table, true); #expect(s.plan?.leave == was && s.toSay == nil); s.wake(now: at(10), calendar: cal); #expect(s.plan?.leave == was)
    }
    @Test func theDarkGoesWithTheTime() {
        for (time, isDark) in [(at(19), false), (at(20), true)] {
            var s = Self.plan(with: "Maya", times: [time]); s.hold(s.openings(now: at(9))!.deal(at: time, for: 2), pens: FakePens(), now: at(9)); Self.hear(&s, booking: .init(state: .booked, starts: time, party: 2)); #expect(s.plan?.dark == isDark)
        }
    }
    /// Before anybody holds it: when they'd leave, when they'd be home, and what's in the way. None of that is a no.
    @Test func theBoardSaysWhatATimeMakesOfTheWalk() {
        var s = Self.plan(with: "Maya", times: [at(13, 15), at(19, 45), at(21)]); s.rules.latestHour = 23
        func says(_ starts: Date, _ sky: Sky? = clear(), busy: [DateInterval] = []) -> [String?] { let then = s.with(starts, sky: sky, busy: busy, now: at(9), calendar: cal)!, said = Self.words.timed(then, now: at(9)); #expect(!then.isOut); return [said.when, said.against] }
        #expect(says(at(13, 15)) == ["Leave at 1:01. Home by 1:49.", nil] && says(at(13, 15), nil) == ["Leave at 1:01. Home by 1:49.", nil], "nobody makes up any weather")
        #expect(says(at(19, 45)) == ["Leave at 7:31. Home by 8:19, after dark.", nil])
        #expect(says(at(5, 45)) == ["Leave at 5:31. Home by 6:19. It's dark when you leave.", "That's earlier than you like to go out."])
        #expect(says(at(13, 15), clear { $0.rainPct = $0.start == at(13) ? 90 : 0 })[1] == "Rain is likely." && says(at(14, 15), clear { $0.rainPct = $0.start == at(13) ? 90 : 0 })[1] == nil, "the weather of that hour")
        #expect(says(at(13, 15), clear(alerts: [.init(event: "Wind Advisory", severity: "Moderate", from: at(8), until: at(20), headline: "WINDY")]))[1] == "US weather service: Windy.")
        #expect(says(at(13, 15), busy: [DateInterval(start: at(13, 30), end: at(14)), DateInterval(start: at(15), end: at(16))])[1] == "You have something else at 1:30." && says(at(13, 15), busy: [DateInterval(start: at(12), end: at(13)), DateInterval(start: at(13, 49), end: at(16))])[1] == nil)
        s.rules.latestHour = 20; #expect(says(at(21)) == ["Leave at 8:46. Home by 9:34, after dark.", "That's later than you like to be home."])
        s.rules.earliestHour = 14; #expect(says(at(13, 15), clear { $0.rainPct = 90 }, busy: [DateInterval(start: at(13), end: at(14))])[1] == "Rain is likely. That's earlier than you like to go out. You have something else at 1:00.", "all of it, the weather first")
        // Out for it already, there's no leaving any more, only being back.
        s.setOff(now: at(12, 30)); let out = s.with(at(13, 15), sky: clear(), busy: [], now: at(12, 40), calendar: cal)!; #expect(out.leave == nil && !out.isEarly && Self.words.timed(out, now: at(12, 40)).when == "Home by 1:49.")
    }
    /// It's theirs to choose, and what they've read isn't asked again. What the service calls extreme isn't.
    @Test func theyChooseTheWeatherOfTheirTableExceptAnExtremeOne() {
        let wet = clear { $0.rainPct = 90 }, extreme = clear(alerts: [.init(event: "Tornado Warning", severity: "Extreme", from: at(12), until: at(17), headline: "TAKE COVER")])
        var s = Self.plan(with: "Maya", times: Self.times), r = SplitMix(4); let deal = s.openings(now: at(9))!.deal(at: at(13, 15), for: 2), then = s.with(at(13, 15), sky: wet, busy: [], now: at(9), calendar: cal)!
        func book(_ s: inout Stall, despite: [Sky.Reason]) { s.hold(deal, despite: despite, pens: FakePens(), now: at(9)); Self.hear(&s, booking: .init(state: .booked, starts: at(13, 15), party: 2, number: "T7")) }
        var blind = s; book(&blind, despite: []); book(&s, despite: then.weather)
        s.check(wet, asked: at(10), busy: [], at: home, now: at(10), calendar: cal, using: &r); #expect(s.phase == .going(s.plan!) && !s.hasTurned && s.plan?.leave == at(13, 1), "they've read that and chose it")
        blind.check(wet, asked: at(10), busy: [], at: home, now: at(10), calendar: cal, using: &r); #expect(blind.hasTurned, "nobody had told them")
        s.check(extreme, asked: at(10), busy: [], at: home, now: at(10), calendar: cal, using: &r); #expect(s.hasTurned && !s.mayGoAnyway)
        var never = Self.plan(with: "Maya", times: Self.times); let was = never, bad = never.with(at(13, 15), sky: extreme, busy: [], now: at(9), calendar: cal)!; #expect(bad.isOut && Self.words.timed(bad, now: at(9)).against == "US weather service: Take cover. Nobody should be out in that.")
        let its = never.openings(now: at(9))!.deal(at: at(13, 15), for: 2)
        never.hold(its, despite: bad.weather, pens: FakePens(), now: at(9)); #expect(never == was, "nobody holds that")
        never.hold(its, despite: [], pens: FakePens(), now: at(9)); #expect(never != was, "and it's only the weather that kept them")
    }
    /// A table nobody can get to in time isn't a choice.
    @Test func onlyTimesTheyCanGetToAreOffered() {
        var s = Self.plan(with: "Maya", times: Self.times); #expect(s.openings(now: at(12, 32))?.times == [at(13, 15), at(14, 15)] && s.openings(now: at(12, 30))?.times == Self.times); s.setOff(now: at(12, 30)); #expect(s.openings(now: at(12, 32))?.times == Self.times, "they're nearly there")
    }
    /// An order for the same plan is ready for the new time. Their yes says what and for how much, and not when.
    @Test func theirYesToTheOrderStandsForTheNewTime() {
        var s = Self.plan(with: "Maya", cents: 950, times: Self.times); s.haveItReady(s.deal!, pens: FakePens(), now: at(9)); let yes = s.run!.yes!
        func both(_ s: inout Stall, _ state: News.Booking.State, _ order: News.Order.State = .waiting) { Self.hear(&s, order: .init(state: order, items: ["dumplings"], cents: 950), booking: .init(state: state, times: state == .none ? Self.times : nil, starts: state == .none ? nil : at(13, 15), party: 2)) }
        both(&s, .none); s.hold(s.openings(now: at(9))!.deal(at: at(13, 15), for: 2), pens: FakePens(), now: at(9)); both(&s, .booked)
        guard case .go(let trip)? = s.toSay else { Issue.record("the helper isn't told"); return }
        #expect(trip.leave == at(13, 1) && trip.yes == yes && trip.items == ["dumplings"] && s.run!.isWanted && s.deal == nil); both(&s, .booked); #expect(s.toSay == nil && s.run!.yes == yes && Self.words.order(s) == "Your helper places the order when you set off.")
        s.setOff(now: at(13, 1)); #expect(s.toSay == .off(s.run!.id))
    }
    /// Our server lets an order through for twelve hours after the yes. A table for tonight can be later than that, and then nobody goes on as if it stood.
    /// Leaving at 12:30, and a yes is good for twelve hours. The evening before, the server would take one and turn it down when they set off, so the board only says from when it can be had.
    @Test func nobodyIsAskedForAYesThatWontLast() throws {
        let s = Self.plan(cents: 950), night = at(20, day: 11), o = s.plan!
        guard case .early(let deal, let from)? = s.ahead(now: night) else { Issue.record("asked for too early"); return }
        let early = Self.words.proposal(.early(deal, from: from), for: o, s.run)
        #expect(from == at(1) && early.button == nil && early.text == "Dumplings, $9.50. You can say yes on the morning you go." && early.heading == "It could be waiting for you")
        #expect(s.ahead(now: at(0, 59)) == .early(deal, from: from)); guard case .ready(deal, _)? = s.ahead(now: at(1)) else { Issue.record("not asked for"); return }
        // Asked for as soon as it is, it's still good when they set off, half an hour late.
        #expect(try Yes(to: deal, with: FakePens().new(), now: at(1)).reaches(at(12, 30)))
        // For a walk at nine it's the evening before.
        #expect(Self.words.proposal(.early(deal, from: at(21, 30, day: 11)), for: o, s.run).text.hasSuffix("You can say yes from the evening before."))
        // What can be had now comes first: a table costs nothing and is held right away, however far off it is.
        guard case .hold? = Self.plan(with: "Maya", cents: 950, times: [at(12, 45)]).ahead(now: night) else { Issue.record("no table"); return }
    }
    @Test func aYesThatRunsOutBeforeTheyLeaveIsAskedForAgain() throws {
        var s = Self.plan(with: "Maya", cents: 950, times: [at(20, 30), at(22)]); s.haveItReady(s.deal!, pens: FakePens(), now: at(9)); let first = s.run!.yes!
        func both(_ s: inout Stall, _ state: News.Booking.State, _ order: News.Order.State = .waiting, _ starts: Date = at(22)) { Self.hear(&s, order: .init(state: order, items: ["dumplings"], cents: 950), booking: .init(state: state, times: state == .none ? [at(20, 30), at(22)] : nil, starts: state == .none ? nil : starts, party: 2)) }
        both(&s, .none); var near = s; near.hold(near.openings(now: at(9))!.deal(at: at(20, 30), for: 2), pens: FakePens(), now: at(9)); both(&near, .booked, .waiting, at(20, 30)); #expect(near.run!.isWanted && near.run!.yes == first)
        s.hold(s.openings(now: at(9))!.deal(at: at(22), for: 2), pens: FakePens(), now: at(9)); both(&s, .booked); both(&s, .booked); s.leaves(in: clear(), now: at(9))
        #expect(!s.run!.isWanted && Self.words.order(s) == "Your yes to the order would run out before you leave, so nothing's ordered yet." && s.toSay == nil && Self.words.plan(s.plan!, s.run).lines == ["SEE YOU", "AT 10:00"])
        #expect(s.ahead(now: at(9)) == nil, "one from now wouldn't reach either"); #expect(try reopened(s) == s)
        // Later that day it does, and then it's asked for like the first one.
        guard case .ready(let deal, _)? = s.ahead(now: at(10, 30)) else { Issue.record("not asked again"); return }
        var again = s; again.haveItReady(deal, pens: FakePens(), now: at(10, 30)); guard case .go(let trip)? = again.toSay else { Issue.record("not told"); return }
        #expect(trip.yes != nil && trip.yes != first && trip.yes?.deal == first.deal && again.run!.isWanted); both(&again, .booked); #expect(again.toSay == nil && Self.words.order(again) == "Your helper places the order when you set off.")
        // Off after all while the first one is still good, it goes in. Off later, the server says no, and nobody has said anything else.
        var early = s; early.setOff(now: at(20)); #expect(early.run!.isWanted && early.run!.hasLeft && early.toSay == .off(early.run!.id) && Self.words.order(early) == "The order's going in.")
        s.setOff(now: at(21, 46)); #expect(!s.run!.isWanted && Self.words.order(s) == "Nothing was ordered."); both(&s, .booked, .refused); #expect(s.run!.snag(isSilent: false) == nil && Self.words.order(s) == "Nothing was ordered.")
    }
    /// Giving it back is one thing, and when they go is another.
    @Test func withoutTheTableThePlanStaysWhereItIs() {
        var s = held(); #expect(s.plan?.leave == at(12, 31) && s.later == nil); s.changeOfPlan(now: at(10)); answer(&s, .cancelled); s.back(now: at(10)); #expect(s.plan?.leave == at(12, 31))
        Self.hear(&s, booking: .init(state: .none, times: Self.times)); s.hold(s.openings(now: at(10))!.deal(at: at(14, 15), for: 2), pens: FakePens(), now: at(10)); #expect(s.plan?.leave == at(12, 31)); Self.hear(&s, booking: .init(state: .booked, starts: at(14, 15), party: 2)); #expect(s.plan?.leave == at(14, 1), "and another one moves it again")
        var r = SplitMix(4); s.check(clear { $0.rainPct = $0.start < at(17) ? 90 : 0 }, asked: at(11), busy: [], at: home, now: at(11), calendar: cal, using: &r); #expect(s.hasTurned && s.later == nil && s.goodDays.isEmpty, "a later walk would miss it")
    }
    @Test func aHelperThatAnswersEverythingButThisDoesntKeepAnybodyWaiting() {
        var s = held(nil); s.nobodyTakesIt(); #expect(s.run!.snag(isSilent: false) == .seatUnsure && s.toSay == nil, "it knew of the table, so it may well have it")
        var t = held(nil); Self.hear(&t, booking: .init(state: .none, times: [at(13, 15)])); #expect(t.run!.snag(isSilent: false) == .seatRefused && t.toSay == nil && t.openings(now: at(9))?.times == [at(13, 15)], "asked for, and no answer about it")
    }

    // MARK: Files

    @Test func aPlanFromBeforeThisOpensAndSoDoesOneFromLater() throws {
        let s = Self.plan(); var o = s.current!, file = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(o)) as? [String: Any]); file["told"] = nil
        #expect(try JSONDecoder().decode(Outing.self, from: JSONSerialization.data(withJSONObject: file)) == o); let run = String(decoding: try JSONEncoder().encode(s.run), as: UTF8.self)
        #expect(!["seat", "isOut", "booking", "links"].contains(where: run.contains), "nothing is added to a helper that has none of it, so that's what a file from before looks like")
        o.told = [Told(page: Self.page, said: true)]; let later = String(decoding: try JSONEncoder().encode(o), as: UTF8.self).replacing(#""order""#, with: #""breakfast""#), opened = try JSONDecoder().decode(Outing.self, from: Data(later.utf8))
        o.told = nil; #expect(opened == o, "an answer nobody can read costs nobody the plan")
    }
    @Test func everySentenceAboutItIsInSpanish() {
        Tongue.$pretend.withValue(.spanish) {
            let words = Words(calendar: cal, locale: Locale(identifier: "es_US")); var s = held(); #expect(words.plan(s.current!, s.run).lines == ["NOS VEMOS", "A LAS 12:45"]); let open = Openings(trip: UUID(), shop: "luckyfold.example", what: "a table", times: [at(13)])
            #expect(words.holding(open, at: at(13), for: 2).button == "Apartarla para 2 a la 1:00" && words.holdingSign(open, at: at(13)) == ["UNA MESA", "A LA 1:00"]); #expect(words.seats(s) == [.init(heading: "Tienen tu mesa", text: "Para 2 a las 12:45. Tu número es T7.")])
            s.changeOfPlan(now: at(10)); #expect(words.calledOff(s).count == 2)
            for (why, it) in [("Temperature (F) is -5", "Afuera hay -5°"), ("Wind (mph) is 41.5", "El viento va a 42 millas por hora"), ("Chance of rain (%) is 90", "La probabilidad de lluvia es del 90%"), ("Chance of rain (%) is unknown", "El pronóstico no dice si va a llover")] { #expect(words.why(Errand(at: at(9), did: "Order dumplings", ok: false, why: why)) == it) }
        }
        // What the helper measured, the way people say it, with their own degrees.
        for (why, it) in [("Temperature (F) is 101.3", "It's 101° out"), ("Wind (mph) is 41.5", "The wind is at 42 mph"), ("Chance of rain (%) is 80", "The chance of rain is 80%"), ("Temperature (F) is unknown", "The forecast doesn't say how warm it is"), ("Wind (mph) is unknown", "The forecast doesn't say how windy it is"),
                          ("Chance of rain (%) is unknown", "The forecast doesn't say whether it'll rain"), ("Wind (mph) is 40. Chance of rain (%) is 92", "The wind is at 40 mph. The chance of rain is 92%"), ("Wind Advisory in effect", "Wind Advisory in effect")] {
            #expect(Self.words.why(Errand(at: at(9), did: "Order dumplings", ok: false, why: why)) == it)
        }
        #expect(Words(calendar: cal, degrees: .celsius).why(Errand(at: at(9), did: "Check the weather", ok: false, why: "Temperature (F) is 104")) == "It's 40° out")
    }
}
