import Foundation

// Somebody can have a place phoned, so what they'd like is ready when they get there. An AI makes the call and says so, and they pay at the counter.
// What starts one is a yes to exactly that call, signed on this phone, and it's never a yes to an order. Our server makes the call (server/calls.mjs), and only that knows which number rings.

/// One call, the way it stands on the board, and the way it's signed.
public struct Call: Hashable, Sendable {
    /// Who can be phoned at all. For now that's the made-up shop, and what rings is our own phone. A real place has no name here, so nothing in this app can ask for one to be called.
    /// Our server and Swytchcode's rules each have a list of their own, and it takes all three to add a place.
    public enum Callee: String, CaseIterable, Sendable { case luckyFold = "luckyfold.example" }
    public let trip: UUID, callee: Callee, number: Number, items: [String], starts: Date, name: String
    /// The most it may cost, in cents, with tax.
    public let most: Int
    /// What their week comes to with that, once it's past the sum they have to be told about. An order's yes has the same.
    public let told: Int?

    /// How long a yes to one is good for, how far ahead somebody may say they'll be there, and the most an order may cost. `shared/call.json` and the rules have the same.
    static let good: TimeInterval = 600, ahead: TimeInterval = 3 * 3600, cap = 2500
    /// Nil unless it's one our server would take: a place that can be phoned, something to order, an amount, a first name, and a time in the next hours.
    public init?(trip: UUID, shop: String, number: Number, items: [String], most: Int, starts: Date, name: String, now: Date, told: Int? = nil) {
        guard let callee = Callee(rawValue: shop), 1...20 ~= items.count, items.allSatisfy(Self.isPlain), 1...Self.cap ~= most, Self.isName(name), 0...Self.ahead ~= starts.timeIntervalSince(now), told.map({ 1...100_000 ~= $0 }) ?? true else { return nil }
        self.trip = trip; self.callee = callee; self.number = number; self.items = items; self.most = most; self.starts = Date(timeIntervalSince1970: starts.timeIntervalSince1970.rounded(.down)); self.name = name; self.told = told
    }
    private static func isPlain(_ item: String) -> Bool { item.contains { !$0.isWhitespace } && item.utf16.count <= 60 && !item.unicodeScalars.contains { $0.properties.generalCategory == .control } }

    /// The first name out of what somebody typed, or nil. It's said aloud to a stranger and read by a model, so it's one word of letters, and there's no room in it for a sentence.
    public static func first(_ typed: String?) -> String? { typed?.split(whereSeparator: \.isWhitespace).first.map { String($0).precomposedStringWithCanonicalMapping }.flatMap { isName($0) ? $0 : nil } }
    static func isName(_ name: String) -> Bool {
        let all = Array(name.unicodeScalars); guard let first = all.first, all.count <= 20, isLetter(first) else { return false }
        return all.dropFirst().allSatisfy { isLetter($0) || [.nonspacingMark, .spacingMark, .enclosingMark].contains($0.properties.generalCategory) || ["'", "\u{2019}", "-"].contains($0) }
    }
    private static func isLetter(_ c: Unicode.Scalar) -> Bool { [.uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter].contains(c.properties.generalCategory) }

