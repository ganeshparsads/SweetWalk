import Foundation

/// How one outing stands with the runner. It's saved with everything else, and what to say next is worked out from what's been answered so far.
/// So a message that didn't get through, because the app was closed or the Wi-Fi was gone, is simply said again.
public struct Run: Codable, Equatable, Identifiable, Sendable {
    /// The outing it was sent on.
    public var id: UUID
    public var place: String
    /// They tapped for it to be ready.
    public internal(set) var isWanted = false
    /// What they said yes to, signed. It goes along with every ask for it, and asking twice with the same yes is still one order.
    public internal(set) var yes: Yes?
    /// The phone couldn't sign it, so nobody was asked for anything.
    var isUnsigned: Bool?
    /// Their yes to a table or a spot. It's another yes than the one to an order, and a trip can have both.
    public internal(set) var seat: Yes?
    var isSeatUnsigned: Bool?
    /// The runner knows they've set off.
    var isOut: Bool?
    /// The trouble they've read about already.
    var read: [Snag]?
    /// They've set off, so an order may have gone in even if nobody's said so yet.
    public internal(set) var hasLeft = false
    /// Plans changed, or they got there without it. A page to pay on is of no use then, so where it is goes at once.
    public internal(set) var isOff = false { didSet { if isOff { pay?.link = nil } } }
    /// The runner knows that it's off.
    public internal(set) var isDone = false
    /// The last it said, without the tips. Those are on the sign.
    public internal(set) var news: RunnerNews?
    /// The shop sells through Square, so they pay for it themselves on Square's page once they've set off. Known from the first price on, and it stays that way.
    public internal(set) var isAtSquare: Bool?
    /// The last that Square said about it. Each answer takes the place of the one before, so a page that's been paid or is over isn't written down anywhere any more.
    public internal(set) var pay: RunnerPay?
    /// Something may have come of it since, so it's asked once more.
    var isPayOld: Bool?
    /// They go without it, and there's a table that stays theirs. Calling off is for everything there is, so nobody pays and the page runs out by itself.
    var isLetGo: Bool?
    /// The page was for test money, so nobody is charged.
    public internal(set) var isTest: Bool?
    /// What came of paying that they've read about already.
    var payRead: RunnerPay.State?
    /// The most it may spend in a week, and what the runner was last told about that.
    var most, told: Int?
    /// When it was last told that they leave.
    var heardLeave: Date?
    /// What the weather had against the time they picked for the table. They saw that and picked it all the same.
    var despite: [Sky.Reason]?
    /// The table is so much later that their yes to an order doesn't last until they leave. So it isn't counted on, and they're asked again.
    public internal(set) var isLapsed: Bool?
    /// It's practice, at a shop that isn't real. So there's never a page for real money.
    var isPractice: Bool?
    /// What there is at a real restaurant that sells through Square, as it was when this was sent. Everything that's asked, signed and opened for it goes by that.
    public internal(set) var sale: Sale?
    /// They've had the page to pay on. At a real restaurant nobody tells us what came of that, so from then on nobody here says that nothing was bought.
    var hasSeenPage: Bool?
    /// What they've said at the counter: that they have it, or that they didn't get it. Until then that's what the app opens with.
    public internal(set) var hasIt: Bool?
    /// They've said that they aren't there yet.
    var isNotThere: Bool?
    /// Nobody has tapped for it: it went in by itself, under a yes in advance, and that was good for this much an order. See `Permit.swift`.
    public internal(set) var alone: Int?
    /// They've been told that there's such an order.
    var isAnnounced: Bool?
    init(_ o: Outing, most: Int, isPractice: Bool? = nil) {
        id = o.id; place = o.spot.name; self.most = most; self.isPractice = isPractice
        if isPractice != true, let its = o.sale { sale = its; isAtSquare = true }
    }
    /// What a yes names the shop by: what the helper knows a restaurant at Square by, or else its own name on the web.
    func shop(_ o: Outing) -> String? { sale?.shop ?? o.spot.shop }

