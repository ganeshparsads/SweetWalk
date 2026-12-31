import Foundation

/// Everything a friend ever sees of a walk: what you call yourself, one of our pictures, what kind of thing it was for, and the day.
/// Not where or at what time, not how long, and never a day without a walk. It's made from one that's over, so it can't say that anybody is out.
public struct Glimpse: Codable, Hashable, Sendable {
    public let name: String
    /// Which of `Me.pictures`. Never a photo.
    public let picture: Int
    public let kind: Lure
    /// "2026-12-25"
    public let day: String
    public init(name: String, picture: Int, kind: Lure, day: String) { self.name = name; self.picture = picture; self.kind = kind; self.day = day }
}
/// It goes by its name out there, so a tile that moves in the app changes nothing about old walks.
extension Lure: Codable {
    public init(from decoder: any Decoder) throws {
        let word = try decoder.singleValueContainer().decode(String.self)
        guard let lure = Self.allCases.first(where: { "\($0)" == word }) else { throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: word)) }
        self = lure
    }
    public func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode("\(self)") }
}
extension Stall {
    /// What friends would see of this walk.
    public func glimpse(of walk: Slice, as me: Me, calendar: Calendar) -> Glimpse { Glimpse(name: me.name, picture: me.picture, kind: kind(of: walk), day: Self.key(walk.when, calendar)) }
}

/// What you are to your friends: whatever you call yourself, and one of these pictures.
public struct Me: Codable, Hashable, Sendable {
    public static let pictures = 8, longest = 16
    public let name: String, picture: Int
    /// Nil when there's nothing in it to call anybody by.
    public init?(_ name: String, picture: Int) {
        guard let tidy = Self.tidy(name), Self.pictures > picture, picture >= 0 else { return nil }
        self.name = tidy; self.picture = picture
    }

    /// What somebody is called who has two first names or three: all of them if they fit, or else as many as do. Only one that's too long by itself is cut off.
    public static func called(_ names: String) -> String? {
        guard let whole = tidy(names) else { return nil }
        let words = names.split(whereSeparator: \.isWhitespace); var some = words[...]
        while some.count > 1, some.joined(separator: " ").count > longest { some = some.dropLast() }
        return some.count == words.count ? whole : tidy(some.joined(separator: " ")) ?? whole
    }

