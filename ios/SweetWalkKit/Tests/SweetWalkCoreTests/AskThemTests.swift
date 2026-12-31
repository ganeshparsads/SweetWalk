import Foundation
import Testing
@testable import SweetWalkCore

/// A table, a ticket or a spot at a real place. Nobody can book one for them there, so what counts is that there's a way, in the right order, and that nothing is claimed that nobody knows.
struct AskThemTests {
    static let words = AheadTests.words, site = AheadTests.site, music = want("live music", .place)
    static let resy = AheadTests.resy, luma = AheadTests.luma, day = PlaceCard.Day(of: at(9), cal.timeZone)
    static let number = Number(["503", "555", "0142"])!, call = PlaceCard.Call(by: .map, number: number), text = PlaceCard.Call(by: .site, number: number, texts: true)

    /// A plan for half past twelve that's fourteen minutes away, with this on the place's card and in what the helper found on their site.
    static func plan(_ want: Want = dumplings, with company: String? = "Maya", site: String? = site, call: PlaceCard.Call? = nil, ways: [News.Link] = [], links: [News.Link] = [], show: Showing? = nil, times: [Date] = []) -> Stall {
        var s = AheadTests.plan(want, site: site, with: company, times: times, links: links); guard var o = s.plan else { return s }
        var card = o.card ?? PlaceCard(day: day); card.call = call; card.ways = ways; o.card = card; o.showing = show; s.phase = .going(o); return s
    }
    static func show(_ url: String?, by: PlaceCard.Source = .site) -> Showing { Showing(name: "Folding night", starts: at(12, 50), ends: nil, cents: nil, by: by, state: nil, url: url) }
    private func page(_ call: PlaceCard.Call = Self.call, _ to: News.Link.To = .table, canText: Bool = true) -> Page { Page(call, for: to, canText: canText)! }
    /// Everything the plan says about it, wherever that stands.
    private func claims(_ s: Stall) -> String { ([Self.words.plan(s.current!, s.run).spoken] + Self.words.seats(s).flatMap { [$0.heading, $0.text].compactMap(\.self) }).joined(separator: " | ") }

    // MARK: A number