    var order: RunnerNews.Order.State { news?.order.state ?? .none }
    var booking: RunnerNews.Booking.State { news?.booking?.state ?? .none }
    /// When the table or the spot is for, as whoever holds it says, or else as they picked it.
    var starts: Date? { news?.booking?.starts ?? { if case .book(_, let starts, _)? = seat?.deal?.what { starts } else { nil } }() }
    /// They've said yes to something here.
    public var isAsked: Bool { isWanted || seat != nil }
    /// Asked for, and nobody has said yet that it's ready to go or held.
    public var isPending: Bool { isWanted && !isSet || seat != nil && booking != .booked }
    /// As far as anybody can tell there may be a table for them. Another is only asked for when there surely isn't.
    public var mayHaveSeat: Bool { seat != nil && ![.refused, .cancelled].contains(booking) }
    /// It's back with a price they'd let it spend, and nobody's asked for anything yet.
    public var canBeReady: Bool { hasPrice && isWithinLimit }
    /// They've turned ordering ahead off, or never turned it on.
    public var mayNotOrder: Bool { most == 0 }
    /// The same, whatever it costs.
    var hasPrice: Bool { !isWanted && !isOff && news?.state == .back && (order == .none || isLapsed == true && order == .waiting) && news!.order.cents > 0 }
    /// The shop wants something else for it now than what they said yes to, so nothing was ordered.
    public var hasNewPrice: Bool { isWanted && !isOff && order == .changed && news!.order.cents > 0 }
    /// The same, and it's within what they let it spend. So the last look comes up once more.
    public var asksAgain: Bool { hasNewPrice && isWithinLimit }
    /// It isn't about the price: their week comes to more than this device knew, and they have to be told that first.
    var isAboutTheWeek: Bool { hasNewPrice && news!.order.week != nil && news!.order.cents == yes?.deal?.cents }
    var isWithinLimit: Bool { (news?.order.cents ?? 0) <= (most ?? .max) }
    /// The runner has heard their yes, and orders when they set off.
    public var isSet: Bool { isWanted && !isOff && order == .waiting }
    /// It's off, and the runner may still be doing something about it. It may have heard that they want it even if its answer never got here.
    var isToBeStopped: Bool { isOff && !isDone && (news?.state == .out || order == .unsure && isAtSquare == true || [.waiting, .placed, .changed, .unpaid].contains(order) || isWanted && order == .none || mayHaveSeat) }
    /// Nothing is on its way or in for it, as far as anybody can tell. Only then may the same thing be asked for again.
    var isSurelyOff: Bool { switch order { case .refused, .cancelled, .changed: true; case .none: !isWanted || !hasLeft || isDone; case .waiting: !hasLeft; case .placed, .unsure, .unpaid: false } }
    /// They asked for it to be ready, and as far as anybody knows it will be. Whoever has had a restaurant's own page knows that better than we do.
    var isStillOn: Bool { isWanted && !isOff && isLetGo != true && hasSeenPage != true && [.none, .waiting, .placed, .unpaid].contains(order) }
    /// It was asked for and they've set off, so it may be too late to cancel. That's worth a question before a plan is called off.
    /// What waits to be paid isn't: nothing was bought, and nobody else can buy it.
    /// At a real restaurant nobody knows any more once they've had the page.
    public var mayBeOrdered: Bool { sale != nil ? hasSeenPage == true && isWanted && !isOff : (isAtSquare != true || [.placed, .unsure].contains(order)) && isWanted && hasLeft && !isOff && !isSurelyOff }
    /// How an order that was called off ended, as far as anybody knows. It's only cancelled when the shop says so.
    public enum Ending: Equatable, Sendable {
        case nothing, calling, cancelled, tooLate, unsure, owed
        /// Which one is the news when there are two.
        var weight: Int { switch self { case .nothing: 0; case .cancelled: 1; case .calling: 2; case .unsure: 3; case .tooLate: 4; case .owed: 5 } }
    }
    var ending: Ending {
        if isAtSquare == true, hasLeft {
            // It's off for the helper long before anybody knows what became of the money. Square is asked about that, and until then nobody says that it's done.
            // At a real restaurant that's known at once, as far as it ever is: nobody can have paid without the page.
            if sale != nil { return hasSeenPage == true ? .unsure : .nothing }
            if isToBeStopped || asksHowItsPaid && pay == nil { return .calling }
            return switch pay?.state { case nil, .nothing, .late, .refused, .off: .nothing; case .back: .cancelled; case .paid, .kept: .tooLate; case .owed: .owed; case .asking, .unpaid: .calling; case .unsure, .theirs: .unsure }
        }
        return switch order {
        case .none where hasLeft && !isDone, .waiting where hasLeft, .placed: isDone ? .tooLate : .calling
        case .unsure: .unsure
        case .cancelled where hasLeft: .cancelled
        default: .nothing
        }
    }
    /// The same for a table that was given back.
    var seatEnding: Ending? {
        guard seat != nil else { return nil }
        return switch booking { case .refused: .nothing; case .cancelled: .cancelled; case .unsure: isDone ? .unsure : .calling; case .booked: isDone ? .tooLate : .calling; case .none: isDone ? .unsure : .calling }
    }
    /// The last it said counts. At a real restaurant nobody can tell the helper that something was sold, so it can't tell us either. And a table is held at the place, so one it doesn't know of any more, because it was started again, is still what it was.
    mutating func hear(_ told: RunnerNews, stopped: Bool) {
        let had = news?.booking
        news = told; news!.tips = []
        if sale != nil { news!.order.number = nil; news!.order.ready = nil; if [.placed, .cancelled].contains(told.order.state) { news!.order.state = .unsure } }
        if told.order.pay == true { isAtSquare = true }
        // The helper never looks at Square, so what Square said last still stands. If the helper knows better, Square is asked again.
        if let pay { heed(pay); if sale == nil, order != told.order.state, told.order.state != .unpaid { isPayOld = true } }
        guard seat != nil, booking == .none else { return }
        if let had, had.state != .none { news!.booking = had } else if stopped { news!.booking = .init(state: .refused) }
    }
    private var no: Errand? { news?.errands.last { !$0.ok && $0.rule != "backed" && ($0.rule == nil || $0.did.hasPrefix("Order")) } }
    /// Why there's no order. If it's the weather, then what the weather is, and not which check of it was missing.
    var refusal: String? {
        if no?.rule?.hasPrefix("r1-") == true, let sky = news?.errands.last(where: { $0.did == "Check the weather" }), !sky.ok, let why = sky.why { return why }
        return no?.why
    }
    /// The rule that did.
    var stoppedBy: String? { no?.rule }
    /// It's asked for with this yes from here on. Whatever came of one before is over.
    mutating func goes(with yes: Yes) { self.yes = yes; isWanted = true; isLapsed = nil; news!.order.state = .none; news!.state = .back; isUnsigned = nil; read = nil; pay = nil; payRead = nil; alone = nil }
    private var noSeat: Errand? { news?.errands.last { !$0.ok && ($0.rule == nil || $0.did.hasPrefix("Hold")) } }
    /// Why there's no table.
    var seatRefusal: String? { noSeat?.why }
    /// Somebody else has it. Every other no is about something else than the time.
    var isTaken: Bool { booking == .refused && noSeat?.rule == Self.stillFree }
    static let stillFree = "r3-still-free"
    /// Something went wrong with the order or the table. Each has a board of its own, so nobody finds out at the counter.
    public enum Snag: String, Codable, Sendable {
        case unsigned, changed, refused, silent, unsure, seatUnsigned, seatRefused, seatSilent, seatUnsure
        public var isAboutSeat: Bool { [.seatUnsigned, .seatRefused, .seatSilent, .seatUnsure].contains(self) }
    }
    /// What they have to know before they go on. Every one of them comes up once, and a new price stays until it's answered.
    /// Before they've left nothing would have gone in anyway, so a runner that doesn't answer then is no trouble yet.
    public func snag(isSilent: Bool) -> Snag? {
        guard !isOff else { return nil }
        if isUnsigned == true { return .unsigned }
        if isSeatUnsigned == true { return .seatUnsigned }
        let food: Snag? = switch order {
        case _ where !isWanted: nil
        case .changed: .changed
        // What came of paying for it has boards of its own. See `due`.
        case .refused, .cancelled: pay == nil ? .refused : nil
        case .unsure: isAtSquare == true ? nil : .unsure
        case .none, .waiting: isSilent && hasLeft ? .silent : nil
        case .unpaid: isSilent && pay == nil ? .silent : nil
        case .placed: nil
        }
        // A table is held right after their yes, so there it matters at once that nobody answers.
        let table: Snag? = switch booking { case _ where seat == nil: nil; case .refused, .cancelled: .seatRefused; case .unsure: .seatUnsure; case .none: isSilent ? .seatSilent : nil; case .booked: nil }
        return [food, table].compactMap(\.self).first { !(read ?? []).contains($0) }
    }