    /// The most a name takes in a letter, in bytes. One character can be made of many.
    static let most = 48
    /// A name the way a board can show it, or nil. Others come from somebody else's phone, so nothing in one may hide, turn the words around it or pile up over the line above. And nobody has to read a nasty one, yours or a friend's.
    static func tidy(_ name: String) -> String? { let short = cleaned(name, longest: longest, most: most); return short.contains(where: \.isLetter) && isKind(name) && Manners.keeps(short) ? short : nil }
    /// Whether it's a name for friends to read. The page where somebody picks one says so when it isn't.
    public static func isKind(_ name: String) -> Bool { Manners.keeps(cleaned(name, longest: 4000, most: 16_000)) }
    /// Any words of somebody else's on one line, no longer than that many characters and bytes.
    static func cleaned(_ text: String, longest: Int, most: Int) -> String {
        var all: [Unicode.Scalar] = [], marks = 0
        for one in String(String.UnicodeScalarView(text.unicodeScalars.prefix(4000))).precomposedStringWithCanonicalMapping.unicodeScalars {
            // The last one is a pattern of dots for people who read by touch, and has none.
            if one.properties.isWhitespace || one == "\u{2800}" { all.append(" "); marks = 0 } else if joins(one) { all.append(one) } else if isSeen(one) {
                guard let last = all.last(where: { !joins($0) }), last != " ", isMark(one) else { marks = 0; if !isMark(one) { all.append(one) }; continue }
                marks += 1; if marks <= 3 { all.append(one) }
            }
        }
        var kept = String.UnicodeScalarView()
        for (i, one) in all.enumerated() {
            // What holds a family together, a heart's color, and the joints of some scripts. Anywhere else they'd only be something nobody sees.
            if joins(one) { guard let before = kept.last, before != " ", !joins(before), isColor(one) ? before.properties.isEmoji && !before.isASCII : i + 1 < all.count && all[i + 1] != " " && !joins(all[i + 1]) else { continue } }
            kept.append(one)
        }
        var short = ""
        for character in String(kept).split(separator: " ").joined(separator: " ") {
            guard short.count < longest, short.utf8.count + character.utf8.count <= most else {
                // A word that doesn't fit goes whole, unless it's all there is.
                if character != " ", let space = short.lastIndex(of: " ") { short = String(short[..<space]) }
                break
            }
            short.append(character)
        }
        // Where it was cut there may be a joint with nothing left to join.
        while let last = short.unicodeScalars.last, last == " " || joins(last) && !isColor(last) { short.unicodeScalars.removeLast() }
        return short
    }
    private static func joins(_ one: Unicode.Scalar) -> Bool { one == "\u{200C}" || one == "\u{200D}" || isColor(one) }
    private static func isColor(_ one: Unicode.Scalar) -> Bool { one == "\u{FE0F}" }
    private static func isMark(_ one: Unicode.Scalar) -> Bool { [.nonspacingMark, .enclosingMark].contains(one.properties.generalCategory) }
    private static func isSeen(_ one: Unicode.Scalar) -> Bool {
        let what = one.properties; return !what.isWhitespace && !what.isDefaultIgnorableCodePoint && ![.control, .format, .surrogate, .privateUse, .unassigned].contains(what.generalCategory)
    }
}
public struct Friend: Codable, Hashable, Identifiable, Sendable {
    public var id, name: String, picture: Int
    public init(id: String, name: String, picture: Int) { self.id = id; self.name = name; self.picture = picture }
}
/// A walk somebody has shown you.
public struct FriendWalk: Hashable, Identifiable, Sendable {
    public var id: String, friend: Friend.ID, seen: Glimpse
    /// You've said sweet to it.
    public var isSweet = false
    public init(id: String, friend: Friend.ID, seen: Glimpse, isSweet: Bool = false) { self.id = id; self.friend = friend; self.seen = seen; self.isSweet = isSweet }
}

/// Your friends, the way whoever keeps them last told it.
public struct Friends: Hashable, Sendable {
    /// There's room for this many.
    public static let atMost = 20
    /// Nil until you've said what to call you, which is asked the first time it matters.
    public var me: Me?
    public var people: [Friend] = []
    /// What they've shown you, newest first.
    public var walks: [FriendWalk] = []
    /// Yours, the way they see them.
    public var shown: [Glimpse] = []
    /// Who would like to be your friend, and hasn't had an answer.
    public var invitations: [Friend] = []
    /// Whose link has just been opened: the first of `invitations`, or somebody who's your friend already. Nobody's, as soon as anything else was asked for.
    public var from: Friend.ID?
    /// A link of yours is out, and nobody has used it yet, as far as this phone knows. It lasts a week, so a yes has to be found before that.
    public var isWaiting = false
    /// What you've asked friends along to, and what they've asked you to, what's soonest first. One of theirs stays in here once it's called off, so you hear of that.
    public var asks: [Invite] = [], asksYou: [Invite] = []
    /// Who you've asked along these days, and who has asked you with an older version of the app, which says no more than that.
    public var asked: Set<Friend.ID> = [], askedYou: [Friend.ID] = []
    /// Who has said yes to your link today. Whoever had it could, so you hear who it was.
    public var saidYes: [Friend.ID] = []
    /// Who has said sweet to a walk of yours, for the newest ones first.
    public var sweets: [Sweet] = []
    public struct Sweet: Hashable, Identifiable, Sendable {
        public let friend: Friend.ID, seen: Glimpse
        public var id: String { "\(friend) \(seen.day) \(seen.kind)" }
        public init(friend: Friend.ID, seen: Glimpse) { self.friend = friend; self.seen = seen }
    }
    public var blocked: [Friend] = []
    /// Made up, and the page says so.
    public var areSamples = false
    public init(me: Me? = nil) { self.me = me }

