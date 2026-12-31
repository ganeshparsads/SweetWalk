import Foundation

// A yes given in advance: the helper may order without asking each time, up to so much an order, for thirty days. It's off until somebody turns it on, and that takes an account, a week's spending and a yes of its own.
// It isn't a yes to any order. What stood on a walk's card when they said they'd go is what goes in, once they've set off, and for that this phone signs an exact yes like any other, which says which one in advance it's from (`Yes`).
// `shared/permit.json` has examples of both texts, and the server's end is server/permit.mjs. Swytchcode has rules of its own for every order under one (r9-permit-…), so nothing hangs on this file alone.

/// The one that's on, as our server has it.
public struct Permit: Codable, Hashable, Sendable {
    public var id: UUID
    /// The most for one order, in cents.
    public var each: Int
    public var until: Date
    /// The amounts there are, and how long one is good for.
    public static let amounts = Array(stride(from: 500, through: Rules.order, by: 100)), usual = 1500, lasts: TimeInterval = 30 * 86400
}

/// What's said about it, signed with the key every yes is signed with. It has no trip, no shop and no price in it, so nobody can take it for a yes to an order.
public struct PermitAsk: Codable, Equatable, Sendable {
    /// Exactly the text that was signed, written the one way a yes is. Then the public half of the key, and the signature.
    public var say, key, sig: String
    private struct Said: Codable {
        var at: Date, each: Int? = nil, off: UUID? = nil, to = "advance", until: Date? = nil, v = 1, yes: UUID? = nil
        func text() throws -> String { try String(decoding: RunnerJSON.encoder.encode(self), as: UTF8.self) }
        /// One or the other, and nothing in between.
        var isWhole: Bool {
            guard to == "advance", v == 1 else { return false }
            if off != nil { return each == nil && until == nil && yes == nil }
            guard yes != nil, let each, let until else { return false }
            return Permit.amounts.contains(each) && until > at && until.timeIntervalSince(at) <= Permit.lasts
        }
    }
    private init(_ said: Said, with pen: any Pen) throws { say = try said.text(); key = pen.key.base64url; sig = try pen.sign(Data(say.utf8)).base64url }
    static func on(_ new: Permit, with pen: any Pen, now: Date) throws -> PermitAsk { try PermitAsk(Said(at: now, each: new.each, until: new.until, yes: new.id), with: pen) }
    static func off(_ id: UUID, with pen: any Pen, now: Date) throws -> PermitAsk { try PermitAsk(Said(at: now, off: id), with: pen) }
    /// Read from the very text that was signed. Nil if that isn't written the one way there is.
    private var said: Said? { (try? RunnerJSON.decoder.decode(Said.self, from: Data(say.utf8))).flatMap { said in said.isWhole && (try? said.text()) == say ? said : nil } }
    /// What it turns on. Nil for the word that turns one off, and for nonsense.
    public var turnsOn: Permit? { said.flatMap { said in said.yes.map { Permit(id: $0, each: said.each!, until: said.until!) } } }
    public var turnsOff: UUID? { said?.off }
}

/// What's on at our server after that, or nothing.
public struct PermitSays: Codable, Equatable, Sendable {
    public var on: Permit?
    public init(on: Permit?) { self.on = on }
    private enum Keys: CodingKey { case on }
    private enum Its: CodingKey { case yes, each, until }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        // An answer without a word about it isn't one.
        guard c.contains(.on) else { throw DecodingError.dataCorruptedError(forKey: .on, in: c, debugDescription: "Nothing about it") }
        guard try !c.decodeNil(forKey: .on) else { on = nil; return }
        let its = try c.nestedContainer(keyedBy: Its.self, forKey: .on)
        on = try Permit(id: its.decode(UUID.self, forKey: .yes), each: its.decode(Int.self, forKey: .each), until: its.decode(Date.self, forKey: .until))
    }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self); guard let on else { return try c.encodeNil(forKey: .on) }
        var its = c.nestedContainer(keyedBy: Its.self, forKey: .on); try its.encode(on.id, forKey: .yes); try its.encode(on.each, forKey: .each); try its.encode(on.until, forKey: .until)
    }
}

/// What this phone keeps of it. The word that turns one off is signed in the same moment as the one that turns it on. So it can still be said once there's no key left to sign with, and nothing has to be asked for that.
struct Advance: Codable, Equatable, Sendable {
    struct One: Codable, Equatable, Sendable { var permit: Permit, off: PermitAsk }
    /// The key it was signed with, by the number of its purse.
    var purse: UUID
    var on: One?
    /// Their yes is on its way, and until our server has said so it isn't on.
    var asked: One?
    /// It's off here, and our server hasn't heard that yet.
    var owed: [One] = []
}

