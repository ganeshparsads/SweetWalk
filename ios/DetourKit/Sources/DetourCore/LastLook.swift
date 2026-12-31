import Foundation

// The last look before a yes to an order, and the board at the counter. What's on them is worked out from what's on offer right now. The yes is the one there has always been, see `haveItReady`.

extension Rules {
    /// The most one order may come to. The rules have the last word on that (`r3-order-cap`), and test/lastlook.test.mjs holds this to them.
    static let order = 2500
}

extension Deal {
    /// One of them, where it's the same thing once or more. Of several things nobody knows what each costs, only what they come to.
    var each: (item: String, cents: Int)? {
        guard case .order(let items, let cents) = what, let item = items.first, items.allSatisfy({ $0 == item }), cents % items.count == 0 else { return nil }
        return (item, cents / items.count)
    }
}

/// What there is to look at once more.
public enum LastLook: Equatable, Sendable {
    case open(Deal)
    /// The price of something else is on its way. Until it's here there's only the one on their menu, and that's nothing to say yes to.
    case asking(Deal?)
    /// It can't be ordered any more, so there's nothing to say yes to.
    case gone
}

extension Stall {
    /// As many of one thing as go on one row to choose from.
    private static let some = 5
    /// What seven days come to with that order, as far as anybody here knows.
    private func week(with deal: Deal) -> Int? {
        guard let order = run?.news?.order, let o = current else { return nil }
        return isPractice == true ? deal.cents : week(with: order, on: o) - order.cents + deal.cents
    }
    /// What's left of their limit before that order. Nil where there's nothing to go by.
    public func left(before deal: Deal) -> Int? { week(with: deal).map { rules.week - $0 + deal.cents } }
    /// Their limit doesn't have room for it any more, so the rules would stop it on the way.
    public func isTooMuch(_ deal: Deal) -> Bool { left(before: deal).map { $0 < deal.cents } ?? false }

    /// How many of it they can have: what one order may come to, and what their week has room for. As many as they've said yes to before is always one of them.
    public var howMany: ClosedRange<Int> {
        guard let deal else { return 1...1 }
        guard let each = deal.each, let left = left(before: deal) else { return deal.items.count...deal.items.count }
        return 1...max(deal.items.count, min(Self.some, min(Rules.order, max(0, left)) / each.cents))
    }
    /// The same for that many of it. Nil when that isn't on offer.
    public func deal(of many: Int) -> Deal? {
        guard var deal, many != deal.items.count else { return deal }
        guard let each = deal.each, howMany.contains(many) else { return nil }
        deal.what = .order(Array(repeating: each.item, count: many), cents: each.cents * many)
        deal.told = week(with: deal).flatMap { $0 > Rules.toldPast ? $0 : nil }
        return deal
    }
    /// What the last look shows, for that many of it. It's the plan's own offer, so a yes that wouldn't last until they leave isn't asked for here either.
    public func lastLook(of many: Int? = nil, isSilent: Bool = false, now: Date) -> LastLook {
        func open(_ deal: Deal) -> LastLook { .open(many.flatMap { self.deal(of: $0) } ?? deal) }
        if run?.hasNewPrice == true { return deal.map(open) ?? .gone }
        switch phase { case .going, .walking: break; default: return .gone }
        guard let o = current, let run, run.id == o.id, !run.isWanted, !run.isOff else { return .gone }
        if case .ready(let deal, _)? = ahead(isSilent: isSilent, now: now) { return open(deal) }
        guard !isSilent, run.news?.state != .back else { return .gone }
        return .asking(o.sale.flatMap { sale in o.dish?.cents.map { Deal(trip: run.id, shop: sale.shop, what: .order([sale.dish], cents: $0)) } })
    }

