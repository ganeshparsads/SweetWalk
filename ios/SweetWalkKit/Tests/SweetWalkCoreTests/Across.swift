import Foundation
import Synchronization
import Testing
@testable import SweetWalkCore

#if os(macOS)
/// The server's own code, in a Node beside these tests, and somebody there who shares no line with this app. `test/across.mjs` is the other end.
/// Without Node these tests fail. Leaving them out would only look as if everything was fine.
final class Across: @unchecked Sendable {
    static let shared = Across()
    struct Order: Encodable, Sendable {
        var id = 0, world: Int, now: Int
        let does: String
        var body: String? = nil, name: String? = nil, picture: Int? = nil, what: String? = nil, say: String? = nil
        enum CodingKeys: String, CodingKey { case id, world, now, does = "do", body, name, picture, what, say }
    }
    struct Reply: Decodable, Sendable { var id: Int, status: Int?, body: String?, trouble: String? }
    struct Trouble: Error { var what: String }

    private struct State { var buffer = Data(), waiting: [Int: CheckedContinuation<Reply, any Error>] = [:], last = 0, isGone = false }
    private let state = Mutex(State()), oneByOne = Mutex(()), node = Process(), orders = Pipe(), replies = Pipe()

    private init() {
        node.executableURL = URL(filePath: "/usr/bin/env"); node.arguments = ["node", "--no-warnings", "test/across.mjs"]; node.currentDirectoryURL = repo
        var all = ProcessInfo.processInfo.environment; all["PATH"] = (all["PATH"].map { $0 + ":" } ?? "") + "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"; node.environment = all
        node.standardInput = orders; node.standardOutput = replies
        replies.fileHandleForReading.readabilityHandler = { [self] in heard($0.availableData) }
        // If it ends early, the tests should say so, and not end with it.
        signal(SIGPIPE, SIG_IGN)
        do { try node.run() } catch { state.withLock { $0.isGone = true } }
    }
    private func heard(_ data: Data) {
        let (replies, lost) = state.withLock { state -> ([Reply], [CheckedContinuation<Reply, any Error>]) in
            // Nothing at all means that it has ended.
            guard !data.isEmpty else { state.isGone = true; defer { state.waiting = [:] }; return ([], Array(state.waiting.values)) }
            state.buffer.append(data); var all: [Reply] = []
            while let end = state.buffer.firstIndex(of: 10) { if let one = try? JSONDecoder().decode(Reply.self, from: state.buffer[..<end]) { all.append(one) }; state.buffer = Data(state.buffer[(end + 1)...]) }
            return (all, [])
        }
        if data.isEmpty { self.replies.fileHandleForReading.readabilityHandler = nil }
        for one in lost { one.resume(throwing: Trouble(what: "Node isn't there, or it has ended. These tests need it, because they run the server's own code.")) }
        for one in replies { state.withLock { $0.waiting.removeValue(forKey: one.id) }?.resume(with: one.trouble.map { .failure(Trouble(what: $0)) } ?? .success(one)) }
    }
    func order(_ order: Order) async throws -> Reply {
        try await withCheckedThrowingContinuation { answer in
            let line = state.withLock { state -> Data? in
                guard !state.isGone else { return nil }
                state.last += 1; var order = order; order.id = state.last; state.waiting[order.id] = answer; return try! JSONEncoder().encode(order) + [10]
            }
            guard let line else { return answer.resume(throwing: Trouble(what: "Node isn't there. These tests need it, because they run the server's own code.")) }
            // An order is longer than what a pipe takes in one piece, so two at once would end up in each other.
            oneByOne.withLock { _ in try? orders.fileHandleForWriting.write(contentsOf: line) }
        }
    }
}

/// A server of its own for each test, the time there, and the people.
final class World: Sendable {
    private static let last = Mutex(0)
    let id = World.last.withLock { $0 += 1; return $0 }
    private let time: Mutex<Date>
    var now: Date { get { time.withLock { $0 } } set { time.withLock { $0 = newValue } } }
    init(_ now: Date = at(11)) { time = Mutex(now) }
    func pass(days: Double) { time.withLock { $0 += days * 86_400 } }

