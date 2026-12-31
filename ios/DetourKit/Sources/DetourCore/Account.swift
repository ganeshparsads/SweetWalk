import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

/// Whoever signs in has one week's limit for all their devices. Nobody has to. What else is different for a guest is in `Guest.swift` (docs/accounts.md).
/// There's no password and no session. This device has a key that signs every yes, and signing in ties that key to a person on our server. So an account is only as good as the purse it was made with.
public struct Account: Codable, Equatable, Sendable {
    /// Why nobody is signed in here any more, when nobody asked for that. The page about it says so until they've read it.
    public enum Over: String, Codable, CaseIterable, Sendable {
        /// This device has another key now, and our server has never heard of that one.
        case key
        /// They stopped it in their Apple Account, or there's another one on this device.
        case apple
        /// Our server says so: they deleted their account on another device, or they've signed in on ten newer ones.
        case elsewhere
    }
    var purse: UUID
    /// When they signed in on this device.
    var since: Date
    /// When our server last said that it's still so.
    var looked: Date
    var over: Over?
    /// It's over here, and our server hasn't heard that yet.
    var isUntold: Bool?
}

/// What a device says about its own account, signed with the key it signs its yeses with. There's no way to say it for another one.
/// `shared/runner.json` has an example of each, and the helper's end is server/people.mjs.
public struct AccountAsk: Codable, Equatable, Sendable {
    public enum Want: String, Codable, CaseIterable, Sendable {
        /// This device is mine. It isn't any more. None of mine are, and forget that they ever were. How does it stand? And send a code to an address.
        case join = "in", leave = "out", delete = "gone", look = "how", mail
    }
    /// What else is in the text that's signed. Whoever comes in says through whom, and only Apple goes without saying, because it was there first. An email address and the code that went there are in here and nowhere else.
    public struct More: Equatable, Sendable {
        public var through: Member.Through?, to, code: String?, lang: Tongue?
        public static let nothing = More()
        public static func from(_ way: Member.Through) -> More { More(through: way == .apple ? nil : way) }
        public static func mail(to address: String, in tongue: Tongue) -> More { More(to: address, lang: tongue) }
        public static func typed(_ code: String, to address: String) -> More { More(through: .email, to: address, code: code) }
    }
    /// Exactly the text that was signed, written the one way a yes is. Then the public half of the key, and the signature.
    public var say, key, sig: String
    /// What Apple, Google or Facebook says about whoever signs in. Nothing else has one.
    public var token: String?
    /// What Apple gives somebody who has just shown who they are, so our server can end it there too. It's good once, and only deleting has any use for it.
    public var code: String?