    // MARK: Paying for it at Square

    /// Somebody has to ask how it stands: nobody has yet, or something may have come of it since. After calling it off that's how anybody knows what became of the money.
    var asksHowItsPaid: Bool {
        guard isAtSquare == true, isWanted, hasLeft, !isOff || isDone && sale == nil else { return false }
        // One that nobody tapped for can be paid before anybody asks. Then it's asked once what with.
        return pay == nil ? isOff || [.unpaid, .unsure].contains(order) || alone != nil && order == .placed : isPayOld == true
    }
    /// Seconds after the time is up in which Square is still asked before the board says that nobody can tell.
    static let grace = 10.0
    /// How it stands, as far as anybody here knows. Nil before they've left, for whatever is paid at the counter, and for what never got as far as Square.
    public func paying(now: Date) -> RunnerPay.State? {
        guard isAtSquare == true, isWanted, hasLeft else { return nil }
        guard let pay else { return switch order { case .none, .waiting, .unpaid, .unsure: .asking; case .placed: .paid; case .refused, .cancelled, .changed: nil } }
        return switch pay.state {
        // At a real restaurant there's nobody to ask any more by then.
        case .unpaid where sale != nil && pay.until.map { $0 <= now } ?? false: believed(.late)
        // Its time is up, and it may have been paid in that very moment. Square is asked right then, so there's a moment before that's worth a board.
        case .unpaid where pay.until.map { $0 + Self.grace <= now } ?? false: .unsure
        case .unpaid where pay.until.map { $0 <= now } ?? false: .unpaid
        // A page that can't be opened is as good as none.
        case .unpaid where checkout(now: now) == nil: .asking
        // There's no such order there. So nothing was bought either.
        case .nothing: .refused
        case let state: state
        }
    }
    /// The page to pay on, for as long as it's open. This is the only way to one, and it's looked at each time. It has to cost exactly what they said yes to.
    /// A page for test money is only for a made-up shop. At a real one they'd read that it's paid, and nobody would make their food. In practice there's never one for real money.
    public func checkout(now: Date) -> Checkout? {
        guard !isOff, isLetGo != true, let pay, [.unpaid, .unsure].contains(pay.state), let until = pay.until, until > now, pay.cents == yes?.deal?.cents, let page = pay.link.flatMap({ sale == nil ? Checkout($0) : Checkout(theirs: $0) }), page.isTest ? yes?.deal?.isMadeUp == true : isPractice != true else { return nil }
        return page
    }
    /// What they have to do about paying, or have to know before they go on. Something to pay stays until it's answered, and everything else comes up once.
    /// Whoever has read that nobody answers is on the way already, and only hears of it again when there's a page.
    public func due(now: Date) -> RunnerPay.State? {
        guard !isOff, let state = paying(now: now) else { return nil }
        if isLetGo == true, ![.paid, .back, .owed].contains(state) { return nil }
        // What nobody tapped for asks nothing of anybody before there's a page. And that Square's test card has paid stands on the walk.
        if pay?.test == true || alone != nil && pay == nil, [.asking, .paid].contains(state) { return nil }
        return switch state { case .asking: alone != nil || read?.contains(.silent) == true ? nil : .asking; case .unpaid: .unpaid; default: payRead == state ? nil : state }
    }
    /// Of an order at a real restaurant Square only ever gives us the page. Whatever sounds like more than that isn't believed: once they've had the page it's between them and the restaurant, and before that nothing can have been bought.
    func believed(_ state: RunnerPay.State) -> RunnerPay.State {
        guard sale != nil else { return state == .theirs ? .unsure : state }
        if hasSeenPage == true { return state == .unpaid ? .unpaid : .theirs }
        return switch state { case .asking, .unpaid, .refused, .off, .late: state; case .nothing: .refused; case .paid, .back, .kept, .owed, .unsure, .theirs: .late }
    }
    /// What Square says about it. Only what may still be paid has a page, and only what they've bought has a number.
    mutating func hear(_ told: RunnerPay) {
        var told = told; if sale != nil { told.state = believed(told.state) }
        // Test money is only for a shop that's made up. Anywhere else they'd read that it's paid, and nobody would make it.
        if told.test == true, yes?.deal?.isMadeUp != true { told.state = .unsure; told.test = nil }
        // It's been forgotten there, but there was a page. So it may have been paid, and nobody can tell.
        if told.state == .nothing, let pay, pay.until != nil { told.state = .unsure; told.until = pay.until; told.link = pay.link; told.cents = pay.cents }
        if isOff || isLetGo == true || ![.unpaid, .unsure].contains(told.state) { told.link = nil }
        if ![.paid, .kept].contains(told.state) { told.number = nil; told.ready = nil }
        pay = told; heed(told)
        // Without a page there's nothing they could do meanwhile, so somebody goes on asking.
        let page = checkout(now: .distantPast); if let page { isTest = page.isTest } else if told.test == true { isTest = true }
        isPayOld = switch told.state { case .asking, .unsure: true; case .theirs: nil; case .unpaid: isOff || isLetGo != true && page == nil ? true : nil; default: nil }
    }
    /// The order stands the way paying for it does.
    private mutating func heed(_ pay: RunnerPay) {
        news?.order.state = switch pay.state { case .asking, .unpaid: .unpaid; case .paid, .kept: .placed; case .nothing, .late, .refused, .off: .refused; case .back, .owed: .cancelled; case .unsure, .theirs: .unsure }
        news?.order.number = pay.number; news?.order.ready = pay.ready
    }
    /// It may have been paid since, or its time is up, or money that was on its way back has got stuck. False when there's nothing left that could change.
    mutating func looksAgain(now: Date) -> Bool {
        guard let pay, !isOff || isDone, [.asking, .unpaid, .unsure, .back].contains(pay.state) else { return false }
        if let until = pay.until, until <= now { self.pay!.link = nil }
        isPayOld = true; return true
    }
    mutating func letGo() { isLetGo = true; pay?.link = nil }
    /// The helper knows that it's off. What was known about paying is from before that, so it's asked for anew.
    mutating func isStopped() { isDone = true; if isAtSquare == true { pay = nil; isPayOld = nil } }