    private func order(_ does: String, _ change: (inout Across.Order) -> Void = { _ in }) async throws -> Across.Reply {
        var order = Across.Order(world: id, now: Int(now.timeIntervalSince1970 * 1000), does: does); change(&order); return try await Across.shared.order(order)
    }
    func ask(_ body: String) async throws -> (status: Int, body: Data) { let said = try await order("ask") { $0.body = body }; return (said.status ?? 0, Data((said.body ?? "").utf8)) }
    struct Row: Decodable { var at, word: String, n: Int, letter: String?, was: String, once, until: Int }
    func kept() async throws -> [Row] { try JSONDecoder().decode([Row].self, from: Data(try await order("kept").body!.utf8)) }
    struct Hanging: Decodable { var at, phone, word: String, apple: String, day: Int?, n, until: Int }
    /// The phones that hang on bells.
    func bells() async throws -> [Hanging] { try JSONDecoder().decode([Hanging].self, from: Data(try await order("bells").body!.utf8)) }
    struct Sleeping: Decodable { var at, phone, word: String, apple: String?, next: Int?, free, until: Int }
    /// The phones that are woken for the coach.
    func wakes() async throws -> [Sleeping] { try JSONDecoder().decode([Sleeping].self, from: Data(try await order("wakes").body!.utf8)) }
    /// Apple knows a phone by this name from now on, or not any more.
    func apple(has phone: PhoneName, isGone: Bool = false) async throws { _ = try await order("phone") { $0.say = phone.bytes.base64url; $0.what = isGone ? "gone" : phone.isTest ? "test" : "live" } }
    /// What Apple gave to a phone, as the text it came in.
    struct Rang: Decodable { var phone, payload: String, about, knock: String? }
    func rang() async throws -> [Rang] { try JSONDecoder().decode([Rang].self, from: Data(try await order("rang").body!.utf8)) }
    /// The server has lost everything.
    func wipe() async throws { _ = try await order("wipe") }
    /// The start of a day, when it throws away what has had its time.
    func ring() async throws { _ = try await order("ring") }
    /// Somebody who isn't this app. What they answer, or see when they look.
    @discardableResult func stranger(_ name: String, _ what: String, _ say: String? = nil) async throws -> String? {
        let said = try await order("person") { $0.name = name; $0.picture = 4; $0.what = what; $0.say = say }.body!
        // A name or a link. Some things only say whether they worked.
        return try? JSONDecoder().decode(String.self, from: Data(said.utf8))
    }
    struct Seen: Decodable, Equatable {
        /// As it stands in the letter, word for word.
        struct Asks: Codable, Equatable { var id: String, `for`, place: String?, at: String, meet: Int, zone: String?; var off: Bool? }
        struct Says: Codable, Equatable { var id: String, `in`: Bool, meet: Int, at: String }
        var name: String, picture: Int, walks, sweet: [String], asked: String?, along: [Asks] = [], answers: [Says] = []
    }
    func strangerSees(_ name: String) async throws -> [Seen] { try JSONDecoder().decode([Seen].self, from: Data(try await order("person") { $0.name = name; $0.picture = 4; $0.what = "look" }.body!.utf8)) }
}

#endif

#if canImport(CryptoKit)
import CryptoKit

