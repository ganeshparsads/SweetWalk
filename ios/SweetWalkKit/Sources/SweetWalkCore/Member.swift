import Foundation

/// The ways to sign in that there are buttons for. Whether somebody is in is up to their account and to nothing else: `Stall.signedIn` and `Stall.isGuest`.
public enum Member {
    public enum Through: String, Codable, CaseIterable, Sendable {
        /// In the order they're drawn in.
        case apple, google, facebook, email
        public var name: String { switch self { case .apple: "Apple"; case .google: "Google"; case .facebook: "Facebook"; case .email: say("email") } }
        public var button: String { say("Continue with \(name)") }
    }
    /// THE ONE LIST. What stands on every board that asks somebody to sign in: the ways our server says it has, as far as this copy of the app knows the way back from there. While it has said nothing, and when it's older than this, that's Apple alone. So no button leads to something nobody has set up.
    public static func shown(_ ways: SignInWays?, _ backs: WaysBack) -> [Through] {
        guard let ways else { return [.apple] }
        return Through.allCases.filter { switch $0 { case .apple: ways.apple; case .email: ways.email; case .google, .facebook: SignInPage($0, ways, backs) != nil } }
    }
}
/// Which ways to sign in our server has, as it says itself (`shared/runner.json`, under `ways`).
public struct SignInWays: Codable, Equatable, Sendable {
    public var apple, email: Bool
    /// Our numbers at Google and Facebook. Whoever asks there needs one, and they're no secrets.
    public var google, facebook: String?
    public init(apple: Bool = false, google: String? = nil, facebook: String? = nil, email: Bool = false) { self.apple = apple; self.google = google; self.facebook = facebook; self.email = email }

    private struct Each: Codable { var apple, email: Bool?, facebook, google: String? }
    private enum Keys: String, CodingKey { case ways }
    public init(from decoder: any Decoder) throws {
        let it = try decoder.container(keyedBy: Keys.self).decode(Each.self, forKey: .ways)
        self.init(apple: it.apple == true, google: it.google, facebook: it.facebook, email: it.email == true)
    }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self); try c.encode(Each(apple: apple ? true : nil, email: email ? true : nil, facebook: facebook, google: google), forKey: .ways)
    }
}
/// What came of a tap on one of them. `closed` is when they've closed the sheet themselves, `address` when they have to type one first, and `exists` when there's an account of theirs already that they made another way.
public enum SignedIn: Equatable, Sendable { case yes, closed, no, address, exists(Member.Through) }

/// Which of the two reminders they want for a walk. Each is picked by itself, so it can be one, both or neither.
public struct Reminds: Codable, Equatable, Sendable {
    public var before, there: Bool
    public init(before: Bool, there: Bool) { self.before = before; self.there = there }
    public var isAny: Bool { before || there }
}
extension Stall {
    /// Both, for whoever has never said. iOS still asks before the first one can come.
    public var remindsBefore: Bool { reminds?.before ?? true }
    public var remindsThere: Bool { reminds?.there ?? true }
    public mutating func remind(_ of: Reminds) { reminds = of }
}
extension Words {
    /// All three as one line in the settings. The third is the word about the next walk.
    public func reminds(_ r: Reminds?, next: Bool) -> String {
        guard r != nil || next else { return say("Asks the first time") }
        let two = r.flatMap { $0.before && $0.there ? say("Before you leave, and when you should be there") : $0.before ? say("Before you leave") : $0.there ? say("When you should be there") : nil }
        let all = [two, next ? say("When there's time for a walk") : nil].compactMap(\.self); return all.isEmpty ? say("Off") : all.joined(separator: ". ")
    }
    /// The button under the two, which says what they've picked.
    public func remindMe(_ r: Reminds) -> String { r.before && r.there ? say("Remind me twice") : r.isAny ? say("Remind me once") : say("No reminders") }
}
extension Words {
    /// `why` is what went wrong, where that's known.
    public func couldNotSignIn(_ why: AccountTrouble? = nil, through way: Member.Through = .apple) -> Trouble { Trouble(lines: [say("SIGN-IN NOT"), say("SUCCESSFUL")], spoken: say("Sign-in not successful"), text: why.map { trouble($0, .join, through: way) } ?? say("Something went wrong. Please try again."), note: nil) }
    public func hasAccount(through: Member.Through) -> Trouble { Trouble(lines: [say("ARE YOU"), say("SURE?")], spoken: say("Are you sure?"), text: say("An account for you exists through \(through.name)."), note: nil) }
    /// The two things iOS decides for the app, as the first board shows them.
    public var language: String { "\(Tongue.current.name) · °\(degrees.letter)" }
}
