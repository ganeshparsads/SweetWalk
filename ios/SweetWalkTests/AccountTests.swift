@testable import SweetWalkCore
import Foundation
import Synchronization
import Testing
@testable import SweetWalk

/// The number Apple has for somebody, and where it's kept.
@Suite struct AppleNumberTests {
    private let safe = MadeUpSafe()
    private var drawer: AppleNumber { AppleNumber(safe: safe.safe) }

    /// It's no use to any other device, so it neither syncs nor goes along in a copy of this one.
    @Test func itStaysOnThisDevice() throws {
        try drawer.keep("001234.abc"); _ = try drawer.load(); try drawer.keep(nil); #expect(safe.asked.map(\.what) == ["lose", "add", "find", "lose"])
        for (what, how) in safe.asked { #expect(how["class"] == "genp" && how["svce"] == "app.sweetwalk.account" && how["acct"] == "apple" && ["0", "false"].contains(how["sync"]) && how["agrp"] == nil && how["accc"] == nil, "\(what): \(how)") }
        #expect(safe.asked[1].how["pdmn"] == "cku", "once it has been unlocked for the first time, and on this one alone")
    }
    @Test func theresNeverMoreThanOne() throws {
        #expect(try drawer.load() == nil); try drawer.keep("one"); try drawer.keep("two"); #expect(try drawer.load() == "two" && safe.kept.count == 1); try drawer.keep(nil); try drawer.keep(nil); #expect(try drawer.load() == nil && safe.kept.isEmpty)
    }
    /// Going on as if there were none would sign somebody out who only hasn't unlocked their phone yet.
    @Test func aLockedKeychainIsntAnEmptyOne() throws {
        try drawer.keep("one"); safe.says = .locked
        #expect(throws: PhoneKeys.Locked.self) { try drawer.load() }; #expect(throws: PhoneKeys.Locked.self) { try drawer.keep("two") }; #expect(throws: PhoneKeys.Locked.self) { try drawer.keep(nil) }
        safe.says = .fine; #expect(try drawer.load() == "one")
    }
}

/// Apple, as far as this goes. It says what it's told to say, and remembers what it was asked.
final class MadeUpApple: SigningIn {
    static let number = "001234.0a1b2c3d4e5f.0905", token = "head.body-from-apple.signature", code = "c0a1.0.once"
    private struct State { var asked: [(nonce: String, name: Bool)] = [], stands = AppleStands.fine, isClosed = false }
    private let state = Mutex(State()), over = AsyncStream<Void>.makeStream()
    var asked: [(nonce: String, name: Bool)] { state.withLock { $0.asked } }
    var says: AppleStands { get { state.withLock { $0.stands } } set { state.withLock { $0.stands = newValue } } }
    /// They close the sheet instead.
    var isClosed: Bool { get { state.withLock { $0.isClosed } } set { state.withLock { $0.isClosed = newValue } } }
    @MainActor func ask(nonce: String, name: Bool) async throws -> AppleSays? { state.withLock { $0.asked.append((nonce, name)) }; return isClosed ? nil : AppleSays(token: Self.token, number: Self.number, name: "Samantha Exampleson", code: Self.code) }
    func stands(_ number: String) async -> AppleStands { number == Self.number ? says : .nobody }
    func endings() -> AsyncStream<Void> { over.stream }
    /// Somebody has stopped it in Settings, while the app is open.
    func stops() { says = .stopped; over.continuation.yield() }
}
/// Google's and Facebook's pages, as far as this goes. No sheet comes up, and nobody is asked anything over the wire.
final class MadeUpWeb: WebSigningIn {
    static let token = "head.body-from-a-page.signature", code = "4/0A-once", more = "a key to more than they were asked for"
    private struct State { var opened: [SignInPage.Visit] = [], swapped: [SignInPage.Swap] = [], isClosed = false, isForAnother = false, isSilent = false, backs = PretendAccount.backs }
    private let state = Mutex(State())
    var opened: [SignInPage.Visit] { state.withLock { $0.opened } }
    var swapped: [SignInPage.Swap] { state.withLock { $0.swapped } }
    var isClosed: Bool { get { state.withLock { $0.isClosed } } set { state.withLock { $0.isClosed = newValue } } }
    /// It comes back with an answer to somebody else's visit. Or nobody swaps the code.
    var isForAnother: Bool { get { state.withLock { $0.isForAnother } } set { state.withLock { $0.isForAnother = newValue } } }
    var isSilent: Bool { get { state.withLock { $0.isSilent } } set { state.withLock { $0.isSilent = newValue } } }
    var backs: WaysBack { get { state.withLock { $0.backs } } set { state.withLock { $0.backs = newValue } } }
    @MainActor func open(_ visit: SignInPage.Visit) async throws -> URL? { state.withLock { $0.opened.append(visit) }; return isClosed ? nil : visit.answer(Self.code, state: isForAnother ? "another" : nil) }
    func swap(_ ask: SignInPage.Swap) async -> Data? { state.withLock { $0.swapped.append(ask) }; return isSilent ? nil : Data(#"{"access_token":"\#(Self.more)","id_token":"\#(Self.token)"}"#.utf8) }
}
/// Our server, as far as it goes for the one device in a test. What it really does is tested in test/people.test.mjs.
final class MadeUpServer: Sendable {
    private struct State { var asked: [AccountAsk.Want] = [], more: [AccountAsk.More] = [], isIn = false, isAway = false, ends = false, ways = SignInWays(apple: true) }
    private let state = Mutex(State())
    static let every = SignInWays(apple: true, google: PretendAccount.google, facebook: PretendAccount.facebook, email: true)
    var asked: [AccountAsk.Want] { state.withLock { $0.asked } }
    /// What else each of those asks said.
    var more: [AccountAsk.More] { state.withLock { $0.more } }
    var ways: SignInWays { get { state.withLock { $0.ways } } set { state.withLock { $0.ways = newValue } } }
    var isIn: Bool { get { state.withLock { $0.isIn } } set { state.withLock { $0.isIn = newValue } } }
    var isAway: Bool { get { state.withLock { $0.isAway } } set { state.withLock { $0.isAway = newValue } } }
    /// It has a key of Apple's, so it can end it there too.
    var ends: Bool { get { state.withLock { $0.ends } } set { state.withLock { $0.ends = newValue } } }
    func hears(_ ask: AccountAsk) -> AccountSays? {
        state.withLock { s in
            guard !s.isAway, let want = ask.want else { return nil }
            s.asked.append(want); s.more.append(ask.more); if want == .mail { return AccountSays(.sent) }; if want == .join, ask.more.through == .email, ask.more.code != PretendAccount.code { return AccountSays(.wrong) }
            if want == .join { s.isIn = true } else if want != .look { s.isIn = false }
            return s.isIn ? AccountSays(.isIn, devices: 1, cents: 950, ends: s.ends ? true : nil) : AccountSays(.out, ended: ask.code == nil ? nil : true)
        }
    }
}
/// A world with nothing in it but somebody to sign in with.
struct Registrar: World, Runner, Registry {
    let usual = FakeWorld(), apple = MadeUpApple(), web = MadeUpWeb(), safe = MadeUpSafe(), server = MadeUpServer(), signal = Kept(true)
    /// What happens while our server is thinking about this.
    let meanwhile = Kept<(@MainActor @Sendable (AccountAsk.Want) async -> Void)?>(nil)
    /// The real way to a helper, for whoever wants to see what goes over it.
    var link: Outside?
    var maySignIn = true, hasRunner = true

    var signIn: (apple: any SigningIn, web: any WebSigningIn, drawer: AppleNumber)? { maySignIn ? (apple, web, AppleNumber(safe: safe.safe)) : nil }
    func ways() async -> SignInWays? { if let link { return await link.ask(.ways) }; return server.isAway ? nil : server.ways }
    func hasSignal() async -> Bool { signal.value }
    func account(_ ask: AccountAsk) async -> AccountSays? {
        if let link { return await link.ask(.me(ask)) }
        if let want = ask.want { await meanwhile.value?(want) }
        return server.hears(ask)
    }
    func here() async throws -> Here { try await usual.here() }
    /// Whether there's anywhere to go.
    var finds = false
    func spots(for search: Lookup, near here: Here, rules: Rules) async throws -> [Spot] { finds ? try await usual.spots(for: search, near: here, rules: rules) : [] }
    func cards(_ ask: CardAsk) async -> CardNews? { finds ? await usual.cards(ask) : nil }
    func advice(on note: Note) async -> Advice? { await usual.advice(on: note) }
    func sky(over here: Here) async throws -> Sky { try await usual.sky(over: here) }
    func busy(_ span: DateInterval) async -> [DateInterval] { [] }
    @MainActor func pay(on page: Checkout) async {}
    var pens: any Pens { Staged.pens }
    func tell(_ ask: RunnerAsk) async -> RunnerNews? { nil }
    func pay(_ trip: UUID) async -> RunnerPay? { nil }
    func rules() async -> RunnerRules? { server.isAway ? nil : Staged.trips?.rules }
    func practising(_ print: @escaping @MainActor @Sendable (ReceiptLine) -> Void) -> any World & Runner { self }
}
/// Something in a struct that a test can change later on.
final class Kept<Value: Sendable>: Sendable {
    private let held: Mutex<Value>
    init(_ value: Value) { held = Mutex(value) }
    var value: Value { get { held.withLock { $0 } } set { held.withLock { $0 = newValue } } }
}

/// An account in the app: one thing after another, whatever comes in between, and what the pages say meanwhile.
/// Who's asked what, and in which order, is tested in the core.
@Suite @MainActor struct AccountBookTests {
    private func model(_ world: Registrar) -> StallModel { StallModel(clock: { Staged.opening }) { _ in world } }
    private func waits(for what: () -> Bool) async -> Bool { for _ in 0..<100 { if what() { return true }; try? await Task.sleep(for: .milliseconds(20)) }; return false }

    @Test func signingInAndOutAgain() async throws {
        let world = Registrar(), model = model(world), book = try #require(model.account); await book.does(.join)
        #expect(model.stall.signedIn == Staged.opening && book.failed == nil && book.underWay == nil && world.server.asked == [.look, .join]); #expect(world.safe.kept.values.map { String(decoding: $0, as: UTF8.self) } == [MadeUpApple.number])
        #expect(world.apple.asked.map(\.nonce) == [try Staged.pens.pen(from: #require(model.stall.purse?.pen)).nonce], "a print of the key that signs their yeses")
        await book.ask(); #expect(book.stands == AccountSays(.isIn, devices: 1, cents: 950) && !book.isSilent)
        // Nobody answers, so nobody makes anything up, and nobody is signed out who only said they'd like to be.
        world.server.isAway = true; await book.ask(); #expect(book.stands == nil && book.isSilent); await book.does(.leave); #expect(book.failed == .init(want: .leave, why: .helper) && model.stall.signedIn != nil)
        book.moveOn(); #expect(book.failed == nil); world.server.isAway = false; await book.does(.leave); #expect(model.stall.signedIn == nil && !world.server.isIn && book.failed == nil && world.safe.kept.isEmpty)
    }
    @Test func deletingItIsTheOnlyThingWithALastWord() async throws {
        let world = Registrar(), model = model(world), book = try #require(model.account); await book.does(.join); #expect(!book.isDeleted); await book.does(.delete); #expect(book.isDeleted && model.stall.signedIn == nil && world.server.asked.last == .delete && world.safe.kept.isEmpty)
        book.moveOn(); #expect(!book.isDeleted); await book.does(.join); await book.does(.leave); #expect(!book.isDeleted)
    }
    /// Apple's sheet comes up once more, and whoever closes that one hears that nothing is gone yet.
    @Test func deletingItEndsItAtAppleToo() async throws {
        let world = Registrar(), model = model(world), book = try #require(model.account); world.server.ends = true; await book.does(.join); await book.ask(); #expect(book.endsAtApple)
        world.apple.isClosed = true; await book.does(.delete); #expect(book.failed == .init(want: .delete, why: .apple) && model.stall.signedIn != nil && !book.isDeleted); #expect(world.apple.asked.last?.name == false, "nobody needs their name for that")
        world.apple.isClosed = false; await book.does(.delete); #expect(book.isDeleted && book.isOverAtApple && model.stall.signedIn == nil && world.safe.kept.isEmpty)
        // Without Apple it goes too, and then something is left to do.
        await book.does(.join); await book.does(.delete, atApple: false); #expect(book.isDeleted && !book.isOverAtApple)
        // Whoever has gone back before the sheet could come up hears nothing of it.
        await book.does(.join); world.meanwhile.value = { want in if want == .look { book.leave() } }; let sheets = world.apple.asked.count; await book.does(.delete); #expect(world.apple.asked.count == sheets && book.failed == nil && !book.isDeleted && model.stall.signedIn != nil)
    }
    @Test func aSecondTapIsTheSameTap() async throws {
        let world = Registrar(), model = model(world), book = try #require(model.account), tapped = { let taps = (0..<3).map { _ in Task { await book.does(.join) } }; for tap in taps { await tap.value } }
        // Whoever closes the sheet after that doesn't get another one.
        world.apple.isClosed = true; await tapped(); #expect(world.apple.asked.count == 1 && world.server.asked == [.look] && model.stall.signedIn == nil && book.failed == nil)
        world.apple.isClosed = false; await tapped(); #expect(world.apple.asked.count == 2 && world.server.asked == [.look, .look, .join] && model.stall.signedIn != nil)
    }
    /// Apple's sheet closes, and the app wakes up behind it while our server is still being asked. With nobody signed in yet it would throw away the number that Apple has just given it.
    @Test func wakingUpInBetweenWaitsItsTurn() async throws {
        let world = Registrar(), model = model(world), book = try #require(model.account); var woken: [Task<Void, Never>] = []
        world.meanwhile.value = { want in guard want == .join else { return }; woken.append(Task { await book.comeBack() }); try? await Task.sleep(for: .milliseconds(60)) }
        await book.does(.join); #expect(woken.count == 1); for one in woken { await one.value }; #expect(!world.safe.kept.isEmpty)
        world.meanwhile.value = nil; await book.comeBack(); #expect(model.stall.signedIn != nil && !world.server.asked.contains(.leave))
    }
    /// Our server took its time, and they went on to something else. Apple's sheet doesn't come up over that.
    @Test func whoeverHasLeftNeverSeesTheSheet() async throws {
        let world = Registrar(), model = model(world), book = try #require(model.account)
        world.meanwhile.value = { want in if want == .look { book.leave() } }; await book.does(.join); #expect(world.apple.asked.isEmpty && book.failed == nil && model.stall.signedIn == nil)
        // The next time it does.
        world.meanwhile.value = nil; await book.does(.join); #expect(world.apple.asked.count == 1 && model.stall.signedIn != nil)
    }
    /// They stop it in Settings, and Apple says so while the app is open. Our server hears it too.
    @Test func appleSaysThatItsOver() async throws {
        let world = Registrar(), model = model(world), book = try #require(model.account); await book.does(.join); await book.comeBack(); #expect(model.stall.signedIn != nil)
        world.apple.stops(); #expect(await waits { !world.server.isIn }); #expect(model.stall.signedOut == .apple && world.server.asked.last == .leave && world.safe.kept.isEmpty)
        // It says why until they've read it.
        book.leave(); #expect(model.stall.signedOut == nil)
    }
    /// When Apple couldn't look it says the same as when there's another person. So that counts only with a signal.
    @Test func anotherAppleAccountNeedsASignalToBeTrue() async throws {
        let world = Registrar(), model = model(world), book = try #require(model.account); await book.does(.join); world.apple.says = .nobody
        world.signal.value = false; await book.comeBack(); #expect(model.stall.signedIn != nil); world.signal.value = true; await book.comeBack(); #expect(model.stall.signedIn == nil && model.stall.signedOut == .apple)
        world.apple.says = .silent; await book.does(.join); await book.comeBack(); #expect(model.stall.signedIn != nil, "no answer is none")
    }
    /// Without the right to ask, or without a helper, there's nothing to sign in to, and no page brings it up.
    @Test func aCopyThatCantSaysNothingOfIt() {
        #expect(StallModel(clock: { Staged.opening }) { _ in FakeWorld() }.account == nil); #expect(model(Registrar(maySignIn: false)).account == nil && model(Registrar(hasRunner: false)).account == nil && model(Registrar()).account != nil)
        let ours = "app.sweetwalk.ios", rights = "SweetWalk/Friends.entitlements"; #expect(AppleSignIn.may(rights: rights, as: ours))
        #expect(!AppleSignIn.may(rights: nil, as: ours) && !AppleSignIn.may(rights: "", as: ours) && !AppleSignIn.may(rights: rights, as: ours + ".test") && !AppleSignIn.may(rights: rights, as: nil))
    }
    /// A name is asked for as long as it's of any use, and what Apple gives is filled in where friends would see it.
    @Test func aNameIsOnlyAskedForFriends() async throws {
        let world = Registrar(), alone = model(world); await alone.account?.does(.join); #expect(world.apple.asked.map(\.name) == [false], "nobody keeps friends here")
        func among(_ town: String) throws -> StallModel { try #require(Staged.model(["-staged", "start", "-account", "out", "-friends", town])) }
        let new = try among("nobody"), known = try among("joined"); await new.circle?.rests(); await known.circle?.rests(); #expect(new.account?.asksForName == true && known.account?.asksForName == false)
    }
    /// Every staged board is what it's called, so whoever looks at one sees that and nothing else.
    @Test(arguments: PretendAccount.since) func aStagedAccountIsWhatItsCalled(_ how: String) async throws {
        let model = try #require(Staged.model(["-staged", "start", "-account", how])), book = try #require(model.account), over: [String: Account.Over] = ["key": .key, "stopped": .apple, "elsewhere": .elsewhere]
        #expect(await waits { model.stall.signedOut != nil || model.stall.signedIn != nil && book.underWay == nil }); try await Task.sleep(for: .seconds(1)); await book.ask()
        #expect(model.stall.signedOut == over[how] && (model.stall.signedIn == nil) == (over[how] != nil)); #expect(book.isSilent == ["silent", "away"].contains(how) || over[how] != nil)
        let spent = model.stall.signedIn == nil ? nil : book.stands.flatMap { model.words.spent($0, of: model.stall.rules.week)?.amounts }; #expect(spent == ["in": "$9.50 of $15", "ends": "$9.50 of $15", "two": "$13.50 of $15", "much": "$34"][how])
    }
    /// Each ending that comes before Apple's sheet has a stand-in that really gets there. The others take a tap on that, and walks have one.
    @Test func theEndingsAreAllDifferent() async throws {
        var seen: [String: AccountTrouble] = [:]
        for how in ["offline", "nohelper", "old", "noapple"] { let model = try #require(Staged.model(["-staged", "start", "-account", how])), book = try #require(model.account); await book.does(.join); seen[how] = book.failed?.why }
        #expect(seen == ["offline": .offline, "nohelper": .helper, "old": .old, "noapple": .apple])
    }
}

/// What goes over the wire for an account, and what's on the receipt about it.
extension OutsideTests {
    @Test func anAccountIsAKeyATokenAndNothingElse() async throws {
        let server = MadeUpServer(); Tap.clean(); Tap.runner = { ask in if case .me(let own) = ask.say { server.hears(own).map { Door.seal($0, to: ask.id) } } else { nil } }
        var lines: [(line: String, sent: Int)] = [], link = Outside(session: Self.session()) { lines.append(("\($0.to): \($0.sent)", Tap.requests.count)) }; link.runner = .init(address: "192.168.1.20:8790", sealed: Door.link)
        let world = Registrar(link: link), model = StallModel(clock: { Staged.opening }) { _ in world }, book = try #require(model.account)
        await book.does(.join); #expect(model.stall.signedIn != nil && model.stall.firstName == "Samantha", "as long a name as friends would see"); await book.ask(); await book.does(.delete); await book.does(.join); await book.does(.leave)
        #expect(server.asked == [.look, .join, .look, .look, .delete, .look, .join, .leave] && Tap.asks.count == 8)
        // Each of them was on the receipt before it went, in words of its own.
        let (how, join) = ("Your helper: Asked how your account stands", "Your helper: Asked it to sign you in, with the number Apple has for you in this app")
        #expect(lines.map(\.line) == [how, join, how, how, "Your helper: Asked it to delete your account", how, join, "Your helper: Asked it to sign you out"] && lines.map(\.sent) == Array(0..<8))
        // The token goes with what it's for, and with nothing else. Neither their name nor the number Apple has for them ever goes by itself.
        #expect(Tap.letters.map { $0.contains(MadeUpApple.token) } == [false, true, false, false, false, false, true, false]); #expect(Tap.letters.allSatisfy { !$0.contains(MadeUpApple.code) }, "nor does a code that nobody can use")
        let all = Tap.letters + Tap.requests.map { "\($0.url!.absoluteString) \($0.allHTTPHeaderFields ?? [:])" }; #expect(all.count == 16)
        for secret in ["Samantha", "Exampleson", MadeUpApple.number] { #expect(all.allSatisfy { !$0.contains(secret) }, "\(secret)") }
    }
}

/// The other ways in, over the wire.
extension OutsideTests {
    /// The address and the code go in the sealed letter to our server, and nobody else hears of either from this app.
    @Test func anAddressGoesToOurServerAndNobodyElse() async throws {
        let server = MadeUpServer(); server.ways = MadeUpServer.every; Tap.clean(); Tap.runner = { ask in switch ask.say { case .me(let own): server.hears(own).map { Door.seal($0, to: ask.id) }; case .ways: Door.seal(server.ways, to: ask.id); default: nil } }
        var lines: [String] = [], link = Outside(session: Self.session()) { lines.append("\($0.to): \($0.sent)") }; link.runner = .init(address: "192.168.1.20:8790", sealed: Door.link)
        let world = Registrar(link: link), model = StallModel(clock: { Staged.opening }) { _ in world }, book = try #require(model.account); await book.lookForWays(); #expect(book.shown == Member.Through.allCases)
        #expect(await book.sends(to: "sam@mail.example")); #expect(!(await book.types("000000", from: "sam@mail.example")) && book.failed?.why == .wrong); #expect(await book.types(PretendAccount.code, from: "sam@mail.example")); await book.does(.leave); #expect(await book.comesIn(through: .google) == .exists(.email)); #expect(await book.comesIn(through: .google, isNew: true) == .yes)
        let typed = "Your helper: Asked it to sign you in, with your email address and the code from there"; #expect(lines == ["Your helper: Asked which ways to sign in there are", "Cloudflare, through your helper: Asked it to send a code to your email address", typed, typed, "Your helper: Asked it to sign you out", "Your helper: Asked how your account stands", "Your helper: Asked it to sign you in, with the number Google has for you"])
        // In the open there's neither of them. Only our server can read the letters.
        let open = Tap.requests.map { "\($0.url!.absoluteString) \($0.allHTTPHeaderFields ?? [:])" }; #expect(open.count == 7 && open.allSatisfy { !$0.contains("mail.example") && !$0.contains(PretendAccount.code) && !$0.contains(MadeUpWeb.token) }); #expect(Tap.letters.map { $0.contains("sam@mail.example") } == [false, true, true, true, false, false, false] && Tap.letters.allSatisfy { !$0.contains(MadeUpWeb.code) && !$0.contains(MadeUpWeb.more) })
    }
    /// The code from their page goes back to them and nowhere else, without a cookie, and only a short and plain yes counts.
    @Test func theCodeIsHandedBackToWhoeverGaveIt() async throws {
        Tap.clean(); var lines: [String] = []; let outside = Outside(session: Self.session()) { lines.append("\($0.to): \($0.sent)") }, ways = MadeUpServer.every, backs = PretendAccount.backs
        let google = try #require(SignInPage(.google, ways, backs)).visit(nonce: "n").swap("once"), facebook = try #require(SignInPage(.facebook, ways, backs)).visit(nonce: "n").swap("once"), said = #"{"id_token":"a.b.c"}"#
        Tap.answers = { _ in (200, Data(said.utf8)) }; #expect(await outside.swap(google) == Data(said.utf8)); #expect(await outside.swap(facebook) == Data(said.utf8)); #expect(lines == ["Google: Handed back the code from its page, for the number it has for you", "Facebook: Handed back the code from its page, for the number it has for you"])
        #expect(Tap.requests.map(\.httpMethod) == ["POST", "GET"] && Tap.requests.map { $0.url?.host() } == ["oauth2.googleapis.com", "graph.facebook.com"] && Tap.requests.allSatisfy { !$0.httpShouldHandleCookies && $0.value(forHTTPHeaderField: "Cookie") == nil } && Tap.requests[0].value(forHTTPHeaderField: "Content-Type") == "application/x-www-form-urlencoded" && Tap.requests[0].url?.query() == nil)
        for (status, data) in [(400, Data(said.utf8)), (302, Data(said.utf8)), (200, Data(repeating: 32, count: 65537))] { Tap.answers = { _ in (status, data) }; #expect(await outside.swap(google) == nil, "\(status)") }
    }
}

/// Somebody who hasn't signed in, in a copy where they could.
@Suite @MainActor struct GuestModelTests {
    /// With the rules for guests on, as they are in the app that people get.
    private func model(_ world: Registrar, vault: Vault? = nil, crew: (any Crew)? = nil, guestRules: Bool = true) -> StallModel { StallModel(vault: vault, crew: crew, guestRules: guestRules, clock: { Staged.opening }) { _ in world } }
    private func waits(for what: () -> Bool) async -> Bool { for _ in 0..<100 { if what() { return true }; try? await Task.sleep(for: .milliseconds(20)) }; return false }
    private func town() -> CountedTown { CountedTown(.all, now: Staged.opening, meet: Staged.opening + 9000) }

    /// The suggestion that comes by itself on the first opening of a day comes for a guest too, by what they've said they like. Nobody else hears of it, and signing in alone doesn't change that.
    @Test func theOneByItselfComesForAGuestToo() async throws {
        let clock = Kept(Staged.opening); var world = Registrar(); world.finds = true
        let m = StallModel(clock: { clock.value }) { [world] _ in world }; m.welcome(); _ = m.add("a park", .place); for words in ["dumplings", "soup"] { _ = m.add(words, .food) }; m.change { $0.afterDark = true; $0.latestHour = 23 }; #expect(m.stall.isHeldBack); await m.wake()
        clock.value += 86400; await m.wake(); #expect(m.greets == 1 && m.stall.current != nil); #expect(await world.usual.asked.notes.isEmpty); m.leave()
        await m.account?.does(.join); #expect(!m.stall.isGuest); clock.value += 86400; await m.wake(); #expect(m.greets == 2 && m.stall.current != nil); #expect(await world.usual.asked.notes.isEmpty); m.leave()
        m.getHelp(true); await m.look(); #expect(await !world.usual.asked.notes.isEmpty, "there was something to ask all along")
    }
    /// It's this copy that says so, whatever an earlier one has saved.
    @Test func whoIsAGuestIsUpToThisCopy() async throws {
        #expect(model(Registrar()).stall.isGuest && !model(Registrar(maySignIn: false)).stall.isGuest && !model(Registrar(hasRunner: false)).stall.isGuest)
        let vault = Vault(url: URL.temporaryDirectory.appending(path: "guest \(UUID()).json")); defer { try? FileManager.default.removeItem(at: vault.url) }
        var saved = Stall(now: Staged.opening, secret: 7); saved.welcome(); saved.canSignIn = true; saved.guestRules = true; vault.save(saved); #expect(!model(Registrar(maySignIn: false), vault: vault).stall.isGuest && !model(Registrar(), vault: vault, guestRules: false).stall.isHeldBack)
        (saved.canSignIn, saved.guestRules) = (nil, nil); vault.save(saved); let here = model(Registrar(), vault: vault); #expect(here.stall.isHeldBack); await here.account?.does(.join); #expect(!here.stall.isGuest && !model(Registrar(), vault: vault).stall.isGuest)
    }
    /// The switch is on in the app that people get. A copy that can't sign anybody in has no guests, so there it changes nothing.
    @Test func theRulesAreOnInTheAppPeopleGet() {
        #expect(StallModel.guestRules); let one = StallModel(crew: town(), clock: { Staged.opening }) { _ in Registrar() }, none = StallModel(crew: town(), clock: { Staged.opening }) { _ in Registrar(maySignIn: false) }
        #expect(one.stall.isHeldBack && one.circle != nil && one.friends == nil && one.comesIn == .guest && !one.hasPicks); #expect(!none.stall.isGuest && !none.stall.isHeldBack && none.friends === none.circle && none.friends != nil && none.comesIn == .plain && none.hasPicks)
    }
    /// With the switch off a guest has their friends, their photo and everything else.
    @Test func withoutTheRulesAGuestKeepsEverything() async throws {
        let crew = town(), one = StallModel(crew: crew, guestRules: false, clock: { Staged.opening }) { _ in Registrar() }; #expect(one.stall.isGuest && !one.stall.isHeldBack && one.friends === one.circle && one.friends != nil && !one.mentionsSigningIn)
        await one.wake(); #expect(await waits { one.company.count == 4 }); #expect(one.friends?.friends?.people.count == 4); let ring = Ring(about: "x", knock: "y"); await one.answer(.isIn, to: ring); await one.opened(by: ring); #expect(!one.asksToSignIn)
    }
    /// Signing in turns nothing on. Whoever hasn't said is asked then: on a board of setup, or once on the start board. No answer there is a no. A guest is never asked, whether their rules are on or not.
    @Test(arguments: [true, false]) func signingInTurnsNothingOn(_ guestRules: Bool) async throws {
        let one = model(Registrar(), guestRules: guestRules); #expect(!one.asksFirst && !one.asksOnce); one.welcome(); #expect(one.stall.isGuest && one.stall.getsHelp == nil && !one.stall.letsItPick && !one.asksOnce)
        await (try #require(one.account)).does(.join); #expect(one.stall.getsHelp == nil && !one.stall.letsItPick && one.asksFirst && one.asksOnce); one.passHelp(); #expect(!one.asksOnce && !one.stall.letsItPick)
        for yes in [true, false] { let other = model(Registrar(), guestRules: guestRules); other.welcome(); await other.account?.does(.join); other.getHelp(yes); #expect(!other.asksOnce && other.stall.letsItPick == yes) }
        let first = model(Registrar(), guestRules: guestRules); await first.account?.does(.join); #expect(first.asksFirst && !first.stall.letsItPick); first.welcome(); #expect(first.stall.getsHelp == nil && !first.stall.letsItPick, "starting out is no answer to it")
        let none = model(Registrar(maySignIn: false), guestRules: guestRules); #expect(none.asksFirst); none.welcome(); #expect(none.stall.getsHelp == nil)
    }
    /// What a tap on one of the ways comes to, for the board that asks. Before our server has said which ones it has there's Apple alone. Whoever closes the sheet has changed their mind, a second tap is the same tap, and nothing about them is kept but that they're in.
    @Test func everyWayInComesToSomething() async throws {
        let world = Registrar(), model = model(world), book = try #require(model.account); world.server.ways = MadeUpServer.every; #expect(book.shown == [.apple]); for way in Member.Through.allCases where way != .apple { #expect(await book.comesIn(through: way) == .no && book.failed == nil && book.mayTry) }; #expect(world.server.asked.isEmpty && world.apple.asked.isEmpty && world.web.opened.isEmpty && model.stall.isGuest)
        world.apple.isClosed = true; #expect(await book.comesIn(through: .apple) == .closed && model.stall.isGuest); world.apple.isClosed = false; world.server.isAway = true; #expect(await book.comesIn(through: .apple) == .no && book.failed?.why == .helper && book.mayTry); world.server.isAway = false
        let taps = (0..<3).map { _ in Task { await book.comesIn(through: .apple) } }; var came: [SignedIn?] = []; for tap in taps { came.append(await tap.value) }; #expect(came.filter { $0 == .yes }.count == 1 && came.filter { $0 == nil }.count == 2 && !model.stall.isGuest && model.comesIn == .member)
    }
    /// An account they've made another way comes first, and only a second yes makes another one. Nothing is asked of Apple before that.
    @Test func anotherAccountIsOfferedFirst() async throws {
        let model = try #require(Staged.model(["-staged", "start", "-account", "exists"])), book = try #require(model.account); await book.lookForWays(); #expect(await book.comesIn(through: .apple) == .exists(.google) && model.stall.isGuest)
        // Through Google they're back in the one they have, and nobody asks them anything.
        let world = Registrar(), one = self.model(world), mine = try #require(one.account); world.server.ways = MadeUpServer.every; await mine.lookForWays(); #expect(await mine.comesIn(through: .google) == .yes); await mine.does(.leave)
        for way in [Member.Through.apple, .facebook, .email] { #expect(await mine.comesIn(through: way) == .exists(.google)) }; #expect(world.apple.asked.isEmpty && world.server.asked.filter { $0 == .join }.count == 1)
        #expect(await mine.comesIn(through: .apple, isNew: true) == .yes && one.stall.comesThrough == .apple); await mine.does(.leave)
        // One that isn't on the board any more can't be offered, so it isn't brought up.
        world.server.ways.apple = false; await mine.lookForWays(); #expect(await mine.comesIn(through: .google) == .yes)
    }
    /// Signing in from the board, signing out and deleting: afterwards there's nothing in the keychain or on our server, and everything of theirs is still here.
    @Test func inAndOutAndGone() async throws {
        let world = Registrar(), model = model(world), book = try #require(model.account); model.welcome(); _ = model.changeAccount { $0.add(Want("dumplings", .food)!) }; let list = model.stall.list; #expect(model.stall.isGuest && !list.isEmpty)
        #expect(await book.comesIn(through: .apple) == .yes && !model.stall.isGuest && !world.safe.kept.isEmpty && world.server.isIn); await book.does(.leave); #expect(model.stall.isGuest && world.safe.kept.isEmpty && !world.server.isIn && model.stall.list == list)
        #expect(await book.comesIn(through: .apple) == .yes); await book.does(.delete); #expect(book.isDeleted && model.stall.isGuest && world.safe.kept.isEmpty && !world.server.isIn && world.server.asked.last == .delete && model.stall.list == list && !model.stall.isNew)
    }
    /// What's stored says nothing about the large model before there's a yes to it.
    @Test func whatAScreenCanAsk() async throws {
        let one = model(Registrar(), crew: town()); #expect(one.stored.count == 4 && !one.stored.contains { $0.contains("DeepSeek") }); #expect(model(Registrar()).stored.count == 3); await one.account?.does(.join); #expect(one.stored.count == 4); one.getHelp(true); #expect(one.stored.count == 5)
        let world = Registrar(), closed = model(world), book = try #require(closed.account); world.apple.isClosed = true; await book.does(.join); #expect(book.failed == nil && closed.stall.isGuest, "whoever closes the sheet is still a guest, and nothing went wrong")
        world.apple.isClosed = false; world.server.isAway = true; await book.does(.join); #expect(book.failed?.want == .join && closed.stall.isGuest)
    }
    /// Their friends are there once they've signed in, and nobody has let go of any of them meanwhile.
    @Test func friendsComeWithAnAccount() async throws {
        let crew = town(), one = model(Registrar(), crew: crew); #expect(one.friends == nil && one.circle != nil && one.company.isEmpty); await one.wake(); #expect(await waits { one.circle?.hasFriends == true }); #expect(one.friends == nil && one.company.isEmpty && one.questions.isEmpty && one.hearsFriends == nil)
        let book = try #require(one.account); await book.does(.join); #expect(await waits { one.company.count == 4 }); #expect(one.friends === one.circle); await book.does(.leave); #expect(one.friends == nil && one.company.isEmpty && one.circle?.friends?.people.count == 4)
    }
    /// "I'm in" under a friend's notification, or a tap on it, leads to the page that says what it takes.
    @Test func anAnswerToAFriendTakesAnAccount() async {
        let one = model(Registrar(), crew: town()), ring = Ring(about: "x", knock: "y"); await one.answer(.isIn, to: ring); #expect(one.asksToSignIn && one.stall.together.isEmpty && one.stall.plan == nil); one.asksToSignIn = false; await one.opened(by: ring); #expect(one.asksToSignIn && one.opens == nil)
        one.asksToSignIn = false; await one.answer(.cant, to: ring); #expect(!one.asksToSignIn); #expect(model(Registrar()).circle == nil)
    }
}

/// The other ways in: what stands on the board, a page of Google's or Facebook's, and a code by email.
@Suite @MainActor struct WaysInBookTests {
    private func model(_ world: Registrar) -> StallModel { StallModel(clock: { Staged.opening }) { _ in world } }
    private func waits(for what: () -> Bool) async -> Bool { for _ in 0..<100 { if what() { return true }; try? await Task.sleep(for: .milliseconds(20)) }; return false }
    private func kept(_ world: Registrar) -> [String] { world.safe.kept.values.map { String(decoding: $0, as: UTF8.self) } }

    /// Asked each time a board comes up, and never before one does. A server that's silent or older means Apple alone, and that way leads somewhere everywhere.
    @Test func theBoardGoesByWhatOurServerSays() async throws {
        let world = Registrar(), model = model(world), book = try #require(model.account); #expect(book.shown == [.apple] && !book.takesMail && model.stored.count == 3)
        world.server.ways = MadeUpServer.every; await book.lookForWays(); #expect(book.shown == Member.Through.allCases && book.takesMail && model.stored.count == 4)
        // This copy has no way back from Google, so there's no button for it, whatever our server has.
        world.web.backs = WaysBack(); #expect(book.shown == [.apple, .email]); world.server.ways = SignInWays(email: true); await book.lookForWays(); #expect(book.shown == [.email])
        world.server.isAway = true; await book.lookForWays(); #expect(book.shown == [.apple])
        // A way that has gone away since leads nowhere, whoever still has a button for it.
        for way in [Member.Through.google, .facebook, .email] { #expect(await book.comesIn(through: way) == .no && book.failed == nil) }; #expect(world.server.asked.isEmpty && world.web.opened.isEmpty, "and nobody was asked anything about somebody")
        // What the app was built with is the one thing it doesn't hear from our server. This copy was built with nothing.
        #expect(WebSignIn.built == WaysBack())
    }
    @Test func aPageOfTheirsTakesThemIn() async throws {
        for way in [Member.Through.google, .facebook] {
            let world = Registrar(), model = model(world), book = try #require(model.account); world.server.ways = MadeUpServer.every; await book.lookForWays(); #expect(await book.comesIn(through: way) == .yes && model.stall.comesThrough == way && kept(world) == [way.rawValue])
            let visit = try #require(world.web.opened.first), nonce = try Staged.pens.pen(from: #require(model.stall.purse?.pen)).nonce; #expect(visit.through == way && visit.page.absoluteString.contains("nonce=\(nonce)&"), "a print of the key that signs their yeses"); #expect(world.web.swapped == [visit.swap(MadeUpWeb.code)])
            #expect(world.server.asked == [.look, .join] && world.server.more == [.nothing, .from(way)] && world.apple.asked.isEmpty)
            // Apple isn't asked about somebody it doesn't know, and nothing has to be ended there.
            world.server.ends = true; world.apple.says = .stopped; await book.comeBack(); await book.ask(); #expect(model.stall.signedIn != nil && !book.endsAtApple); await book.does(.delete); #expect(book.isDeleted && book.deleted == way && world.apple.asked.isEmpty && kept(world).isEmpty && model.stall.comesThrough == nil)
        }
    }
    @Test func aPageThatComesToNothing() async throws {
        let world = Registrar(), model = model(world), book = try #require(model.account); world.server.ways = MadeUpServer.every; await book.lookForWays()
        world.web.isClosed = true; #expect(await book.comesIn(through: .google) == .closed && book.failed == nil && world.web.swapped.isEmpty); world.web.isClosed = false
        // An answer to somebody else's visit isn't one, and its code is never used.
        world.web.isForAnother = true; #expect(await book.comesIn(through: .google) == .no && book.failed == .init(want: .join, why: .apple, through: .google) && world.web.swapped.isEmpty); world.web.isForAnother = false
        world.web.isSilent = true; #expect(await book.comesIn(through: .facebook) == .no && book.failed?.through == .facebook && world.web.swapped.count == 1); #expect(!world.server.asked.contains(.join) && kept(world).isEmpty && model.stall.isGuest && model.stall.comesThrough == nil)
        // Whoever has gone on to something else gets no page over that.
        world.web.isSilent = false; world.meanwhile.value = { want in if want == .look { book.leave() } }; let pages = world.web.opened.count; _ = await book.comesIn(through: .google); #expect(world.web.opened.count == pages && book.failed == nil && model.stall.isGuest)
    }
    @Test func aCodeByEmailTakesThemIn() async throws {
        let world = Registrar(), model = model(world), book = try #require(model.account), to = "sam@mail.example"; book.again = .milliseconds(400); world.server.ways = SignInWays(apple: true, email: true); await book.lookForWays(); #expect(await book.comesIn(through: .email) == .address && world.server.asked.isEmpty)
        #expect(await book.sends(to: to) && book.justWritten == to && world.server.asked == [.mail] && world.server.more[0].to == to)
        // For as long as one is fresh no other goes there, and whoever asks again is sent on to the one they have. Another address gets one at once.
        #expect(await book.sends(to: to) && world.server.asked == [.mail]); #expect(await book.sends(to: "priya@mail.example") && world.server.asked == [.mail, .mail] && book.justWritten == "priya@mail.example"); #expect(await waits { book.justWritten == nil }); #expect(await book.sends(to: to) && world.server.asked.count == 3)
        #expect(!(await book.types("000000", from: to)) && book.failed == .init(want: .join, why: .wrong, through: .email) && model.stall.isGuest); #expect(await book.types(PretendAccount.code, from: to) && model.stall.comesThrough == .email && kept(world) == ["email"] && book.failed == nil)
        #expect(world.apple.asked.isEmpty && world.web.opened.isEmpty); #expect(!String(decoding: try JSONEncoder().encode(model.stall), as: UTF8.self).contains("mail.example"), "the address isn't kept, and neither is the code")
        world.server.isAway = true; await book.lookForWays(); #expect(book.shown == [.apple] && book.takesMail, "what's stored goes for whoever came in this way, too"); world.server.isAway = false
        await book.does(.leave); #expect(model.stall.isGuest && kept(world).isEmpty); world.server.isAway = true; #expect(!(await book.sends(to: to)) || book.justWritten == to)
    }
    /// Every way that's on the board leads somewhere in a staged copy too, and what goes wrong there has an ending of its own.
    @Test func stagedCopiesHaveAllOfThem() async throws {
        // The book only knows its day for as long as somebody has the board.
        var boards: [StallModel] = []; func staged(_ how: String, _ ways: [String] = []) async throws -> AccountBook { let board = try #require(Staged.model(["-staged", "start", "-account", how] + ways)); boards.append(board); let book = try #require(board.account); await book.lookForWays(); return book }
        #expect(try await staged("out").shown == Member.Through.allCases); #expect(try await staged("out", ["-ways", "apple,email"]).shown == [.apple, .email]); #expect(try await staged("out", ["-ways", "email"]).shown == [.email]); for how in ["old", "nohelper", "offline"] { #expect(try await staged(how).shown == [.apple]) }
        for (how, why) in [("nomail", AccountTrouble.post), ("often", .often)] { let book = try await staged(how); #expect(!(await book.sends(to: "sam@mail.example")) && book.failed?.why == why) }
        let book = try await staged("out"); #expect(await book.sends(to: "sam@mail.example")); for n in 1...5 { #expect(!(await book.types("000000", from: "sam@mail.example")) && book.failed?.why == (n < 5 ? .wrong : .over)) }; #expect(await book.types(PretendAccount.code, from: "sam@mail.example"))
    }
}