/// Keys that are kept for as long as a test runs. The real keychain is never asked. Two devices of one person can have the same one, as two iPhones with the same Apple Account would.
final class Ring: Keyring {
    struct Key: FriendKey {
        let secret: Curve25519.KeyAgreement.PrivateKey
        var open: Data { secret.publicKey.rawRepresentation }
        func agree(with other: Data) throws -> Data { try secret.sharedSecretFromKeyAgreement(with: .init(rawRepresentation: other)).withUnsafeBytes { Data($0) } }
    }
    struct Broken: Error {}
    private let state = Mutex<(kept: [Key], isBroken: Bool, made: Int, asked: Int)>(([], false, 0, 0))
    init(_ keys: [Key] = []) { state.withLock { $0.kept = keys } }
    /// The keychain doesn't answer, as before a phone was unlocked for the first time.
    var isBroken: Bool { get { state.withLock { $0.isBroken } } set { state.withLock { $0.isBroken = newValue } } }
    var made: Int { state.withLock { $0.made } }
    /// How often anybody has looked in here.
    var asked: Int { state.withLock { $0.asked } }
    var kept: [Key] { get { state.withLock { $0.kept } } set { state.withLock { $0.kept = newValue } } }
    func keys() throws -> [any FriendKey] { try state.withLock { $0.asked += 1; if $0.isBroken { throw Broken() }; return $0.kept } }
    func new() throws -> any FriendKey { try state.withLock { if $0.isBroken { throw Broken() }; let key = Key(secret: .init()); $0.kept.append(key); $0.made += 1; return key } }
    func once() -> any FriendKey { Key(secret: .init()) }
    func lose(_ key: any FriendKey) throws { state.withLock { $0.kept.removeAll { $0.open == key.open } } }
}
/// The file on somebody's phone.
final class Desk: Drawer {
    private let file = Mutex<Data?>(nil)
    var bytes: Data? { get { file.withLock { $0 } } set { file.withLock { $0 = newValue } } }
    func load() -> Data? { bytes }
    func save(_ new: Data) { bytes = new }
    func clear() { bytes = nil }
}
#endif

