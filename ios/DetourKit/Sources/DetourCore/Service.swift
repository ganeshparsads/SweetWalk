import Foundation

/// Who else takes orders, bookings and sign-ups for a place, by the name people know them by. It's the helper's own list, `SERVICES` in agent/links.mjs, and `test/links.test.mjs` holds the two together.
struct Service: Sendable {
    let to: RunnerNews.Link.To, by: String, hosts: [String]
    /// Whoever has their app has their name and their table in there already, so a page of theirs opens in that.
    static let withAnApp: Set<String> = ["Resy", "OpenTable", "Luma", "Eventbrite"]

    static let all: [Service] = [
        "table": ["Toast Tables": ["tables.toasttab.com"], "OpenTable": ["opentable.com"], "Resy": ["resy.com"], "Tock": ["exploretock.com"], "Yelp": ["yelp.com", "yelpreservations.com"], "SevenRooms": ["sevenrooms.com"], "Table Agent": ["tableagent.com"], "Eat App": ["eatapp.co"],
                  "Wisely": ["wisely.io", "wisely.com", "getwisely.io", "getwisely.com"]],
        "order": ["Toast": ["toasttab.com"], "Square": ["square.site", "squareup.com", "square.online"], "Clover": ["clover.com"], "ChowNow": ["chownow.com"], "Olo": ["olo.com", "olo.express"], "Slice": ["slicelife.com"], "Popmenu": ["popmenu.com"], "SpotOn": ["spoton.com"],
                  "Menufy": ["menufy.com"], "BeyondMenu": ["beyondmenu.com"], "Owner": ["owner.com"], "Lunchbox": ["lunchbox.io"], "Too Good To Go": ["toogoodtogo.com"]],
        "spot": ["Eventbrite": ["eventbrite.com"], "Luma": ["lu.ma", "luma.com"], "Ticketmaster": ["ticketmaster.com"], "Live Nation": ["livenation.com"], "DICE": ["dice.fm"], "See Tickets": ["seetickets.us", "seetickets.com"], "Etix": ["etix.com"], "AXS": ["axs.com"], "Tixr": ["tixr.com"],
                 "Prekindle": ["prekindle.com"], "Brown Paper Tickets": ["brownpapertickets.com"], "Humanitix": ["humanitix.com"], "SeatGeek": ["seatgeek.com"], "TicketWeb": ["ticketweb.com"], "Universe": ["universe.com"], "LibCal": ["libcal.com"], "BiblioCommons": ["bibliocommons.com"], "Fandango": ["fandango.com"],
                 "Atom Tickets": ["atomtickets.com"], "Veezi": ["veezi.com"], "Meetup": ["meetup.com"], "Mindbody": ["mindbodyonline.com", "healcode.com"], "ClassPass": ["classpass.com"], "Rock Gym Pro": ["rockgympro.com"], "Approach": ["approach.app"], "Acuity": ["acuityscheduling.com", "as.me"],
                 "Calendly": ["calendly.com"], "ACTIVE": ["active.com", "activecommunities.com"], "CourtReserve": ["courtreserve.com"], "Playtomic": ["playtomic.io", "playtomic.com"], "rec.us": ["rec.us"], "FareHarbor": ["fareharbor.com"], "Peek": ["peek.com"], "Zen Planner": ["zenplanner.com"]],
    ].flatMap { to, all in all.map { Service(to: .init(rawValue: to)!, by: $0.key, hosts: $0.value) } }

    /// The one that host belongs to. Where one is part of another, it's the closer one: tables.toasttab.com is for tables, and the rest of it for orders.
    static func at(_ host: String) -> Service? {
        all.flatMap { service in service.hosts.filter { host == $0 || host.hasSuffix(".\($0)") }.map { (service, $0.count) } }.max { $0.1 < $1.1 }?.0
    }
}

/// A place's own phone number, in the three parts people read one in. It's a US one and nothing else: whoever dials it can't be sent on to an extension, and there's no room in it for a star, a hash or a pause.
/// The helper has looked at it already (`numberOf` in agent/links.mjs), and `test/links.test.mjs` holds the two together.
public struct Number: Codable, Hashable, Sendable {
    let parts: [String]
    /// The other countries that dial +1, and what's dear to call. A place somebody walks to has none of these.
    private static let far: Set<String> = ["242", "246", "264", "268", "284", "345", "441", "473", "649", "658", "664", "721", "758", "767", "784", "809", "829", "849", "868", "869", "876", "900"]

