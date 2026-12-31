import Foundation

// What friends' letters say, and what your own devices tell each other. `shared/friends.json` has an example of every one of them.
// Each comes from somewhere else: from a friend's phone, from another version of the app, or from somebody who isn't the app at all. So whatever isn't the way it should be is left out, and the rest counts.

/// The days a walk in a letter can have: five weeks back, and tomorrow, because a friend may live where it's a day later already.
/// A letter writes a day by the calendar most of the world shares. This phone may go by another, where the same year is 2569.
struct Days: Sendable {
    static let back = 35
    /// From tomorrow back, each the way a letter writes it and the way this phone does.
    private let all: [(written: String, here: String)]
    /// The moment itself, for what's over at a time and not with a day.
    let now: Date
    init(_ now: Date, _ calendar: Calendar) {
        self.now = now
        var world = Calendar(identifier: .gregorian); world.timeZone = calendar.timeZone
        let noon = world.startOfDay(for: now) + 12 * 3600
        all = (-1...Self.back).map { ago in let day = world.date(byAdding: .day, value: -ago, to: noon)!; return (Stall.key(day, world), Stall.key(day, calendar)) }
    }
    var today: String { all[1].written }
    /// Nil for a day that isn't one of them.
    func ago(_ written: String) -> Int? { all.firstIndex { $0.written == written }.map { $0 - 1 } }
    func here(_ written: String) -> String? { all.first { $0.written == written }?.here }
    func written(_ here: String) -> String? { all.first { $0.here == here }?.written }

    static func isDay(_ text: String) -> Bool { text.wholeMatch(of: /[0-9]{4}-[0-9]{2}-[0-9]{2}/) != nil }
    /// A walk is its day and its kind, "2026-12-25 food", and that's all a letter has of one.
    static func parts(_ walk: String) -> (day: String, kind: String)? {
        let parts = walk.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2, isDay(parts[0]), parts[1].wholeMatch(of: /[a-z]{1,16}/) != nil else { return nil }
        return (parts[0], parts[1])
    }
    /// The newest of these, each once, whatever this phone's clock says. A kind that only a newer version of the app knows stays in, for whoever knows it.
    static func newest(_ walks: some Sequence<String>) -> [String] { Array(Set(walks.filter { parts($0) != nil }).sorted(by: >).prefix(Shown.most)) }
    /// The ones among them that somebody can have been on in these days.
    func walks(_ said: some Sequence<String>) -> [String] { Self.newest(said.filter { Self.parts($0).flatMap { ago($0.day) } != nil }) }
}

// MARK: - Reading what somebody else wrote

