import Foundation

/// What Apple says about somebody who signs in: a token for our server, the number it knows them by in this app and no other, and what they're called, if they gave us that. The code is for ending it again, and it's thrown away unless they're deleting their account.
public struct AppleSays: Equatable, Sendable {
    public var token, number: String, name, code: String?
    public init(token: String, number: String, name: String? = nil, code: String? = nil) { self.token = token; self.number = number; self.name = name; self.code = code }
}

/// Keeps somebody's account. Who is asked what, and in which order, is in here, so a test goes through the same steps as the app. Whoever is asked gets handed in: Apple, Google, Facebook, our server, and the keychain of this device.
@MainActor public protocol AccountKeeper: AnyObject {
    var stall: Stall { get }
    func change<T>(_ by: (inout Stall) throws -> T) rethrows -> T
    var now: Date { get }
    var pens: any Pens { get }
    /// Our server. Nil when nobody answers.
    func tell(_ ask: AccountAsk) async -> AccountSays?
    /// Whether this device has a signal, and whether the helper answers anything at all. An older one does, though it has never heard of accounts.
    func hasSignal() async -> Bool
    func isHelperThere() async -> Bool
    /// Apple's sheet, for whoever holds this pen. Nil when they've closed it.
    func askApple(for pen: any Pen) async throws -> AppleSays?
    /// Google's or Facebook's page, for whoever holds this pen, and the token that comes of it. Nil when they've closed it.
    func askTheirPage(_ way: Member.Through, for pen: any Pen) async throws -> String?
    /// Whether somebody with this number still signs in to this app, with the Apple Account that's on this device. Nil when Apple doesn't say.
    func holds(_ number: String) async -> Bool?
    /// Apple's number for them. It's only for asking Apple that, and it never leaves this device any other way. Whoever came another way has the name of that way in its place, because an empty drawer means that this is another device.
    func number() throws -> String?
    func keep(_ number: String?) throws
}

extension AccountKeeper {
    /// What went wrong, if anything did. Whoever closes the sheet has changed their mind, and then there's nothing to say. Somebody who's in already has nothing to do here, and nothing that went wrong now could be about them.
    public func signIn(through way: Member.Through = .apple) async -> AccountTrouble? {
        guard stall.signedIn == nil else { return nil }
        do {
            let pen = try change { try $0.penToSignIn(pens, now: now) }
            // Whoever is asked wants to see their face or a password. So our server is asked first, and nobody does that for nothing.
            guard let stands = try await say(.look) else { return await silence() }
            change { $0.hears(stands.state, to: .look, now: now) }; if stands.state == .closed { return .old }
            let token: String, mark: String, name: String?
            do {
                if way == .apple { guard let said = try await askApple(for: pen) else { return nil }; (token, mark, name) = (said.token, said.number, said.name) }
                else { guard let said = try await askTheirPage(way, for: pen) else { return nil }; (token, mark, name) = (said, way.rawValue, nil) }
            } catch { return await hasSignal() ? .apple : .offline }
            return try await join(through: way, more: .from(way), token: token, mark: mark, name: name)
        } catch { return losesKey() }
    }
    /// Has a code sent to an address. Nobody is signed in by that. Whoever types it in here is somebody who reads what comes there, and until then nothing but this board knows the address.
    public func sendCode(to address: String) async -> AccountTrouble? {
        guard stall.signedIn == nil else { return nil }
        do {
            _ = try change { try $0.penToSignIn(pens, now: now) }
            guard let said = try await say(.mail, more: .mail(to: address, in: .current)) else { return await hasSignal() ? .helper : .offline }
            return switch said.state { case .sent: nil; case .wait: .often; case .closed: .old; default: .post }
        } catch { return losesKey() }
    }
    public func signIn(with code: String, to address: String) async -> AccountTrouble? {
        guard stall.signedIn == nil else { return nil }
        do { _ = try change { try $0.penToSignIn(pens, now: now) }; return try await join(through: .email, more: .typed(code, to: address), mark: Member.Through.email.rawValue) } catch { return losesKey() }
    }
    /// The last step, which is the same whichever way they came. `mark` is what's in the keychain for as long as they're signed in.
    private func join(through way: Member.Through, more: AccountAsk.More, token: String? = nil, mark: String, name: String? = nil) async throws -> AccountTrouble? {
        // It's kept before they're signed in, so whoever is signed in has one here.
        do { try keep(mark) } catch { return .device }
        change { $0.isCalled(name) }
        var said = try await say(.join, more: more, token: token)
        // An answer can get lost on its way back, so it's asked once how it stands now. If nobody says, they aren't signed in here, and our server hears that as soon as it listens.
        if said == nil { said = try await say(.look); if said == nil { change { $0.mayBeSignedIn(now: now) } } }
        if said?.state == .isIn { change { $0.hears(.isIn, to: .join, through: way, now: now) }; return nil }
        try? keep(nil)
        switch said?.state { case .refused: return .refused; case .unsure: return .apple; case .full: return .full; case .closed: return .old; case .wrong: return .wrong; case .over: return .over; default: return await hasSignal() ? .helper : .offline }
    }
    /// Nobody answered. That's the signal, the helper, or a helper that has never heard of accounts.
    private func silence() async -> AccountTrouble {
        guard await hasSignal() else { return .offline }
        return await isHelperThere() ? .old : .helper
    }
    public func signOut() async -> AccountTrouble? { await end(.leave) }
    /// For all their devices. What this one knows about them stays where it is.
    /// For whoever came through Apple, our server is asked first whether it can end it there too. If it can, Apple's sheet comes up, and what Apple gives them there goes along. Whoever closes the sheet has deleted nothing yet, and can do it without Apple then.
    public func delete(atApple: Bool = true) async -> AccountTrouble? {
        guard atApple, stall.comesThrough == .apple else { return await end(.delete) }
        do {
            guard let stands = try await say(.look) else { return await hasSignal() ? .helper : .offline }
            guard stands.state == .isIn, stands.ends == true, let saved = stall.purse?.pen else { return await end(.delete) }
            let pen = try pens.pen(from: saved), apple: AppleSays?
            do { apple = try await askApple(for: pen) } catch { return await hasSignal() ? .apple : .offline }
            guard let code = apple?.code else { return .apple }
            return await end(.delete, code: code)
        } catch { return losesKey() }
    }
    /// It's only over once our server says so. If its answer got lost, it's asked once how it stands now.
    private func end(_ want: AccountAsk.Want, code: String? = nil) async -> AccountTrouble? {
        do {
            var said = try await say(want, code: code); if said == nil { said = try await say(.look) }
            guard let said, [.out, .closed].contains(said.state) else { return await hasSignal() ? .helper : .offline }
            change { $0.hears(.out, to: want, now: now) }; try? keep(nil); return nil
        } catch { return losesKey() }
    }