    /// It says nothing of a trip, a shop or a price, so nobody can take it for a yes.
    private struct Said: Codable {
        var at: Date, code: String?, lang: Tongue?, me: Want, through: Member.Through?, to: String?, v: Int
        func text() throws -> String { try String(decoding: RunnerJSON.encoder.encode(self), as: UTF8.self) }
        var more: More { More(through: through, to: to, code: code, lang: lang) }
    }
    public init(_ want: Want, more: More = .nothing, token: String? = nil, code: String? = nil, with pen: any Pen, now: Date) throws {
        say = try Said(at: now, code: more.code, lang: more.lang, me: want, through: more.through, to: more.to, v: 1).text(); key = pen.key.base64url; sig = try pen.sign(Data(say.utf8)).base64url; self.token = token; self.code = code
    }
    private var said: Said? { (try? RunnerJSON.decoder.decode(Said.self, from: Data(say.utf8))).flatMap { said in said.v == 1 && (try? said.text()) == say ? said : nil } }
    /// What it wants, read from the very text that was signed. Nil if that isn't written the one way there is.
    public var want: Want? { said?.me }
    public var more: More { said?.more ?? .nothing }
    /// Three pieces of base64url with a point between them, which is what a token looks like, whoever made it.
    static func isToken(_ text: String) -> Bool { text.utf8.count <= 4096 && text.wholeMatch(of: /[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/) != nil }
    static func isCode(_ text: String) -> Bool { text.utf8.count <= 512 && text.wholeMatch(of: /[A-Za-z0-9_.-]+/) != nil }
    /// Signing in takes a token, or an address and the code that went there, and nothing else has any use for either. The code of Apple's only goes with deleting.
    var isWhole: Bool {
        guard let said, token.map(Self.isToken) ?? true, code.map({ said.me == .delete && Self.isCode($0) }) ?? true else { return false }
        let more = said.more, hasAddress = more.to.map { MailAddress.written($0) == $0 } == true
        return switch said.me {
        case .join where more.through == .email: token == nil && hasAddress && more.lang == nil && more.code.map(MailAddress.isCode) == true
        case .join: token != nil && more.through != .apple && more == More(through: more.through)
        case .mail: token == nil && hasAddress && more == More(to: more.to, lang: more.lang) && more.lang != nil
        case .leave, .delete, .look: token == nil && more == .nothing
        }
    }
}

/// How it stands with the account of the device that asked, and with nobody else's.
public struct AccountSays: Codable, Equatable, Sendable {
    /// `refused` means the token isn't right for this app, this device and this moment. `unsure` means whoever made it can't be asked for their keys right now, or that an email didn't go out, `full` that so many people have come today that there's no room for more, and `closed` that nobody can sign in that way at this helper.
    /// The last four are about a code by email: it's on its way, enough of them have gone out for now, this isn't the one, and no code is good any more.
    public enum State: String, Codable, CaseIterable, Sendable { case isIn = "in", out, refused, unsure, full = "enough", closed, sent, wait, wrong, over }
    public var state: State
    /// How many devices are theirs, and what was ordered on all of them in the last seven days. Only somebody who's signed in has these.
    public var devices, cents: Int?
    /// Whether this helper could end it at Apple too, for somebody who deletes their account. And once they have, whether it did.
    public var ends, ended: Bool?
    private enum CodingKeys: String, CodingKey { case state = "is", devices, cents, ends, ended }
    public init(_ state: State, devices: Int? = nil, cents: Int? = nil, ends: Bool? = nil, ended: Bool? = nil) { self.state = state; self.devices = devices; self.cents = cents; self.ends = ends; self.ended = ended }
}

#if canImport(CryptoKit)
extension Pen {
    /// What whoever says who somebody is puts in the token for this device, so it's worth nothing to anybody without this key. It's a print of the key's public half, for this and for nothing else.
    public var nonce: String { Data(SHA256.hash(data: Data(AccountAsk.purpose.utf8) + key)).base64url }
}
#endif
extension AccountAsk { static let purpose = "detour runner 1 sign in" }

// MARK: - What's kept of it here

extension Stall {
    /// This device's key is what our server knows them by, so without it nobody is signed in.
    private var hasItsKey: Bool { account != nil && account!.purse == purse?.number }
    /// Whether they can give a yes in advance at all (`Permit`). Our server keeps one only for somebody it knows. Practice has nobody's account in it, and there the shop is made up.
    public var mayLetItOrder: Bool { rules.week > 0 && (isPractice == true || signedIn != nil) }
    /// Since when they've been signed in on this device. Nil if they aren't.
    public var signedIn: Date? { hasItsKey && account!.over == nil && account!.isUntold != true ? account!.since : nil }
    /// Which way they came in on this device, or did the last time. It's remembered when they sign out, so nobody makes a second account by mistake, and forgotten when it's deleted. Whoever came before there was more than one way came through Apple.
    public var comesThrough: Member.Through? { through ?? (account.map { $0.over == nil && $0.isUntold != true } == true ? .apple : nil) }
    public mutating func cameThrough(_ way: Member.Through?) { through = way }
    /// Why they aren't any more, if nobody asked for that.
    public var signedOut: Account.Over? { account.flatMap { $0.over ?? ($0.isUntold == true || hasItsKey ? nil : .key) } }
    /// Our server knows them by this key, or nothing but this key can still tell it that it's over. So it's kept for longer than a week's spending needs it. The coach knows them by it too.
    var isPurseKept: Bool { coaching != nil || hasItsKey && (account!.isUntold == true || account!.over == nil) }

