import Foundation

// What there is to do ahead for a plan. The helper has it ready or holds a table, or they do it themselves on the place's own page.
// Nobody can see what happens on that page, so the app asks, and goes by what they say and by nothing else.

/// When, and for how many: what they'd ask for there, and after a yes what they have.
public struct Seat: Codable, Hashable, Sendable {
    public var starts: Date, party: Int
    public init(starts: Date, party: Int) { self.starts = starts; self.party = party }
}

/// A page that was opened from a plan, or a number they asked at, and what they said came of it. Until they've said, nothing is known, and nothing is made of it.
public struct Told: Codable, Hashable, Sendable {
    public var page: Page
    public var said: Bool?
    /// What they went there for. With a yes it's what they have, if they said for when.
    public var seat: Seat?
    /// They've asked, and nobody there has answered yet. After a message the app asks once when they're back in it, and from then on they say when there's an answer.
    public enum Wait: String, Codable, Sendable { case first, on }
    public var waits: Wait?
}

extension Outing {
    /// They did it on a page of the place's, and said so.
    public func did(_ to: RunnerNews.Link.To) -> Page? { told?.first { $0.page.to == to && $0.said == true }?.page }
    /// Everything they did that way.
    public var done: [Page] { (told ?? []).filter { $0.said == true }.map(\.page) }
    /// The one they haven't said anything about.
    public var unsaid: Told? { told?.first { $0.said == nil && $0.waits == nil } }
    /// The one they're waiting to hear about from whoever's there.
    public var asked: Told? { told?.first { $0.said == nil && $0.waits != nil } }
    /// The table or the spot they have, and for when.
    public var has: (page: Page, seat: Seat)? { told?.lazy.compactMap { told in told.said == true && told.page.to != .order ? told.seat.map { (page: told.page, seat: $0) } : nil }.first }
    /// What they went there to ask for, or what they have there.
    public func seat(on page: Page) -> Seat? { told?.first { $0.page == page }?.seat }
    /// Whether what's on there has a time of its own. The walk is timed by that already.
    var isTimed: Bool { showing.map { !$0.isAllDay } ?? false }
}

/// What can be held there: a table, or a spot at something that's on, at one of these times.
public struct Openings: Hashable, Sendable {
    public var trip: UUID, shop, what: String, times: [Date]
    /// One table, and that's as many as the rules allow at it.
    public static let people = 1...8
    public var isTable: Bool { what == RunnerNews.Booking.aTable }
    /// The first one from then on, or else the last one before it.
    public func first(from then: Date) -> Date { times.first { $0 >= then } ?? times[times.count - 1] }
    public func deal(at starts: Date, for party: Int) -> Deal { Deal(trip: trip, shop: shop, what: .book(what, starts: starts, party: party)) }
}

/// The plan as it would be with one of those times, and what's in the way of it then. That's theirs to judge, unless the weather service calls it extreme.
public struct Timed: Equatable, Sendable {
    /// Nil once they're out for it.
    public var leave: Date?
    public var home: Date, isDark = false, isBeforeSunrise = false
    /// The gravest first. Empty when nobody knows.
    public var weather: [Sky.Reason] = []
    /// Earlier or later than they've said they're out.
    public var isEarly = false, isLate = false
    /// What else is in their calendar that it runs into.
    public var over: [DateInterval] = []
    /// When the first of that starts.
    public var busy: Date? { over.first?.start }
    public var isOut: Bool { weather.contains(where: \.isFinal) }
}
extension Stall {
    public func with(_ starts: Date, sky: Sky?, busy: [DateInterval], now: Date, calendar: Calendar) -> Timed? {
        guard let o = current else { return nil }
        let way = Double(o.minutes) * 60, isOut = if case .walking = phase { true } else { false }, then = o.moved(to: starts - way, calendar), from = isOut ? now : then.leave
        return Timed(leave: isOut ? nil : then.leave, home: then.home, isDark: then.dark == true, isBeforeSunrise: !isOut && then.isBeforeSunrise == true, weather: sky?.judge(from: from, to: then.home, comfort: rules.comfort)?.reasons ?? [],
                     isEarly: !isOut && then.leave < rules.first(on: starts, calendar) ?? starts, isLate: then.home > rules.last(on: starts, calendar) ?? starts, over: busy.during(from, then.home))
    }
}

