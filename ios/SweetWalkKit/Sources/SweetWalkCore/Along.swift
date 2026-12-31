import Foundation

// A friend asked along: what to, what they say to it, and the knock that tells their phone sooner. `shared/friends.json` has an example of every one of these.
// They come from somebody else's phone, so they're read like the rest of a letter: whatever isn't the way it should be is left out. And nothing ever happens because of a knock alone.

/// Something a friend is asked along to: what for, where, and when to meet. Nothing else about a plan goes to anybody, and least of all where somebody sets out from.
public struct Along: Codable, Hashable, Identifiable, Sendable {
    /// 16 random bytes, made for this and nothing else, so it says nothing about the plan it's for.
    public let id: String
    /// In the words of whoever asks. Nil when it's only about seeing each other.
    public private(set) var what: String?
    /// What the place is called. Nil when that's nothing a board can show.
    public private(set) var place: String?
    public private(set) var at: Dot
    /// When whoever asks is there.
    public private(set) var meet: Date
    /// What time it goes by there.
    public private(set) var zone: String?
    public internal(set) var isOff = false

    /// The same on both phones: whole seconds, the place to about a meter, and only words that can be shown.
    public init(id: String = Along.newID(), what: String?, place: String?, at: Dot, meet: Date, zone: String?, isOff: Bool = false) {
        func short(_ x: Double) -> Double { (x * 100_000).rounded() / 100_000 }
        self.id = id; self.what = what.flatMap { Self.tidy($0, Self.longest.what) }; self.place = place.flatMap { Self.tidy($0, Self.longest.place) }
        self.at = Dot(short(at.latitude), short(at.longitude)); self.meet = Date(timeIntervalSince1970: meet.timeIntervalSince1970.rounded()); self.isOff = isOff
        self.zone = zone.flatMap { $0.utf8.count <= 40 && TimeZone(identifier: $0) != nil ? $0 : nil }
    }
    public static func newID() -> String { Data((0..<16).map { _ in UInt8.random(in: 0...255) }).base64url }

    /// What somebody says to one: in, or can't, and the time and place they said it about.
    /// A notification doesn't say where that is on the map, so whoever answers one leaves that out, and then it's wherever the letter says.
    public struct Answer: Codable, Hashable, Sendable {
        public let id: String, isIn: Bool, meet: Date, at: Dot?
        public init(id: String, isIn: Bool, meet: Date, at: Dot? = nil) { self.id = id; self.isIn = isIn; self.meet = meet; self.at = at }
        public init(_ isIn: Bool, to along: Along) { self.init(id: along.id, isIn: isIn, meet: along.meet, at: along.at) }
        /// Whether it was said about this one as it is now. It counts until the time is more than ten minutes away from what they were told, or the place is another one.
        func isAbout(_ along: Along) -> Bool { id == along.id && Along.isClose(meet, along.meet) && (at ?? along.at) == along.at }
    }

    /// As many to one friend, and as many answers. And up to this far from what somebody was told, it's still the same time.
    static let most = 3, close: TimeInterval = 600
    /// Nobody plans farther ahead than a week, and it can be a day later already where a friend is.
    static let farthest: TimeInterval = 8 * 86_400
    public static func isClose(_ a: Date, _ b: Date) -> Bool { abs(a.timeIntervalSince(b)) <= close }
    /// Whether somebody who knows of one of them knows enough about the other: the same thing at the same place, and nearly at the same time.
    public func isSame(as other: Along) -> Bool { what == other.what && place == other.place && at == other.at && isOff == other.isOff && Self.isClose(meet, other.meet) }
    /// What they've said to it. Nil while they haven't, and once it has moved away from what they said it about.
    func said(in answers: [Answer]) -> Bool? { answers.last { $0.isAbout(self) }?.isIn }

    // MARK: Somebody else's words

