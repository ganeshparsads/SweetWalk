import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

/// What a yes is to: this, at this price, at this shop, for this walk, and nothing else.
/// The board draws it, the button hands back the one it was drawn from, and that one is what gets signed.
public struct Deal: Hashable, Sendable {
    public enum What: Hashable, Sendable { case order([String], cents: Int), book(String, starts: Date, party: Int) }
    public var trip: UUID
    public var shop: String
    public var what: What
    /// What their week comes to with it, in cents. It's only there once that's past `Rules.toldPast`, and then the board says it above the button.
    public var told: Int?
    public init(trip: UUID, shop: String, what: What, told: Int? = nil) { self.trip = trip; self.shop = shop; self.what = what; self.told = told }

    /// The shop goes by a name on the web that nobody can own.
    var isMadeUp: Bool { shop.hasSuffix(".example") }
    /// What it comes to. Whatever is only held costs nothing.
    public var cents: Int { if case .order(_, let cents) = what { cents } else { 0 } }
    /// What the helper is asked to order.
    public var items: [String] { if case .order(let items, _) = what { items } else { [] } }
}

/// A yes, signed on the phone it was given on. `shared/yes.json` has examples of good ones and bad ones, and both sides are tested against them.
public struct Yes: Codable, Equatable, Sendable {
    /// Exactly the text that was signed. It's JSON written the one way there is: keys in order, nothing between them, nothing twice.
    public var say: String
    /// The public half of the key, and the signature.
    public var key, sig: String

    /// What `say` is made of.
    private struct Said: Codable {
        var at: Date, cents: Int, shop: String, to: String, trip: UUID, v: Int, yes: UUID
        var items: [String]?, party: Int?, starts: Date?, told: Int?, under: UUID?, what: String?
        func text() throws -> String { try String(decoding: RunnerJSON.encoder.encode(self), as: UTF8.self) }
        var deal: Deal? {
            switch (v, to, items, what, starts, party) {
            case (1, "order", let items?, nil, nil, nil) where !items.isEmpty && cents >= 0 && told ?? 1 > 0 && (told == nil || under == nil): Deal(trip: trip, shop: shop, what: .order(items, cents: cents), told: told)
            case (1, "book", nil, let what?, let starts?, let party?) where party > 0 && cents == 0 && told == nil && under == nil: Deal(trip: trip, shop: shop, what: .book(what, starts: starts, party: party))
            default: nil
            }
        }
    }
    /// The text of a yes to this. Every yes has a number of its own, so it counts once. `under` is the yes in advance it's from, and then nobody has tapped for it (`Permit`).
    static func text(_ deal: Deal, under: UUID? = nil, now: Date, id: UUID) throws -> String {
        var said = Said(at: now, cents: deal.cents, shop: deal.shop, to: "order", trip: deal.trip, v: 1, yes: id)
        switch deal.what {
        case .order(let items, _): said.items = items; said.told = deal.told; said.under = under
        case .book(let what, let starts, let party): said.to = "book"; said.what = what; said.starts = starts; said.party = party
        }
        return try said.text()
    }
    public init(to deal: Deal, under: UUID? = nil, with pen: any Pen, now: Date, id: UUID = UUID()) throws {
        say = try Self.text(deal, under: under, now: now, id: id); key = pen.key.base64url; sig = try pen.sign(Data(say.utf8)).base64url
    }
    /// What it was given to, read from the very text that was signed. Nil if that isn't written the one way there is.
    public var deal: Deal? { said?.deal }
    /// The yes in advance it was signed under. Nil when they tapped for it.
    public var under: UUID? { said?.under }
    private var said: Said? {
        guard let said = try? RunnerJSON.decoder.decode(Said.self, from: Data(say.utf8)), let again = try? said.text(), again == say else { return nil }
        return said
    }
    /// Our server lets an order through for this long after the yes (`LASTS` in server/yes.mjs). Nobody leaves to the minute, so it has to reach half an hour further.
    static let lasts: TimeInterval = 12 * 3600, spare: TimeInterval = 1800
    /// Whether it still counts for somebody who leaves then.
    func reaches(_ leave: Date, spare: TimeInterval = spare) -> Bool { said.map { leave.timeIntervalSince($0.at) <= Self.lasts - spare } ?? false }
}

/// Whoever signs. The key stays where it was made, and only its public half is ever sent.
public protocol Pen: Sendable {
    /// The public half: 65 bytes.
    var key: Data { get }
    /// What it takes to pick the pen up again once the app was closed. On an iPhone nothing but its own chip can make anything of it.
    var saved: Data { get }
    /// 64 bytes.
    func sign(_ text: Data) throws -> Data
    /// The number of the purse it signs for.
    var number: UUID { get }
}
/// Where pens come from. The app hands it in, so the rules in here never know where a key is kept.
public protocol Pens: Sendable {
    func new() throws -> any Pen
    func pen(from saved: Data) throws -> any Pen
}

#if canImport(CryptoKit)
extension Pen {
    /// The first 16 bytes of the SHA-256 of its public key, so a yes can only ever spend from the purse of whoever gave it.
    public var number: UUID { SHA256.hash(data: key).withUnsafeBytes { UUID(uuid: $0.loadUnaligned(as: uuid_t.self)) } }
}
#endif

extension Data {
    var base64url: String { base64EncodedString().replacing("+", with: "-").replacing("/", with: "_").replacing("=", with: "") }
}

extension Spot {
    /// The shop's own name on the web, which is what a yes names it by. The map lists some websites without their https.
    public var shop: String? { Self.shop(site) }
    static func shop(_ site: String?) -> String? {
        guard let site, let host = (URL(string: site)?.host() ?? URL(string: "//" + site)?.host())?.lowercased(), host.contains(".") else { return nil }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