/// What stood on a walk's card as they said they'd go: this, there, at that price. Nothing else is ever ordered without asking.
public struct Stood: Codable, Hashable, Sendable {
    public var shop: String, items: [String], cents: Int
    /// They'd rather be asked this time, or it couldn't be ordered that way. Then it takes a tap, like any other order.
    var asks: Bool?
}

extension Stall {
    /// The one that counts now. It's gone with the account, with the key it was signed with, once a week's spending is nothing, and after its thirty days.
    public func permit(now: Date) -> Permit? { mayLetItOrder && advance?.purse == purse?.number ? advance?.on.flatMap { $0.permit.until > now ? $0.permit : nil } : nil }
    /// The last one ran out by itself, then.
    public func ranOut(now: Date) -> Date? { advance?.on.flatMap { $0.permit.until <= now ? $0.permit.until : nil } }

    /// Their yes to that, signed. It isn't on before our server has said so. Whatever was on until then isn't any more, whether this gets through or not.
    public mutating func letItOrder(upTo each: Int, pens: any Pens, now: Date) throws -> PermitAsk? {
        guard mayLetItOrder, Permit.amounts.contains(each) else { return nil }
        let now = Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.down)), pen = try pen(from: pens, now: now), new = Permit(id: UUID(), each: each, until: now + Permit.lasts)
        let ask = try PermitAsk.on(new, with: pen, now: now), one = try Advance.One(permit: new, off: .off(new.id, with: pen, now: now))
        takesBackTheYes(); advance = Advance(purse: pen.number, asked: one, owed: advance?.owed ?? []); return ask
    }
    /// What our server said to that, or nil when nobody did. It's on when it's exactly what they signed. If it isn't, nobody knows whether it got there, so the next thing said is that it's off.
    public mutating func hears(_ said: PermitSays?, to ask: PermitAsk) {
        if let id = ask.turnsOff { if said != nil { advance?.owed.removeAll { $0.permit.id == id } } }
        else if let one = advance?.asked, one.permit.id == ask.turnsOn?.id {
            advance!.asked = nil; if said?.on == one.permit { advance!.on = one; advance!.owed = [] } else { advance!.owed.append(one) }
        }
        if advance?.on == nil, advance?.asked == nil, advance?.owed.isEmpty == true { advance = nil }
    }
    /// It's off, from here on. What was to go in under it and hasn't yet is called off with it.
    public mutating func takesBackTheYes() {
        guard let was = advance else { return }
        advance!.owed += [was.on, was.asked].compactMap(\.self); advance!.on = nil; advance!.asked = nil
        func stops(_ run: Run?) -> Run? { guard var run, run.alone != nil, !run.isOff, [.none, .waiting].contains(run.order) else { return run }; if run.mayHaveSeat { run.letGo() } else { run.isOff = true }; return run }
        run = stops(run); for i in upcoming.indices { waiting![i].run = stops(waiting![i].run) }
    }
    /// It doesn't outlive what it hangs on: the account, and an amount for the week.
    mutating func endsInAdvance() { if advance?.on != nil || advance?.asked != nil, !mayLetItOrder || advance?.purse != purse?.number { takesBackTheYes() } }
    /// The word that one is off, for as long as our server hasn't heard it. One that has run out needs none. If the app was closed while their yes was on its way, nobody knows what came of it, so that one is off as well.
    public mutating func saysItsOff(now: Date) -> PermitAsk? {
        if let one = advance?.asked { advance!.owed.append(one); advance!.asked = nil }
        advance?.owed.removeAll { $0.permit.until <= now }
        if advance?.on == nil, advance?.owed.isEmpty == true { advance = nil }
        return advance?.owed.first?.off
    }

    // MARK: What it orders

    /// What's on offer for that walk at a price somebody has said: what the helper has just been told there, or before that what's on the restaurant's own menu at Square.
    private func priced(_ o: Outing) -> Stood? {
        let run = run(for: o.id)
        if let run, let order = run.news?.order, run.news?.state == .back { return run.hasPrice ? run.shop(o).map { Stood(shop: $0, items: order.items, cents: order.cents) } : nil }
        guard isPractice != true, let sale = run?.sale ?? o.sale, let cents = o.dish?.cents else { return nil }
        return Stood(shop: sale.shop, items: [sale.dish], cents: cents)
    }
    /// The week has room for it, and it isn't past the sum that somebody has to look at first.
    private func hasRoom(for it: Stood, on o: Outing) -> Bool {
        let week = isPractice == true ? it.cents : week(with: .init(state: .none, items: it.items, cents: it.cents), on: o)
        return week <= min(rules.week, Rules.toldPast)
    }
    /// Something to take along, for whoever goes alone, in weather it may order in, and nobody has ordered it there themselves. With somebody else along they sit down to eat, so that's asked.
    private func isForOne(_ o: Outing) -> Bool { o.want.kind == .food && o.friend == nil && o.outlook?.mayOrder == true && o.told?.contains { $0.page.to == .order } != true }
    /// What the helper orders by itself if they go for this one. It stands on the card, and what didn't stand there is asked about.
    public func byItself(on o: Outing, now: Date) -> Stood? {
        guard let permit = permit(now: now), isForOne(o), let it = priced(o), 1...permit.each ~= it.cents, hasRoom(for: it, on: o) else { return nil }
        return it
    }
    /// The order that goes in without another tap: exactly what stood on the card, at the same shop and for no more. Everything else is a question, as it always was: another thing, a higher price, the first time something was called off here, a shop that's shut.
    func alone(now: Date, _ calendar: Calendar) -> Deal? {
        guard let o = current, let stood = o.stood, stood.asks != true, let permit = permit(now: now), isForOne(o), let run, run.id == o.id, run.hasPrice, !run.isAsked, run.isLapsed != true, former == nil, mayOrderAhead,
              let deal, deal.told == nil, deal.shop == stood.shop, deal.items == stood.items, deal.cents <= min(stood.cents, permit.each), hasRoom(for: Stood(shop: deal.shop, items: deal.items, cents: deal.cents), on: o),
              !isShut(o, leaving: isOnTheWay ? nil : now, now: now, calendar) else { return nil }
        return deal
    }
    private var isOnTheWay: Bool { if case .walking = phase { true } else { false } }
    /// Whether there's still time for something to be made before they're there.
    func isEarlyEnough(_ now: Date) -> Bool { if case .walking(let o, let since) = phase { now < since + Double(o.minutes) * 60 - Self.nearly } else { true } }
    /// They've set off, so what stood on the card goes in. It's signed for exactly that, and says which yes in advance it's from. True when there's something to send.
    @discardableResult public mutating func ordersByItself(pens: any Pens, now: Date, calendar: Calendar) -> Bool {
        guard isOnTheWay, isEarlyEnough(now), let deal = alone(now: now, calendar), let permit = permit(now: now) else { return false }
        guard let pen = try? pen(from: pens, now: now), pen.number == advance?.purse, let yes = try? Yes(to: deal, under: permit.id, with: pen, now: now) else { asksThisTime(); return false }
        run!.goes(with: yes); run!.alone = permit.each; run!.hasLeft = true; return true
    }
    /// "Ask me this time": it takes a tap again, on this walk and only on this one.
    public mutating func asksThisTime() { if var o = current, o.stood != nil { o.stood!.asks = true; phase = phase.with(o) } }
    /// It wasn't let, because the yes in advance doesn't count any more or isn't one to this. So nothing was ordered, and the same thing is on offer the way it always was.
    mutating func asksAfterAll() {
        guard let run, run.alone != nil, !run.isOff, run.order == .refused, let rule = run.stoppedBy, rule.hasPrefix("r9-") else { return }
        self.run!.isWanted = false; self.run!.yes = nil; self.run!.alone = nil; self.run!.news!.order.state = .none; asksThisTime()
        if rule == Permit.inForce { takesBackTheYes() }
    }
    /// "Call it off", on the walk. The walk goes on. With a table there it's between the two of them, because calling off is for everything there is.
    public var mayCallItOff: Bool { run.map { $0.id == current?.id && $0.alone != nil && $0.isWanted && !$0.isOff && !$0.mayHaveSeat && [.none, .waiting, .placed, .unpaid].contains($0.order) && ($0.sale == nil || $0.hasSeenPage != true) } == true && isOnTheWay }
    public mutating func callsItOff() { if mayCallItOff { callOff() } }
    /// What was on the card at the tap on "Let's go". The place and the weather were asked once more after that, and a price that only came in then didn't stand there.
    public mutating func stoodThere(_ stood: Stood?) { if var o = current, o.stood != nil { o.stood = stood; phase = phase.with(o) } }
    /// Somebody has to ask for the page to pay on, or whether it's paid, so that it can be told, also when nobody has the app open.
    public var waitsForItsPage: Bool { run.map { $0.alone != nil && $0.isAnnounced != true && ($0.pay == nil || $0.pay?.state == .asking) } == true }
    /// Once there's an order nobody has tapped for, or a page to pay on, that's news. It's told once.
    public mutating func toldOnce(now: Date) -> Run? {
        guard let run, run.alone != nil, run.isAnnounced != true, !run.isOff, run.order == .placed && (run.isAtSquare != true || run.pay != nil) || run.checkout(now: now) != nil else { return nil }
        self.run!.isAnnounced = true; return run
    }
}
extension Permit {
    /// The rule that says it doesn't count any more.
    static let inForce = "r9-permit-in-force"
}