    /// How many characters a board has room for, and how many bytes a knock has. What somebody types in the app is never longer than the first of these.
    static let longest = (what: (characters: 48, bytes: 192), place: (characters: 80, bytes: 320))
    /// On one line, with nothing in it that nobody sees, and with no way to reach anybody. Nil when there's nothing left to read, or when it's something nobody should have to.
    /// What can only be an address goes whole. "St.Johns" is a place and "evil.example" is an address, so both of those get a space after the dot, and then neither leads anywhere.
    static func tidy(_ text: String, _ longest: (characters: Int, bytes: Int)) -> String? {
        let all = Me.cleaned(text, longest: 4000, most: 16_000).split(separator: " ").filter { word in !["//", "www.", "@"].contains { word.lowercased().contains($0) } }
        guard Manners.keeps(all.joined(separator: " ")) else { return nil }
        let apart = all.joined(separator: " ").replacing(#/([\p{L}\p{N}])\.(?=\p{L}{2})/#) { "\($0.1). " }
        let short = Me.cleaned(apart.split(separator: " ").filter { !Backed.saysWhere(String($0)) }.joined(separator: " "), longest: longest.characters, most: longest.bytes)
        return short.contains { $0.isLetter || $0.isNumber } && !Backed.saysWhere(short) && Manners.keeps(short) ? short : nil
    }

    // MARK: The way a letter has it

    enum CodingKeys: String, CodingKey { case id, what = "for", place, at, meet, zone, isOff = "off" }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self), id = try c.decode(String.self, forKey: .id), at = try Self.dot(c.decode(String.self, forKey: .at))
        guard let at, Data(base64url: id, count: 16) != nil else { throw DecodingError.dataCorruptedError(forKey: .at, in: c, debugDescription: "") }
        self.init(id: id, what: c.maybe(.what), place: c.maybe(.place), at: at, meet: try c.time(.meet), zone: c.maybe(.zone), isOff: c.maybe(.isOff) ?? false)
    }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self); try c.encode(id, forKey: .id); try c.encodeIfPresent(what, forKey: .what); try c.encodeIfPresent(place, forKey: .place)
        try c.encode(Self.text(at), forKey: .at); try c.encode(Int(meet.timeIntervalSince1970), forKey: .meet); try c.encodeIfPresent(zone, forKey: .zone); if isOff { try c.encode(true, forKey: .isOff) }
    }
    fileprivate static func text(_ at: Dot) -> String { String(format: "%.5f,%.5f", at.latitude, at.longitude) }
    fileprivate static func dot(_ text: String) -> Dot? {
        guard let m = text.wholeMatch(of: /(-?[0-9]{1,2}\.[0-9]{5}),(-?[0-9]{1,3}\.[0-9]{5})/), let latitude = Double(String(m.1)), let longitude = Double(String(m.2)), abs(latitude) <= 85, abs(longitude) <= 180 else { return nil }
        return Dot(latitude, longitude)
    }
}
extension Along.Answer {
    enum CodingKeys: String, CodingKey { case id, isIn = "in", meet, at }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self); id = try c.decode(String.self, forKey: .id); isIn = try c.decode(Bool.self, forKey: .isIn); meet = try c.time(.meet); at = Along.dot(try c.decode(String.self, forKey: .at))
        guard at != nil, Data(base64url: id, count: 16) != nil else { throw DecodingError.dataCorruptedError(forKey: .id, in: c, debugDescription: "") }
    }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self); try c.encode(id, forKey: .id); try c.encode(isIn, forKey: .isIn); try c.encode(Int(meet.timeIntervalSince1970), forKey: .meet); try c.encodeIfPresent(at.map(Along.text), forKey: .at)
    }
}
extension KeyedDecodingContainer {
    /// Whole seconds since the first day of 1970, and none that a calendar would choke on.
    fileprivate func time(_ key: Key) throws -> Date {
        let seconds = try decode(Int.self, forKey: key); guard 1..<(1 << 33) ~= seconds else { throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "") }
        return Date(timeIntervalSince1970: Double(seconds))
    }
}

/// Something about a time to meet, which is worth nothing once that has passed.
protocol Timely { var id: String { get }; var meet: Date { get }; var isOff: Bool { get } }
extension Along: Timely {}
extension Along.Answer: Timely { var isOff: Bool { false } }
extension Array where Element: Timely {
    /// What still counts of these: each once, the way it was said last, and three at most. What's called off makes room first, and then what was said first.
    func left(_ now: Date) -> [Element] {
        var left = enumerated().filter { i, one in one.meet > now && one.meet < now + Along.farthest && !self[(i + 1)...].contains { $0.id == one.id } }.map(\.element)
        while left.count > Along.most { left.remove(at: left.firstIndex(where: \.isOff) ?? 0) }
        return left
    }
    /// With this one at the end, in the place of what had the same id.
    func with(_ new: Element) -> [Element] { filter { $0.id != new.id } + [new] }
}

// MARK: - A knock

/// What a knock says: an invitation without where that is on the map, and what's become of it. There's no name in it, because a phone knows who rings with which bell.
struct Knock: Lettered, Hashable, Sendable {
    /// The first three are from whoever asked, and the other two from whoever was asked.
    enum News: String, Codable, CaseIterable, Sendable { case asks, moved, off, isIn = "in", cant; var isAnswer: Bool { self == .isIn || self == .cant } }
    let id: String, news: News, what, place: String?, meet: Date, zone: String?
    init(_ news: News, _ along: Along) { id = along.id; self.news = news; what = along.what; place = along.place; meet = along.meet; zone = along.zone }