    /// Nobody there gives a price for it any more, so it wasn't ordered.
    var hasNoPrice: Bool { order == .refused && no?.rule == "r3-known-price" }
    /// It's their own limit for a week that said no, and that's theirs to change.
    public var isOverWeek: Bool { order == .refused && no?.rule == Self.ownWeek }
    static let ownWeek = "r3-own-week"
    /// The helper has so many calls a month, for everybody together, and they're used up. So it can't order or hold anything before the next one, wherever they go.
    var isOffThisMonth: Bool { news?.errands.contains { !$0.ok && $0.rule == Self.nextMonth } == true }
    static let nextMonth = "month-used-up"

    /// Rules that only ever stop something nobody asked for: another thing, another shop, or a job that isn't the runner's.
    static let overreaches: Set<String> = ["r2-on-the-sign", "r2-exactly-that", "r6-at-the-place", "r5-only-your-phone", "r7-known-actions"]
    /// What it was stopped from doing that you'd want to know about. A page that got read too far is only on the receipt.
    public var overreach: Errand? {
        let all = (news?.errands ?? []).filter { !$0.ok && Self.overreaches.contains($0.rule ?? "") }
        return all.first { $0.did.hasPrefix("Order") } ?? all.first
    }
}

/// The number a week's spending is counted under, so the limit is yours and nobody else uses it up. It says nothing about you, and it lasts only as long as the limit needs it.
/// It's the fingerprint of the key that every yes is signed with, and both are gone together.
struct Purse: Codable, Equatable, Sendable {
    /// The limit looks back seven days, from when an order went in. That can be a few hours after it was asked for.
    static let lasts: TimeInterval = 8 * 86400, week: TimeInterval = 7 * 86400
    var number = UUID()
    var asked: Date
    /// What it takes to pick up the pen again. Files from before every yes was signed have none, and get one with the next yes.
    var pen: Data?
    /// What has gone in for that number, as far as this device knows, so that it can say what a week comes to. The order book has the last word on it.
    struct Spent: Codable, Equatable, Sendable { var trip: UUID, cents: Int, at: Date }
    var spent: [Spent]?
    func isGood(_ now: Date) -> Bool { asked > now - Self.lasts }
}