    /// What else they could have from the same menu, at today's price and with one tap. What's in the same part of it comes first. `cards` is what the places have said lately, with all of their menus.
    /// Nobody has a second dish at a made-up shop, or where the helper reads a price off a website.
    public func others(on cards: [String: PlaceCard]) -> [PlaceCard.Dish] {
        guard case .going(let o) = phase, let run, run.id == o.id, !run.isAsked, !run.isOff, o.outlook?.mayOrder != false, let sale = o.sale, let card = cards[o.spot.key], card.takes == true, let menu = card.menu, menu.by == .square else { return [] }
        let part = menu.all.first { $0.name == sale.dish }?.section
        let all = menu.all.filter { $0.name != sale.dish && $0.choose != true && 1...min(Rules.order, max(1, rules.week)) ~= $0.cents ?? 0 }
        return Array((all.filter { $0.section == part } + all.filter { $0.section != part }).prefix(8))
    }
    /// They'd rather have that one. The plan is for it from here on, and the helper is asked what it costs.
    public mutating func rather(_ dish: PlaceCard.Dish) {
        guard case .going(var o) = phase, let run, run.id == o.id, !run.isAsked, !run.isOff, o.sale != nil, dish.cents != nil, dish.choose != true else { return }
        o.rather = dish.name; o.card!.menu = .init(isWhole: false, all: [dish], by: o.card!.menu?.by); phase = .going(o); sendRunner()
    }

    // MARK: At the counter

    /// This long before they'd be there, the way there isn't what they open the app for any more.
    static let nearly: TimeInterval = 120
    /// They're there, or as good as, and something is waiting for them.
    public func isAtTheCounter(now: Date) -> Bool {
        guard let run, run.id == current?.id, run.order == .placed, !run.isOff, run.hasIt == nil else { return false }
        return switch phase { case .paid: true; case .walking(let o, let since): run.isNotThere != true && now >= since + Double(o.minutes) * 60 - Self.nearly; default: false }
    }
    /// They have it, or they say they didn't get it. Whoever was still on the way is there now. What they have goes with the walk, so the month has it too.
    public mutating func hasIt(_ did: Bool, now: Date, calendar: Calendar) {
        guard isAtTheCounter(now: now) else { return }
        arrive(now: now, calendar: calendar); run!.hasIt = did
        if did, let order = run!.news?.order, let i = crate.firstIndex(where: { $0.id == run!.id }) { crate[i].bought = .init(items: order.items, cents: order.cents) }
    }
    /// They're not there yet, so the way there goes up again.
    public mutating func isNotThere() { run?.isNotThere = true }
}

extension Stall.Slice {
    /// What was waiting for them there, and what it came to.
    public struct Bought: Codable, Hashable, Sendable { public var items: [String], cents: Int }
}