/// One of many. The ones that make no sense are left out, and they don't take the others along.
private struct Maybe<Value: Decodable>: Decodable {
    let value: Value?
    init(from decoder: any Decoder) { value = try? Value(from: decoder) }
}
extension KeyedDecodingContainer {
    func maybe<T: Decodable>(_ key: Key, _ type: T.Type = T.self) -> T? { (try? decodeIfPresent(T.self, forKey: key)) ?? nil }
    fileprivate func those<T: Decodable>(_ key: Key, _ type: T.Type = T.self) -> [T] { maybe(key, [Maybe<T>].self)?.compactMap(\.value) ?? [] }
    fileprivate func each<T: Decodable>(_ key: Key, _ type: T.Type = T.self) -> [String: T] { maybe(key, [String: Maybe<T>].self)?.compactMapValues(\.value) ?? [:] }
    /// Bytes that have to be exactly this many.
    fileprivate func bytes(_ key: Key, _ count: Int) throws -> Data {
        guard let bytes = Data(base64url: try decode(String.self, forKey: key), count: count) else { throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "") }
        return bytes
    }
    fileprivate func name(_ key: Key) throws -> String {
        guard let name = Me.tidy(try decode(String.self, forKey: key)) else { throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "") }
        return name
    }
    /// A newer version may have more pictures, and this one shows somebody without any for those.
    fileprivate func picture(_ key: Key) -> Int { maybe(key, Int.self).flatMap { (0..<1000).contains($0) ? $0 : nil } ?? -1 }
    fileprivate func day(_ key: Key) throws -> String {
        let day = try decode(String.self, forKey: key); guard Days.isDay(day) else { throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "") }
        return day
    }
}
/// A letter says in its text, too, how it's written and what number it has.
private struct Letter<Text: Codable>: Codable {
    let v, n: Int, text: Text
    init(_ text: Text, _ n: Int) { v = 1; self.n = n; self.text = text }
    enum CodingKeys: CodingKey { case v, n }
    init(from decoder: any Decoder) throws { let c = try decoder.container(keyedBy: CodingKeys.self); v = try c.decode(Int.self, forKey: .v); n = try c.decode(Int.self, forKey: .n); text = try Text(from: decoder) }
    func encode(to encoder: any Encoder) throws { try text.encode(to: encoder); var c = encoder.container(keyedBy: CodingKeys.self); try c.encode(v, forKey: .v); try c.encode(n, forKey: .n) }
}
protocol Lettered: Codable {}
extension Lettered {
    /// Nil for anything but this very letter: another version, another number, or nothing that could be read.
    init?(_ text: Data, _ n: Int) {
        guard let letter = try? JSONDecoder().decode(Letter<Self>.self, from: text), letter.v == 1, letter.n == n else { return nil }
        self = letter.text
    }
    func text(_ n: Int) throws -> Data { let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]; return try e.encode(Letter(self, n)) }
}

// MARK: - What goes to somebody else

/// The first letter of whoever made a link, and the yes to it: a name, a picture, and the open half of a key.
struct Hello: Lettered, Hashable, Sendable {
    var name: String, picture: Int, key: Data
    init(name: String, picture: Int, key: Data) { self.name = name; self.picture = picture; self.key = key }
    enum CodingKeys: CodingKey { case name, picture, key }
    init(from decoder: any Decoder) throws { let c = try decoder.container(keyedBy: CodingKeys.self); name = try c.name(.name); picture = c.picture(.picture); key = try c.bytes(.key, 32) }
    func encode(to encoder: any Encoder) throws { var c = encoder.container(keyedBy: CodingKeys.self); try c.encode(name, forKey: .name); try c.encode(picture, forKey: .picture); try c.encode(key.base64url, forKey: .key) }
}

/// Everything somebody shows one friend right now.
struct Shown: Lettered, Hashable, Sendable {
    static let most = 60
    /// Nil when it wasn't one that anybody could be called by.
    var name: String?, picture: Int
    var walks: [String] = []
    /// The friend's walks that somebody has said sweet to, and the day they last asked the friend along. That day is all an older version of the app knows of it.
    var sweet: [String] = [], asked: String?
    /// What they've asked the friend along to, and what they say to what the friend has asked them.
    var along: [Along] = [], answers: [Along.Answer] = []
    init(name: String?, picture: Int, walks: [String] = [], sweet: [String] = [], asked: String? = nil, along: [Along] = [], answers: [Along.Answer] = []) {
        self.name = name; self.picture = picture; self.walks = walks; self.sweet = sweet; self.asked = asked; self.along = along; self.answers = answers
    }
    enum CodingKeys: CodingKey { case name, picture, walks, sweet, asked, along, answers }
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self); name = try? c.name(.name); picture = c.picture(.picture)
        walks = c.those(.walks); sweet = c.those(.sweet); asked = try? c.day(.asked); along = c.those(.along); answers = c.those(.answers)
    }
    func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self); try c.encodeIfPresent(name, forKey: .name); try c.encode(picture, forKey: .picture); try c.encode(walks, forKey: .walks); try c.encode(sweet, forKey: .sweet); try c.encodeIfPresent(asked, forKey: .asked)
        if !along.isEmpty { try c.encode(along, forKey: .along) }; if !answers.isEmpty { try c.encode(answers, forKey: .answers) }
    }
    /// An ask counts that day and the two after.
    static let asks = -1...2
    /// What still counts of it today. A letter gets old by itself, and nobody has to write it again for that. What somebody said sweet to is only in here, so none of that goes because a clock is wrong.
    /// Somebody who has been asked along to something was asked for that, so once it's over or called off they aren't asked any more.
    func now(_ days: Days) -> Shown {
        let isRecent = asked.flatMap(days.ago).map(Self.asks.contains) ?? false, ahead = along.left(days.now), isAsked = isRecent && (along.isEmpty || ahead.contains { !$0.isOff })
        return Shown(name: name, picture: picture, walks: days.walks(walks), sweet: Days.newest(sweet), asked: isAsked ? asked : nil, along: ahead, answers: answers.left(days.now))
    }
}