extension Stall {
    /// Puts the purse on an ask with a yes in it, and the most that may come out of it in a week. Nothing else you say to the runner has them.
    public mutating func withPurse(_ ask: RunnerAsk, now: Date) -> RunnerAsk {
        guard case .go(var trip) = ask, trip.yes != nil, let purse else { return ask }
        self.purse!.asked = max(purse.asked, now)
        trip.purse = purse.number; trip.week = rules.week
        return .go(trip)
    }
    /// Sends the runner ahead to the place on the sign. All it can do there is read their website, so without one it stays home.
    public mutating func sendRunner() {
        switch phase { case .offer, .going: break; default: return }
        guard let o = current else { return }
        if run?.id == o.id { return goesFor(o) }
        guard o.spot.site != nil || o.sale != nil else { return }
        letGoOfFormer(); if let run, run.isAsked { letGo(of: run) }
        run = Run(o, most: rules.week, isPractice: isPractice)
    }
    /// What the place sells may only be known once the helper is out already, or it has sold out since. As long as nobody has asked for anything, it goes by what's true now.
    private mutating func goesFor(_ o: Outing) {
        guard let run, run.sale != o.sale, !run.isAsked, !run.isOff, isPractice != true else { return }
        self.run = o.spot.site != nil || o.sale != nil ? Run(o, most: rules.week) : nil
    }
    /// What they could say yes to now. It takes a price they'd let the runner spend, weather it may order in, and nothing in the way of asking for it.
    /// A new price can come up on the way there too. So can the first one: whoever says "Let's go" has set off before anybody knew what it costs, and what was to go in by itself and couldn't is asked about.
    public var deal: Deal? { deal(upTo: rules.week) }
    /// The same if they let the helper spend that much in a week. When it's their week that's too full for it, the rules say so, and that board leads to the limit. Where it takes them past the sum they have to be told about, what the week comes to is part of it.
    func deal(upTo most: Int) -> Deal? {
        guard let o = current, o.want.kind == .food, o.outlook?.mayOrder == true, let run, run.id == o.id, let shop = run.shop(o), let order = run.news?.order, former?.isSurelyOff ?? true else { return nil }
        let isOpen = switch phase { case .going: run.hasPrice || run.hasNewPrice; case .walking(let o, let since): run.hasNewPrice || run.hasPrice && (since == o.leave || o.stood != nil); default: false }, week = isPractice == true ? order.cents : week(with: order, on: o)
        return isOpen && order.cents <= most ? Deal(trip: run.id, shop: shop, what: .order(order.items, cents: order.cents), told: week > Rules.toldPast ? week : nil) : nil
    }
    /// What seven days come to with that order: whatever has gone in by the time they leave, what's agreed for their other walks, and this. When the order book has said so itself, that counts.
    func week(with order: RunnerNews.Order, on o: Outing) -> Int {
        if order.state == .changed, let said = order.week { return said }
        let spent = (purse?.spent ?? []).filter { $0.trip != o.id && $0.at > o.leave - Purse.week }, theirs = upcoming.compactMap(\.run).filter { one in one.id != o.id && one.isWanted && !one.isOff && !spent.contains { $0.trip == one.id } && [.none, .waiting].contains(one.order) }
        return order.cents + spent.map(\.cents).reduce(0, +) + theirs.compactMap { $0.yes?.deal?.cents }.reduce(0, +)
    }
    /// Keeps count of what has gone in. An order counts from then on, also when it was called off later, the way it does in the order book. One that surely never came to anything doesn't.
    private mutating func count(_ run: Run?, now: Date?) {
        guard let run, isPractice != true, purse != nil, let cents = run.yes?.deal?.cents else { return }
        var all = purse!.spent ?? []
        switch run.order {
        // Called off before they set off. The helper calls that cancelled too, and nothing had gone in.
        case .cancelled where !run.hasLeft: all.removeAll { $0.trip == run.id }
        case .placed, .unsure, .unpaid, .cancelled: if let now, !all.contains(where: { $0.trip == run.id }) { all = all.filter { $0.at > now - Purse.lasts } + [.init(trip: run.id, cents: cents, at: now)] }
        case .refused: all.removeAll { $0.trip == run.id }
        case .none, .waiting, .changed: break
        }
        purse!.spent = all.isEmpty ? nil : all
    }
    /// They've ordered something before, in an app that never asked whether it may.
    var hasOrdered: Bool { ([run, former] + upcoming.flatMap { [$0.run, $0.former] }).contains { $0?.yes != nil } || errands.contains { $0.ok && $0.did.hasPrefix("Order ") } }
    /// Only for the staged boards and the tests: something has gone in already, on another day.
    public mutating func spend(cents: Int, at date: Date) { purse = purse ?? Purse(asked: date); purse!.spent = (purse!.spent ?? []) + [.init(trip: UUID(), cents: cents, at: date)] }
    /// They'd like it waiting for them. The runner is told next, and the order goes in when they've set off.
    /// `shown` is what stood on the board. If that isn't what's on offer any more, or they've tapped already, nothing is signed.
    /// The board can be for more than one of it. What each costs is still what the helper said.
    public mutating func haveItReady(_ shown: Deal, pens: any Pens, now: Date) {
        let deal = deal(of: shown.items.count)
        guard shown == deal, mayOrderAhead else { return }
        do {
            let yes = try Yes(to: shown, with: pen(from: pens, now: now), now: now)
            run!.goes(with: yes); if case .walking = phase { run!.hasLeft = true }; letGoOfFormer()
        } catch {
            // Whatever was wrong with that pen, the next yes gets another.
            run!.isUnsigned = true; purse = nil
        }
    }
    /// The one the purse goes with. After eight days without an order there's another pen, and with it another number, except for somebody who's signed in with this one. So there is on another phone, where nobody can pick up the old one.
    mutating func pen(from pens: any Pens, now: Date) throws -> any Pen {
        if let purse, purse.isGood(now) || isPurseKept, let saved = purse.pen, let pen = try? pens.pen(from: saved) { return pen }
        let pen = try pens.new(); purse = Purse(number: pen.number, asked: now, pen: pen.saved); return pen
    }
    /// The new price isn't worth it to them. The plan stays, and the runner hears that nothing is wanted any more.
    /// With a table held that's between the two of them: calling off is for everything there is, and nothing went in anyway.
    /// Whoever would rather not pay goes without it too. What's behind them is a table that stays theirs, or nothing at all.
    public mutating func goWithout() {
        guard let run, !run.isOff, run.hasNewPrice || run.isAtSquare == true && run.isWanted && run.hasLeft && [.none, .waiting, .unpaid].contains(run.order) else { return }
        if !run.mayHaveSeat { callOff() } else if run.hasNewPrice { self.run!.isWanted = false; self.run!.yes = nil } else { self.run!.letGo() }
    }
    /// They've read about it and go on.
    public mutating func goOn(after snag: Run.Snag) { let read = run?.read ?? []; if snag == .unsigned { run?.isUnsigned = nil } else if snag == .seatUnsigned { run?.isSeatUnsigned = nil } else { run?.read = read + [snag] } }
    /// The same for what came of paying.
    public mutating func goOn(after state: RunnerPay.State) { run?.payRead = state }
    /// They're back from Square's page, the app is open again, or the time to pay is up. Square is asked once more, if anything can have come of it.
    @discardableResult public mutating func looksAtPaying(now: Date) -> Bool { let mine = run?.looksAgain(now: now) == true, theirs = former?.looksAgain(now: now) == true; return mine || theirs }
    /// Somebody who'd still read what came of it.
    private var isWaitedFor: Bool { switch phase { case .going, .walking, .paid, .closed(.declined): true; default: false } }
    /// What Square says about paying for it.
    public mutating func hear(_ told: RunnerPay) {
        if told.trip == former?.id { former!.hear(told); count(former, now: nil); return }
        guard told.trip == run?.id else { if let id = waits(told.trip) { on(id) { $0.hear(told) } }; return }
        run!.hear(told); count(run, now: nil); isTooLateToPay()
    }
    /// Whoever is there already gets it at the counter. What waits to be paid is called off, but only once Square has said that it isn't.
    /// With a table held it runs out by itself, because calling off is for everything there is.
    private mutating func isTooLateToPay() { if case .paid = phase, let run, !run.isOff, [.asking, .unpaid].contains(run.pay?.state), !run.mayHaveSeat { callOff() } }
    /// A runner that answers everything but this is from before there was a signed yes, and takes no orders. So there won't be one, and nobody is left waiting.
    /// One that knew of a table knows what a yes to it is, so there nobody can tell what came of it.
    public mutating func nobodyTakesIt(_ trip: UUID? = nil) {
        if let trip, run?.id != trip { if let id = waits(trip) { on(id) { $0.nobodyTakesIt(trip) } }; return }
        guard let run, !run.isOff else { return }
        if run.isWanted, run.order == .none { self.run!.news?.order.state = .refused } else if run.seat != nil, run.booking == .none { self.run!.news?.booking?.state = .unsure }
    }
    /// Asked for before every yes was signed. What the runner was told then doesn't go in without another tap, so it's on offer again, or not to be had if they've left.
    mutating func askAnew() {
        guard let run, run.isWanted, run.yes == nil, !run.isOff, [.none, .waiting].contains(run.order) else { return }
        self.run!.news?.order.state = run.hasLeft ? .refused : .none; self.run!.isWanted = run.hasLeft
    }
    /// Another plan, or another order for the same one, so the one Back didn't bring back is history. If it may still go in, it still has to be called off.
    mutating func letGoOfFormer() { letGo(of: former); former = nil }
    /// Back puts a plan up again, but not its order: that was called off, and stays off. The runner is sent out afresh, under another number,
    /// because it does one order a trip and this one is over. So the same thing can be asked for again. Out on the walk there's nothing left to ask for.
    mutating func sendAgain(for o: Outing, isOut: Bool) -> Outing {
        guard let old = run, old.isOff, old.id == o.id else { return o }
        // Nothing was asked for, and it never heard that it was off. So nothing has happened.
        if !old.isAsked, !old.isDone { run!.isOff = false; return o }
        if old.isAsked { letGoOfFormer(); former = old }
        if isOut { run = nil; return o }
        var again = o; again.id = UUID()
        run = Run(again, most: rules.week, isPractice: isPractice)
        return again
    }

