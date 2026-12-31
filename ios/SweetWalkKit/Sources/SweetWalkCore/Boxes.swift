import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

/// Your key for friends. One half is open, and friends get it. The other never leaves the key, which only says what it agrees on with somebody else's open half.
public protocol FriendKey: Sendable {
    /// 32 bytes.
    var open: Data { get }
    /// 32 bytes that nobody but the two can work out.
    func agree(with other: Data) throws -> Data
}
/// Where that key is kept. The app hands it in, so nothing in here knows where that is, and no test touches a real one.
public protocol Keyring: Sendable {
    /// All of yours. There's one, unless two of your devices each made one before they had heard of each other. An error isn't the same as none.
    func keys() throws -> [any FriendKey]
    /// Makes one and keeps it, for all of your devices. That takes it off this phone, so it's on the receipt first.
    func new() async throws -> any FriendKey
    /// One for a single letter, which nobody keeps.
    func once() -> any FriendKey
    /// Throws it away, on all of your devices.
    func lose(_ key: any FriendKey) throws
}
/// The way to the boxes.
public protocol Carrier: Sendable {
    /// Takes one ask to the door, and brings back whatever the answer is. `line` says in words what goes out, and it's on the receipt before anything does. It throws when there was no answer.
    func carry(_ ask: Data, line: String) async throws -> (status: Int, body: Data)
}
/// One file on this phone. Nothing gets there that says who anybody is, because it was sealed before.
public protocol Drawer: Sendable {
    func load() -> Data?
    func save(_ file: Data) throws
    func clear()
}

extension Data {
    /// The bytes it stands for, if there are exactly this many and they're written the one way there is.
    init?(base64url text: String, count: Int) {
        guard text.utf8.count == (count * 4 + 2) / 3, let bytes = Data(base64Encoded: text.replacing("-", with: "+").replacing("_", with: "/") + String(repeating: "=", count: (4 - text.utf8.count % 4) % 4)), bytes.count == count, bytes.base64url == text else { return nil }
        self = bytes
    }
}

#if canImport(CryptoKit)
/// One place at the server where a letter can lie. Where it is, the word that lets somebody write in it and what seals the letter all come from one secret, so whoever has that needs nothing else, and nobody without it can even find the place.
/// Beside each of the two boxes that friends share hangs a bell, and it's worked out the same way. Whoever reads the box hangs their phone on it, and whoever writes in the box rings it.
/// `shared/friends.json` says how, with examples, and the other end that's tested against it is `test/friend.mjs`.
struct Box: Hashable, Sendable {
    enum What: String { case hello, answer, own, fromMaker = "maker to guest", fromGuest = "guest to maker", ringsGuest = "maker to guest, bell", ringsMaker = "guest to maker, bell" }
    let at, word, key: Data
    init(_ secret: Data, _ what: What) {
        func part(_ name: String, _ size: Int) -> Data { Self.derived(from: secret, Data("sweet walk friends 1, \(what.rawValue), \(name)".utf8), size) }
        at = part("address", 16); word = part("word", 32); key = part("key", 32)
    }

