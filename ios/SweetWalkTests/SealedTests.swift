import CryptoKit
import Foundation
import Testing
@testable import SweetWalk

/// The phone's end of the link to the runner, against the same messages the runner's end is tested with.
struct SealedTests {
    struct Shared: Decodable {
        struct Message: Decodable { var by: String, id, phone, to: UUID?, text: String, size: Int, nonce, bytes: Data }
        struct Refused: Decodable { var why: String, to: UUID?, bytes: Data }
        var key: String, now: Int64, asks, answers: [Message], refusedAnswers: [Refused]
    }
    static let shared = try! JSONDecoder().decode(Shared.self, from: Data(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appending(path: "shared/sealed.json")))
    let link = Sealed(key: shared.key)!

    @Test func bothEndsMakeTheSameBytes() throws {
        for (list, key) in [(Self.shared.asks, link.asks), (Self.shared.answers, link.answers)] {
            #expect(!list.isEmpty)
            for m in list { #expect(try Sealed.seal(Sealed.padded(Data(m.text.utf8), to: m.size), key, about: m.to?.uuidString ?? "", nonce: ChaChaPoly.Nonce(data: m.nonce)) == m.bytes, "\(m.by)") }
        }
    }
    @Test func theRunnersAnswersOpen() throws {
        for m in Self.shared.answers { let text = try #require(link.answer(m.bytes, to: m.to!)); #expect(String(decoding: text, as: UTF8.self).trimmingCharacters(in: .whitespaces) == m.text) }
    }
    @Test func changedAndMisdirectedAnswersDont() {
        #expect(Self.shared.refusedAnswers.count > 5)
        for r in Self.shared.refusedAnswers { #expect(link.answer(r.bytes, to: r.to!) == nil, "\(r.why)") }
    }
    @Test func anAskCarriesItsTimeAndNothingShows() throws {
        struct Ask: Decodable { struct Say: Decodable { var kind: String }; var at: Int64, id, phone: UUID, say: Say }
        let (id, bytes) = try link.ask(Data(#"{"kind":"pottery","v":1}"#.utf8), now: Date(timeIntervalSince1970: 1_798_056_360.25))
        let ask = try JSONDecoder().decode(Ask.self, from: try #require(Sealed.open(bytes, link.asks)))
        #expect(ask.at == 1_798_056_360_250 && ask.id == id && ask.phone == Sealed.phone && ask.say.kind == "pottery")
        #expect(bytes.count == Sealed.length + 28 && bytes.range(of: Data("pottery".utf8)) == nil)
        #expect(try link.ask(Data("{}".utf8)).bytes != link.ask(Data("{}".utf8)).bytes)
    }
    /// The answers' key would be there for anyone to read.
    @Test func plainHttpNeverLeavesYourOwnNetwork() {
        for near in ["10.0.0.7:8790", "192.168.1.20:8790", "172.16.0.1:8790", "172.31.9.9:8790", "127.0.0.1:8790", "localhost:8790"] { #expect(Outside.door(near, "runner")?.absoluteString == "http://\(near)/runner") }
        for far in ["detour.example", "detour.example:8790", "8.8.8.8:8790", "172.32.0.1:8790", "172.15.0.1", "192.169.1.20:8790", "10.example", "10.0.0.7.example", "10.0.0", "10..0.0.7", "localhost.example"] { #expect(Outside.door(far, "answers")?.scheme == "https", "\(far)") }
    }
    @Test func onlyARealKeyWorks() {
        for key in ["", "short", String(Self.shared.key.dropLast()), Self.shared.key + "A", String(repeating: "!", count: 43)] { #expect(Sealed(key: key) == nil, "\(key)") }
    }
}
