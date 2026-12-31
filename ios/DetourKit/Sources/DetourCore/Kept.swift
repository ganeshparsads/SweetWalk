import Foundation

/// What this phone remembers about friends, so there's something to show without a connection, and nothing is lost when a server was emptied.
struct Kept: Codable, Equatable, Sendable {
    /// The prints of your keys. When one is missing, another device of yours has thrown it away, and everything with it.
    var keys: Set<String> = []
    var book = Book()
    /// The highest number seen in each box, and the day each letter of yours was last written.
    var seen: [String: Int] = [:], wrote: [String: Int] = [:]
    /// By friendship: their newest letter, and yours to them. Whoever is silent had no letter there the last time.
    var theirs: [String: Shown] = [:], yours: [String: Shown] = [:], silent: Set<String> = []
    /// The prints of letters nobody answered for. You were told that nothing has changed, so if one did get there it doesn't count. `emptied` is for a friend's box that this phone has emptied itself.
    var unsure: [String: String] = [:]
    static let emptied = "emptied"
    /// Whose links you've opened, the newest first, and each yes that may have got there.
    var invitations: [Invitation] = [], yeses: [String: Yes] = [:]
    /// What Apple calls this phone, as long as it may show anything, and the bells it hangs on, by their address.
    var phone: PhoneName?, hung: [Hung]?
    /// What this phone has told friends' phones, or still has to.
    var rings: [Ring]?

    struct Invitation: Codable, Equatable, Sendable { var id: Friend.ID, link: Data, from: Hello }
    /// The very letter, because the same one again is as good as once and another one isn't.
    struct Yes: Codable, Equatable, Sendable { var to: Invitation, key, letter: Data }
    struct Hung: Codable, Equatable, Sendable { var bell: String, phone: PhoneName, day: Int }
    /// Which friendship it's for, what it's about, and whether it rang there. That's nil until somebody has said so, and it's tried again a few times.
    struct Ring: Codable, Equatable, Sendable { var tie: String, news: Knock.News, along: Along, hasRung: Bool? = nil, tries = 0 }

    /// Without friendships that are over and all that was known about them. `boxes` are the ones still in use.
    mutating func tidy(boxes: Set<String>, bells: Set<String>) {
        book = book.tidied()
        func still<T>(_ all: [String: T]) -> [String: T] { all.filter { book.friends[$0.key] != nil } }
        func used<T>(_ all: [String: T]) -> [String: T] { all.filter { boxes.contains($0.key) } }
        theirs = still(theirs); yours = still(yours); silent = silent.filter { book.friends[$0] != nil }; seen = used(seen); wrote = used(wrote); unsure = used(unsure)
        hung = hung?.filter { bells.contains($0.bell) }; rings = rings?.filter { book.friends[$0.tie] != nil }
    }

    /// When both of you sent a link there are two friendships with one person, and the first that has a letter counts. Both of you come to the same.
    func tie(with print: String) -> String? { let all = book.ties(with: print); return all.first { !silent.contains($0) && theirs[$0] != nil } ?? all.first }
    /// Everything somebody has from you.
    func shown(to id: String, _ days: Days) -> Shown {
        Shown(name: book.me?.name, picture: book.me?.picture ?? 0, walks: Array(book.walks), sweet: yours[id]?.sweet ?? [], asked: yours[id]?.asked, along: yours[id]?.along ?? [], answers: yours[id]?.answers ?? []).now(days)
    }

    /// Writes down what a friend's phone should be told, unless it has been. Something that moves by less than ten minutes from what it was told last is still the same, however often it does.
    mutating func owe(_ news: Knock.News, _ along: Along, in tie: String) {
        let was = told(along.id, in: tie, isAnswer: news.isAnswer); var next = Ring(tie: tie, news: news, along: along)
        if let was, was.along.isSame(as: along), !news.isAnswer || was.news == news {
            // Nobody has heard of the old time yet, so the new one goes out.
            guard was.hasRung == nil else { return }; next.news = was.news; next.tries = was.tries
        } else if news == .asks, was?.hasRung == true, was?.news != .off { next.news = .moved }
        rings = (rings ?? []).filter { $0 != was } + [next]
    }
    /// The last thing a friend's phone was told about this one, or should be.
    func told(_ id: Along.ID, in tie: String, isAnswer: Bool = false) -> Ring? { rings?.last { $0.tie == tie && $0.along.id == id && $0.news.isAnswer == isAnswer } }
    /// Whether that's still what your letter says. Another device of yours may have said something else since.
    func isStillSo(_ ring: Ring) -> Bool {
        if ring.news.isAnswer { return yours[ring.tie]?.answers.contains { $0.isIn == (ring.news == .isIn) && $0.isAbout(ring.along) } ?? false }
        return yours[ring.tie]?.along.contains { $0.id == ring.along.id && $0.isSame(as: ring.along) } ?? false
    }