    /// The week a call counts in, together with their orders: what they let the helper spend in seven days, and what has gone out of that on all of their devices, which only our server knows.
    public struct Week: Hashable, Sendable {
        public var limit, used: Int
        public init(limit: Int, used: Int) { self.limit = limit; self.used = used }
        public var left: Int { Swift.max(0, limit - used) }
        /// What it comes to with that much more, where they have to be told.
        public func told(with cents: Int) -> Int? { used + cents > Rules.toldPast ? used + cents : nil }
    }
    /// What they can pick for the most it may cost, in cents.
    public struct Most: Equatable, Sendable {
        /// Where it starts. It has room for tax over the price on the menu, which is all anybody knows before the call.
        public let usual: Int
        /// Whole dollars, from the price up to what there's room for. Nil where that leaves nothing to pick.
        public let all: ClosedRange<Int>?
        public func within(_ picked: Int?) -> Int { all.flatMap { all in picked.map { min(max($0, all.lowerBound), all.upperBound) } } ?? usual }
        /// "15", "$15" or "15 dollars", and never more than there is.
        public func dollars(in typed: String) -> Int? { typed.split { !$0.isNumber }.first.map { within(min(Int($0) ?? 1000, 1000) * 100) } }
    }
    /// None of it is more than their week has left, and where not even the price on the menu fits it's nil.
    public static func most(for cents: Int, left: Int = .max) -> Most? {
        let room = Swift.min(cap, left); guard cents >= 1, cents <= room else { return nil }
        let some = (cents * 5 / 4 + 99) / 100 * 100, least = (cents + 99) / 100 * 100, last = room / 100 * 100
        return least < last ? Most(usual: Swift.min(some, last), all: least...last) : Most(usual: Swift.min(some, room), all: nil)
    }
}

extension Yes {
    /// What a yes to a call is made of. It's written the one way there is, as every yes is.
    private struct Calls: Codable {
        var at: Date, cents: Int, items: [String], name, number, shop: String, starts: Date, to: String, told: Int?, trip: UUID, v: Int, yes: UUID
        func text() throws -> String { try String(decoding: RunnerJSON.encoder.encode(self), as: UTF8.self) }
    }
    /// All that anybody is ever phoned for: food and drink, ordered ahead for pickup. There's no other kind of yes to a call.
    private static let pickup = "pickup"
    static func text(_ call: Call, now: Date, id: UUID) throws -> String {
        try Calls(at: now, cents: call.most, items: call.items, name: call.name, number: call.number.dialed, shop: call.callee.rawValue, starts: call.starts, to: pickup, told: call.told, trip: call.trip, v: 1, yes: id).text()
    }
    /// A yes to have them phoned: that number, for those things, for that name, at no more than that.
    public init(toCall call: Call, with pen: any Pen, now: Date, id: UUID = UUID()) throws {
        say = try Self.text(call, now: now, id: id); key = pen.key.base64url; sig = try pen.sign(Data(say.utf8)).base64url
    }
    /// The call it was given to, read from the very text that was signed. Nil for every other yes.
    public var call: Call? {
        guard let said = try? RunnerJSON.decoder.decode(Calls.self, from: Data(say.utf8)), (try? said.text()) == say, said.v == 1, said.to == Self.pickup, said.number.hasPrefix("+1"), said.number.utf8.count == 12 else { return nil }
        let digits = said.number.dropFirst(2), parts = [digits.prefix(3), digits.dropFirst(3).prefix(3), digits.suffix(4)].map(String.init)
        return Number(parts).flatMap { Call(trip: said.trip, shop: said.shop, number: $0, items: said.items, most: said.cents, starts: said.starts, name: said.name, now: said.at, told: said.told) }
    }
}

/// What the app says to our server about a call: whether there could be one there, that this is a yes to one, or how the one on that trip stands.
public struct CallAsk: Codable, Equatable, Sendable {
    public var trip: UUID, place: RunnerAsk.Trip.Place?
    /// Whose it is: the number of the purse their yeses come from.
    public var purse: UUID?
    /// The most the helper may spend for them in seven days. It goes along with a yes.
    public var week: Int?
    public var yes: Yes?
    public init(trip: UUID, place: RunnerAsk.Trip.Place? = nil, purse: UUID? = nil, week: Int? = nil, yes: Yes? = nil) { self.trip = trip; self.place = place; self.purse = purse; self.week = week; self.yes = yes }
}

extension PlaceCard.Call {
    /// The number a place has on its own website, for the staged boards. Everywhere else it comes from our server.
    public init(site number: Number) { self.init(by: .site, number: number) }
}

extension Spot {
    /// All that's said about a place when it's to be phoned.
    public var toCall: RunnerAsk.Trip.Place { .init(name: name, site: site, area: at.area) }
}