extension Words {
    /// The last look: the total in the largest letters, then the ticket, and under it the button with the same price.
    public struct LastLook: Equatable, Sendable {
        /// A name and what goes with it. `more` is a smaller line under the name.
        public struct Row: Hashable, Sendable {
            public var name, text: String; public var more: String?
            /// What they said yes to, where it costs something else by now. It's crossed out in front of the new price.
            public var was: String?
        }
        /// What it comes to, for the letters and as it's read out.
        public var total, spoken: String
        /// The letters: the total, and over a new price that it's what it costs now.
        public var lines: [String]
        /// Why they're asked again. Nil the first time.
        public var news: Line?
        public var place: String, things: [Row], terms: [Row]
        /// What isn't known yet, that it's test money, and what it makes of their week.
        public var notes: [String]
        /// Nil where a yes would come to nothing, because their week has no room for it.
        public var button: String?
    }
    /// `left` is what their limit has left before this one, and `arrive` when they'd be there.
    public func lastLook(_ deal: Deal, _ run: Run, week: Int, left: Int?, arrive: Date?) -> LastLook {
        let isOut = run.hasLeft, isTooMuch = left.map { $0 < deal.cents } ?? false, there = arrive.map { say("When you get there, \(at($0))") } ?? say("When you get there")
        // Whoever is out already gets the page next.
        let once = isOut ? say("Right after this") : say("Once you've set off")
        let terms: [LastLook.Row] = if isPractice {
            [.init(name: say("Ready"), text: there), .init(name: say("You pay on Square's test page"), text: once), .init(name: say("Can be called off"), text: say("Until it's ready. You get the test money back."))]
        } else if run.sale != nil {
            [.init(name: say("Ready"), text: say("\(run.place) tells you when")), .init(name: say("You pay on their page at Square"), text: once), .init(name: say("Can be called off"), text: say("Until you pay there. After that only \(run.place) can."))]
        } else if run.isAtSquare == true {
            [.init(name: say("Ready"), text: there), .init(name: say("You pay at Square"), text: once), .init(name: say("Can be called off"), text: say("Until it's ready. You get all of your money back."))]
        } else {
            [.init(name: say("Ready"), text: there), .init(name: say("You pay there"), text: say("When you pick it up")), .init(name: say("Can be called off"), text: isOut ? say("Your helper can try, until it's ready.") : say("Until you set off. After that your helper can only try."))]
        }
        // Asked again for the same price is about their week, and then nothing costs anything else now.
        let total = price(deal.cents), was = run.hasNewPrice ? run.yes?.deal.map(\.cents) : nil, isNew = was != nil && was != deal.cents
        return LastLook(total: total, spoken: practising(isNew ? say("It's now \(total) at \(run.place)") : say("\(total) at \(run.place)")), lines: isNew ? [say("IT'S NOW"), total] : [total], news: again(run, isNew), place: run.place, things: things(deal.items, deal.cents, was: isNew ? was : nil), terms: terms,
                        notes: [run.sale != nil ? say("Tax and any fees are added on their page.") : nil, isPractice ? testMoney : nil, isTooMuch ? nil : deal.told.map { say("That makes \(price($0)) this week.") }, isPractice ? nil : ofTheWeek(deal, week, left)].compactMap(\.self),
                        button: isTooMuch ? nil : isNew ? say("Yes, \(total) is fine") : offer(deal).button)
    }
    /// What's left of their limit, where that changes something: there's no room for this one, or none for the same again.
    private func ofTheWeek(_ deal: Deal, _ week: Int, _ left: Int?) -> String? {
        guard let left, week > 0 else { return nil }; let after = left - deal.cents
        if after < 0 { return left <= 0 ? say("Nothing is left of your \(budget(week)) this week, so your helper can't order it.") : say("There's \(price(left)) left of your \(budget(week)) this week, so your helper can't order it.") }
        return after < deal.cents && deal.told == nil ? say("That leaves \(price(after)) of your \(budget(week)) this week.") : nil
    }
    /// Why the board is up once more, in the words of the one that says that nothing was ordered. See `trouble`. That there's a new price is in the letters already.
    private func again(_ run: Run, _ isNew: Bool) -> Line? {
        guard run.hasNewPrice else { return nil }
        let plain = Words(calendar: calendar, locale: locale, degrees: degrees, isPad: isPad).trouble(.changed, run); return Line(heading: isNew ? nil : plain.spoken, text: plain.text)
    }
    /// Each thing once, with how many there are of it and what those cost. Only what they all come to is known where they aren't the same.
    func things(_ items: [String], _ cents: Int, was: Int? = nil) -> [LastLook.Row] {
        let all = Self.counted(isPractice ? items.map { say(kept: $0) } : items); guard all.count > 1 else { return all.map { .init(name: Self.many($0).capitalizedFirst, text: price(cents), more: $0.1 > 1 ? say("\(price(cents / $0.1)) each") : nil, was: was.map { price($0) }) } }
        return all.map { .init(name: Self.many($0).capitalizedFirst, text: "") }
    }
    /// Every thing once, in the order it was in, and how often it's there.
    static func counted(_ items: [String]) -> [(String, Int)] { items.reduce(into: []) { all, item in if let i = all.firstIndex(where: { $0.0 == item }) { all[i].1 += 1 } else { all.append((item, 1)) } } }
    /// "dumplings", "2 × dumplings", and "2 × fortune cookie" for a fortune cookie.
    static func many(_ one: (String, Int)) -> String { one.1 == 1 ? one.0 : "\(one.1) \u{00D7} \(["a ", "an ", "un ", "una "].first(where: one.0.hasPrefix).map { String(one.0.dropFirst($0.count)) } ?? one.0)" }