    enum CodingKeys: String, CodingKey { case id, news = "is", what = "for", place, meet, zone }
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self); news = try c.decode(News.self, forKey: .news)
        // The same look at every word as for the invitation itself.
        let along = Along(id: try c.decode(String.self, forKey: .id), what: c.maybe(.what), place: c.maybe(.place), at: Dot(0, 0), meet: try c.time(.meet), zone: c.maybe(.zone)); (id, what, place, meet, zone) = (along.id, along.what, along.place, along.meet, along.zone)
        guard Data(base64url: id, count: 16) != nil else { throw DecodingError.dataCorruptedError(forKey: .id, in: c, debugDescription: "") }
    }
    func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self); try c.encode(id, forKey: .id); try c.encode(news, forKey: .news); try c.encodeIfPresent(what, forKey: .what); try c.encodeIfPresent(place, forKey: .place)
        try c.encode(Int(meet.timeIntervalSince1970), forKey: .meet); try c.encodeIfPresent(zone, forKey: .zone)
    }
}
/// Something friends have asked each other along to.
public struct Invite: Hashable, Identifiable, Sendable {
    public let friend: Friend.ID, along: Along
    /// What was said to it: in, or can't. Nil until something was, and nobody hears more than that.
    public let isIn: Bool?
    /// Of one of yours, whether their phone was told. Without that they see it when they open the app.
    public let hasRung: Bool
    public var id: Along.ID { along.id }
    public init(friend: Friend.ID, along: Along, isIn: Bool? = nil, hasRung: Bool? = nil) { self.friend = friend; self.along = along; self.isIn = isIn; self.hasRung = hasRung ?? false }
}
/// All that whoever opens a knock on this phone may know: for each friend a name, and the key of the bell they ring here.
public struct Knocker: Codable, Equatable, Sendable {
    /// What the keychain calls the one place where they lie. The app leaves them there, and what opens a knock looks at them.
    public static let place = "app.sweetwalk.knocks"
    public let name: String, key: Data
    public init(name: String, key: Data) { self.name = name; self.key = key }
}
/// What Apple calls a phone, and which of Apple's two services knows it by that. A copy that Xcode put there belongs to the one for trying things out.
public struct PhoneName: Codable, Hashable, Sendable {
    public let bytes: Data, isTest: Bool
    public init(_ bytes: Data, isTest: Bool) { self.bytes = bytes; self.isTest = isTest }
    /// Whether a copy of the app belongs to that one. It says so in the file that lets it run on this phone, and a copy from TestFlight or the App Store has no such file.
    public static func isTest(profile: Data?) -> Bool {
        // It's a list in plain letters with a signature around it, and the signature is nothing that could be read as text.
        guard let text = profile.map({ String(decoding: $0, as: UTF8.self) }), let said = text.firstMatch(of: /<key>aps-environment<\/key>\s*<string>(\w+)<\/string>/) else { return false }
        return said.1 == "development"
    }
}

/// What a phone shows once somebody has knocked.
public struct Heard: Equatable, Sendable {
    /// Every knock comes with this and nothing else, so it's what stands there until one has been opened, and when it can't be. `edge/push.mjs` sends the same.
    public static let unopened = "A friend asked you along"
    /// What comes along with one, by the names `edge/push.mjs` gives them.
    public static let about = "about", knock = "knock"
    /// The two answers below a question, by the names iOS gives them back by, and what iOS knows the pair of them as.
    public enum Reply: String, CaseIterable, Sendable { case isIn = "in", cant }
    public static let question = "along"
    /// Nil once the time to meet has passed. Then nothing is said about it any more, and the phone stays quiet.
    public let note: Words.Note?
    /// Which invitation that is, and the time it was for, so that an answer is about what stood there.
    public let id: Along.ID, meet: Date
    /// Whether it's a question.
    public let isAsked: Bool
    /// What a tap below it says.
    public func answer(_ isIn: Bool) -> Along.Answer { Along.Answer(id: id, isIn: isIn, meet: meet) }

    #if canImport(CryptoKit)
    /// `about` and `knock` are what came along. Nil when none of these keys opens it.
    public init?(about: String?, knock: String?, from knockers: [Knocker], words: Words, now: Date) {
        guard let about = about.flatMap({ Data(base64url: $0, count: 16) }), let bytes = knock.flatMap({ Data(base64url: $0, count: Box.knocked) }) else { return nil }
        for who in knockers {
            guard let name = Me.tidy(who.name), let text = Box.heard(bytes, about: about, with: who.key), let knock = Knock(text, 1) else { continue }
            note = now < knock.meet && knock.meet < now + Along.farthest ? words.note(knock, from: name, now: now) : nil
            id = knock.id; meet = knock.meet; isAsked = note != nil && (knock.news == .asks || knock.news == .moved); return
        }
        return nil
    }
    #endif
}
/// What whoever opens knocks on this phone puts on a notification, and what has rung here already. Somebody could play an old knock again, and by then it needn't be so any more.
public struct Rung: Codable, Equatable, Sendable {
    /// About each invitation the prints of all that rang, and of what the last one said. That's kept for as long as any of them could still say something.
    private struct About: Codable, Equatable, Sendable { var rang: Set<String> = [], last = "", until = Date.distantPast }
    private var all: [String: About] = [:]
    public init() {}