/// What our server says about a call. It's read field by field, and nothing in it is ever more than something to show.
public struct CallNews: Equatable, Sendable, Decodable {
    /// `none` is that there's no call on that trip, `no` that a rule or our server said no to it, `over` that somebody hung up and nobody has reported yet, and `off` that it was them.
    public enum State: String, Decodable, Sendable { case none, no, calling, talking, over, ordered, refused, nobody, unsure, off, failed }
    /// Something that was said on the phone.
    public struct Line: Hashable, Sendable {
        /// The AI said it, and not somebody at the place.
        public var isOurs: Bool, said: String
        public init(isOurs: Bool, said: String) { self.isOurs = isOurs; self.said = said }
        static let most = 40, longest = 300
    }
    public var trip: UUID, state: State
    /// Which rule said no.
    public var rule: String?
    /// What they said it comes to, and when it's ready.
    public var cents: Int?, ready: Date?
    public var words: [Line] = []
    /// The place's own number, when it can be phoned right now, and what their week has come to by then.
    public var call: PlaceCard.Call?, used: Int?
    public init(trip: UUID, state: State, rule: String? = nil, cents: Int? = nil, ready: Date? = nil, words: [Line] = [], call: PlaceCard.Call? = nil, used: Int? = nil) { self.trip = trip; self.state = state; self.rule = rule; self.cents = cents; self.ready = ready; self.words = words; self.call = call; self.used = used }

    private enum Keys: String, CodingKey { case trip, state, rule, cents, ready, words, call, used }
    private struct Heard: Decodable { var who, said: String }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        trip = try c.decode(UUID.self, forKey: .trip); state = try c.decode(State.self, forKey: .state); rule = try? c.decodeIfPresent(String.self, forKey: .rule)
        cents = (try? c.decodeIfPresent(Int.self, forKey: .cents)).flatMap { 1...Call.cap ~= $0 ? $0 : nil }; ready = try? c.decodeIfPresent(Date.self, forKey: .ready)
        // An order without a total or a time isn't one.
        if state == .ordered, cents == nil || ready == nil { state = .unsure }
        words = ((try? c.decodeIfPresent([Heard].self, forKey: .words)) ?? []).prefix(Line.most).compactMap { heard in
            let said = heard.said.onOneLine; return said.isEmpty || !["us", "them"].contains(heard.who) ? nil : Line(isOurs: heard.who == "us", said: said.count > Line.longest ? said.prefix(Line.longest) + "\u{2026}" : said)
        }
        // A number without what their week has come to is nothing to go by.
        used = (try? c.decodeIfPresent(Int.self, forKey: .used)).flatMap { 0...100_000 ~= $0 ? $0 : nil }
        call = state == .none && used != nil ? try? c.decodeIfPresent(PlaceCard.Call.self, forKey: .call) : nil; if call == nil { used = nil }
    }
}

/// A call from the yes to how it ended. It only goes forward: once it's known what came of it, nothing that comes in later changes that.
public struct Phoning: Equatable, Sendable {
    public enum Stage: Equatable, Sendable {
        case calling, talking, ended, ordered(cents: Int, ready: Date), refused, nobody, unsure, off, failed, no(rule: String?)
        /// It's still going on, or nobody has heard yet how it went.
        public var isOn: Bool { step < 3 }
        fileprivate var step: Int { switch self { case .calling: 0; case .talking: 1; case .ended: 2; default: 3 } }
    }
    public let call: Call, yes: Yes, began: Date
    /// Where they can be phoned by hand.
    public let number: PlaceCard.Call
    public private(set) var stage = Stage.calling
    public private(set) var words: [CallNews.Line] = []
    /// They've hung up. That's told to our server until it has heard it.
    public private(set) var isHungUp = false
    /// Our server knows of this one. Until then the same yes goes along each time, and it counts once.
    private var isKnown = false
    /// Nobody waits longer than this for a word about it. The call itself is three minutes at most.
    static let longest: TimeInterval = 600