    public func friend(_ id: Friend.ID) -> Friend? { people.first { $0.id == id } }
    /// The newest from each of them, so nobody fills the page and nobody's missing for having been out less.
    public var latest: [FriendWalk] {
        var seen: Set<Friend.ID> = []
        return walks.enumerated().sorted { ($1.element.seen.day, $0.offset) < ($0.element.seen.day, $1.offset) }.map(\.element).filter { friend($0.friend) != nil && seen.insert($0.friend).inserted }
    }

    /// How many days somebody has been out since Monday.
    public struct Week: Hashable, Identifiable, Sendable {
        /// Nil is you.
        public let friend: Friend?, days: Int
        public var id: String { friend?.id ?? "" }
        public var name: String { friend?.name ?? say("You") }
    }
    /// Most days out first, never by distance, and you come first when it's a tie. Nobody is shown with none, you neither: that would only say who stayed in.
    public func week(with you: Int, now: Date, calendar: Calendar) -> [Week] {
        let days = Set(SweetWalkCore.Week.days(of: now, calendar: calendar).map { Stall.key($0, calendar) })
        return (people.map { one in Week(friend: one, days: Set(walks.filter { $0.friend == one.id }.map(\.seen.day)).intersection(days).count) } + [Week(friend: nil, days: you)])
            .filter { $0.days > 0 }.sorted { ($0.days, $0.friend == nil ? 1 : 0, $1.name) > ($1.days, $1.friend == nil ? 1 : 0, $0.name) }
    }
}

/// Something you do with your friends.
public enum Deed: Hashable, Sendable {
    case call(Me)
    case show(Glimpse)
    /// Say sweet to a walk, or take it back.
    case sweet(FriendWalk.ID, Bool)
    /// To this. The same one again, with another time or place, is how it moves.
    case askAlong(Friend.ID, Along)
    case callOff(Friend.ID, Along.ID)
    /// What you say to something a friend has asked you along to, and the time you say it about.
    case reply(Friend.ID, Along.Answer)
    /// An invitation, and yes or no.
    case answer(Friend.ID, Bool)
    case remove(Friend.ID)
    /// Blocked, or not any more. Nobody becomes a friend again by that.
    case block(Friend.ID, Bool)
}
/// It didn't happen, and nothing has changed.
public struct NotDone: Error, Equatable {
    public enum Why: Sendable {
        /// Nobody answered.
        case away
        /// This link has made a friend already, or it's too old.
        case usedUp
        /// You made this link yourself.
        case yours
        /// There's no room for one more.
        case full
    }
    public let why: Why
    public init(_ why: Why = .away) { self.why = why }
}