// MARK: - In words

extension Words {
    /// What the board says before anybody lets it: which orders, how much, when, who pays, and how it ends. Up to how much an order stands over it and on the button.
    public func lettingItOrder(upTo each: Int, week: Int) -> [LastLook.Row] {
        if isPractice { return [.init(name: say("It orders when you set off"), text: say("Without asking first")), .init(name: say("It still asks if something changes"), text: say("When it costs more than \(budget(each)) by then")),
                                .init(name: say("Nobody is charged"), text: say("It's paid with Square's test card")), .init(name: say("You can call it off on the walk"), text: say("It ends with practice"))] }
        return [.init(name: say("It orders when you set off"), text: say("What was there when you said you'd go. One order a walk, \(budget(min(week, Rules.toldPast))) in seven days at most.")),
                .init(name: say("It still asks if something changes"), text: say("A new price, another item, rain, a friend")),
                .init(name: say("You pay the way you do now"), text: say("At the counter, or on their Square page")),
                .init(name: say("You can stop it any time"), text: say("It turns itself off after 30 days"))]
    }
    public func letIt(upTo each: Int) -> String { say("Yes, up to \(budget(each)) an order") }
    /// Under the switch. Nil where there's nothing to say beside what it's called.
    public func lets(_ s: Stall, now: Date) -> String? {
        s.permit(now: now).map { say("Up to \(budget($0.each)) an order, until \(date($0.until)).") } ?? s.ranOut(now: now).map { say("It was on until \(date($0)).") }
    }
    /// Goes wherever a week's limit is shown for whoever's phone it is.
    public func asks(_ s: Stall, now: Date) -> String { s.permit(now: now).map { say("It orders by itself up to \(budget($0.each)), and asks before anything else.") } ?? asksFirst }
    public var itDidntTurnOn: String { say("Your helper didn't answer, so it's still off. Try again in a moment.") }
    /// On the card of a walk, before they say that they'll go.
    public func byItself(_ it: Stood, on o: Outing) -> String {
        let thing = "\(list(it.items)), \(price(it.cents))"
        return o.sale == nil ? say("Ordered when you leave: \(thing)") : say("Cart ready when you leave: \(thing)")
    }
    /// "by itself, up to $15"
    func limit(_ each: Int) -> String { say("by itself, up to \(budget(each))") }
    /// At the shop for test money nobody has to pay for what nobody tapped for.
    func byCard(_ run: Run) -> String? { run.pay?.test == true ? say("Paid with Square's test card.") : nil }
    /// Beside the way to pay for something nobody tapped for. It isn't ordered before that's done.
    func gotReady(_ each: Int) -> String { say("Your helper got this ready by itself, up to \(budget(each)).") }
    /// When the app isn't in front: what it ordered, where, for how much, when it's ready, and that nobody tapped for it. At a real restaurant it's a cart, and nobody says that anything was ordered.
    public func ordered(_ run: Run) -> Note {
        let order = run.news?.order ?? .init(state: .none), thing = "\(thing(order))."
        guard order.state == .placed else { return Note(title: run.sale == nil ? say("Pay for it at Square") : say("Your cart at \(run.place) is ready"), body: [thing, stands(.unpaid, run), run.alone.map(gotReady)].compactMap(\.self).joined(separator: " ")) }
        return Note(title: say("Ordered at \(run.place)"), body: [thing, order.ready.map { say("Ready \(at($0)).") }, byCard(run), run.alone.map { say("Your helper ordered it by itself, up to \(budget($0)).") }].compactMap(\.self).joined(separator: " "))
    }
}