    /// The pen they sign in with. A device that has never ordered anything gets its first one now.
    mutating func penToSignIn(_ pens: any Pens, now: Date) throws -> any Pen { try pen(from: pens, now: now) }
    /// Something about the account, in this device's own words. It never makes a new key for that, because our server couldn't know that one.
    func says(_ want: AccountAsk.Want, more: AccountAsk.More = .nothing, token: String? = nil, code: String? = nil, pens: any Pens, now: Date) throws -> AccountAsk {
        struct NoPen: Error {}
        guard let saved = purse?.pen else { throw NoPen() }
        return try AccountAsk(want, more: more, token: token, code: code, with: pens.pen(from: saved), now: now)
    }
    /// What our server said to that. It counts only when it's an answer to what was asked.
    mutating func hears(_ said: AccountSays.State, to want: AccountAsk.Want, through way: Member.Through = .apple, now: Date) {
        guard let number = purse?.number else { return }
        switch (want, said) {
        case (.join, .isIn): let isNew = signedIn == nil; account = Account(purse: number, since: signedIn ?? now, looked: now); cameThrough(way); if isNew { takesThemIn() }
        case (.look, .isIn): if signedIn != nil { account!.looked = now } else { mayBeSignedIn(now: now) }
        case (.look, .out), (.look, .closed): if signedIn != nil { account!.over = .elsewhere; firstName = nil; cameThrough(nil); coachIsGone() } else { isTold() }
        case (.leave, .out), (.delete, .out): isTold(); firstName = nil; if want == .delete { cameThrough(nil); coachIsGone(); showing = nil }
        default: break
        }
        endsWithTheYes(); endsInAdvance()
    }
    /// It was asked to take them in, and nobody knows whether it did. Nobody is signed in here, so that's what it hears next.
    mutating func mayBeSignedIn(now: Date) {
        guard signedIn == nil, let number = purse?.number else { return }
        account = Account(purse: number, since: now, looked: now, over: account?.over, isUntold: true)
    }
    /// They've stopped it at Apple, or there's another Apple Account on this device. It's over here at once, and our server hears it as soon as it listens.
    mutating func stopsAtApple() { if signedIn != nil { account!.over = .apple; account!.isUntold = true; firstName = nil; cameThrough(nil) }; endsWithTheYes(); endsInAdvance() }
    /// Apple says it once, the first time somebody signs in, so it's kept whatever comes of that.
    mutating func isCalled(_ names: String?) { if let name = names.flatMap(Me.called) { firstName = name } }
    /// The key can't be used any more, so the next yes gets another, and nobody is signed in with that one.
    mutating func losesKey() { purse = nil; endsInAdvance() }
    /// They know why they aren't signed in any more.
    mutating func knowsWhy() { if hasItsKey, account!.isUntold == true { account!.over = nil } else if signedIn == nil { through = comesThrough; account = nil } }
    /// Our server knows that it's over. Whoever hasn't read why still can.
    private mutating func isTold() { if account?.over == nil { through = comesThrough; account = nil } else { account!.isUntold = nil } }