    /// How it stands on all their devices, for the page about it. Nil when nobody can say right now.
    public func look() async -> AccountSays? {
        guard stall.signedIn != nil, let said = try? await say(.look) else { return nil }
        hear(said, .look); return said
    }
    /// The app was opened, or they've come back to it. Nobody waits for this.
    public func wake() async {
        // With nobody signed in there's nobody whose number it could be. One can be left from before the app was deleted.
        if stall.signedIn == nil { try? keep(nil) } else { await askWhetherItHolds() }
        if let want = stall.dueAboutAccount(now: now), let said = try? await say(want) { hear(said, want) }
    }
    /// They can stop it in Settings, or there's another Apple Account on this device. Only Apple knows, so it's asked, about whoever came through it. Google and Facebook would only tell somebody who keeps a key of theirs, and nobody here does.
    public func askWhetherItHolds() async {
        guard stall.signedIn != nil, let mine = try? number() ?? "" else { return }
        // Whoever is signed in has one. Without it this is another device, which got everything from the old one but its keys.
        if mine.isEmpty { change { $0.losesKey() } } else if stall.comesThrough == .apple, await holds(mine) == false { change { $0.stopsAtApple() }; try? keep(nil) }
    }
    public func hasReadWhy() { change { $0.knowsWhy() } }

    private func hear(_ said: AccountSays, _ want: AccountAsk.Want) { change { $0.hears(said.state, to: want, now: now) }; if stall.signedIn == nil { try? keep(nil) } }
    /// Says it with the key there is. An answer about a key that has been replaced since isn't one.
    private func say(_ want: AccountAsk.Want, more: AccountAsk.More = .nothing, token: String? = nil, code: String? = nil) async throws -> AccountSays? {
        let mine = stall.purse?.number, said = await tell(try stall.says(want, more: more, token: token, code: code, pens: pens, now: now))
        return stall.purse?.number == mine ? said : nil
    }
    /// It can't sign any more, and nobody is signed in with a key that can't.
    private func losesKey() -> AccountTrouble { change { $0.losesKey() }; try? keep(nil); return .device }
}