    /// All of it the way the screens want it, and the days the way this phone writes them.
    func friends(_ days: Days) -> Friends {
        var all = Friends(me: book.me.flatMap { Me($0.name, picture: (0..<Me.pictures).contains($0.picture) ? $0.picture : 0) })
        func seen(_ walk: String, _ name: String, _ picture: Int) -> Glimpse? {
            guard let (day, kind) = Days.parts(walk), let here = days.here(day), let lure = Lure.allCases.first(where: { "\($0)" == kind }) else { return nil }
            return Glimpse(name: name, picture: picture, kind: lure, day: here)
        }
        func inOrder(_ a: Friend, _ b: Friend) -> Bool { (a.name.lowercased(), a.id) < (b.name.lowercased(), b.id) }
        let people = Set(book.friends.values.map(\.print)).compactMap { print in tie(with: print).map { (id: $0, tie: book.friends[$0]!) } }.map { id, tie in
            let said = theirs[id]; return (id: id, who: Friend(id: tie.print, name: said?.name ?? tie.name, picture: said?.name == nil ? tie.picture : said!.picture))
        }.sorted { inOrder($0.who, $1.who) }
        for (id, who) in people {
            let theirs = theirs[id]?.now(days), yours = yours[id]?.now(days); all.people.append(who)
            for walk in theirs?.walks ?? [] { if let seen = seen(walk, who.name, who.picture) { all.walks.append(FriendWalk(id: "\(who.id) \(walk)", friend: who.id, seen: seen, isSweet: yours?.sweet.contains(walk) ?? false)) } }
            if let me = all.me { for walk in theirs?.sweet ?? [] where book.walks.contains(walk) { if let seen = seen(walk, me.name, me.picture) { all.sweets.append(Friends.Sweet(friend: who.id, seen: seen)) } } }
            for one in yours?.along ?? [] where !one.isOff { all.asks.append(Invite(friend: who.id, along: one, isIn: one.said(in: theirs?.answers ?? []), hasRung: told(one.id, in: id)?.hasRung)) }
            for one in theirs?.along ?? [] { all.asksYou.append(Invite(friend: who.id, along: one, isIn: one.said(in: yours?.answers ?? []))) }
            if yours?.asked != nil { all.asked.insert(who.id) }
            // An older version of the app only says that they asked, and not what for.
            if theirs?.asked != nil, theirs?.along.isEmpty == true { all.askedYou.append(who.id) }
            if book.friends.values.contains(where: { $0.print == who.id && $0.maker && $0.since == days.today }) { all.saidYes.append(who.id) }
        }
        // They're in order already, so of two on the same day the first stays first.
        all.walks = all.walks.enumerated().sorted { ($1.element.seen.day, $0.offset) < ($0.element.seen.day, $1.offset) }.map(\.element)
        all.sweets = all.sweets.enumerated().sorted { ($1.element.seen.day, $0.offset) < ($0.element.seen.day, $1.offset) }.map(\.element)
        all.asks.sort { ($0.along.meet, $0.id) < ($1.along.meet, $1.id) }; all.asksYou.sort { ($0.along.meet, $0.id) < ($1.along.meet, $1.id) }
        if let me = all.me { all.shown = days.walks(book.walks).compactMap { seen($0, me.name, me.picture) } }
        all.isWaiting = !book.links.isEmpty
        all.invitations = invitations.map { Friend(id: $0.id, name: $0.from.name, picture: $0.from.picture) }
        all.blocked = book.blocked.filter { Book.isBlocked($0.value) }.map { Friend(id: $0.key, name: $0.value.name, picture: $0.value.picture) }.sorted(by: inOrder)
        return all
    }
}

/// The file itself: what's sealed, boxes that still have to be emptied, and whether everything is to be forgotten and hasn't been yet.
struct OnFile: Codable, Equatable {
    var sealed: Data?, left: [Leftover] = [], isOver: Bool?
    /// A box nobody needs any more, or one's own that gets a last word. Where it is and the word that empties it say nothing about anybody, and they work once the keys are gone. After `day` and 60 more the server has thrown it away by itself.
    /// The same goes for a bell.
    struct Leftover: Codable, Equatable, Sendable { var at, word: Data, day: Int, last: Data? = nil, isBell: Bool? = nil }
}

#if canImport(CryptoKit)
import CryptoKit

/// One of your keys, and the box your own devices share by it.
struct Own: Sendable {
    let key: any FriendKey, print: String, box: Box
    /// Seals the file on this phone. Without the key in the keychain it's noise, wherever a copy of it ends up.
    private let file: Data
    init(_ key: any FriendKey) throws {
        let secret = try Box.agreed(key, key.open); self.key = key; print = Box.print(of: key.open); box = Box(secret, .own); file = Box.derived(from: secret, Data("sweet walk friends 1, this phone, key".utf8))
    }
    func sealed(_ kept: Kept) -> Data? { (try? JSONEncoder().encode(kept)).flatMap { try? ChaChaPoly.seal($0, using: SymmetricKey(data: file)).combined } }
    func opened(_ bytes: Data) -> Kept? { (try? ChaChaPoly.open(ChaChaPoly.SealedBox(combined: bytes), using: SymmetricKey(data: file))).flatMap { try? JSONDecoder().decode(Kept.self, from: $0) } }
}
#endif
