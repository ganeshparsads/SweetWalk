import CryptoKit
import SweetWalkCore
import Foundation
import Security

/// Your key for friends, in the phone's keychain. It syncs, so Apple carries it to your other devices, sealed all the way, and can't open it either. Without iCloud Keychain it stays on this phone.
/// This is the only file that knows the keychain. Like the pen for a yes it's handed in, so no test and no staged board ever touches a real one.
struct PhoneKeys: Keyring {
    var safe = Safe.phones
    let print: @MainActor @Sendable (ReceiptLine) -> Void

    /// The three things that are asked of a keychain.
    struct Safe: Sendable {
        var find, add, lose: @Sendable ([CFString: Any]) -> (status: OSStatus, found: [Data])
        fileprivate static var phones: Safe {
            Safe(find: { var found: CFTypeRef?; let status = SecItemCopyMatching($0 as CFDictionary, &found); return (status, found as? [Data] ?? []) },
                 add: { (SecItemAdd($0 as CFDictionary, nil), []) }, lose: { (SecItemDelete($0 as CFDictionary), []) })
        }
    }
    /// The keychain said no. That isn't the same as having no key, so nothing goes on as if there were none.
    struct Locked: Error { let status: OSStatus }

    private struct Key: FriendKey {
        let held: Curve25519.KeyAgreement.PrivateKey
        var open: Data { held.publicKey.rawRepresentation }
        func agree(with other: Data) throws -> Data { try held.sharedSecretFromKeyAgreement(with: .init(rawRepresentation: other)).withUnsafeBytes { Data($0) } }
    }
    private static func item(_ more: [CFString: Any]) -> [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: "app.sweetwalk.friends", kSecAttrSynchronizable: true].merging(more) { $1 } }
    private static func name(_ key: any FriendKey) -> String { key.open.base64EncodedString() }

    func keys() throws -> [any FriendKey] {
        let (status, found) = safe.find(Self.item([kSecMatchLimit: kSecMatchLimitAll, kSecReturnData: true]))
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Locked(status: status) }
        return found.compactMap { try? Key(held: .init(rawRepresentation: $0)) }
    }
    func new() async throws -> any FriendKey {
        let key = Key(held: .init())
        await print(ReceiptLine(at: .now, to: say("iCloud Keychain"), sent: say("A new key for friends, which only your own devices can open")))
        // It can be read once the phone has been unlocked for the first time, and it may travel. One that may not leave this phone would never sync.
        let status = safe.add(Self.item([kSecAttrAccount: Self.name(key), kSecAttrLabel: "Sweet Walk", kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock, kSecValueData: key.held.rawRepresentation])).status
        guard status == errSecSuccess else { throw Locked(status: status) }
        return key
    }
    func once() -> any FriendKey { Key(held: .init()) }
    func lose(_ key: any FriendKey) throws {
        let status = safe.lose(Self.item([kSecAttrAccount: Self.name(key)])).status
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Locked(status: status) }
    }
}

/// The names beside the bells: for each friend what they go by here, and the key of the bell they ring on this phone. That's for whatever opens a knock while the app is closed, so it lies in the one place in the keychain that `SweetWalkKnock` can look at. Nothing else is ever left there.
/// Every device writes down its own, so this never leaves the phone.
struct Nameplates: Sendable {
    var safe = PhoneKeys.Safe.phones
    /// What iOS calls that place. It begins with Apple's number for the team, so the project fills it in.
    var place = Bundle.main.object(forInfoDictionaryKey: "SweetWalkKnock") as? String ?? ""
    /// All of them, in place of the ones that were there.
    func put(_ all: [Knocker]) {
        let item: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: Knocker.place, kSecAttrAccessGroup: place]
        _ = safe.lose(item)
        guard !all.isEmpty, let bytes = try? JSONEncoder().encode(all) else { return }
        // A friend may well ask while the phone lies there locked, so it can be read as soon as somebody has unlocked it once.
        _ = safe.add(item.merging([kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly, kSecValueData: bytes]) { $1 })
    }
}

/// The number Apple knows you by in this app, for whoever signed in with Apple. It's there for one thing: asking Apple whether that still holds.
/// It's for this device alone. It doesn't sync, and a copy of the phone doesn't get it either, so another one has to be signed in by whoever holds it.
struct AppleNumber: Sendable {
    var safe = PhoneKeys.Safe.phones
    /// There's never more than this one.
    private static func item(_ more: [CFString: Any]) -> [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: "app.sweetwalk.account", kSecAttrAccount: "apple", kSecAttrSynchronizable: false].merging(more) { $1 } }

    func load() throws -> String? {
        let (status, found) = safe.find(Self.item([kSecMatchLimit: kSecMatchLimitAll, kSecReturnData: true]))
        guard status == errSecSuccess || status == errSecItemNotFound else { throw PhoneKeys.Locked(status: status) }
        return found.first.flatMap { String(data: $0, encoding: .utf8) }
    }
    /// Whatever was there goes first. Nil only takes it away.
    func keep(_ number: String?) throws {
        let gone = safe.lose(Self.item([:])).status
        guard gone == errSecSuccess || gone == errSecItemNotFound else { throw PhoneKeys.Locked(status: gone) }
        guard let number else { return }
        let status = safe.add(Self.item([kSecAttrLabel: "Sweet Walk", kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly, kSecValueData: Data(number.utf8)])).status
        guard status == errSecSuccess else { throw PhoneKeys.Locked(status: status) }
    }
}

/// What this phone remembers of your friends, in one file beside the others. It was sealed with that key before it got here, so without the keychain it's noise.
struct FriendFile: Drawer {
    var url = URL.applicationSupportDirectory.appending(path: "friends.sealed")
    func load() -> Data? { try? Data(contentsOf: url) }
    func save(_ file: Data) throws { try file.keep(at: url) }
    func clear() { try? FileManager.default.removeItem(at: url) }
}
