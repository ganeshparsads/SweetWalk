import Foundation
#if canImport(CryptoKit)
import CryptoKit

/// Takes letters to the server's boxes and brings others back. It knows nothing about friends, and neither does the server.
struct Post: Sendable {
    let carrier: any Carrier
    /// Nobody answered, so nobody knows whether it got there.
    struct Silence: Error {}
    static let atOnce = 40, days = (link: 7, friends: 60), highest = 1 << 53 - 1

    struct Letter: Sendable { let n: Int, bytes: Data; var print: String { Post.print(of: bytes) } }
    /// The boxes somebody has asked about, and what was in them.
    struct Found: Sendable {
        var asked: Set<Data> = [], letters: [Data: Letter] = [:]
        mutating func add(_ more: Found) { asked.formUnion(more.asked); letters.merge(more.letters) { $1 } }
    }
    /// A letter on its way, and what the receipt says about it.
    struct Sent: Sendable {
        let at, word: Data, n: Int, letter: Data, days: Int, line: String
        init(_ letter: Data, _ n: Int, in box: Box, days: Int = Post.days.friends, _ line: String) { at = box.at; word = box.word; self.n = n; self.letter = letter; self.days = days; self.line = line }
        fileprivate init(_ last: Data, in one: OnFile.Leftover, _ line: String) { at = one.at; word = one.word; n = Post.highest; letter = last; days = Post.days.friends; self.line = line }
    }
    /// What becomes of one. `newer` and `taken` mean that something else was there first.
    enum Outcome: String, Decodable, Sendable { case written, newer, taken, empty }

    static func print(of letter: Data) -> String { Data(SHA256.hash(data: letter)).base64url }

    func read(_ boxes: [Data], _ line: String) async throws -> Found {
        var found = Found(), left = boxes[...]
        while !left.isEmpty {
            let some = left.prefix(Self.atOnce); left = left.dropFirst(Self.atOnce)
            let said: Read = try await ask(Asked(does: "read", boxes: some.map(\.base64url)), line); guard said.boxes.count == some.count else { throw Silence() }
            for (at, there) in zip(some, said.boxes) {
                // A server can say anything. A letter that isn't one, or has a number that none can have, counts as none.
                found.asked.insert(at); if let there, 1...Self.highest ~= there.n, let bytes = Data(base64url: there.letter, count: Box.sealed) { found.letters[at] = Letter(n: there.n, bytes: bytes) }
            }
        }
        return found
    }
    func leave(_ one: Sent) async throws -> Outcome {
        try await become(Asked(does: "write", box: one.at.base64url, word: one.word.base64url, n: one.n, letter: one.letter.base64url, days: one.days), one.line)
    }
    /// Side by side, and in the order they came in.
    func leave(_ all: [Sent]) async -> [(Sent, Result<Outcome, any Error>)] { await each(all, leave) }
    enum Cleared { case yes, no, notOurs }
    /// Empties boxes, and leaves a last word where there is one. The server says the same no to a wrong word as to one knock too many, so after a no it takes a look. If there's still a letter and another no, somebody else's word is on that box, and nothing of ours is in it.
    func clear(_ all: [(one: OnFile.Leftover, line: String)]) async -> [(OnFile.Leftover, Cleared)] {
        await each(all) { one, line -> Cleared in
            if let last = one.last { _ = try await leave(Sent(last, in: one, line)); return .yes }
            if one.isBell == true { do { try await takeDown(from: one.at, one.word, line); return .yes } catch is NotDone { return .notOurs } }
            func empty() async throws -> Bool { do { _ = try await become(Asked(does: "empty", box: one.at.base64url, word: one.word.base64url), line); return true } catch is NotDone { return false } }
            if try await empty() { return .yes }
            guard try await !read([one.at], line).letters.isEmpty else { return .yes }
            return try await empty() ? .yes : .notOurs
        }.map { ($0.one, (try? $1.get()) ?? .no) }
    }

    // MARK: Bells