/// The one thing to ask about on a plan.
public enum Ahead: Hashable, Sendable {
    /// The helper can have it ready at that price. Their own page to order on is the second choice then.
    case ready(Deal, or: Page?)
    /// It orders that by itself once they've set off, because they've let it and it stood on the card. There's nothing to answer, only a way to be asked after all.
    case byItself(Deal)
    /// It could have that ready too, and they've never said how much it may spend. The button leads to where they do. No order comes of that by itself: the next question is `ready`.
    case turnOn(or: Page?)
    /// The helper could do it, and whoever is up for it is a guest. The button leads to where they sign in, and their own page is the second choice. `hold` is what there is to hold, and without it there's something to order.
    case signIn(hold: Openings?, or: Page?)
    /// It can, but a yes to it wouldn't last until they leave. From then on it does.
    case early(Deal, from: Date)
    /// The helper can hold one of these times.
    case hold(Openings)
    /// They can do it themselves on this page, which is for just that.
    case page(Page)
    /// There's such a page, and nobody needs it to go there. So it's no question, and leaving comes first.
    case could(Page)
    /// There's no such page, and somebody there can be asked for this at their number.
    case ask(Page, Seat)
    /// They have asked, and there's no answer yet.
    case asked(Page, Seat)
    /// There's a website, and nobody knows whether it takes orders, or tables.
    case maybe(Page)
    /// There's no website at all. Or they'd sit down there, and nobody has found a way to have a table kept.
    case there
}

extension Stall {
    private func theirs(_ o: Outing) -> Run? { run.flatMap { $0.id == o.id ? $0 : nil } }

