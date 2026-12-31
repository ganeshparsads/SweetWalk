import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// Somebody's account: since when, what it adds up to on all their devices, what's stored, and the two ways out of it. Whoever isn't signed in any more reads why, on the board to sign in again.
struct AccountPage: View {
    let book: AccountBook, model: StallModel
    @Environment(\.pages) private var pages
    /// They've tapped Sign out here, so this page is on its way to the one before it and doesn't turn into another first.
    @State private var isLeaving = false
    /// What went wrong on another page isn't told here. A sheet can cover this one, and then it comes up again with what went wrong meanwhile.
    @State private var isNew = true

    var body: some View {
        ZStack { if model.stall.signedIn != nil || isLeaving { mine } else { SignInBoard(why: .you, book: book, model: model, stay: back) } }
            .onAppear { if isNew { isNew = false; book.moveOn() } }.onDisappear { book.leave() }
    }
    private var mine: some View {
        LongBoard(spacing: 16) {
            PageTitle(say("MY ACCOUNT"))
            if let since = model.stall.signedIn { Part { Text(model.words.signedIn(since: since, through: model.stall.comesThrough ?? .apple, now: model.now)).heading() } }
            if let spent = book.stands.flatMap({ model.words.spent($0, of: model.stall.rules.week, asks: model.words.asks(model.stall, now: model.now)) }) { Part(title: spent.amounts, text: spent.meaning) {} } else if book.isSilent {
                Part(text: say("Your helper isn't answering, so nobody can say right now what it has spent, or on how many devices you're signed in.")) { Button(say("Ask again")) { Task { await book.ask() } }.buttonStyle(OutlinedButton()) }
            } else { Part(text: say("Asking what your helper has spent\u{2026}")) {} }
            Stored(model: model)
            Text(say("Signing out is for this \(model.words.device) alone. Your streak, places and walks stay on it, and what it has spent this week still counts for it.")).aside()
            if let failed = book.failed { WentWrong(failed: failed, model: model) }
            VStack(spacing: 10) {
                Button(say("Sign out"), action: leave).buttonStyle(OutlinedButton()).disabled(book.underWay != nil)
                Button(say("Delete my account")) { pages.wrappedValue.append(.deleteAccount) }.buttonStyle(RedButton())
            }
        }
        .environment(\.paint, .page)
        .task { await book.ask() }
    }
    private func back() { _ = pages.wrappedValue.popLast() }
    private func leave() { isLeaving = true; Task { await book.does(.leave); if model.stall.signedIn == nil { back() } else { isLeaving = false } } }
}

/// What didn't work, and what to do about it. It comes into sight by itself, and whoever listens hears it at once.
struct WentWrong: View {
    let failed: AccountBook.Failure, model: StallModel
    @Environment(\.reveal) private var reveal
    private static let place = "trouble"
    var body: some View {
        let words = model.words.trouble(failed.why, failed.want, through: failed.through)
        Text(words).sentence().padding(.bottom, 8).id(Self.place)
            .onAppear { reveal?(Self.place); AccessibilityNotification.Announcement(words).post() }
    }
}

/// Once more before it's gone, on a board of its own: what goes, and what stays. It only says that it's done when our server has, and then the one thing that only they can do.
struct DeletePage: View {
    let book: AccountBook, model: StallModel
    static let paint = Paint.stop
    @Environment(\.pages) private var pages
    /// Apple's sheet covers the page for a while, as it does on the board about signing in.
    @State private var isNew = true
    var body: some View {
        ZStack {
            if book.isDeleted {
                Plainly(trouble: model.words.deletedAccount(atApple: book.isOverAtApple, through: book.deleted ?? .apple)) { Button(say("Done"), action: leave).buttonStyle(PaintedButton()) }
            } else { asking }
        }
        // Whoever is still tapping when it's gone doesn't tap that away as well.
        .steady(book.isDeleted)
        .environment(\.paint, Self.paint).environment(\.goBack, leave)
        .onAppear { if isNew { isNew = false; book.moveOn() } }.onDisappear { book.leave() }
    }
    private var asking: some View {
        let means = model.words.deletingAccount(atApple: book.endsAtApple, friends: model.circle != nil)
        return Hoarding(least: 150) { SignText(say("DELETE"), say("IT ALL?")) } panel: {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 9) { Text(say("Gone for good")).heading(); MarkedList(lines: means.goes, mark: "xmark") }
                VStack(alignment: .leading, spacing: 9) { Text(say("Stays on this \(model.words.device)")).heading(); MarkedList(lines: means.stays, mark: "checkmark") }
                if let note = means.note { Text(note).aside() }
                if let failed = book.failed { WentWrong(failed: failed, model: model) }
                VStack(spacing: 10) {
                    Button(say("Keep it"), action: leave).buttonStyle(PaintedButton())
                    Button(say("Delete my account")) { Task { await book.does(.delete) } }.buttonStyle(OutlinedButton()).disabled(book.underWay != nil)
                    // Nobody has to show Apple anything to be rid of it here.
                    if book.failed?.why == .apple { Button(say("Delete it without Apple")) { Task { await book.does(.delete, atApple: false) } }.buttonStyle(OutlinedButton()).disabled(book.underWay != nil) }
                }
            }
        }
    }
    /// Back to where they were. After the last word that isn't the page about an account they don't have any more.
    private func leave() { pages.wrappedValue.removeAll { $0 == .deleteAccount || book.isDeleted && $0 == .account } }
}
