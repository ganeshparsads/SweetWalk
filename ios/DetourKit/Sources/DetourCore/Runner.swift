import Foundation

/// The runner goes ahead of you: it reads a place's own website, has your order ready and holds you a table. It works at Cloudflare or on your own computer,
/// and Swytchcode's rules decide everything it may do. These are the only things a phone and a runner ever say to each other.
/// `shared/runner.json`, `shared/note.json`, `shared/cards.json` and `shared/sellers.json` have an example of each, and both sides are tested against them.
public enum RunnerAsk: Equatable, Sendable {
    /// Somewhere to go. Together with a `Note`, which has no names in it, and the places in a `CardAsk`, this is all the runner ever learns about anyone.
    public struct Trip: Codable, Equatable, Sendable {
        public struct Place: Codable, Equatable, Sendable {
            public var name: String
            /// The website Apple's map lists for it.
            public var site: String?
            /// Rounded to about a kilometer.
            public var area: String
            /// What the helper knows it by, for one that takes orders through Square, and the one thing on the sign, by the name it has on their menu there.
            public var square, dish: String?
            public init(name: String, site: String?, area: String) { self.name = name; self.site = site; self.area = area }
        }
        public var trip: UUID
        public var want: String
        public var items: [String]
        public var place: Place
        public var leave: Date
        public var minutes: Int
        /// What a week's spending is counted under. Only an order has one.
        public var purse: UUID?
        /// The most its owner lets it spend in a week, in cents. Only an order has one.
        public var week: Int?
        /// What they said yes to, signed on this phone. Without one nothing is ever ordered or held.
        public var yes: Yes?
        /// Whether this app knows the page that an order at a real restaurant is paid on. It only says so where the card from the helper had the word for it, because one that's older than that word takes nothing it doesn't know. Always yes, or not a word.
        var carts: Bool?
        public init(trip: UUID, want: String, items: [String], place: Place, leave: Date, minutes: Int) {
            self.trip = trip; self.want = want; self.items = items; self.place = place; self.leave = leave; self.minutes = minutes
        }
    }
    case go(Trip)
    /// What's happened so far.
    case news(UUID)
    /// They've set off, so an order may go in.
    case off(UUID)
    /// Plans changed.
    case stop(UUID)
    /// How it stands with an order they pay for themselves, on Square's page. Nobody but Square can say that it's paid.
    case pay(UUID)
    /// What the runner may and may not do, in plain words.
    case rules
    /// Which kind of place to put first. The runner passes the note on to a large model, and nothing with it.
    case choose(Note)
    /// Which kinds of place somebody means by what they typed. The same large model gets the words and what they're for, and nothing else.
    case wish(Wish, Wish.For)
    /// Where practice takes place today, and what can be tried there.
    case practice
    /// Something written on the made-up shop's website, for a helper that believes every word. Or how far that is.
    case trick(Trick)
    /// What some places say about themselves, before any of them is suggested.
    case cards(CardAsk)
    /// Something about this device's own account. It goes to our server alone, and whoever reads strangers' pages for it never hears of it.
    case me(AccountAsk)
    /// What they did, for a coach that they've turned on. It's kept at our server, and the large model hears it without whose it is.
    case coach(CoachAsk)
    /// A yes given in advance, or the word that turns it off. Our server alone hears it, like what's said about the account.
    case permit(PermitAsk)
    /// Which ways to sign in there are, asked by a board that's about to show them.
    case ways
    /// Which restaurants around here take orders through Square.
    case sellers(SellerAsk)
    /// Having the place phoned, and how that stands. See `Call.swift`.
    case call(CallAsk)
    /// They've hung up on that trip's call.
    case hang(UUID)
}

extension RunnerAsk {
    /// It only wants to know how things stand.
    public var isJustAsking: Bool { switch self { case .news, .pay: true; case .call(let ask): ask.yes == nil; default: false } }
}

