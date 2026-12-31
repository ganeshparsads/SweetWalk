import SweetWalkCore
import SweetWalkDesign
import SwiftUI

// The one sign-in there is, wherever somebody comes from, and what a guest goes without. What a tap does is up to `AccountBook`, and what an account is for up to `Guest.swift`.

/// Where they've come from, which is what the board says above the buttons. `first` is the very first board, `you` their settings and their profile, `plans` the suggestions, `helper` whatever it could have ordered or held, and `friends` the page about them.
enum SignInWhy: CaseIterable, Hashable { case first, you, plans, helper, friends }

/// The ways in, and everything that can come of a tap on one of them. Nothing is lost by saying no.
struct SignInBoard: View {
    let why: SignInWhy, book: AccountBook, model: StallModel
    /// They're in. Nil where the board turns into something else by itself then.
    var done: (@MainActor () -> Void)?
    /// They'd rather stay as they are. Nil where the bar at the foot is the way on.
    var stay: (@MainActor () -> Void)?
    @State private var stage = Stage.asking
    /// The address they've typed, for as long as this board is up.
    @State private var typed = ""
    /// Apple's sheet covers the board for a while, and what went wrong meanwhile has to be there after it.
    @State private var isNew = true
    @Environment(\.openURL) private var openURL
    @Environment(\.pages) private var pages
    @Environment(\.dynamicTypeSize) private var type
    /// The way past it stays at the edge then, on every board of setup.
    private var isLarge: Bool { type.isAccessibilitySize }

    private enum Stage: Equatable { case asking, closed, address, code(String), failed(Member.Through), exists(Member.Through, tried: Member.Through) }

    var body: some View {
        ZStack {
            switch stage {
            case .asking, .closed: asking
            case .address: AddressBoard(typed: $typed, book: book, model: model) { stage = .code($0) }.environment(\.hasBar, true).environment(\.goBack) { again() }
            case .code(let address): CodeBoard(address: address, book: book, model: model, done: { done?() }) { retype() }.environment(\.hasBar, true).environment(\.goBack) { retype() }
            case .failed(let through): notIn(through).environment(\.hasBar, true).environment(\.goBack) { again() }
            case .exists(let has, let tried): areYouSure(has, tried).environment(\.hasBar, true).environment(\.goBack) { again() }
            }
        }
        .environment(\.paint, Self.paint)
        .onAppear { if isNew { isNew = false; book.moveOn() } }.onDisappear { book.leave() }
        .task { await book.lookForWays() }
    }
    static let paint = Paint.page