    /// One question at a time, and each of them only until it's answered. Whoever has company sits down to eat, so a table comes first, and once there is one the food can be ready too.
    /// Whoever goes alone takes it along, so ordering comes first, and a table only where nothing can be ordered. Where nobody eats it's a spot, or else a table.
    /// What the helper can do comes before what they'd do themselves. `isSilent` means it isn't answering, so nobody waits for what it finds.
    /// For a table, a ticket or a spot there's always a way, if anybody has found one: what's on has its own page at the place, then the place's own link or its service's, then whoever sells the tickets, and last somebody there who can be asked. `canText` is whether this device can send a message.
    public func ahead(isSilent: Bool = false, canText: Bool = true, now: Date, calendar: Calendar = .current) -> Ahead? {
        // Somebody to go with comes first, as long as nobody knows who.
        if case .walking(let o, _) = phase { return onTheWay(o, isSilent, now, calendar) }
        guard case .going(let o) = phase, o.want.kind != .person, o.friend == nil || o.named != nil else { return nil }
        let run = theirs(o), alone = alone(now: now, calendar)
        // In practice there's one thing to try. No page of the shop's leads anywhere, because there's no such shop.
        if isPractice == true { return run?.isWanted == true ? nil : alone.map(Ahead.byItself) ?? deal.map { .ready($0, or: nil) } }
        if let run, !run.isOff, run.news?.state != .back, !isSilent { return nil }
        // The helper reads their pages for the plan, and before that for the card. Either can have found it.
        func page(_ to: RunnerNews.Link.To) -> Page? { ((run?.news?.links ?? []) + (o.card?.ways ?? [])).filter { $0.to == to }.lazy.compactMap { Page($0, for: o.spot) }.first }
        func bill(by whom: PlaceCard.Source) -> Page? { o.showing.flatMap { $0.by == whom ? $0.url : nil }.flatMap { Page(.init(to: .spot, url: $0), for: o.spot) } }
        func number(_ to: RunnerNews.Link.To) -> Page? { o.kind.keeps == to || to == .spot && o.isTimed ? o.card?.call.flatMap { Page($0, for: to, canText: canText) } : nil }
        func order() -> Ahead? {
            if run?.isWanted == true || o.told?.contains(where: { $0.page.to == .order }) == true { return nil }
            if let alone { return .byItself(alone) }
            // A yes that wouldn't last until they leave isn't worth asking for yet. Whose first one ran out has been told so already.
            let from = o.leave - (Yes.lasts - Yes.spare), isEarly = now < from
            if run?.isLapsed == true, isEarly { return nil }
            // Whoever has said nothing isn't asked again. The amount is on the helper's page.
            let isNew = rules.ordersAhead == nil
            if !mayOrderAhead {
                // Whoever has said that it orders nothing isn't told about it again.
                let could = rules.ordersAhead != false && deal(upTo: Rules.spending.all.upperBound) != nil
                return could ? .signIn(hold: nil, or: page(.order)) : former?.isSurelyOff == false ? nil : page(.order).map(Ahead.page)
            }
            if isEarly, let deal = isNew ? deal(upTo: Rules.spending.all.upperBound) : deal { return .early(deal, from: from) }
            if let deal { return .ready(deal, or: page(.order)) }
            if isNew, deal(upTo: Rules.spending.all.upperBound) != nil { return .turnOn(or: page(.order)) }
            return former?.isSurelyOff == false ? nil : page(.order).map(Ahead.page)
        }
        /// `way` is theirs to go, once there's nothing the helper can hold.
        func seat(_ way: @autoclosure () -> Page?) -> Ahead? {
            if run?.mayHaveSeat == true { return nil }
            if let asked = o.asked { return .asked(asked.page, asked.seat ?? self.seat(for: o)) }
            if o.told?.contains(where: { $0.page.to != .order }) == true { return nil }
            func go(_ its: Page) -> Ahead { its.number == nil ? .page(its) : .ask(its, self.seat(for: o)) }
            // A guest can book it with them all the same, so signing in only comes up where there's no way to.
            if !mayHoldATable { return way().map(go) ?? couldHold(now: now).map { .signIn(hold: $0, or: nil) } }
            return openings(now: now).map(Ahead.hold) ?? way().map(go)
        }
        guard o.want.kind == .food else {
            // With no film and no hours there's no time to hold a seat for, or to ask anybody for one. Their website has those, and the plan has a button for that.
            if o.kind == .movies, o.showing == nil, o.card?.hours == nil, o.card?.today == nil { return nil }
            if o.showing != nil || o.kind.takesASpot { return seat(bill(by: .site) ?? page(.spot) ?? bill(by: .tickets) ?? page(.table) ?? number(.spot)) }
            // Nobody signs up to walk in a park. A link on its website is for its courses.
            guard o.hasDoor else { return nil }
            return seat(nil) ?? (run?.mayHaveSeat == true || o.told?.isEmpty == false ? nil : (page(.spot) ?? page(.table)).map(Ahead.could))
        }
        // Whoever takes it along alone has nobody to ask for a table.
        let isAnswered = run?.isAsked == true || o.told?.isEmpty == false, sits = o.friend != nil && o.kind.keeps == .table
        if let one = o.friend != nil ? seat(page(.table) ?? number(.table)) ?? order() : order() ?? (isAnswered ? nil : seat(page(.table))) { return one }
        // Nothing is known to take orders. That's worth saying as long as nothing else has been asked for.
        guard !isAnswered, former?.isSurelyOff ?? true else { return nil }
        // Somebody has looked for a table, and there was no way to one. Where nobody has, their website may still have it.
        if sits, o.card != nil || run?.news?.state == .back { return .there }
        return o.spot.site == nil ? .there : Page(siteOf: o.spot, card: o.card, for: sits ? .table : .order).map(Ahead.maybe)
    }
    /// On the way there it's only ever the order, and only where nobody could be asked before: they've said "Let's go", or it was to go in by itself and didn't. What goes in by itself is no question either.
    private func onTheWay(_ o: Outing, _ isSilent: Bool, _ now: Date, _ calendar: Calendar) -> Ahead? {
        guard !isSilent, isEarlyEnough(now), mayOrderAhead, let run = theirs(o), run.hasPrice, o.told?.contains(where: { $0.page.to == .order }) != true, alone(now: now, calendar) == nil else { return nil }
        return deal.map { .ready($0, or: nil) }
    }
    /// What they'd ask for there: for everybody who's going, once they're there. What's on has a time of its own, and nobody asks for a table at 6:52.
    public func seat(for o: Outing) -> Seat {
        let quarter = 900.0
        return Seat(starts: o.isTimed ? o.showing!.starts : Date(timeIntervalSince1970: (o.arrive.timeIntervalSince1970 / quarter).rounded(.up) * quarter), party: party(for: o))
    }
    /// What it can turn out to be for, once they say they have it: about when they'd asked for, and nothing they'd be late for. What's on has only the one time.
    public func times(for page: Page, now: Date) -> [Date] {
        guard page.to != .order, let o = current else { return [] }
        let asked = (o.told?.first { $0.page.to == page.to }?.seat ?? seat(for: o)).starts, way = if case .going = phase { Double(o.minutes) * 60 } else { 0.0 }
        return o.isTimed ? [asked] : [-30, -15, 0, 15, 30, 45, 60, 90].map { asked + $0 * 60 }.filter { $0 == asked || $0 - way >= now }
    }