    /// Signs the yes. Nil where the pen won't write.
    public init?(_ call: Call, at number: PlaceCard.Call, with pen: any Pen, now: Date) {
        guard number.number == call.number, let yes = try? Yes(toCall: call, with: pen, now: now) else { return nil }
        self.call = call; self.number = number; self.yes = yes; began = now
    }
    /// The number to phone them at by hand, as on "Ask them".
    public var page: Page? { Page(number, for: .order, canText: false) }
    public var isOrdered: Bool { if case .ordered = stage { true } else { false } }

    /// What to say to our server next.
    public func ask(_ place: RunnerAsk.Trip.Place, purse: UUID, week: Int, now: Date) -> RunnerAsk {
        // Once it has ended, all that's left to ask is how it went.
        if isHungUp, stage != .ended { return .hang(call.trip) }
        return isKnown || now.timeIntervalSince(began) >= Call.good ? .call(CallAsk(trip: call.trip)) : .call(CallAsk(trip: call.trip, place: place, purse: purse, week: week, yes: yes))
    }
    /// What it answered, or nil if it didn't.
    public mutating func hear(_ news: CallNews?, now: Date) {
        guard stage.isOn else { if let news, news.trip == call.trip, words.isEmpty { words = news.words }; return }
        guard let news, news.trip == call.trip else { if now.timeIntervalSince(began) >= Self.longest { stage = .unsure }; return }
        if news.state != .none, news.state != .no { isKnown = true }
        if !news.words.isEmpty { words = news.words }
        let next: Stage = switch news.state {
        case .calling: .calling
        case .talking: .talking
        case .over: .ended
        // Whatever our server says, more than they said yes to is never an order.
        case .ordered: if let cents = news.cents, let ready = news.ready, cents <= call.most { .ordered(cents: cents, ready: ready) } else { .unsure }
        case .refused: .refused
        case .nobody: .nobody
        case .unsure: .unsure
        case .off: .off
        case .failed: .failed
        case .no: isHungUp ? .off : .no(rule: news.rule)
        // It was never made. Hung up before anybody was called, that's what they wanted.
        case .none: isHungUp ? .off : isKnown ? .unsure : .failed
        }
        if next.step >= stage.step { stage = next } else if now.timeIntervalSince(began) >= Self.longest { stage = .unsure }
    }
    /// They hang up. Our server ends the call at once.
    public mutating func hangUp() { if stage.isOn { isHungUp = true } }
}

extension Stall {
    /// The pen of whoever is signed in and has the helper on, for a yes to a call. Nobody else can have a place phoned. It's the one that their account knows, and never a new one.
    public func penForACall(from pens: any Pens) -> (any Pen)? {
        guard signedIn != nil, rules.ordersAhead == true, let saved = purse?.pen, let pen = try? pens.pen(from: saved), pen.number == purse?.number else { return nil }
        return pen
    }
    /// What they go by, if it's a name that can be said on a call.
    public var callName: String? { Call.first(myName) ?? Call.first(firstName) }
    /// Puts the call on the list of what the helper did, and once it's over how that went. Only practice has any, and nobody saves that.
    public mutating func phoned(_ it: Phoning) {
        guard isPractice == true else { return }
        let rule: String? = if case .no(let rule) = it.stage { rule } else { nil }, isNo = if case .no = it.stage { true } else { false }
        // One trip has a call or an order. So from here on nothing on this walk is ordered by itself, whatever they've let it do.
        asksThisTime()
        errands.removeAll { $0.did == Self.phones && $0.at == it.began }; errands.append(Errand(at: it.began, did: Self.phones, ok: !isNo, rule: rule, why: isNo ? "They weren't called" : nil))
    }
    static let phones = "Phone them to order ahead"
    /// What was ordered by phone counts toward the week, like every other order. Our server has the last word on that, and with this the next board here says the same. It's the one thing practice changes on a real day.
    public mutating func spent(on it: Phoning) {
        guard isPractice != true, purse != nil, case .ordered(let cents, _) = it.stage, !(purse!.spent ?? []).contains(where: { $0.trip == it.call.trip }) else { return }
        purse!.spent = (purse!.spent ?? []).filter { $0.at > it.began - Purse.lasts } + [.init(trip: it.call.trip, cents: cents, at: it.began)]
    }
}

