import CryptoKit
import SweetWalkCore
import Foundation

/// The phone's own key, for a yes to something that costs money. It's made in the phone's chip and can't get out of there. What's saved is only of use to that chip, and it's in the app's own file, with the purse it belongs to.
/// Using it asks nobody anything, because the tap on the price was the question. A simulator gets an ordinary key.
struct PhonePens: Pens {
    var hasChip = Self.isInChip
    private static var isInChip: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        SecureEnclave.isAvailable
        #endif
    }
    func new() throws -> any SweetWalkCore.Pen { hasChip ? InChip(held: try .init()) : Plain(held: .init()) }
    func pen(from saved: Data) throws -> any SweetWalkCore.Pen { hasChip ? InChip(held: try .init(dataRepresentation: saved)) : Plain(held: try .init(rawRepresentation: saved)) }

    private struct InChip: SweetWalkCore.Pen {
        let held: SecureEnclave.P256.Signing.PrivateKey
        var key: Data { held.publicKey.x963Representation }
        var saved: Data { held.dataRepresentation }
        func sign(_ text: Data) throws -> Data { try held.signature(for: text).rawRepresentation }
    }
    private struct Plain: SweetWalkCore.Pen {
        let held: P256.Signing.PrivateKey
        var key: Data { held.publicKey.x963Representation }
        var saved: Data { held.rawRepresentation }
        func sign(_ text: Data) throws -> Data { try held.signature(for: text).rawRepresentation }
    }
}