#if os(macOS)
/// Counts from nothing, whoever asks.
final class Count: Sendable { private let n = Mutex(0); func next() -> Int { n.withLock { $0 += 1; return $0 - 1 } } }
/// The way from one phone to the server, and all that can go wrong on it.
final class Wire: Carrier {
    enum Fault { /// The ask never gets there.
        case lost, /// It gets there, and the answer doesn't come back.
        mute, /// Somebody on the way, or the server itself, says something else.
        says(Data), /// It's too busy, or doesn't want to.
        refuses(Int), /// Nothing comes back, for as long as this lasts.
        hangs }
    struct Asked { let does: String, boxes: [String], n: Int?, line: String, body: String }
    let world: World
    private let state = Mutex<(asked: [Asked], fault: (@Sendable (Asked) -> Fault?)?)>(([], nil))
    init(_ world: World) { self.world = world }
    var asked: [Asked] { state.withLock { $0.asked } }
    var lines: [String] { asked.map(\.line) }
    /// What goes wrong with an ask, or nil. It's asked for each, and once more for one that goes out again.
    func fail(_ fault: (@Sendable (Asked) -> Fault?)?) { state.withLock { $0.fault = fault } }
    func forget() { state.withLock { $0.asked = [] } }
    func carry(_ ask: Data, line: String) async throws -> (status: Int, body: Data) {
        let said = try JSONSerialization.jsonObject(with: ask) as! [String: Any], body = String(decoding: ask, as: UTF8.self)
        let one = Asked(does: said["do"] as! String, boxes: said["boxes"] as? [String] ?? [said["box"] as! String], n: said["n"] as? Int, line: line, body: body)
        let fault = state.withLock { $0.asked.append(one); return $0.fault }?(one)
        if case .hangs = fault { while case .hangs = state.withLock({ $0.fault })?(one) { try await Task.sleep(for: .milliseconds(2)) }; throw URLError(.timedOut) }
        switch fault { case .lost: throw URLError(.notConnectedToInternet); case .refuses(let status): return (status, Data("Not here".utf8)); case .says(let data): return (200, data); case .mute, .hangs, nil: break }
        let answer = try await world.ask(body)
        if case .mute = fault { throw URLError(.networkConnectionLost) }
        return answer
    }
}
/// One device of somebody's.
struct Phone: Sendable {
    let world: World, ring: Ring, desk: Desk, wire: Wire, crew: Letters
    /// What Apple calls it. Nobody can ring it before `mayShow`.
    let name = PhoneName(Data((0..<32).map { _ in UInt8.random(in: 0...255) }), isTest: false)
    /// With somebody else's `ring` it's another device of theirs. `late` is how far off its clock is, and `desk` what's on it already.
    init(_ world: World, ring: Ring = Ring(), desk: Desk = Desk(), calendar: Calendar = cal, late: TimeInterval = 0) {
        self.world = world; self.ring = ring; self.desk = desk; let wire = Wire(world); self.wire = wire
        crew = Letters(page: URL(string: "https://friends.example/friend")!, ring: ring, carrier: wire, drawer: desk, now: { world.now - late }, calendar: { calendar })
    }
    /// The app was closed and opened again.
    func again(calendar: Calendar = cal) -> Phone { Phone(world, ring: ring, desk: desk, calendar: calendar) }
    @discardableResult func call(_ name: String, _ picture: Int = 1) async throws -> Phone { _ = try await crew.does(.call(Me(name, picture: picture)!)); return self }
    /// By this phone's own calendar.
    @discardableResult func show(_ kind: Lure, _ day: String = "2026-05-12") async throws -> Friends { let me = try #require(await crew.known()?.me); return try await crew.does(.show(Glimpse(name: me.name, picture: me.picture, kind: kind, day: day))) }
    /// Its owner has said yes to notifications, or takes that back.
    @discardableResult func mayShow(_ isSo: Bool = true) async throws -> Phone { try await world.apple(has: name); await crew.hears(as: isSo ? name : nil); return self }
    /// What has rung here so far, the way whoever opens a knock on this phone says it.
    func heard(_ words: Words = Words(calendar: cal, locale: Locale(identifier: "en_US")), now: Date? = nil) async throws -> [Heard?] {
        let who = try #require(await crew.knockers()); return try await world.rang().filter { $0.phone == name.bytes.base64url }.map { Heard(about: $0.about, knock: $0.knock, from: who, words: words, now: now ?? world.now) }
    }
    /// Makes the two friends, all the way: a link, a yes, and a look on both sides.
    func befriend(_ other: Phone) async throws {
        let link = try await crew.link(), who = try #require(try await other.crew.open(link).invitations.first); _ = try await other.crew.does(.answer(who.id, true)); _ = try await crew.look(); _ = try await other.crew.look()
    }
}
#endif

#if os(macOS)
extension Phone {
    /// The stand-in's towns once more, with real people who've left letters on a real server. The link is one that somebody there has given you.
    static func town(_ town: StandIn.Town, _ now: Date = at(11)) async throws -> (phone: Phone, link: URL) {
        let world = World(now), phone = Phone(world); func link(from name: String) async throws -> URL { URL(string: try #require(try await world.stranger(name, "link")))! }
        guard ![.nobody, .used].contains(town) else {
            let link = try await link(from: "Sam"); if town == .used { try await world.stranger("Maya", "yes", link.absoluteString) }; return (phone, link)
        }
        try await phone.call("Jo", 7); let days = Days(now, cal), monday = Week.days(of: now, calendar: cal).count { $0 <= now } - 1
        for (name, walks) in [("Maya", [(0, "food"), (1, "green"), (2, "books")]), ("Priya", [(0, "food"), (2, "shows")]), ("Jo", [(1, "green")]), ("Sam", [(1, "friend"), (3, "games")])] {
            if town == .invited, name == "Sam" { _ = try await phone.crew.open(link(from: name)); continue }
            try await world.stranger(name, "yes", phone.crew.link().absoluteString); _ = try await phone.crew.look()
            for (ago, kind) in walks { let day = days.written(Stall.key(cal.date(byAdding: .day, value: -min(ago, monday), to: now)!, cal))!; try await world.stranger(name, "show", "\(day) \(kind)") }
        }
        if town == .asked {
            // One has the version from before there were invitations, and the other one this.
            let noon = cal.date(bySettingHour: 12, minute: 10, second: 0, of: cal.date(byAdding: .day, value: 1, to: now)!)!
            try await world.stranger("Priya", "claim", #"{"asked":"\#(days.today)"}"#); try await world.stranger("Maya", "asks", String(decoding: JSONEncoder().encode(lunch(noon)), as: UTF8.self))
        }
        if town == .joined { try await phone.show(.food); _ = try await world.strangerSees("Maya"); try await world.stranger("Maya", "sweet", "2026-05-12 food") }
        _ = try await phone.crew.look(); let last = try await link(from: "Sam")
        if town == .away { phone.wire.fail { _ in .lost } }; if town == .drops { phone.wire.fail { $0.does == "read" ? nil : .lost } }
        return (phone, last)
    }
}
#endif