    /// What there is to say to our server without anybody asking for it: that it's over, as soon as it listens, and how it stands, once a day. That's how a device finds out that they've deleted their account on another one.
    func dueAboutAccount(now: Date) -> AccountAsk.Want? {
        guard hasItsKey else { return nil }
        return account!.isUntold == true ? .leave : signedIn != nil && abs(now.timeIntervalSince(account!.looked)) >= 86400 ? .look : nil
    }
}

// MARK: - In words

/// Why signing in, signing out or deleting didn't work. Whoever closes the sheet has changed their mind, and that isn't one of these.
public enum AccountTrouble: CaseIterable, Sendable {
    /// There's no signal, nothing came back from Apple or whoever else was asked, or our helper didn't answer.
    case offline, apple, helper
    /// The token wasn't right. So many people came today that there's no room for more. The helper is older than this and can't do it yet. This device's key or its keychain didn't work.
    case refused, full, old, device
    /// The email didn't go out. Enough of them have, for now. That isn't the code. And no code is good any more.
    case post, often, wrong, over
    /// Whether the same button could work the next time.
    public var isWorthAnotherTry: Bool { ![.full, .old, .often].contains(self) }
}

extension Words {
    /// "December 27", and with the year once that's another one.
    func since(_ date: Date, now: Date) -> String {
        guard calendar.component(.year, from: date) != calendar.component(.year, from: now) else { return self.date(date) }
        return date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.wide).day().year())
    }
    /// What the way to the page about it says, beside the friends and the rest.
    public func account(_ s: Stall, now: Date) -> String {
        if let date = s.signedIn { return say("Signed in since \(since(date, now: now))") }
        return s.signedOut != nil ? say("You're signed out here") : s.isHeldBack ? say("Guest") : say("One limit a week for all your devices, if you like")
    }
    /// Beside a week's spending, which is where it makes a difference.
    public func whoseWeek(_ s: Stall) -> String { s.signedIn == nil ? say("This is for this \(device) alone. Sign in, and it's for all your devices together.") : say("This is for all your devices together.") }
    public func signedIn(since date: Date, through way: Member.Through = .apple, now: Date) -> String { say("Signed in with \(way.name) since \(since(date, now: now)).") }
    /// What the helper has spent on all of them, out of what they let it, and what that means. `asks` is whether it asks before an order, as it stands right now. Nil when nobody has said.
    public func spent(_ said: AccountSays, of week: Int, asks: String? = nil) -> (amounts: String, meaning: String)? {
        guard said.state == .isIn, let cents = said.cents, let devices = said.devices, devices > 0 else { return nil }
        let sum = (Decimal(cents) / 100).formatted(.currency(code: "USD").precision(.fractionLength(cents % 100 == 0 ? 0 : 2)).locale(locale))
        let meaning = devices == 1 ? say("That's what your helper has ordered for you in the last seven days. You're signed in on one device, this one.") : say("That's what your helper has ordered for you in the last seven days, on your \(devices) devices together.")
        // Each of them has a limit of its own to set, and they come together with what they've spent already.
        if week == 0 { return (sum, meaning) }
        guard cents > week else { return (say("\(sum) of \(budget(week))"), meaning + " " + (asks ?? asksFirst)) }
        return (sum, meaning + " " + say("Here you've set \(budget(week)), so it won't order anything on this \(device) for now."))
    }
    /// The last question before it's gone: what goes, and what stays on this device. When our server can end it at Apple too, Apple wants to see first that it's them.
    public func deletingAccount(atApple: Bool, friends: Bool) -> (goes: [String], stays: [String], note: String?) {
        ([say("Your sign-in, on all your devices"), say("Which devices are yours, on our server")], [say("Your streak, places and labels")] + (friends ? [say("Your friends")] : []), atApple ? say("Apple asks first if it's you. That way it ends there too.") : nil)
    }
    /// Where our server couldn't end it, Apple goes on listing the app among those somebody signs in to, and Google and Facebook always do. Then only they can take it off that list, so this says where. Nobody has a list of the apps an email address was typed into.
    public func deletedAccount(atApple: Bool, through way: Member.Through = .apple) -> Trouble {
        let left: String? = switch way {
        case .apple: atApple ? say("It's over at Apple too, so nothing is left to do.") : say("One thing is left, and only you can do it: in Settings, tap your name, then Sign in with Apple, then Sweet Walk, and stop it there.")
        case .google: say("One thing is left, and only you can do it: in your Google Account, open the linked apps, pick Sweet Walk, and remove it there.")
        case .facebook: say("One thing is left, and only you can do it: in Facebook's settings, open Apps and websites, and remove Sweet Walk there.")
        case .email: nil
        }
        return Trouble(lines: [say("ACCOUNT"), say("DELETED")], spoken: say("Account deleted"), text: say("Walks work as before. You can start a new account any time."), note: left)
    }
    /// Why they aren't signed in here any more.
    public func signedOut(_ why: Account.Over) -> String {
        switch why {
        case .key: say("This \(device) has a new key, so you're signed out here. You can sign in again.")
        case .apple: say("You've stopped it at Apple, or this \(device) has another Apple Account now. So you're signed out here.")
        case .elsewhere: say("You're signed out here. Maybe you deleted your account on another device, or this \(device) wasn't used for half a year.")
        }
    }
    /// What didn't work, and what to do about it.
    public func trouble(_ it: AccountTrouble, _ want: AccountAsk.Want, through way: Member.Through = .apple) -> String {
        guard want == .join || want == .mail else {
            // They wanted to be out of it. As long as our server hasn't said so, they aren't.
            return switch it { case .offline: say("There's no signal, so you're still signed in here. Try again when there is."); case .device: signedOut(.key); case .apple where want == .delete: say("Apple hasn't heard from you, so nothing is deleted yet and you're still signed in here. Try again, or delete it without Apple."); default: say("Your helper didn't answer, so you're still signed in here. Try again in a moment.") }
        }
        return switch it {
        case .offline: say("There's no signal, so you're not signed in yet. Try again when there is.")
        case .apple: say("Nothing came back from \(way.name), so you're not signed in yet. Try again in a moment.")
        case .helper: say("Your helper didn't answer, so you're not signed in yet. Try again in a moment.")
        case .refused: say("What \(way.name) said doesn't fit this \(device), so you're not signed in yet. Try once more.")
        case .full: say("So many people signed in today that there's no room for more. Try again tomorrow.")
        case .old: say("Your helper can't do this yet. Everything else works as it did.")
        case .device: say("This \(device) couldn't keep its key for it, so you're not signed in yet. Try once more.")
        case .post: say("The email couldn't go out. Check the address, or try again in a moment.")
        case .often: say("Enough codes have gone out for now. Try again later.")
        case .wrong: say("That isn't the code. The newest email has it.")
        case .over: say("No code is good any more. Send another one.")
        }
    }
    /// What our server knows somebody by who is signed in, for the page about what went out.
    public func knownBy(_ way: Member.Through) -> String {
        switch way {
        case .apple: say("You're signed in, so our server knows this \(device) by a number that Apple has for you in this app. It doesn't say who you are.")
        case .google, .facebook: say("You're signed in, so our server knows this \(device) by a number made from the one \(way.name) has for you. It doesn't say who you are.")
        case .email: say("You're signed in, so our server knows this \(device) by a number made from your email address. The address itself isn't there.")
        }
    }
    /// The two boards of signing in with an email address: what comes, what becomes of the address, and what's on its way.
    public var getsACode: String { say("A code of six digits comes to it.") }
    public var isNoAddress: String { say("That isn't an email address.") }
    public var addressStays: String { say("We don't keep the address. Cloudflare delivers the email, and its record of that has the address for 31 days.") }
    public func isOnItsWay(to address: String) -> String { say("A code is on its way to \(address). It's good for ten minutes, on this \(device).") }
    public var anotherAfter: String { say("Another code can go out after 30 seconds.") }
}