// MARK: - What it says

extension Words {
    /// The one board there is before every call. All that's on it is in what they sign, or in what the voice is told.
    public struct CallThem: Equatable, Sendable {
        public var lines: [String], spoken, place, number: String, things: [LastLook.Row]
        /// When they'd be there. Nil where it's said along with the only thing there is.
        public var when: String?
        /// Who takes the money, and what it makes of their week.
        public var pays: String, notes: [String]
        /// Who calls, what they say first, and what they're told.
        public var calls: String
        /// Nil where their week has no room for it.
        public var button: String?
    }
    /// `most` is what they've picked, and nil where there's nothing to pick.
    public func callThem(_ deal: Deal, at place: String, number: Number, arrive: Date, week: Call.Week, most: Int?) -> CallThem {
        let isOne = isOne(arrive) && Tongue.current == .spanish; var things = things(deal.items, deal.cents), when: String? = isOne ? say("For one \(time(arrive))") : say("For \(time(arrive))")
        if things.count == 1 { things[0].name = isOne ? say("\(things[0].name), for one \(time(arrive))") : say("\(things[0].name), for \(time(arrive))"); when = nil }
        return CallThem(lines: two(say("CALL THEM")), spoken: practising(say("Call \(place) to order ahead")), place: place, number: number.text, things: things, when: when,
                        pays: say("You pay at the counter."), notes: ofTheWeek(week, most),
                        calls: ([say("An AI calls and says it's an AI. The call is written down."), say("Retell AI, which makes the call, gets your first name and the order.")] + rings(place)).joined(separator: " "),
                        button: most == nil ? nil : say("Call them"))
    }
    /// What it makes of their week, in the words that the last look before an order has for it.
    private func ofTheWeek(_ week: Call.Week, _ most: Int?) -> [String] {
        guard let most else { return [week.left == 0 ? say("Nothing is left of your \(budget(week.limit)) this week, so your helper can't order it.") : say("There's \(price(week.left)) left of your \(budget(week.limit)) this week, so your helper can't order it.")] }
        return [week.told(with: most).map { say("That makes \(price($0)) this week.") }, say("That leaves \(price(week.left - most)) of your \(budget(week.limit)) this week.")].compactMap(\.self)
    }
    /// Which phone it is that rings.
    private func rings(_ place: String) -> [String] { isPractice ? [say("\(place) is made up. Sweet Walk's own phone rings.")] : [] }
    /// They can't be phoned any more, so there's nothing to say yes to.
    public var noCall: Trouble { Trouble(lines: two(say("NO CALL")), spoken: practising(say("No call")), text: say("They can't be phoned right now."), note: nil) }
    /// The pen wouldn't write.
    public var unsignedCall: String { say("This \(device) couldn't sign your yes, so nobody was called.") }
    /// The way to it on the plan and on the walk. While there's a call it says how that's going.
    public func callRow(_ place: String, _ it: Phoning?) -> (name: String, detail: String) {
        guard let it else { return (say("Call to order ahead"), say("An AI makes the call for you")) }
        return (phoning(it, at: place).spoken, say("See the call"))
    }
    /// The same, for whoever can't see it.
    public func callButton(_ place: String, _ it: Phoning?) -> String {
        guard let it else { return say("Call \(place) to order ahead") }
        return "\(phoning(it, at: place).spoken). \(say("See the call"))"
    }
    /// What's being ordered, for whom, and for how much at most: "Dumplings for Sam, $12 at most."
    private func wish(_ call: Call) -> String { say("\(what(call.items)) for \(call.name), \(price(call.most)) at most.") }
    private func what(_ items: [String]) -> String { list(isPractice ? items.map { say(kept: $0) } : items).capitalizedFirst }

