import SweetWalkCore
import Foundation
import Security
import UserNotifications

/// iOS starts this for every knock of a friend's phone, before anything of it is shown. It opens the knock, and puts a sentence of ours where "A friend asked you along" stood.
///
/// It's a program of its own, apart from the app, and this is all it has: for each friend a name and the key of the bell they ring here, and a note of what has rung before. It can't see anything the app keeps, nor the key that your friends hang on, and it reaches nobody. `test/knock.test.mjs` holds it to that.
/// What it says is decided in `SweetWalkCore.Rung`, where it can be tested. And whatever it says, nothing ever happens because of it: the app goes by the letter.
final class Knock: UNNotificationServiceExtension {
    override func didReceive(_ request: UNNotificationRequest, withContentHandler show: @escaping (UNNotificationContent) -> Void) {
        guard let content = request.content.mutableCopy() as? UNMutableNotificationContent else { return show(request.content) }
        let about = content.userInfo[Heard.about] as? String, knock = content.userInfo[Heard.knock] as? String
        let shows = Before.changed { $0.shows(about: about, knock: knock, from: Names.read(), words: Words(), now: .now) }
        // What can't be opened names nobody, and says the same as the app does while nobody has looked.
        content.title = shows.note?.title ?? ""; content.body = shows.note?.body ?? say(kept: Heard.unopened)
        if shows.isQuiet { content.sound = nil; content.interruptionLevel = .passive }
        if shows.isAsked { content.categoryIdentifier = Heard.question }
        show(content)
    }
}

/// The names beside the bells, the way the app left them. They're the only thing in this program's own place in the keychain, and it can look at them and do nothing else.
private enum Names {
    static func read() -> [Knocker] {
        let one: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: Knocker.place, kSecReturnData: true]
        var found: CFTypeRef?
        guard SecItemCopyMatching(one as CFDictionary, &found) == errSecSuccess, let bytes = found as? Data else { return [] }
        return (try? JSONDecoder().decode([Knocker].self, from: bytes)) ?? []
    }
}

/// What has rung here before, in a file of its own. Somebody could play an old knock again, and it wouldn't say anything new.
private enum Before {
    /// Two can come at the same moment, and then the second waits until the first is written down.
    private static let turn = NSLock()
    private static var file: URL { URL.applicationSupportDirectory.appending(path: "rung.json") }
    static func changed(_ change: (inout Rung) -> Rung.Shows) -> Rung.Shows {
        turn.lock(); defer { turn.unlock() }
        let was = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Rung.self, from: $0) } ?? Rung()
        var rung = was; let shows = change(&rung)
        if rung != was, let bytes = try? JSONEncoder().encode(rung) {
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? bytes.write(to: file, options: .atomic)
        }
        return shows
    }
}