    /// What to say to the runner next. Nil when there's nothing to say, which is most of the time.
    public var toSay: RunnerAsk? {
        // An order from an earlier outing that still has to be called off comes first.
        if let loose { return .stop(loose) }
        // Every walk has errands of its own. Whatever's called off goes first, because somebody may be cooking. Then comes what there is to say for one of them, before asking how another stands, and in each case what's up comes first.
        let all = [says] + upcoming.map { $0.plan.flatMap { about($0.id)?.says } }, some = all.compactMap(\.self)
        return some.first { if case .stop = $0 { true } else { false } } ?? some.first { !$0.isJustAsking } ?? some.first
    }
    /// Whether something was asked for in what that's about: an order or a table is worth more tries than a line about wontons.
    public func isAsked(by ask: RunnerAsk) -> Bool {
        ask.about.flatMap { run(for: $0) }?.isAsked ?? (run?.isAsked == true)
    }
    /// The walk that waits which this trip was for.
    private func waits(_ trip: UUID) -> Outing.ID? { upcoming.first { $0.run?.id == trip || $0.former?.id == trip }?.plan?.id }
    /// The same for the one that's up, and for nothing else.
    private var says: RunnerAsk? {
        if let former, former.isToBeStopped { return .stop(former.id) }
        if let former, former.asksHowItsPaid, isWaitedFor { return .pay(former.id) }
        guard let run else { return nil }
        if run.isOff { return run.isToBeStopped ? .stop(run.id) : run.asksHowItsPaid && isWaitedFor ? .pay(run.id) : nil }
        // Somebody at the counter wants to know whether it's paid, too.
        if case .paid(let o) = phase, o.id == run.id, run.asksHowItsPaid { return .pay(run.id) }
        switch phase { case .offer, .going, .walking: break; default: return nil }
        guard let o = current, o.id == run.id else { return nil }
        let yes = run.isWanted ? run.yes : nil
        func go(_ yes: Yes?) -> RunnerAsk { .go(.init(o, yes: yes, sale: run.sale)) }
        // Nobody's answered yet, the runner was started again and has forgotten, or there's something to ask for now.
        guard let news = run.news, news.state != .none, !(yes != nil && run.order == .none && news.state == .back) else { return go(yes) }
        if let seat = run.seat, run.booking == .none, news.state == .back { return go(seat) }
        // The plan has moved, so it goes by another time too. A yes it has already changes nothing for being said again.
        if case .going = phase, let heard = run.heardLeave, heard != o.leave { return go(yes) }
        // They changed how much it may spend while something's waiting to go in.
        if run.order == .waiting, yes != nil, let told = run.told, told != rules.week { return go(yes) }
        if case .walking = phase, run.order == .waiting || run.seat != nil && run.isOut != true { return .off(run.id) }
        if run.asksHowItsPaid { return .pay(run.id) }
        return news.state == .out ? .news(run.id) : nil
    }