    public struct Shows: Equatable, Sendable {
        /// Nil leaves the sentence it came with, the one that names nobody.
        public var note: Words.Note?
        /// Without a sound, and the screen stays dark: there's nothing new in it.
        public var isQuiet = false
        /// It's a question, so the two answers go below it.
        public var isAsked = false
    }
    #if canImport(CryptoKit)
    public mutating func shows(about: String?, knock: String?, from knockers: [Knocker], words: Words, now: Date) -> Shows {
        // Until the phone was unlocked for the first time nobody here can open anything, and a friend may well have asked.
        guard let about, let knock, let heard = Heard(about: about, knock: knock, from: knockers, words: words, now: now) else { return Shows() }
        all = all.filter { $0.value.until > now }; guard let note = heard.note else { return Shows(isQuiet: true) }
        var here = all[about] ?? About(); let said = Box.print(of: Data("\(note.title)\n\(note.body)".utf8)), isTheSame = here.last == said, isNew = here.rang.insert(Box.print(of: Data(knock.utf8))).inserted
        guard isNew || isTheSame else { return Shows(isQuiet: true) }
        here.last = said; here.until = max(here.until, heard.meet); all[about] = here
        return Shows(note: note, isQuiet: isTheSame, isAsked: heard.isAsked)
    }
    #endif
}

// MARK: - In words

extension Words {
    /// "Maya: Dumplings at Lucky Fold, tomorrow (Monday) at 12:10. Coming?" The name goes on top, as it does with a message.
    func note(_ knock: Knock, from name: String, now: Date) -> Note {
        let plan = meeting(knock.what, knock.place, meeting(knock.meet, zone: knock.zone, now: now, lasts: true))
        return switch knock.news {
        case .asks: Note(title: name, body: say("\(plan). Coming?"))
        case .moved: Note(title: say("\(name) moved it"), body: say("\(plan). Coming?"))
        case .off: Note(title: say("\(name) called it off"), body: say("\(plan)."))
        case .isIn: Note(title: say("\(name)'s in"), body: say("\(plan)."))
        case .cant: Note(title: say("\(name) can't"), body: say("\(plan)."))
        }
    }
    /// "Dumplings at Lucky Fold, tomorrow at 12:10"
    public func meeting(_ along: Along, now: Date) -> String { meeting(along.what, along.place, meeting(along.meet, zone: along.zone, now: now)) }
    private func meeting(_ what: String?, _ place: String?, _ when: String) -> String {
        // What was ready to tap is said in the language of whoever reads it.
        switch (what.map { Typed.again($0).capitalizedFirst }, place) {
        case (let what?, let place?): say("\(what) at \(place), \(when)")
        case (let what?, nil): say("\(what), \(when)")
        case (nil, let place?): say("Meet at \(place), \(when)")
        case (nil, nil): say("A walk together, \(when)")
        }
    }
    /// When to meet, by the clock of whoever reads it, and by the one there if that's another.
    /// Nobody has it on their own board before their eyes, so an hour that could be in the morning or in the evening says which. A notification can lie there until the next day, so one that `lasts` says which day tomorrow is.
    func meeting(_ meet: Date, zone: String?, now: Date, lasts: Bool = false) -> String {
        let hour = calendar.component(.hour, from: meet), day = day(of: meet, now: now)
        let weekday = meet.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).weekday(.wide))
        var said = day == nil ? say("today \(at(meet))") : lasts && day == say("tomorrow") ? say("tomorrow (\(weekday)) \(at(meet))") : when(meet, now: now)
        if !is24 { switch hour { case 5..<10: said = say("\(said) in the morning"); case 10..<17: break; case 17: said = say("\(said) in the afternoon"); case 18..<22: said = say("\(said) in the evening"); default: said = say("\(said) at night") } }
        guard let there = zone.flatMap(TimeZone.init(identifier:)), there.secondsFromGMT(for: meet) != calendar.timeZone.secondsFromGMT(for: meet) else { return said }
        var words = self; words.calendar.timeZone = there; return say("\(said) (\(words.time(meet)) there)")
    }
}