    private var sign: [String] {
        switch why {
        case .first: ["SWEET", "WALK"]
        case .you: [say("SIGN IN")]
        case .plans: [say("WANT BETTER"), say("PLANS?")]
        case .helper: [say("MY HELPER")]
        case .friends: [say("FIND EACH"), say("OTHER")]
        }
    }
    private var pitch: String {
        switch why {
        case .first: say("Sign in or make an account")
        case .you: model.words.signingInAdds(friends: model.circle != nil)
        case .plans: say("These are good walks close to you. Sign in, and what you've liked before helps pick them.")
        case .helper: say("Sign in, and your helper can order ahead and hold a table for you. It asks you before every order.")
        case .friends: model.invitation == nil ? say("Sign in so a friend can find you, and you can see when they went out.") : say("Somebody has sent you an invitation. Sign in, and you'll see who.")
        }
    }
    private var asking: some View {
        Hoarding(least: why == .first ? 160 : 110) { SignText(lines: sign, spoken: why == .first ? "Sweet Walk" : sign.joined(separator: " ").lowercased().capitalizedFirst) } panel: {
            VStack(alignment: .leading, spacing: 14) {
                if let over = model.stall.signedOut { Text(model.words.signedOut(over)).aside().bold() }
                if stage == .closed { Text(say("You closed the page, so nothing has changed.")).aside().bold() }
                Text(pitch).sentence()
                // Our server has to say first which ones there are. Until then there's Apple alone, and a finger that was on its way to that one doesn't land on another.
                if book.shown.isEmpty { Text(model.words.trouble(.old, .join)).sentence() }
                VStack(spacing: 10) { ForEach(book.shown, id: \.self) { way in WayIn(through: way) { go(way) } } }.steady(book.shown).disabled(book.underWay != nil)
                VStack(spacing: 0) {
                    if !isLarge { past }
                    Button(say("What we store")) { pages.wrappedValue.append(.stored) }.buttonStyle(PlainButton())
                }
                if why == .plans { Text(say("Your plans fit your time, your goals and how far you like to walk. Our planner never sees your location.")).aside() }
            }
        }
        .footed(when: isLarge && stay != nil) { past }
        // At the left, because the mark is at the right on every board.
        .overlay { if why == .first { GeometryReader { space in language.padding(.leading, space.size.width > 600 ? 48 : 24) } } }
    }
    @ViewBuilder private var past: some View { if let stay { Button(guest, action: stay).buttonStyle(PlainButton()) } }
    private var guest: String { why == .first ? say("Use as a guest") : say("Stay a guest") }
    /// iOS keeps the language, so this leads to its settings. It's the one thing somebody has to be able to change before they can read the rest.
    private var language: some View {
        Button { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } } label: { Label { Text(model.words.language) } icon: { Image(systemName: "globe") } }
            // The mark is on the same line, so in very large words this stops growing before it gets there.
            .buttonStyle(OutlinedButton(wide: false, tight: true)).dynamicTypeSize(...DynamicTypeSize.accessibility2).modifier(ShowsLarge(name: model.words.language, icon: "globe")).padding(.top, 4).accessibilityHint(say("Opens Settings"))
            .environment(\.paint, Self.paint)
    }

    /// Where it's known what went wrong it says so, and what can't work today isn't offered again.
    private func notIn(_ through: Member.Through) -> some View {
        Plainly(trouble: model.words.couldNotSignIn(book.failed?.why, through: through)) {
            if book.mayTry { Button(say("Try again")) { go(through) }.buttonStyle(PaintedButton()).disabled(book.underWay != nil) }
            Button(guest) { (stay ?? again)() }.buttonStyle(PaintedButton(quiet: true))
        }
    }
    /// They have an account that they've made another way. That one is offered first, so nobody gets a second one by mistake.
    private func areYouSure(_ has: Member.Through, _ tried: Member.Through) -> some View {
        Plainly(trouble: model.words.hasAccount(through: has)) {
            Group {
                WayIn(through: has) { go(has) }
                Button(say("Make new account with \(tried.name)")) { go(tried, isNew: true) }.buttonStyle(PaintedButton(quiet: true))
            }
            .disabled(book.underWay != nil)
        }
    }
    private func again() { book.moveOn(); stage = .asking }
    private func retype() { book.moveOn(); stage = .address }
    private func go(_ through: Member.Through, isNew: Bool = false) {
        Task {
            switch await book.comesIn(through: through, isNew: isNew) {
            case .yes?: done?()
            case .closed?: stage = .closed
            case .address?: stage = .address
            case .no?: stage = .failed(through)
            case .exists(let has)?: stage = .exists(has, tried: through)
            case nil: break
            }
        }
    }
}