    /// Lets whoever has this bell's key ring this phone, for the next 60 days.
    private func hang(_ phone: PhoneName, on bell: Box, _ line: String) async throws {
        let _: Hangs = try await ask(Asked(does: "bell", box: bell.at.base64url, word: bell.word.base64url, days: Self.days.friends, phone: phone.bytes.base64url, apple: phone.isTest ? "test" : "live"), line)
    }
    /// Takes one phone off a bell, or all of them. A bell that never hung there is down as well.
    private func takeDown(_ phone: PhoneName? = nil, from at: Data, _ word: Data, _ line: String) async throws {
        let _: Hangs = try await ask(Asked(does: "unbell", box: at.base64url, word: word.base64url, phone: phone?.bytes.base64url), line)
    }
    /// True once Apple has taken the knock for a phone. A no is as good as silence at the other end, whatever the reason: no phone hangs there, or it has rung often enough for a day.
    func ring(_ bell: Box, about: Data, _ knock: Data, _ line: String) async throws -> Bool {
        struct Rang: Decodable { enum How: String, Decodable { case rung, silent }; var `is`: How }
        do { let said: Rang = try await ask(Asked(does: "ring", box: bell.at.base64url, word: bell.word.base64url, about: about.base64url, knock: knock.base64url), line); return said.is == .rung } catch is NotDone { return false }
    }
    /// A phone on each of these bells, or off them again, and which of them that worked for.
    func hang(_ phone: PhoneName, on bells: [(bell: Box, line: String)]) async -> [Box] { await each(bells) { try await hang(phone, on: $0.bell, $0.line) }.filter { (try? $1.get()) != nil }.map(\.0.bell) }
    func takeDown(_ bells: [(bell: Box, phone: PhoneName, line: String)]) async -> [Box] { await each(bells) { try await takeDown($0.phone, from: $0.bell.at, $0.bell.word, $0.line) }.filter { (try? $1.get()) != nil }.map(\.0.bell) }
    /// The coach's bell is this phone's own, and nobody else ever rings it: at that half hour our server wakes the app. Nobody else hangs there, so taking it down takes everything.
    func hang(for coach: CoachBell, _ line: String) async throws {
        let _: Hangs = try await ask(Asked(does: "bell", box: coach.at.base64url, word: coach.word.base64url, days: CoachBell.days, phone: coach.phone.bytes.base64url, apple: coach.phone.isTest ? "test" : "live", half: coach.half), line)
    }
    func takeDown(_ coachs: CoachBell, _ line: String) async throws { try await takeDown(from: coachs.at, coachs.word, line) }
    private struct Hangs: Decodable { enum How: String, Decodable { case hung, down }; var `is`: How }

    private struct Asked: Encodable {
        var v = 1
        let does: String
        var boxes: [String]? = nil, box: String? = nil, word: String? = nil, n: Int? = nil, letter: String? = nil, days: Int? = nil
        var phone: String? = nil, apple: String? = nil, about: String? = nil, knock: String? = nil, half: Int? = nil
        enum CodingKeys: String, CodingKey { case v, does = "do", boxes, box, word, n, letter, days, phone, apple, about, knock, half }
    }
    private struct Read: Decodable { struct Lying: Decodable { var n: Int, letter: String }; var boxes: [Lying?] }
    private struct Became: Decodable { var `is`: Outcome }
    private func become(_ asked: Asked, _ line: String) async throws -> Outcome { let said: Became = try await ask(asked, line); return said.is }
    /// Any ask is as good twice as once. When no answer comes, it goes out one more time. 404 is this server's only no.
    private func ask<Answer: Decodable>(_ asked: Asked, _ line: String) async throws -> Answer {
        let body = try JSONEncoder().encode(asked)
        for line in [line, say("The same once more, because no answer came")] {
            guard let (status, said) = try? await carrier.carry(body, line: line) else { continue }
            if status == 200, let answer = try? JSONDecoder().decode(Answer.self, from: said) { return answer }
            if status == 404 { throw NotDone() }
        }
        throw Silence()
    }
    private func each<One: Sendable, Answer: Sendable>(_ all: [One], _ work: @escaping @Sendable (One) async throws -> Answer) async -> [(One, Result<Answer, any Error>)] {
        await withTaskGroup(of: (Int, Result<Answer, any Error>).self) { group in
            for (i, one) in all.enumerated() { group.addTask { do { return (i, .success(try await work(one))) } catch { return (i, .failure(error)) } } }
            var said: [(Int, Result<Answer, any Error>)] = []; for await one in group { said.append(one) }
            return said.sorted { $0.0 < $1.0 }.map { (all[$0.0], $0.1) }
        }
    }
}
#endif