/// Whoever keeps your friends: who they are, what they've shown you, and what goes from you to them. The screens know nothing else about it, so any service can take its place, whatever kind of account it wants.
///
/// - It has happened once it returns, for both of you, and an error means that nothing has. The screens say no more than that.
/// - What anybody sees of a walk is a `Glimpse`. It keeps nothing else about one, and passes nothing on that isn't in it.
/// - Showing the same walk twice is showing it once.
/// - Nobody is told about a no, about being removed, or about being blocked. After any of those neither sees the other's walks. Somebody who's blocked can't come back with another link.
/// - If it talks to the world, that's in `Outside`, and goes on the receipt first.
/// - Somebody who has never had to do with friends has nothing here, and nobody is asked anything about them.
public protocol Crew: Sendable {
    /// How it was the last time, as far as this phone knows by itself. Nobody is asked. Nil for somebody who has no friends to know about.
    func known() async -> Friends?
    /// Whether it's certain on this phone alone that nobody is a friend. Nobody is asked. False also when it can't be told: they may have friends on another device, or the phone says nothing right now. It has no answer by default, so none of them can forget to give one.
    func hasNobody() async -> Bool
    func look() async throws -> Friends
    /// Gives back how things are after it.
    func does(_ deed: Deed) async throws -> Friends
    /// Makes one person your friend, once they've said yes. The same one for a few days, until somebody has used it or you go by another name. Nothing in it says who you are.
    func link() async throws -> URL
    /// Somebody has given you theirs. After this they're the first of `invitations`, unless you're friends already, and `from` says who it was. They don't hear of it before you've said yes.
    func open(_ link: URL) async throws -> Friends
    /// No friends any more, on any of your devices: nothing of yours stays with anybody. It's over on this phone at once, also if the app is closed right after. Whatever others have to be asked for waits for a connection, if there's none.
    func forget() async
    /// Does what was left over from that. With nothing left it asks nobody.
    func finish() async
    /// What Apple calls this phone, so friends can have it say that there's something new. Nil when it may not show anything, and then nobody can any more.
    func hears(as phone: PhoneName?) async
    /// Who may ring this phone: all that whoever opens a knock has to know, and nothing else. Nil when it can't be told right now.
    func knockers() async -> [Knocker]?
    /// Which friend rang this phone with that. Somebody can answer a notification before the letter has got here, and this is how their answer finds its way. Nil when none of your friends did.
    func whose(about: String?, knock: String?) async -> Friend.ID?
}
extension Crew {
    public func finish() async {}
    public func hears(as phone: PhoneName?) async {}
    public func knockers() async -> [Knocker]? { nil }
    public func whose(about: String?, knock: String?) async -> Friend.ID? { nil }
}

extension Friends {
    /// Copies we try things out in, and the ones people get.
    public enum Build: CaseIterable, Sendable {
        case tried, released
        #if DEBUG
        public static let this = tried
        #else
        public static let this = released
        #endif
    }
    /// Who keeps them in this copy: `service`, if it was built with an address for one. Without that there's no way to friends anywhere in the ones people get: no page, no button, no door, nothing made up and nothing promised.
    public static func crew(in build: Build = .this, _ service: (any Crew)? = nil) -> (any Crew)? {
        if let service { return service }
        switch build {
        case .released: return nil
        case .tried:
            #if DEBUG
            return StandIn()
            #else
            return nil
            #endif
        }
    }
}

// MARK: - In words

extension Words {
    /// Before a friend is let go. It reads the same wherever it's asked.
    public func lettingGo(of who: Friend) -> Trouble {
        Trouble(lines: [say("REMOVE"), "\(who.name.uppercased())?"], spoken: say("Remove \(who.name)?"), text: say("You won't see each other's walks. \(who.name) isn't told, and either of you can send a new invitation."), note: nil)
    }
    /// "Out for good food"
    public func outFor(_ kind: Lure) -> String {
        switch kind {
        case .food: say("Out for good food"); case .green: say("Out for some green"); case .friend: say("Out to see a friend")
        case .shows: say("Out for a live show"); case .books: say("Out for books & art"); case .games: say("Out for games & sport")
        }
    }
    /// "Yesterday. Out for good food."
    public func line(_ seen: Glimpse, now: Date) -> String { "\(day(seen.day, now: now)). \(outFor(seen.kind))." }
    /// "Today", "Yesterday", "Tuesday", or the date once that's a week ago. A friend's phone may already be a day ahead.
    public func day(_ key: String, now: Date) -> String {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, let day = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return "" }
        return switch calendar.dateComponents([.day], from: day, to: calendar.startOfDay(for: now)).day ?? 0 {
        case ..<1: say("Today")
        case 1: say("Yesterday")
        case ..<7: day.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).weekday(.wide)).capitalizedFirst
        default: date(day)
        }
    }
}