    /// `test/links.test.mjs` holds the helper's check to the same list.
    @Test func aNumberIsOneOnBothSides() throws {
        let file = CardTests.file["numbers"] as! [String: Any], yes = file["is"] as! [[String]], never = file["never"] as! [[String]]; #expect(yes.count > 3 && never.count > 20)
        for parts in yes { let number = try #require(Number(parts), "\(parts)"); #expect(number.dialed == "+1" + parts.joined() && number.text == "(\(parts[0])) \(parts[1])-\(parts[2])") }
        for parts in never { #expect(Number(parts) == nil, "\(parts)"); #expect(throws: (any Error).self) { try JSONDecoder().decode(Number.self, from: JSONEncoder().encode(parts)) } }
        #expect(try JSONDecoder().decode(Number.self, from: JSONEncoder().encode(Self.number)) == Self.number)
    }
    /// Whatever dials it gets a plus and eleven digits. There's no room for anything else in there.
    @Test func whatOpensIsTheNumberAndNothingElse() {
        #expect(page().url.absoluteString == "tel:+15035550142" && page(Self.text).url.absoluteString == "sms:+15035550142" && page(Self.text, canText: false).url.absoluteString == "tel:+15035550142")
        #expect(!page().isText && page(Self.text).isText && !page(Self.text, canText: false).isText && !page().hasApp && !page().isCheckout && page().by == nil)
        // A link that calls itself one is still no way to anything.
        for url in ["tel:+15035550142", "tel:*72,5035550142", "sms:+15035550142", "sms:+15035550142&body=JOIN", "facetime:5035550142"] { #expect(Page(.init(to: .table, url: url), for: spot(site: Self.site)) == nil, "\(url)") }
    }
    @Test func theCardBringsItAndLooksAtItAgain() throws {
        func call(_ told: Any) throws -> PlaceCard.Call? { try CardTests.card(["call": told])?.call }
        #expect(try call(["by": "site", "number": ["503", "555", "0142"], "texts": true]) == Self.text && call(["by": "map", "number": ["503", "555", "0142"]]) == Self.call)
        #expect(try call(["by": "map", "number": ["503", "555", "0142"], "texts": true]) == Self.call, "only their own page can say they take texts")
        for bad: Any in [["by": "somebody", "number": ["503", "555", "0142"]], ["by": "Ticketmaster", "number": ["503", "555", "0142"]], ["by": "site", "number": ["*72", "555", "0142"]], ["by": "site", "number": "5035550142"], ["by": "site"], "5035550142", 5035550142, ["by": "site", "number": [503, 555, 142]]] {
            #expect(try call(bad) == nil, "\(bad)"); #expect(try CardTests.card(["call": bad]) != nil, "and the rest of the card still counts")
        }
        let file = CardTests.file["answers"] as! [[String: Any]], cards = try CardTests.cards(file[0]["answer"]!); #expect(cards[0]?.call?.texts == true && cards[1]?.call?.by == .map && cards[1]?.call?.number.text == "(503) 555-0143")
    }
    /// A card that was kept before there were numbers is still one. And a site that didn't answer today doesn't take the number away, or make anything older.
    @Test func aCardWithoutOneIsStillACard() throws {
        var old = PlaceCard(day: Self.day); old.call = Self.text; var saved = try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as! [String: Any]; #expect(saved["call"] != nil); saved["call"] = nil
        #expect(try JSONDecoder().decode(PlaceCard.self, from: JSONSerialization.data(withJSONObject: saved)).call == nil)
        var new = PlaceCard(day: Self.day.ahead(1)); #expect(old.renewed(by: new).call == Self.text && old.renewed(by: new).day == new.day); new.call = Self.call; #expect(old.renewed(by: new).call == Self.call)
    }

    // MARK: Which way comes first

    /// The place's own link or its service's, as the helper found it for the plan or for the card. Then somebody there. And what the helper can hold comes before all of that.
    @Test func aTableHasAWay() throws {
        let table = Page(Self.resy, for: spot(site: Self.site))!, seat = Seat(starts: at(12, 45), party: 2)
        #expect(Self.plan(call: Self.call, links: [Self.resy]).ahead(now: at(9)) == .page(table) && Self.plan(call: Self.call, ways: [Self.resy]).ahead(now: at(9)) == .page(table), "either can have found it")
        #expect(Self.plan(call: Self.call).ahead(now: at(9)) == .ask(page(), seat) && Self.plan(site: nil, call: Self.call).ahead(now: at(9)) == .ask(page(), seat))
        #expect(Self.plan(call: Self.text).ahead(now: at(9)) == .ask(page(Self.text), seat) && Self.plan(call: Self.text).ahead(canText: false, now: at(9)) == .ask(page(), seat), "whoever can't send one calls")
        if case .hold? = Self.plan(call: Self.call, times: AheadTests.times).ahead(now: at(9)) {} else { Issue.record("the helper can hold one") }
        // A hostile link on the card is none, and then it's the number.
        #expect(Self.plan(call: Self.call, ways: [.init(to: .table, url: "https://candles.example/tables"), .init(to: .table, url: "https://resy.com.candles.example/x", by: "Resy")]).ahead(now: at(9)) == .ask(page(), seat))
    }
    /// With neither there's nothing to tap, and it doesn't say that they have to have one.
    @Test func withoutAnyWayTheyJustWalkIn() throws {
        for site in [Self.site, nil] { let s = Self.plan(site: site); #expect(s.ahead(now: at(9)) == .there); #expect(Self.words.proposal(.there, for: s.plan!) == .init(heading: "Just walk in", text: "We found no way to book a table at Lucky Fold.", button: nil)) }
        // Where nobody has looked nobody knows that. Their website may have it.
        var s = AheadTests.plan(with: "Maya", isBack: false), o = s.plan!; o.card = nil; s.phase = .going(o); let theirs = Page(siteOf: o.spot, for: .table)!; #expect(s.ahead(now: at(9)) == .maybe(theirs))
        #expect(Self.words.proposal(.maybe(theirs), for: o) == .init(heading: "Want a table?", text: "If Lucky Fold takes bookings, you'll find that on their site. Then come back here.", button: "Open their site"))
    }
    /// What's on has a page of its own at the place, and that's closer to it than any other link of theirs. Whoever sells the tickets comes after the place, and somebody on the phone after both.
    @Test func aShowHasAWay() {
        let own = Self.show("https://luckyfold.example/folding-night"), sold = Self.show("https://www.ticketmaster.com/event/1", by: .tickets), luma = Page(Self.luma, for: spot(site: Self.site))!, seat = Seat(starts: at(12, 50), party: 1)
        func first(_ show: Showing?, ways: [News.Link] = [], call: PlaceCard.Call? = Self.call) -> Ahead? { Self.plan(Self.music, with: nil, call: call, ways: ways, show: show).ahead(now: at(9)) }
        if case .page(let page)? = first(own, ways: [Self.luma]) { #expect(page.url.absoluteString == own.url && page.to == .spot && page.by == nil) } else { Issue.record("its own page") }
        // Many places sell their own shows at a service. That's named by our own list, whatever the page says.
        if case .page(let page)? = first(Self.show("https://www.eventbrite.com/e/folding-night"), ways: [Self.luma]) { #expect(page.by == "Eventbrite" && page.to == .spot) } else { Issue.record("where they sell it") }
        #expect(first(sold, ways: [Self.luma]) == .page(luma)); if case .page(let page)? = first(sold) { #expect(page.by == "Ticketmaster" && page.url.absoluteString == sold.url) } else { Issue.record("whoever sells the tickets") }
        #expect(first(Self.show(nil)) == .ask(page(Self.call, .spot), seat) && first(Self.show("https://candles.example/tickets")) == .ask(page(Self.call, .spot), seat) && first(Self.show("http://luckyfold.example/folding-night")) == .ask(page(Self.call, .spot), seat))
        #expect(first(Self.show(nil), call: nil) == nil, "and where there's no way it says nothing")
        let its = Self.words.proposal(first(own)!, for: Self.plan(Self.music, with: nil, show: own).plan!); #expect(its.button == "Open its page" && its.text == "It has a page of its own on their site. If you need a ticket you get it there, then come back here.")
    }
    /// A class, a court and a show take a place of their own, so signing up is the first thing to do. Nobody signs up to walk in a park, and a shop has it as its second button at most. With something on that day it comes first anywhere.
    @Test func signingUpOnlyComesFirstWhereNobodyGetsInWithoutIt() throws {
        let link = News.Link(to: .spot, url: "https://www.active.com/heron-park", by: "ACTIVE"), page = try #require(Page(link, for: spot(site: Self.site)))
        func first(_ words: String, _ show: Showing? = nil) -> Ahead? { Self.plan(want(words, .place), with: nil, call: Self.call, ways: [link], show: show).ahead(now: at(9)) }
        for words in ["yoga", "a dance class", "pottery", "climbing", "a tennis court", "swimming", "live music", "a movie", "a museum"] { #expect(first(words) == .page(page), "\(words)") }
        for words in ["a park", "a trail", "a walk by the water", "a view", "the beach", "a playground", "a dog park"] { #expect(first(words) == nil, "\(words)"); #expect(first(words, Self.show(nil)) == .page(page), "\(words), with something on") }
        for words in ["a bookshop", "a library", "a garden", "a flea market"] { #expect(first(words) == .could(page), "\(words)") }
        // It's asked about once, like everything else.
        var s = Self.plan(want("a library", .place), with: nil, ways: [link]); s.opens(page); s.tells(.spot, false); #expect(s.ahead(now: at(9)) == nil)
    }
    /// Nobody is told to call a park, a shop or a counter, and nobody alone has to ask for a table.
    @Test func onlyWhereSomebodyKeepsOne() {
        for (words, kind) in [("coffee", Want.Kind.food), ("ice cream", .food), ("bread", .food), ("bookshop", .place), ("park", .place), ("library", .place)] { let s = Self.plan(want(words, kind), call: Self.call); if case .ask? = s.ahead(now: at(9)) { Issue.record("\(words)") } }
        for (words, kind, to) in [("dumplings", Want.Kind.food, News.Link.To.table), ("pizza", .food, .table), ("yoga", .place, .spot), ("pottery", .place, .spot), ("climbing", .place, .spot), ("live music", .place, .spot)] {
            if case .ask(let page, _)? = Self.plan(want(words, kind), call: Self.call).ahead(now: at(9)) { #expect(page.to == to, "\(words)") } else { Issue.record("\(words)") }
        }
        if case .ask? = Self.plan(with: nil, call: Self.call).ahead(now: at(9)) { Issue.record("alone they take it along") }
        // Something that's on at a library is something else than the library.
        if case .ask(let page, let seat)? = Self.plan(want("library", .place), with: nil, call: Self.call, show: Self.show(nil)).ahead(now: at(9)) { #expect(page.to == .spot && seat.starts == at(12, 50)) } else { Issue.record("a talk at the library") }
        var practice = Self.plan(call: Self.call); practice.isPractice = true; #expect(practice.ahead(now: at(9)) == nil, "there's nobody to call on a street that isn't there")
    }

    // MARK: What to ask

    /// When they get there, on the quarter of an hour, and for everybody who comes.
    @Test func itAsksForWhenTheyreThere() {
        let s = Self.plan(call: Self.call); #expect(s.plan!.arrive == at(12, 44) && s.seat(for: s.plan!) == Seat(starts: at(12, 45), party: 2))
        var o = s.plan!; for (leave, asked) in [(at(12, 31), at(12, 45)), (at(12, 32), at(13)), (at(12, 16), at(12, 30))] { o.leave = leave; #expect(s.seat(for: o).starts == asked) }
        o.showing = Self.show(nil); #expect(s.seat(for: o).starts == at(12, 50), "what's on has its own time")
    }
    /// Our words, and only what, how many and when. Not who they are, where they are or why, and nothing a page of theirs has said.
    @Test func theWordsAreOursAndSayNoMore() {
        let table = page(Self.text), spot = page(Self.text, .spot), two = Seat(starts: at(19), party: 2)
        #expect(Self.words.asks(table, two, now: at(9)) == "Do you have a table for 2 today at 7:00?" && Self.words.message(table, two, now: at(9)) == "Hi! Do you have a table for 2 today at 7:00?")
        #expect(Self.words.asks(spot, Seat(starts: at(19), party: 1), now: at(9)) == "Do you have room for 1 today at 7:00?" && Self.words.asks(table, two, now: at(9, day: 11)) == "Do you have a table for 2 tomorrow at 7:00?")
        #expect(Self.words.asks(table, two, now: at(9, day: 9)) == "Do you have a table for 2 Tuesday at 7:00?", "a day that isn't today or tomorrow has its name")
        #expect(Self.words.message(table, two, isOff: true, now: at(9)) == "Hi! We can't come, so please cancel the table for 2 today at 7:00. Thank you!" && Self.words.message(spot, two, isOff: true, now: at(9)) == "Hi! I can't come, so please cancel for 2 today at 7:00. Thank you!")
        Tongue.$pretend.withValue(.spanish) {
            let words = Words(calendar: cal, locale: Locale(identifier: "es_US"))
            #expect(words.message(table, two, now: at(9)) == "¡Hola! ¿Tienen mesa para 2 hoy a las 7:00?" && words.message(spot, two, now: at(9, day: 11)) == "¡Hola! ¿Tienen lugar para 2 mañana a las 7:00?")
            #expect(words.message(table, two, isOff: true, now: at(9)) == "¡Hola! No podemos ir, así que por favor cancelen la mesa para 2 hoy a las 7:00. ¡Gracias!")
            #expect(words.button(table) == "Escribir al (503) 555-0142" && words.button(page()) == "Llamar al (503) 555-0142")
        }
        // Nothing else that's known about the plan gets in.
        var s = Self.plan(Self.music, call: Self.text, show: Showing(name: "Free candles", starts: at(12, 50), ends: nil, cents: nil, by: .site, state: nil)); s.opens(page(Self.text, .spot))
        let said = Self.words.message(page(Self.text, .spot), s.seat(for: s.plan!), now: at(9)); for no in ["Maya", "candles", "music", "Lucky", "Sweet", "luckyfold"] { #expect(!said.localizedCaseInsensitiveContains(no), "\(no)") }
    }
    /// The number and what will happen stand there before anybody taps.
    @Test func theButtonSaysWhatItDoes() {
        let o = Self.plan(call: Self.call).plan!, seat = Seat(starts: at(12, 45), party: 2)
        #expect(Self.words.proposal(.ask(page(), seat), for: o, now: at(9)) == .init(heading: "Want a table?", text: "Call and ask them: Do you have a table for 2 today at 12:45?", button: "Call (503) 555-0142"))
        #expect(Self.words.proposal(.ask(page(Self.text), seat), for: o, now: at(9)) == .init(heading: "Want a table?", text: "Your message says this, and you send it: Do you have a table for 2 today at 12:45?", button: "Text (503) 555-0142"))
        let pad = Words(calendar: cal, locale: Locale(identifier: "en_US"), isPad: true); #expect(pad.proposal(.ask(page(), seat), for: o, canCall: false, now: at(9)) == .init(heading: "Want a table?", text: "This iPad can't call, so ask at (503) 555-0142: Do you have a table for 2 today at 12:45?", button: "I asked them"))
    }

    // MARK: What came of it

    /// They have somebody on the phone, or have just hung up. What to ask is still up, and nothing says that anything's booked.
    @Test func askingProvesNothing() throws {
        var s = Self.plan(call: Self.call); s.opens(page()); let told = try #require(s.current?.unsaid); #expect(told.seat == Seat(starts: at(12, 45), party: 2) && s.current?.done == [] && s.current?.has == nil)
        #expect(Self.words.asking(page(), s.current!, now: at(9)) == .init(lines: ["GOT A", "TABLE?"], spoken: "Got a table?", text: "Do you have a table for 2 today at 12:45? Tell us what they said.", note: "Lucky Fold, (503) 555-0142"))
        #expect(claims(s) == "See you out there" && Self.words.answers(page()) == ("Yes, it's booked", "No, I'll just go"))
        s.waits(for: .table); #expect(claims(s) == "See you out there" && s.current?.unsaid == nil && s.ahead(now: at(9)) == .asked(page(), Seat(starts: at(12, 45), party: 2)))
        #expect(Self.words.proposal(s.ahead(now: at(9))!, for: s.current!, now: at(9)) == .init(heading: "You asked them", text: "No answer yet. Do you have a table for 2 today at 12:45?", button: "They answered"))
        for word in ["book", "have your", "held"] { #expect(!claims(s).localizedCaseInsensitiveContains(word)) }
        s.setOff(now: at(12, 30)); #expect(Self.words.seats(s) == [.init(heading: "You asked them", text: "No answer yet. For 2 at 12:45.")], "on the way there it's still open")
    }
    /// After a message nobody can have an answer yet. It asks once when they're back, and after that only they bring it up.
    @Test func itAsksOnce() {
        var s = Self.plan(call: Self.text); let page = page(Self.text); s.opens(page); s.waits(for: .table, .first); #expect(s.current?.unsaid == nil && s.current?.asked?.waits == .first)
        s.isBack(); #expect(s.current?.unsaid?.page == page); s.waits(for: .table); let quiet = s; s.isBack(); #expect(s == quiet, "nobody's asked twice")
        s.isAnswered(.table); #expect(s.current?.unsaid?.page == page); s.tells(.table, false); #expect(s.current?.asked == nil && s.current?.unsaid == nil && s.ahead(now: at(9)) == nil)
        // A message they didn't send never was one.
        var none = Self.plan(call: Self.text); let before = none; none.opens(page); none.tells(.table, nil); #expect(none == before); none.isBack(); none.isAnswered(.table); none.waits(for: .table); #expect(none == before)
    }
    /// They said yes, so the plan says what they have and for when, it leaves in time for that, and their calendar has it.
    @Test func whatTheyHaveIsThePlan() throws {
        for (link, by) in [(Self.resy, "Booked on Resy."), (nil, "You asked them by phone.")] as [(News.Link?, String)] {
            var s = Self.plan(call: Self.call, links: [link].compactMap(\.self)); let page = link.map { Page($0, for: spot(site: Self.site))! } ?? page(); s.opens(page)
            #expect(s.times(for: page, now: at(9)).first == at(12, 15) && s.times(for: page, now: at(9)).contains(at(13, 15))); s.has(.table, Seat(starts: at(13, 15), party: 2), now: at(9), cal)
            let o = try #require(s.plan); #expect(o.leave == at(13, 1) && o.arrive == at(13, 15) && o.has?.seat.starts == at(13, 15) && o.id == Self.plan().plan?.id || o.leave == at(13, 1))
            #expect(Self.words.plan(o, s.run).lines == ["SEE YOU", "AT 1:15"] && Self.words.seats(s) == [.init(heading: "They have your table", text: "For 2 at 1:15. \(by)")] && s.ahead(now: at(9)) != .page(page))
            let entry = Self.words.entry(o, s.run); #expect(entry.from == at(13, 15) && entry.note.hasPrefix("For 2 at 1:15. \(by)\nLeave at 1:01.")); #expect(s.isExpected(o) && s.isArranged(o))
            // It's theirs to call off, and nobody here can.
            s.changeOfPlan(now: at(10)); #expect(Self.words.closing(s) == (link == nil ? "What you arranged by phone stays on until you tell them." : "What you arranged on their site stays on until you cancel it there."))
        }
        #expect(Self.words.dropping(page(), Self.plan().plan!).text == "They have you down, so only they can cancel it. Tell them at (503) 555-0142 before you drop the plan.")
    }
    /// What's on has the walk timed already. And nobody who's out there is told to have left at another time.
    @Test func onlyATableMovesThePlan() {
        var s = Self.plan(Self.music, with: nil, call: Self.call, show: Self.show(nil)); s.opens(page(Self.call, .spot)); #expect(s.times(for: page(Self.call, .spot), now: at(9)) == [at(12, 50)]); let leave = s.plan!.leave
        s.has(.spot, Seat(starts: at(12, 50), party: 1), now: at(9), cal); #expect(s.plan?.leave == leave && s.plan?.showing != nil && Self.words.plan(s.plan!, s.run).lines == ["YOU'RE", "IN"] && Self.words.seats(s).map(\.text) == ["For 1 at 12:50. You asked them by phone."])
        var out = Self.plan(call: Self.call); out.setOff(now: at(12, 30)); let left = out.current!.leave; out.opens(page()); out.has(.table, Seat(starts: at(13, 15), party: 2), now: at(12, 35), cal); #expect(out.current?.leave == left && out.current?.has?.seat.starts == at(13, 15))
        // Too soon to be there in time: it keeps its time instead of having left already.
        var late = Self.plan(call: Self.call); late.opens(page()); #expect(late.times(for: page(), now: at(12, 40)) == [at(12, 45), at(13), at(13, 15), at(13, 30), at(13, 45), at(14, 15)].filter { $0 == at(12, 45) || $0 >= at(12, 54) }); late.has(.table, Seat(starts: at(12, 45), party: 2), now: at(12, 40), cal); #expect(late.plan?.leave == at(12, 30))
    }
    /// Dropping it while nobody has answered: they may still say yes.
    @Test func whoeverIsStillAskedIsntForgotten() {
        var s = Self.plan(call: Self.text); s.opens(page(Self.text)); s.waits(for: .table); #expect(s.isArranged(s.plan!)); s.changeOfPlan(now: at(10)); #expect(Self.words.closing(s) == "You asked them, so tell them if you're not coming.")
    }
    /// The phone can be put away in the middle of all that. And what was saved before any of this existed still opens.
    @Test func itsKept() throws {
        var s = Self.plan(call: Self.text); s.opens(page(Self.text)); s.waits(for: .table, .first); #expect(try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)) == s)
        let old = #"{"page":{"to":"table","url":"https://resy.com/lucky-fold","by":"Resy"},"said":true}"#, told = try JSONDecoder().decode(Told.self, from: Data(old.utf8)); #expect(told.page.by == "Resy" && told.seat == nil && told.waits == nil && told.page.number == nil)
    }
}