extension RunnerAsk.Trip {
    /// All that's said about an outing. Who you go with stays on the phone, and so does where you start.
    /// Nothing is listed to order until there's a yes to it, and then it's what the yes is to.
    public init(_ o: Outing, yes: Yes? = nil, sale: Sale? = nil) {
        self.init(trip: o.id, want: o.want.kind == .person ? "a visit" : o.want.after.words, items: yes?.deal?.items ?? [],
                  place: Place(name: o.spot.name, site: o.spot.site, area: o.spot.at.area), leave: o.leave, minutes: o.minutes)
        self.yes = yes; place.square = sale?.square; place.dish = sale?.dish; carts = sale?.carts
    }
}

extension RunnerAsk: Codable {
    private enum Keys: String, CodingKey { case v, `do`, trip, pays, carts, purse, week, yes, trick, says, wish, `for`, say, key, sig, token, code, place }
    struct Name: CodingKey { var stringValue: String; var intValue: Int? { nil }; init(stringValue: String) { self.stringValue = stringValue }; init?(intValue: Int) { nil } }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        func no(_ key: Keys, _ why: String) -> DecodingError { .dataCorruptedError(forKey: key, in: c, debugDescription: why) }
        guard try c.decode(Int.self, forKey: .v) == 1 else { throw no(.v, "Another version") }
        // Apps from before it could be paid at Square don't say it, and there's no other answer than yes.
        for key in [Keys.pays, .carts] where c.contains(key) { guard try c.decode(Bool.self, forKey: key) else { throw no(key, "Another version") } }
        /// These, and not a word more.
        func only(_ keys: [Keys]) throws {
            let more = try decoder.container(keyedBy: Name.self).allKeys.map(\.stringValue).filter { !([.v, .do] + keys).map(\.rawValue).contains($0) }
            guard more.isEmpty else { throw no(.do, "Too few or too many") }
        }
        /// Which trip, and not a word more.
        func trip(_ also: Keys...) throws -> UUID { try only([.trip] + also); return try c.decode(UUID.self, forKey: .trip) }
        switch try c.decode(String.self, forKey: .do) {
        case "go":
            let trip = try Trip(from: decoder), place = trip.place
            guard place.square.map(Seller.isWord) ?? (place.dish == nil) else { throw no(.do, "Too few or too many") }
            self = .go(trip)
        case "news": self = .news(try trip())
        case "off": self = .off(try trip(.pays))
        case "stop": self = .stop(try trip())
        case "pay": self = .pay(try trip())
        case "rules": self = .rules
        case "choose": self = .choose(try Note(from: decoder))
        case "wish": try only([.wish, .for]); self = .wish(try c.decode(Wish.self, forKey: .wish), try c.decode(Wish.For.self, forKey: .for))
        case "practice": try only([]); self = .practice
        case "trick":
            try only([.trip, .purse, .week, .yes, .trick, .says]); let trick = try Trick(from: decoder)
            guard trick.isWhole else { throw no(.trick, "Too few or too many") }
            self = .trick(trick)
        case "cards": self = .cards(try CardAsk(from: decoder))
        case "me":
            try only([.say, .key, .sig, .token, .code]); let ask = try AccountAsk(from: decoder)
            guard ask.isWhole else { throw no(.say, "Too few or too many") }
            self = .me(ask)
        case "ways": try only([]); self = .ways
        case "coach":
            try only([.say, .key, .sig]); let ask = try CoachAsk(from: decoder)
            guard ask.want != nil else { throw no(.say, "Too few or too many") }
            self = .coach(ask)
        case "permit":
            try only([.say, .key, .sig]); let ask = try PermitAsk(from: decoder)
            guard ask.turnsOn != nil || ask.turnsOff != nil else { throw no(.say, "Too few or too many") }
            self = .permit(ask)
        case "sellers": self = .sellers(try SellerAsk(from: decoder))
        case "call": try only([.trip, .place, .purse, .week, .yes]); self = .call(try CallAsk(from: decoder))
        case "hang": self = .hang(try trip())
        case let other: throw DecodingError.dataCorruptedError(forKey: .do, in: c, debugDescription: "Can't \(other)")
        }
    }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(1, forKey: .v)
        switch self {
        // This app can open Square's page. It says so wherever that decides about an order, and then a shop that's paid there has a price.
        case .go(let trip): try c.encode("go", forKey: .do); try trip.encode(to: encoder); try c.encode(true, forKey: .pays)
        case .news(let id): try c.encode("news", forKey: .do); try c.encode(id, forKey: .trip)
        case .off(let id): try c.encode("off", forKey: .do); try c.encode(id, forKey: .trip); try c.encode(true, forKey: .pays)
        case .stop(let id): try c.encode("stop", forKey: .do); try c.encode(id, forKey: .trip)
        case .pay(let id): try c.encode("pay", forKey: .do); try c.encode(id, forKey: .trip)
        case .rules: try c.encode("rules", forKey: .do)
        case .choose(let note): try c.encode("choose", forKey: .do); try note.encode(to: encoder)
        case .wish(let wish, let goal): try c.encode("wish", forKey: .do); try c.encode(wish, forKey: .wish); try c.encode(goal, forKey: .for)
        case .practice: try c.encode("practice", forKey: .do)
        case .trick(let trick): try c.encode("trick", forKey: .do); try trick.encode(to: encoder)
        case .cards(let some): try c.encode("cards", forKey: .do); try some.encode(to: encoder)
        case .me(let ask): try c.encode("me", forKey: .do); try ask.encode(to: encoder)
        case .ways: try c.encode("ways", forKey: .do)
        case .coach(let ask): try c.encode("coach", forKey: .do); try ask.encode(to: encoder)
        case .permit(let ask): try c.encode("permit", forKey: .do); try ask.encode(to: encoder)
        case .sellers(let some): try c.encode("sellers", forKey: .do); try some.encode(to: encoder)
        case .call(let ask): try c.encode("call", forKey: .do); try ask.encode(to: encoder)
        case .hang(let id): try c.encode("hang", forKey: .do); try c.encode(id, forKey: .trip)
        }
    }
}