    /// What the helper could hold right now. On the walk too, when the time they'd picked turns out to be gone. For a guest it holds nothing new.
    public func openings(now: Date) -> Openings? { mayHoldATable ? couldHold(now: now) : nil }
    private func couldHold(now: Date) -> Openings? {
        guard let o = current, let run = theirs(o), let shop = run.shop(o), !run.isOff, former?.mayHaveSeat != true, let booking = run.news?.booking, run.seat == nil || booking.state == .refused, [.none, .refused].contains(booking.state) else { return nil }
        switch phase { case .going, .walking: break; default: return nil }
        // Whoever hasn't left yet has to get there first.
        // And another walk of theirs is no time for a table at this one.
        let way = if case .going = phase { Double(o.minutes) * 60 } else { 0.0 }, after = o.home.timeIntervalSince(o.arrive), others = outFor(besides: [o.id])
        let times = (booking.times ?? []).filter { $0 - way > now && others.during($0 - way, $0 + after).isEmpty }.sorted()
        return times.isEmpty ? nil : Openings(trip: run.id, shop: shop, what: booking.what, times: times)
    }
    /// They'd like that table. It costs nothing, so the helper holds it right away. `shown` is what stood on the button, and if that can't be had any more nothing is signed.
    /// `despite` is what the board said the weather has against that time, and `over` what else they have on then.
    public mutating func hold(_ shown: Deal, despite: [Sky.Reason] = [], over: [DateInterval] = [], pens: any Pens, now: Date) {
        guard !despite.contains(where: \.isFinal), case .book(let what, let starts, let party) = shown.what, let open = openings(now: now), open.times.contains(starts), Openings.people.contains(party), open.deal(at: starts, for: party) == shown else { return }
        do {
            let yes = try Yes(to: shown, with: pen(from: pens, now: now), now: now)
            run!.seat = yes; run!.despite = despite.isEmpty ? nil : despite; run!.news!.booking = .init(state: .none, what: what, times: open.times); run!.news!.state = .back; run!.isSeatUnsigned = nil; run!.read?.removeAll(where: \.isAboutSeat)
            // Once it's held, the plan goes by that time, and then none of this is news.
            if !over.isEmpty, var o = current { o.over = (o.over ?? []) + over; phase = phase.with(o) }
        } catch { run!.isSeatUnsigned = true; purse = nil }
    }

    /// They're off to do it themselves. That's written down before the page opens, so they're asked how it went however they come back.
    public mutating func opens(_ page: Page) { retell(page.to, with: Told(page: page, seat: page.to == .order ? nil : current.map(seat))) }
    /// How it went, in their own words. Nil when they'd rather not say, and then it's as if the page had never been opened.
    public mutating func tells(_ to: RunnerNews.Link.To, _ did: Bool?) {
        guard let told = current?.told?.first(where: { $0.page.to == to }) else { return }
        // For when they have it only they can say, and then it's `has`.
        retell(to, with: did.map { Told(page: told.page.isCheckout ? current.flatMap { Page(siteOf: $0.spot, card: $0.card) } ?? told.page : told.page, said: $0) })
        // From here on it's between them and the restaurant, whichever it was. The helper has no part in it any more.
        if told.page.isCheckout, did != nil { run?.isWanted = false; run?.yes = nil; run?.pay = nil }
    }
    /// They have it, for then and for that many. From here on the plan goes by that, the way it goes by a table the helper holds. What's on has timed the walk already.
    public mutating func has(_ to: RunnerNews.Link.To, _ seat: Seat, now: Date, _ calendar: Calendar) {
        tells(to, true)
        guard to != .order, var o = current, let i = o.told?.firstIndex(where: { $0.page.to == to && $0.said == true }) else { return }
        o.told![i].seat = seat; phase = phase.with(o)
        let leave = seat.starts - Double(o.minutes) * 60
        if !o.isTimed, leave > now { leaves(at: leave, now: now, calendar) }
    }
    /// They've sent a message, so there's nothing to say about it until somebody answers. Or whoever's there couldn't say yet.
    public mutating func waits(for to: RunnerNews.Link.To, _ wait: Told.Wait = .on) {
        guard var told = current?.told?.first(where: { $0.page.to == to && $0.said == nil }) else { return }
        told.waits = wait; retell(to, with: told)
    }
    /// There's an answer, and only they know what it is.
    public mutating func isAnswered(_ to: RunnerNews.Link.To) {
        guard var told = current?.told?.first(where: { $0.page.to == to && $0.said == nil && $0.waits != nil }) else { return }
        told.waits = nil; retell(to, with: told)
    }
    /// They're back in the app after they've sent it, so it's asked once. After that nobody brings it up again but them.
    public mutating func isBack() { if let told = current?.asked, told.waits == .first { isAnswered(told.page.to) } }
    /// They're off to pay on a restaurant's own page. Nobody but them ever learns what came of it, so that's written down before it opens, and then they're asked.
    public mutating func opens(_ checkout: Checkout) {
        guard run?.sale != nil, run?.isOff == false else { return }
        run!.hasSeenPage = true; opens(Page(checkout))
    }
    private mutating func retell(_ to: RunnerNews.Link.To, with new: Told?) {
        switch phase { case .going, .walking: break; default: return }
        guard var o = current else { return }
        let all = (o.told ?? []).filter { $0.page.to != to } + [new].compactMap(\.self)
        o.told = all.isEmpty ? nil : all; phase = phase.with(o)
    }
}