/// One of the ways, in the colors its owner wants it in. The one with an address is ours, so it's painted like everything else.
private struct WayIn: View {
    let through: Member.Through, go: @MainActor () -> Void
    @ScaledMetric(relativeTo: .title3) private var mark: CGFloat = 22
    var body: some View {
        if through == .email { Button(through.button, action: go).buttonStyle(PaintedButton(quiet: true)) } else {
            Button(action: go) { HStack(spacing: 12) { picture.frame(width: mark, height: mark).accessibilityHidden(true); Text(through.button) } }.buttonStyle(Branded(through: through))
        }
    }
    @ViewBuilder private var picture: some View {
        switch through {
        case .apple: Image(systemName: "apple.logo").font(.system(.title3, design: .rounded))
        case .google: Image("Google").resizable().scaledToFit()
        case .facebook: Image("Facebook").resizable().scaledToFit()
        case .email: EmptyView()
        }
    }
}
private struct Branded: ButtonStyle {
    let through: Member.Through
    func makeBody(configuration: Configuration) -> some View {
        let isLight = through == .google
        configuration.label
            .font(.system(.title3, design: .rounded, weight: .bold)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(isLight ? Color(hex: 0x1F1F1F) : .white)
            .padding(.horizontal, 20).padding(.vertical, 12).atLeast(58, maxWidth: .infinity)
            .background(Color(hex: isLight ? 0xFFFFFF : through == .apple ? 0x000000 : 0x0866FF), in: Corner.button)
            .overlay { if isLight { Corner.button.strokeBorder(Color(hex: 0x747775), lineWidth: 1) } }
            .contentShape(Corner.button).opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// What's the same without an account and what isn't. It only comes after somebody has picked "Use as a guest".
struct GuestBoard: View {
    /// Whether this copy has friends in it to go without.
    let hasFriends: Bool
    let stay, join: @MainActor () -> Void
    @Environment(\.dynamicTypeSize) private var type
    private var isLarge: Bool { type.isAccessibilitySize }
    var body: some View {
        Hoarding(least: 130) { SignText(say("WALKING"), say("AS A GUEST")) } panel: {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 9) {
                    Text(say("Works the same")).heading()
                    MarkedList(lines: [say("Suggestions, walks and your streak"), say("Ordering on a shop's own site")], mark: "checkmark")
                }
                VStack(alignment: .leading, spacing: 9) {
                    Text(say("What you'd miss")).heading()
                    MarkedList(lines: [say("As a guest, you get good walks close to you."), say("It can order ahead for you.")] + (hasFriends ? [say("You can still send someone an invite.")] : []), leads: [say("Walks picked for you."), say("Our helper.")] + (hasFriends ? [say("Friends in the app.")] : []), mark: "xmark")
                }
                if !isLarge { answers }
                Text(say("You can sign in later, and what you did as a guest stays.")).aside()
            }
        }
        .footed(when: isLarge) { answers }
    }
    private var answers: some View {
        VStack(spacing: 10) {
            Button(say("Continue as a guest"), action: stay).buttonStyle(PaintedButton())
            Button(say("Sign in instead"), action: join).buttonStyle(PaintedButton(quiet: true))
        }
    }
}

/// For a guest, where the account would be.
struct GuestCard: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        Part(title: say("You're using this as a guest"), text: model.words.signingInAdds(friends: model.circle != nil)) {
            Button(say("Sign in")) { pages.wrappedValue.append(.signIn(.you)) }.buttonStyle(PaintedButton())
        }
    }
}

/// The same on the start board, once by itself: after the first finished walk, or the next time the app opens for whoever was past that before there were guests. Either answer is the end of it, and so is going on to a walk.
struct GuestOnce: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        if model.mentionsSigningIn {
            Placard(paint: .box, foot: 10, spacing: 14) {
                Text(model.words.signingInAdds(friends: model.circle != nil)).sentence()
                // Side by side, so the note is short and Start stays in sight.
                Beside(spacing: 10) {
                    Button(say("Sign in")) { model.passSignIn(); pages.wrappedValue.append(.signIn(.you)) }.buttonStyle(PaintedButton())
                    Button(say("Stay a guest")) { withAnimation(.quick) { model.passSignIn() } }.buttonStyle(OutlinedButton())
                }
            }
        }
    }
}

/// What's stored about whoever signs in, one line for each place it's in, and how to be rid of it. It's one tap from every board that asks somebody to, and on the page about their account.
struct Stored: View {
    let model: StallModel
    var body: some View {
        Open(title: say("What we store")) {
            MarkedList(lines: model.stored, mark: "circle.fill")
            if model.stall.isGuest { Text(say("Delete your account: Profile, My account.")).aside() }
            if model.hasPolicy { Button(say("Our privacy policy")) { model.readPolicy() }.buttonStyle(OutlinedButton()) }
        }
    }
}
struct StoredPage: View {
    let model: StallModel
    var body: some View { LongBoard(spacing: 14) { PageTitle(say("WHAT"), say("WE STORE"), spoken: say("What we store")); Stored(model: model) }.environment(\.paint, .page) }
}