/// Something the runner tried, and whether the rules let it.
public struct Errand: Codable, Hashable, Identifiable, Sendable {
    public var at: Date
    /// "Read luckyfold.example", "Order a candle for $18.00"
    public var did: String
    public var ok: Bool
    /// The rule that stopped it, and what that rule says.
    public var rule, why: String?
    /// Of an order that nobody tapped for: the most it was let order by itself. The phone writes that down, because the receipt only says that it was by itself.
    public internal(set) var upTo: Int?
    var isAlone: Bool { did.hasPrefix("Order ") && did.hasSuffix(" by itself") }
    public var id: String { "\(at.timeIntervalSinceReferenceDate) \(did)" }
    public init(at: Date, did: String, ok: Bool, rule: String? = nil, why: String? = nil) { self.at = at; self.did = did; self.ok = ok; self.rule = rule; self.why = why }
}

public struct RunnerNews: Codable, Equatable, Sendable {
    public enum State: String, Codable, Sendable { case none, out, back }
    public struct Order: Codable, Hashable, Sendable {
        /// `none` with a price is what it would cost. `waiting` means it goes in when you set off, and not before. `unsure` means nobody can tell whether it did.
        /// `changed` means it costs something else than what they said yes to, so nothing was ordered, and it takes a new yes.
        /// `unpaid` means it's agreed, and nobody has bought anything until they've paid for it themselves. `RunnerPay` says how that stands.
        public enum State: String, Codable, Sendable { case none, waiting, placed, refused, unsure, cancelled, changed, unpaid }
        public var state: State
        public var items: [String]
        public var cents: Int
        public var ready: Date?
        /// What the shop calls it by at the counter: "D42".
        public var number: String?
        /// They pay for it themselves, on Square's page, and not at the counter. That's known from the first price on.
        public var pay: Bool?
        /// What their week comes to with it, when that's what they have to be told first. Another device of theirs may have ordered something nobody here heard of.
        public var week: Int?
        public init(state: State, items: [String] = [], cents: Int = 0, ready: Date? = nil, number: String? = nil, pay: Bool? = nil, week: Int? = nil) { self.state = state; self.items = items; self.cents = cents; self.ready = ready; self.number = number; self.pay = pay; self.week = week }
    }
    /// A table, or a spot at something that's on there. It costs nothing, so it's held right after their yes and not only when they leave.
    public struct Booking: Codable, Hashable, Sendable {
        /// `none` with times is what could be held. `refused` comes with the times that are left, and `unsure` means nobody can tell whether it's held.
        public enum State: String, Codable, Sendable { case none, booked, refused, unsure, cancelled }
        public var state: State
        /// "a table", or the name of what's on.
        public var what: String
        public var times: [Date]?
        public var starts: Date?
        public var party: Int?
        /// What the place calls it by: "T7".
        public var number: String?
        public init(state: State, what: String = aTable, times: [Date]? = nil, starts: Date? = nil, party: Int? = nil, number: String? = nil) { self.state = state; self.what = what; self.times = times; self.starts = starts; self.party = party; self.number = number }
        public static let aTable = "a table"
        public var isTable: Bool { what == Self.aTable }
    }
    /// Where they can order, book a table or sign up by themselves. `Page` looks at it again before anybody can open it.
    public struct Link: Codable, Hashable, Sendable {
        public enum To: String, Codable, CaseIterable, Sendable { case order, table, spot }
        public var to: To
        public var url: String
        /// The service it leads to, if it isn't the place's own site.
        public var by: String?
        public init(to: To, url: String, by: String? = nil) { self.to = to; self.url = url; self.by = by }
    }
    public var trip: UUID
    public var state: State
    public var errands: [Errand]
    public var tips: [Tip]
    public var order: Order
    /// Neither is there when there's nothing to say about it, and a runner from before there were any never says it.
    public var booking: Booking?
    public var links: [Link]?
    public init(trip: UUID, state: State, errands: [Errand] = [], tips: [Tip] = [], order: Order = Order(state: .none), booking: Booking? = nil, links: [Link]? = nil) { self.trip = trip; self.state = state; self.errands = errands; self.tips = tips; self.order = order; self.booking = booking; self.links = links }
}

