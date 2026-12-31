#if DEBUG
import Foundation
import Synchronization

/// Stands in for the phone's keychain, so no test and no staged board ever touches a real one. It keeps what it's given, and remembers how it was asked. Everything in a question goes by the short name Apple has for it.
final class MadeUpSafe: Sendable {
    enum Says: Int32 { case fine = 0, nothingThere = -25300, locked = -25308 }
    private struct State { var kept: [String: Data] = [:], asked: [(what: String, how: [String: String])] = [], says = Says.fine }
    private let state = Mutex(State())
    var kept: [String: Data] { get { state.withLock { $0.kept } } set { state.withLock { $0.kept = newValue } } }
    var says: Says { get { state.withLock { $0.says } } set { state.withLock { $0.says = newValue } } }
    var asked: [(what: String, how: [String: String])] { state.withLock { $0.asked } }

    var safe: PhoneKeys.Safe { .init(find: { self.answer("find", $0) }, add: { self.answer("add", $0) }, lose: { self.answer("lose", $0) }) }
    private func answer(_ what: String, _ question: [CFString: Any]) -> (status: OSStatus, found: [Data]) {
        var how: [String: String] = [:], key: Data?
        for (name, value) in question { if let bytes = value as? Data { key = bytes } else { how[name as String] = "\(value)" } }
        let name = how["acct"] ?? "", asked = (what: what, how: how), given = key
        return state.withLock { state in
            state.asked.append(asked); guard state.says == .fine else { return (state.says.rawValue, []) }
            switch what {
            case "add": state.kept[name] = given; return (Says.fine.rawValue, [])
            case "lose": return ((state.kept.removeValue(forKey: name) == nil ? Says.nothingThere : .fine).rawValue, [])
            default: return ((state.kept.isEmpty ? Says.nothingThere : .fine).rawValue, state.kept.sorted { $0.key < $1.key }.map(\.value))
            }
        }
    }
}
#endif