    /// Nil unless it's one somebody can have. 555 is nobody's, except for the hundred numbers that stories use.
    public init?(_ parts: [String]) {
        guard parts.map(\.utf8.count) == [3, 3, 4], parts.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } }) else { return nil }
        let (area, office, line) = (parts[0], parts[1], parts[2])
        guard area.first! > "1", office.first! > "1", !area.hasSuffix("11"), !office.hasSuffix("11"), area != "555", office != "976", !Self.far.contains(area), office != "555" || line.hasPrefix("01"), Set(office + line).count > 1 else { return nil }
        self.parts = parts
    }
    public init(from decoder: any Decoder) throws { guard let number = Self(try decoder.singleValueContainer().decode([String].self)) else { throw PlaceCard.Unreadable() }; self = number }
    public func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(parts) }
    /// "(503) 555-0142"
    public var text: String { "(\(parts[0])) \(parts[1])-\(parts[2])" }
    /// What the phone gets to dial.
    public var dialed: String { "+1" + parts.joined() }
}

/// A page they can order, book or sign up on by themselves: the place's own, or one that a service everybody knows has for it. Where there's none it can be the place's phone number, and then they ask somebody there.
/// The helper has looked at every link already. The phone looks once more, so this is the only way to one that opens.
public struct Page: Codable, Hashable, Sendable {
    public let to: RunnerNews.Link.To
    /// For a number it's that number and nothing else.
    public let url: URL
    /// The service, by our own name for it and never by what a page or the helper says. Nil on the place's own site.
    public let by: String?
    /// Where somebody there is asked, by phone.
    public let number: Number?
    /// They say themselves that they take texts there. Anybody else is called.
    public let texts: Bool?
    public var isText: Bool { number != nil && texts == true }
    public var hasApp: Bool { by.map(Service.withAnApp.contains) ?? false }

    /// Nil unless it's https, says plainly where it goes, and goes to the place this plan is for or to a service that does just that.
    public init?(_ link: RunnerNews.Link, for spot: Spot) {
        guard let url = Self.plain(link.url), let host = url.host()?.lowercased() else { return nil }
        if Self.isTheirs(host, spot.site) { by = nil } else if let service = Service.at(host), service.to == link.to { by = service.by } else { return nil }
        to = link.to; self.url = url; number = nil; texts = nil
    }
    /// Their own website, for an order or a table that nobody knows whether they take: the menu there, if anybody has found it, or else the first page, as Apple's map lists it. The map lists some without their https.
    public init?(siteOf spot: Spot, card: PlaceCard? = nil, for to: RunnerNews.Link.To = .order) {
        guard let url = (to == .order ? Self.theirs(card?.pages?.menu, spot.site) : nil) ?? Self.front(spot.site) else { return nil }
        self.to = to; self.url = url; by = nil; number = nil; texts = nil
    }
    /// The one they pay on at a real restaurant.
    init(_ checkout: Checkout) { to = .order; url = checkout.url; by = nil; number = nil; texts = nil }
    /// The place's own number, to ask at. `canText` is whether this device can send one.
    init?(_ call: PlaceCard.Call, for to: RunnerNews.Link.To, canText: Bool) {
        let isText = canText && call.texts == true
        guard let url = URL(string: (isText ? "sms:" : "tel:") + call.number.dialed) else { return nil }
        self.to = to; self.url = url; by = nil; number = call.number; texts = isText ? true : nil
    }
    public var isCheckout: Bool { to == .order && by == nil && (url.host().map(Checkout.theirs.contains) ?? false) }
    /// A page of theirs further in, held against the same rules as any other. Nil when it isn't on their own website.
    fileprivate static func theirs(_ text: String?, _ site: String?) -> URL? { text.flatMap(plain).flatMap { url in url.host().map { isTheirs($0.lowercased(), site) } ?? false ? url : nil } }
    fileprivate static func front(_ site: String?) -> URL? {
        guard let site, var parts = URLComponents(string: site.contains("//") ? site : "//\(site)"), ["http", "https", nil].contains(parts.scheme?.lowercased()) else { return nil }
        parts.scheme = "https"; return parts.string.flatMap(plain)
    }
    /// Whether a page there is one of the place's own.
    fileprivate static func isTheirs(_ host: String, _ site: String?) -> Bool { Spot.shop(site).map { [$0, "www.\($0)"].contains(host) } ?? false }
    /// No name or password in front, no other door, no bare number, and nothing in it that could make it look like something else.
    fileprivate static func plain(_ text: String) -> URL? {
        guard text.utf8.count <= 500, text.unicodeScalars.allSatisfy({ (0x21...0x7E).contains($0.value) && $0 != "\\" }), let parts = URLComponents(string: text), parts.scheme?.lowercased() == "https", parts.user == nil, parts.password == nil, parts.port == nil,
              let end = parts.host?.split(separator: ".", omittingEmptySubsequences: false), end.count > 1, end.last!.contains(where: \.isLetter), !end.contains("") else { return nil }
        return parts.url
    }
}

/// The page that somebody's words are from. An address that came with an answer is a stranger's, so it's only followed to where those words can be from, and this is the only way to one that opens.
public struct Origin: Hashable, Sendable {
    public let url: URL