    /// How it's going, and then how it went.
    public func phoning(_ it: Phoning, at place: String) -> Trouble {
        let call = it.call, nothing = say("Nothing was ordered.")
        func board(_ sign: String, _ spoken: String, _ text: String, _ note: String?...) -> Trouble { let notes = note.compactMap(\.self); return Trouble(lines: halves(sign), spoken: practising(spoken), text: text, note: notes.isEmpty ? nil : notes.joined(separator: " ")) }
        if it.isHungUp, it.stage.isOn { return board(say("HANGING UP"), say("Hanging up"), say("Ending the call to \(place)."), nil) }
        return switch it.stage {
        case .calling: board(say("CALLING THEM"), say("Calling \(place)"), wish(call), say("The call takes 3 minutes at most."))
        case .talking: board(say("THEY PICKED UP"), say("They picked up"), wish(call), say("The call takes 3 minutes at most."))
        case .ended: board(say("CALL ENDED"), say("Call ended"), say("What came of it isn't here yet."), nil)
        case .ordered(let cents, let ready): board(say("IT'S ORDERED"), say("Ordered"), say("\(what(call.items)) for \(call.name), \(price(cents)). Ready \(at(ready))."), say("You pay there."), say("To call it off, phone them."), isPractice ? say("\(place) isn't real, so nothing was bought and nobody was charged.") : nil)
        case .refused: board(say("THEY COULDN'T"), say("They couldn't"), say("\(place) didn't take the order."), nothing)
        case .nobody: board(say("NOBODY PICKED UP"), say("Nobody picked up"), nothing, nil)
        case .unsure: board(say("NOT SURE"), say("Not sure"), say("We don't know if \(place) took the order. Call them yourself."), nil)
        case .off: board(say("YOU HUNG UP"), say("You hung up"), say("As far as we know, nothing was ordered."), nil)
        case .failed: board(say("NO CALL"), say("No call"), say("The call couldn't be made."), nothing)
        case .no(let rule): board(say("NO CALL"), say("No call"), rule.flatMap(Self.rule) ?? say("The call couldn't be made."), nothing)
        }
    }
    /// The same on the plan and on the walk, in one line. Once it's clear that nothing was ordered there's nothing to say about it.
    public func phoned(_ it: Phoning, at place: String) -> Line? {
        switch it.stage {
        case .ordered(let cents, let ready): Line(heading: say("Ordered by phone"), text: say("\(what(it.call.items)), \(price(cents)). Ready \(at(ready)). You pay there."))
        case .calling, .talking, .ended: Line(heading: phoning(it, at: place).spoken, text: wish(it.call))
        case .unsure: Line(heading: say("Not sure"), text: say("We don't know if \(place) took the order. Call them yourself."))
        default: nil
        }
    }
    /// For whoever has put the phone away.
    public func ring(_ it: Phoning, at place: String) -> Note? {
        guard !it.stage.isOn else { return nil }
        let said = phoning(it, at: place); return Note(title: said.spoken, body: said.text)
    }
    /// Whose words those are.
    public func who(_ line: CallNews.Line, at place: String) -> String { line.isOurs ? say("The AI") : place }
    /// How practice ended where something was ordered by phone. Nothing was bought that way either.
    public func practiceOver(_ s: Stall, silent: Bool = false, phoned it: Phoning?, at place: String) -> Trouble {
        var over = practiceOver(s, silent: silent)
        if let it, case .ordered(let cents, _) = it.stage, s.run?.isWanted != true { over.text = "\(say("\(place) took the order on the phone: \(what(it.call.items)), \(price(cents)).")) \(say("\(place) isn't real, so nothing was bought and nobody was charged."))" }
        return over
    }
}