    /// "Fried rice, $11", on what they can have instead.
    public func dish(_ dish: PlaceCard.Dish) -> String { ([dish.name] + (dish.cents.map { [price($0)] } ?? [])).joined(separator: ", ") }
    /// The price of something else isn't here yet.
    public var asksThePrice: String { say("Your helper is asking what that costs today.") }
    /// The same where nothing at all is known about it.
    public var asksForIt: Trouble { practising(Trouble(lines: two(say("ONE MOMENT")), spoken: say("One moment"), text: asksThePrice, note: nil)) }
    /// It can't be ordered any more, and nobody has said yes to anything. That's all there is to say, and the walk is as it was.
    public func gone(_ s: Stall, silent: Bool = false) -> Trouble {
        let place = s.run?.place ?? s.current?.spot.name ?? ""
        let why = silent ? say("Your helper isn't answering, so it can't order anything.") : s.current?.outlook?.mayOrder == false ? say("The shop won't make it ready in this weather. Get it there.") : noPrice(place)
        return practising(Trouble(lines: [say("NOTHING"), say("ORDERED")], spoken: say("Nothing ordered"), text: why, note: nil))
    }
    /// They don't sell it any more, or not right now. All that's known is that there's no price.
    func noPrice(_ place: String) -> String { say("\(place) has no price for it any more. It may be sold out.") }

    /// What to say at the counter, in the largest letters there are, and under it what they're waiting for. Nil unless the shop has said that there's an order.
    public struct Counter: Equatable, Sendable { public var lines: [String], spoken, place: String, things: [LastLook.Row], note: String }
    public func counter(_ run: Run, now: Date) -> Counter? {
        guard run.order == .placed, !run.isOff, let order = run.news?.order else { return nil }
        let what = list(isPractice ? order.items.map { say(kept: $0) } : order.items), says = order.number.map { (lines: [say("SAY"), $0.uppercased()], spoken: say("Say \($0) at the counter.")) } ?? (lines: [say("ASK FOR"), what.uppercased(with: locale)], spoken: say("Ask for \(what) at the counter."))
        let ready = order.ready.flatMap { $0 > now ? say("Ready \(at($0)).") : nil }, pays = byCard(run) ?? (isPractice ? say("Paid with test money.") : run.isAtSquare == true ? say("It's paid.") : say("You pay here."))
        return Counter(lines: says.lines, spoken: practising(says.spoken), place: run.place, things: things(order.items, order.cents), note: [ready, pays].compactMap(\.self).joined(separator: " "))
    }

    /// For whoever stands there and can't find it: everything the shop could know it by, to be held out to them. The two answers are under it.
    public struct ShowThem: Equatable, Sendable { public var lines: [String], spoken, place: String, things: [LastLook.Row], order, note, no: String }
    /// Nil whenever there's nothing to say at the counter either.
    public func showThem(_ run: Run, now: Date) -> ShowThem? {
        guard let it = counter(run, now: now), let order = run.news?.order else { return nil }
        // The time it was promised for says which one it is, also once that has passed.
        let which = switch (order.number, order.ready.map(at)) {
        case (let number?, let ready?): say("Order \(number) for Sweet Walk, ready \(ready).")
        case (let number?, nil): say("Order \(number) for Sweet Walk.")
        case (nil, let ready?): say("An order for Sweet Walk, ready \(ready).")
        case (nil, nil): say("An order for Sweet Walk.")
        }
        // Whoever has paid at Square is owed something, and nobody in practice orders anything there.
        let owesNothing = !isPractice && run.isAtSquare != true
        return ShowThem(lines: [say("SHOW THEM"), say("THIS")], spoken: practising(say("Show them this")), place: it.place, things: it.things, order: which,
                        note: owesNothing ? say("You haven't paid anything. If they don't have it, you owe nothing.") : isPractice ? say("Paid with test money.") : say("It's paid."), no: owesNothing ? say("No luck, I'll order here") : say("No luck"))
    }
    /// What they had there, on the card of that walk: "Dumplings, $9.50."
    public func had(_ walk: Stall.Slice) -> String? { walk.bought.map { "\(list($0.items).capitalizedFirst), \(price($0.cents))." } }
    /// What they've agreed to for a walk that's still to come, on its card. Nil until the helper has it.
    public func agreed(_ run: Run?) -> String? { run.flatMap { $0.isSet ? $0.news.map { thing($0.order) } : nil } }
}