    /// Nil where nobody said it, and where nobody can be asked. `site` is the place's own website, as the map lists it.
    public init?(_ tip: Tip, site: String?) { self.init(tip.source, tip.page, site) }
    public init?(_ saying: Words.Saying, site: String?) {
        switch saying.by {
        case .site: self.init(.theirs, nil, site)
        case .map: self.init(.map, nil, site)
        // A show has a page of its own there. What's on a menu at Square doesn't, so that leads to whoever they are.
        case .tickets: self.init(at: saying.page.flatMap(Page.plain).flatMap { page in page.host().flatMap { Service.at($0.lowercased())?.by } == PlaceCard.Source.tickets.rawValue ? page : nil } ?? Sights.url("www.ticketmaster.com", "/"))
        case .square: self.init(at: Sights.url("squareup.com", "/"))
        // Overture's list only says what has closed. That's named beside it, without a link.
        case .list, nil: return nil
        }
    }
    /// Where it says when something begins that we only know the day of: the place's own page for it, or else the one with all of what's on, its first one, or the page that sells the tickets.
    public init?(startOf o: Outing) {
        guard let show = o.showing, show.isAllDay else { return nil }
        let page = show.url.flatMap(Page.plain), host = page?.host()?.lowercased() ?? ""
        let own = Page.isTheirs(host, o.spot.site) ? page : nil, sells = Service.at(host)?.by == PlaceCard.Source.tickets.rawValue ? page : nil
        guard let url = own ?? Page.theirs(o.card?.pages?.shows, o.spot.site) ?? Page.front(o.spot.site) ?? sells else { return nil }
        self.url = url
    }
    /// Where a movie theater has its times when nobody has told us any: its own page with all of them, or else its first one, as the map lists it. Whoever sells tickets for all of them isn't the theater, so an address there leads nowhere from here.
    public init?(timesAt o: Outing, _ calendar: Calendar) {
        guard o.hasNoTimes(calendar), let url = Page.theirs(o.card?.pages?.shows, o.spot.site) ?? Page.front(o.spot.site), let host = url.host()?.lowercased(), Service.at(host) == nil else { return nil }
        self.url = url
    }
    /// The place's own website, for whoever wants to see more of it than fits on a card. Nil where the map lists none.
    public init?(siteOf o: Outing) {
        let deeper = o.kind.hasShows || o.showing != nil ? o.card?.pages?.shows : o.card?.pages?.menu
        guard let url = Page.theirs(deeper, o.spot.site) ?? Page.front(o.spot.site) else { return nil }; self.url = url
    }
    /// Whoever says what it's like out.
    public static let weather = Origin(at: Sights.url("www.weather.gov", "/"))
    private init(at url: URL) { self.url = url }
    private init?(_ source: Tip.Source, _ page: String?, _ site: String?) {
        let page = page.flatMap(Page.plain), host = page?.host()?.lowercased()
        let url: URL? = switch source {
        case .encyclopedia: host == "en.wikipedia.org" ? page : nil
        case .sightings: host == "www.inaturalist.org" ? page : nil
        case .map: Sights.url("www.openstreetmap.org", "/copyright")
        // Whoever read it there doesn't always say on which page. Then it's the first one.
        case .theirs: host.map { Page.isTheirs($0, site) } ?? false ? page : Page.front(site)
        case .sun: nil
        }
        guard let url else { return nil }
        self.url = url
    }
}

/// Square's own page, where they pay for an order themselves. The helper's side has looked at the link already. The phone looks once more, so this is the only way to one that opens.
public struct Checkout: Hashable, Sendable {
    /// For real money, and for test money.
    static let hosts = ["square.link", "sandbox.square.link"]
    /// Where a real restaurant's own page to pay on is. It's Square's too, and always for real money.
    static let theirs = ["square.link", "cash.app"]
    public let url: URL
    /// Nobody is charged there.
    public let isTest: Bool

    /// Nil unless it starts with one of those two, whole and as they're written here, and has something behind the slash. So there's no room for a name, a password or another door in front of that slash.
    public init?(_ link: String) { self.init(link, at: Self.hosts) }
    /// The same for a real restaurant. On cash.app anybody can have a page of their own behind a dollar sign, where they're simply given money. The page of an order there begins the same way, so what's behind the host has to be exactly that, letter by letter, as `shared/sellers.json` has it.
    init?(theirs link: String) {
        self.init(link, at: Self.theirs)
        guard !isTest, url.host() != "cash.app" || link.split(separator: "/", maxSplits: 3, omittingEmptySubsequences: false)[3].wholeMatch(of: #/\$[A-Za-z][A-Za-z0-9_\-]{0,19}/checkout/[A-Za-z0-9_\-]{16,64}/#) != nil else { return nil }
    }
    private init?(_ link: String, at hosts: [String]) {
        let parts = link.split(separator: "/", maxSplits: 3, omittingEmptySubsequences: false)
        guard parts.count == 4, parts[0] == "https:", parts[1].isEmpty, let host = hosts.first(where: { parts[2] == $0 }), let url = Page.plain(link), url.host() == host, url.pathComponents.contains(where: { $0 != "/" }) else { return nil }
        self.url = url; isTest = host == Self.hosts[1]
    }
}
