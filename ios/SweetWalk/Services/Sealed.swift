import CryptoKit
import Foundation

/// What this phone and the runner say to each other. Both ends have the same random key, and the key never travels.
/// `shared/sealed.json` has messages both ends have to agree on, and some that both have to refuse. The runner's end is `agent/sealed.mjs`.
struct Sealed: Sendable {
    /// Made up each time the app starts. It keeps your iPad from ending a trip your phone began, and says nothing else.
    static let phone = UUID()
    /// The same for practice. A runner has one trip at a time for each phone, and practice mustn't end the one they've really planned.
    static let practice = UUID()
    /// Each direction has a key of its own, so nothing can be sent back the way it came.
    let asks, answers: SymmetricKey

    /// Nil unless it's a random key of 256 bits, the way `npm start -- --lan` writes it.
    init?(key: String) {
        let base64 = key.replacing("-", with: "+").replacing("_", with: "/") + "="
        guard key.count == 43, let bytes = Data(base64Encoded: base64), bytes.count == 32 else { return nil }
        func own(_ direction: String) -> SymmetricKey { HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: bytes), info: Data(direction.utf8), outputByteCount: 32) }
        asks = own("detour runner 1 phone to runner")
        answers = own("detour runner 1 runner to phone")
    }

    /// Every ask is this long. The longest note about choosing fits, so its length doesn't show either.
    static let length = 3072
    /// Seals one ask, written as JSON. Keep the `id`: only the answer to this very ask opens with it. An ask counts once, and only within a minute.
    func ask(_ say: Data, id: UUID = UUID(), phone: UUID = Self.phone, now: Date = .now) throws -> (id: UUID, bytes: Data) {
        let start = #"{"at":\#(Int64(now.timeIntervalSince1970 * 1000)),"id":"\#(id.uuidString)","phone":"\#(phone.uuidString)","say":"#
        return (id, try Self.seal(Self.padded(Data(start.utf8) + say + Data("}".utf8), to: Self.length), asks))
    }
    /// The answer to that ask, as JSON. Nil if it was changed, cut short, or meant for another ask.
    func answer(_ bytes: Data, to id: UUID) -> Data? { Self.open(bytes, answers, about: id.uuidString) }

    /// Spaces at the end, so the length doesn't say what kind of message it is.
    static func padded(_ json: Data, to size: Int) -> Data { json + Data(repeating: 0x20, count: (size - json.count % size) % size) }
    /// 12 random bytes, the sealed text, then 16 bytes that show nothing was changed.
    static func seal(_ text: Data, _ key: SymmetricKey, about: String = "", nonce: ChaChaPoly.Nonce = .init()) throws -> Data {
        try ChaChaPoly.seal(text, using: key, nonce: nonce, authenticating: Data(about.utf8)).combined
    }
    static func open(_ bytes: Data, _ key: SymmetricKey, about: String = "") -> Data? {
        guard let box = try? ChaChaPoly.SealedBox(combined: bytes) else { return nil }
        return try? ChaChaPoly.open(box, using: key, authenticating: Data(about.utf8))
    }
}