/// How it stands with an order they pay for on Square's page. The helper has no part in this and never hears of it.
public struct RunnerPay: Codable, Equatable, Sendable {
    /// `asking` has no page yet. `late`, `refused` and `off` mean that nothing was bought: nobody paid in time, it couldn't be sold, or it was called off before.
    /// Called off after it was paid it's `back` once Square has taken on sending the money, `kept` when it was too late for that, and `owed` when Square couldn't send it after all.
    /// `unsure` says neither that it was bought nor that it wasn't, and `nothing` that there's no such order. Only `paid` and `kept` say that something was bought.
    /// `theirs` is for a real restaurant: they've had its page, and Square never tells us what came of that. So it's between them and the restaurant.
    public enum State: String, Codable, CaseIterable, Sendable { case nothing = "none", asking, unpaid, paid, late, refused, off, back, kept, owed, unsure, theirs }
    public var trip: UUID
    public var state: State
    public var cents: Int
    /// Until when the page is open, and where it is. `Checkout` looks at that again before anybody can open it.
    public var until: Date?
    public var link: String?
    /// What to say at the counter, and when it's ready. Only something they've bought has these.
    public var number: String?
    public var ready: Date?
    /// Nobody tapped for it, and it's at the shop for test money. So Square's test card pays for it, there's no page, and there's nothing to do.
    public var test: Bool?
    public init(trip: UUID, state: State, cents: Int, until: Date? = nil, link: String? = nil, number: String? = nil, ready: Date? = nil, test: Bool? = nil) { self.trip = trip; self.state = state; self.cents = cents; self.until = until; self.link = link; self.number = number; self.ready = ready; self.test = test }
    /// Seconds from one ask to the next. Whoever asks sooner gets the same answer again.
    public static let every = 2.0
}

public struct RunnerRules: Codable, Equatable, Sendable {
    /// `told` is the sum past which they're told what a week comes to. A helper from before there was one doesn't say it.
    public struct Caps: Codable, Equatable, Sendable { public var order, week: Int, told: Int?; public init(order: Int, week: Int, told: Int? = nil) { self.order = order; self.week = week; self.told = told } }
    public var may, never: [String]
    public var caps: Caps
    public init(may: [String], never: [String], caps: Caps) { self.may = may; self.never = never; self.caps = caps }
}

/// How both sides write JSON: dates as text, keys in order.
public enum RunnerJSON {
    public static var encoder: JSONEncoder { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]; return e }
    public static var decoder: JSONDecoder { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }
}