    /// What the runner answered. It can only talk about where it was sent, and a line on the sign has to rest on the words it quotes.
    public mutating func hear(_ told: RunnerNews, to ask: RunnerAsk, now: Date, calendar: Calendar) {
        // For one of those that wait it's that one that hears it.
        if let id = waits(told.trip) { on(id) { $0.hear(told, to: ask, now: now, calendar: calendar) }; return }
        guard [run?.id, former?.id, loose].contains(told.trip) else { return }
        // They've picked something else from the menu meanwhile, and this is still about the one before. So it's asked again.
        if told.trip == run?.id, let sale = run?.sale, run?.isAsked == false, !told.order.items.allSatisfy({ $0 == sale.dish }) { return }
        for var errand in told.errands where !errands.contains(where: { $0.id == errand.id }) { if told.trip == run?.id, errand.isAlone { errand.upTo = run?.alone }; errands.append(errand) }
        if errands.count > 200 { errands.removeFirst(errands.count - 200) }
        let stopped = if case .stop = ask { true } else { false }
        if told.trip == loose { if stopped { loose = alsoLoose.isEmpty ? nil : alsoLoose.removeFirst() }; return }
        if told.trip == former?.id {
            if stopped { former!.isStopped() }
            if !stopped || told.state != .none { former!.hear(told, stopped: stopped); count(former, now: now) }
            return
        }
        if let o = current, o.id == told.trip {
            learn(told.tips.filter { t in t.source == .theirs && t.until <= now + 31 * 86400 && t.quote.map { Backed.objection(line: t.line, thing: t.thing, quote: $0, when: t.when ?? "", in: "\($0)\n\(t.when ?? "")", about: o.spot.name) == nil } ?? false }, about: o.id)
        }
        if stopped {
            run!.isStopped()
            // They came back while it was being told, so it has to go again.
            if !run!.isOff { run!.isOff = true; sendAgain(); return }
        }
        // A runner that was started again knows nothing about this trip, so what was known before still stands.
        if stopped, told.state == .none { return }
        run!.hear(told, stopped: stopped); count(run, now: now)
        if case .off = ask, told.state != .none { run!.isOut = true }
        if case .go(let trip) = ask { run!.heardLeave = trip.leave; if let week = trip.week { run!.told = week } }
        // Asked for an order and got no answer about one. That's a no, or this would ask forever.
        if case .go(let trip) = ask, !trip.items.isEmpty, told.state == .back, told.order.state == .none { run!.news!.order.state = .refused }
        if case .go(let trip) = ask, trip.items.isEmpty, trip.yes != nil, told.state == .back, run!.seat != nil, run!.booking == .none { run!.news!.booking = .init(state: .refused, times: told.booking?.times) }
        asksAfterAll(); keepToTheTable(now: now, calendar)
    }
    /// A table or a spot that's held is for its own time, so the plan goes by that from then on: they leave so that they're there for it. Only the word of whoever holds it counts, and nobody who's on their way is told to have left later.
    mutating func keepToTheTable(now: Date, _ calendar: Calendar) {
        guard let o = plan, let run, run.id == o.id, !run.isOff, run.booking == .booked, let starts = run.starts else { return }
        leaves(at: starts - Double(o.minutes) * 60, despite: run.despite, now: now, calendar)
    }
    /// The plan is for another time from here on, because somebody there expects them then.
    mutating func leaves(at leave: Date, despite: [Sky.Reason]? = nil, now: Date, _ calendar: Calendar) {
        guard let o = plan, leave != o.leave else { return }
        let new = o.moved(to: leave, calendar)
        if case .going = phase { phase = .going(new) } else { storm?.plan = new }
        guard let run, run.id == o.id, !run.isOff else { return }
        self.run!.heardLeave = run.heardLeave ?? o.leave
        if let despite { setAside(despite, for: leave, now: now, calendar) }
        guard run.isWanted, [.none, .waiting].contains(run.order), run.yes?.reaches(leave) == false else { return }
        self.run!.isWanted = false; self.run!.isLapsed = true
    }
    /// Lets the runner know it's not needed any more.
    mutating func callOff() { if run != nil { run!.isOff = true } }
}