// MARK: - What your own devices tell each other

/// All that's known about your friends, the same on all of your devices.
/// Two of them can have written at once. Then both are put together: in any order and as often as you like it comes to the same, no walk gets lost, and nobody who's gone comes back.
struct Book: Lettered, Hashable, Sendable {
    struct Name: Codable, Hashable, Sendable { var name: String, picture: Int, turn: Int }
    struct Link: Codable, Hashable, Sendable {
        var day: String, secret: Data
        /// Which of your names it gives.
        var turn: Int
    }
    /// A friendship, by what the two of you share. The name is the one they first gave, for as long as there's no letter from them.
    struct Tie: Codable, Hashable, Sendable { var maker: Bool, name: String, picture: Int, print: String, secret: Data, since: String }

    var me: Name?
    var walks: Set<String> = []
    /// Yours that are still out, and who you're friends with. Each goes by the name of its link.
    var links: [String: Link] = [:], friends: [String: Tie] = [:]
    /// Friendships and links that are over, with the day.
    var gone: [String: String] = [:]
    /// By the print of their key. Each change is a turn, and after an odd number of them somebody is blocked.
    var blocked: [String: Name] = [:]
    /// Everything was forgotten, and this is the last word.
    var over = false
    init() {}

    /// As many as fit a letter, with room for what two devices do at once.
    static let friendsAtMost = Friends.atMost, linksAtMost = 5, blockedAtMost = 24, goneAtMost = 60

    func joined(with other: Book) -> Book {
        var all = self; all.over = over || other.over
        all.me = [me, other.me].compactMap { $0 }.max { ($0.turn, $0.name, $0.picture) < ($1.turn, $1.name, $1.picture) }
        all.walks.formUnion(other.walks)
        all.gone.merge(other.gone, uniquingKeysWith: max)
        all.friends.merge(other.friends) { min($0, $1) }
        all.links.merge(other.links) { ($0.turn, $1.day, $1.secret.base64url) > ($1.turn, $0.day, $0.secret.base64url) ? $0 : $1 }
        all.blocked.merge(other.blocked) { ($0.turn, $0.name, $0.picture) > ($1.turn, $1.name, $1.picture) ? $0 : $1 }
        all.leaveOut(); return all
    }
    /// Gone comes before friends, and friends before a link that's still out.
    private mutating func leaveOut() {
        for id in gone.keys { friends[id] = nil; links[id] = nil }
        for id in friends.keys { links[id] = nil }
    }
    /// No fuller than a letter can be. It goes by what's newest and never by this phone's clock, because that can be wrong for a day, and what's dropped is gone for good.
    func tidied() -> Book {
        var all = self; all.walks = Set(Days.newest(walks))
        if gone.count > Self.goneAtMost { all.gone = Dictionary(uniqueKeysWithValues: gone.sorted { ($0.value, $0.key) > ($1.value, $1.key) }.prefix(Self.goneAtMost).map { ($0.key, $0.value) }) }
        // Somebody who's blocked stays that way, however many there are. Only who isn't any more makes room.
        let open = blocked.filter { !Self.isBlocked($0.value) }.keys.sorted(); for print in open.prefix(max(0, blocked.count - Self.blockedAtMost)) { all.blocked[print] = nil }
        all.leaveOut(); return all
    }