    static func derived(from secret: Data, salt: Data = Data(), _ purpose: Data, _ size: Int = 32) -> Data {
        HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: secret), salt: salt, info: purpose, outputByteCount: size).withUnsafeBytes { Data($0) }
    }
    /// What two friends share, made anew for every friendship out of what their keys agree on and the link.
    static func shared(_ agreed: Data, link: Data, maker: Data, guest: Data) -> Data { derived(from: agreed, salt: link, Data("sweet walk friends 1, friends, ".utf8) + maker + guest) }
    /// What a friendship is called among your own devices.
    static func name(of link: Data) -> String { derived(from: link, Data("sweet walk friends 1, link, name".utf8), 8).base64url }
    /// What somebody is remembered by.
    static func print(of open: Data) -> String { Data(SHA256.hash(data: open)).prefix(16).base64url }
    static func agreed(_ key: any FriendKey, _ other: Data) throws -> Data {
        let agreed = try key.agree(with: other)
        // There are a few open halves that agree on nothing with anybody, and then everybody could work it out.
        guard agreed.count == 32, agreed.contains(where: { $0 != 0 }) else { throw NotDone(.usedUp) }
        return agreed
    }

    // MARK: A letter

    /// Every letter is this long, so its length says nothing. The fullest one there can be fits.
    static let letter = 12_288, sealed = 12_316
    static let version: UInt8 = 1
    /// What's sealed along with a letter and never sent: where it lies, how it's written, and its number. So nobody can put it somewhere else, or an old one in its place.
    private static func about(_ at: Data, _ n: Int) -> Data { at + [Self.version] + withUnsafeBytes(of: UInt64(n).bigEndian) { Data($0) } }
    private func about(_ n: Int) -> Data { Self.about(at, n) }
    private static func filled(_ text: Data, to size: Int) throws -> Data {
        guard text.count <= size else { throw NotDone(.full) }
        return text + Data(repeating: 0x20, count: size - text.count)
    }
    func sealed(_ text: Data, _ n: Int, nonce: Data? = nil) throws -> Data { try Self.seal(text, to: Self.letter, key, about(n), nonce) }
    func opened(_ letter: Data, _ n: Int) -> Data? { letter.count == Self.sealed && n > 0 ? Self.open(letter, key, about(n)) : nil }

    private static func seal(_ text: Data, to size: Int, _ key: Data, _ about: Data, _ nonce: Data?) throws -> Data {
        try ChaChaPoly.seal(filled(text, to: size), using: SymmetricKey(data: key), nonce: nonce.map { try ChaChaPoly.Nonce(data: $0) } ?? ChaChaPoly.Nonce(), authenticating: about).combined
    }
    private static func open(_ letter: Data, _ key: Data, _ about: Data) -> Data? {
        (try? ChaChaPoly.SealedBox(combined: letter)).flatMap { try? ChaChaPoly.open($0, using: SymmetricKey(data: key), authenticating: about) }
    }

    // MARK: A knock

    /// A knock is as long as this, and the fullest one there can be fits. Apple takes no more than 4,096 bytes with everything around it.
    static let knock = 1_024, knocked = 1_052
    /// What a knock says it's about, to somebody who can't open it. The newest one about an invitation takes the place of the one before, and nobody else can tell which invitation that is.
    func about(_ invitation: Along.ID) -> Data { Self.derived(from: key, Data("sweet walk friends 1, knock, \(invitation)".utf8), 16) }
    /// It's sealed along with what it's about, so nobody can say that it's about something else.
    func knock(_ text: Data, about: Data, nonce: Data? = nil) throws -> Data { try Self.seal(text, to: Self.knock, key, Self.about(about, 1), nonce) }
    /// Whoever opens one has the bell's key and nothing else.
    static func heard(_ knock: Data, about: Data, with key: Data) -> Data? { knock.count == knocked && key.count == 32 ? open(knock, key, Self.about(about, 1)) : nil }

    /// A yes. It's sealed for whoever made the link and nobody else, by a key made for this one letter, so somebody who finds the link later can't open it.
    func answer(_ text: Data, link: Data, to maker: Data, once: any FriendKey, nonce: Data? = nil) throws -> Data {
        try once.open + Self.seal(text, to: Self.letter - once.open.count, Self.forMaker(Self.agreed(once, maker), link, once.open, maker), about(1), nonce)
    }
    func answered(_ letter: Data, link: Data, to maker: any FriendKey) -> Data? {
        guard letter.count == Self.sealed else { return nil }
        let once = Data(letter.prefix(32)); guard let agreed = try? Self.agreed(maker, once) else { return nil }
        return Self.open(Data(letter.dropFirst(32)), Self.forMaker(agreed, link, once, maker.open), about(1))
    }
    private static func forMaker(_ agreed: Data, _ link: Data, _ once: Data, _ maker: Data) -> Data { derived(from: agreed, salt: link, Data("sweet walk friends 1, answer, key, ".utf8) + once + maker) }
}
#endif