    static func isBlocked(_ name: Name) -> Bool { !name.turn.isMultiple(of: 2) }
    func isBlocked(_ print: String) -> Bool { blocked[print].map(Self.isBlocked) ?? false }
    func ties(with print: String) -> [String] { friends.filter { $0.value.print == print }.keys.sorted() }
    mutating func end(_ ids: some Sequence<String>, _ day: String) { for id in ids { friends[id] = nil; links[id] = nil; gone[id] = day } }
}
extension Book.Tie: Comparable {
    /// The same friendship is written the same way on all of your devices, unless they heard of it on different days.
    static func < (a: Self, b: Self) -> Bool { (a.since, a.name, a.picture, a.print, a.secret.base64url, a.maker ? 0 : 1) < (b.since, b.name, b.picture, b.print, b.secret.base64url, b.maker ? 0 : 1) }
}

extension Book.Name {
    init(from decoder: any Decoder) throws { let c = try decoder.container(keyedBy: CodingKeys.self); self.init(name: try c.name(.name), picture: c.picture(.picture), turn: try c.decode(Int.self, forKey: .turn)); guard turn > 0, turn < 1 << 40 else { throw DecodingError.dataCorruptedError(forKey: .turn, in: c, debugDescription: "") } }
}
extension Book.Link {
    enum CodingKeys: CodingKey { case day, secret, turn }
    init(from decoder: any Decoder) throws { let c = try decoder.container(keyedBy: CodingKeys.self); self.init(day: try c.day(.day), secret: try c.bytes(.secret, 32), turn: try c.decode(Int.self, forKey: .turn)) }
    func encode(to encoder: any Encoder) throws { var c = encoder.container(keyedBy: CodingKeys.self); try c.encode(day, forKey: .day); try c.encode(secret.base64url, forKey: .secret); try c.encode(turn, forKey: .turn) }
}
extension Book.Tie {
    enum CodingKeys: CodingKey { case maker, name, picture, print, secret, since }
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self); guard Data(base64url: try c.decode(String.self, forKey: .print), count: 16) != nil else { throw DecodingError.dataCorruptedError(forKey: .print, in: c, debugDescription: "") }
        self.init(maker: try c.decode(Bool.self, forKey: .maker), name: try c.name(.name), picture: c.picture(.picture), print: try c.decode(String.self, forKey: .print), secret: try c.bytes(.secret, 32), since: try c.day(.since))
    }
    func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self); try c.encode(maker, forKey: .maker); try c.encode(name, forKey: .name); try c.encode(picture, forKey: .picture); try c.encode(print, forKey: .print); try c.encode(secret.base64url, forKey: .secret); try c.encode(since, forKey: .since)
    }
}
extension Book {
    enum CodingKeys: CodingKey { case me, walks, links, friends, gone, blocked, over }
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self); me = c.maybe(.me); walks = Set(c.those(.walks, String.self).filter { Days.parts($0) != nil })
        func named<T>(_ all: [String: T], _ size: Int) -> [String: T] { all.filter { Data(base64url: $0.key, count: size) != nil } }
        links = named(c.each(.links), 8); friends = named(c.each(.friends), 8); blocked = named(c.each(.blocked), 16)
        gone = named(c.each(.gone, String.self), 8).filter { Days.isDay($0.value) }; over = c.maybe(.over) ?? false
    }
    func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self); if over { return try c.encode(true, forKey: .over) }
        try c.encodeIfPresent(me, forKey: .me); try c.encode(walks.sorted(), forKey: .walks); try c.encode(links, forKey: .links); try c.encode(friends, forKey: .friends); try c.encode(gone, forKey: .gone); try c.encode(blocked, forKey: .blocked)
    }
}
