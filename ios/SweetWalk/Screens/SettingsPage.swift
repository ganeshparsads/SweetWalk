import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// Whatever can be set, one of the four parts of the app at the foot. Friends have a page of their own there too, so there's nothing about them here.
/// It's grouped the way somebody would look for it: their account, what we suggest, what happens on a walk, and the app itself. Each row says what's set behind it, so it only has to be opened to change that.
struct SettingsPage: View {
    let model: StallModel
    @State private var showsReminders = false
    @Environment(\.pages) private var pages
    @Environment(\.openURL) private var openURL

    var body: some View {
        let words = model.words
        LongBoard(spacing: 12) {
            PageTitle(say("SETTINGS"))
            if model.account != nil { if model.stall.isGuest { GuestCard(model: model) } else { MyAccountCard(model: model) { open(.account) } } }
            Text(say("What we suggest")).heading()
            Suggesting(model: model)
            if model.hasRunner, model.stall.letsItPick { CoachSwitch(model: model) }
            PlannedForYou(model: model)
            Text(say("On a walk")).heading()
            RowBox {
                if !model.otherMaps.isEmpty { RowButton(say("Show the way in"), model.mapsApp?.name ?? say("Ask every time")) { model.changeMaps() } }
                RowButton(say("Reminders"), model.reminds) { showsReminders = true }
                if model.health != nil { RowButton(say("Apple Health"), words.appleHealth(model.stall, model.healthLeave)) { open(.walked) } }
            }
            Text(say("The app")).heading()
            RowBox {
                if model.hasRunner { RowButton(say("My helper"), words.helps(model.stall, now: model.now)) { open(.helper) }
                    RowButton(say("Weekly budget"), words.weeklyBudget(model.stall, now: model.now)) { open(.budget) }
                    RowButton(say("Try your helper"), say("Order from a made-up shop. Nobody is charged.")) { open(.practice) }
                }
                // iOS has both, for this app alone if somebody likes, so that's where this leads.
                RowButton(say("Language and units"), words.language) { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
                RowButton(say("My data"), say("Saved on this \(words.device). See it or erase it")) { open(.privacy) }
                if model.hasPolicy { RowButton(say("Privacy policy"), say("Who hears what, and for how long")) { model.readPolicy() } }
                if model.postbox != nil { RowButton(say("Write to us"), say("Opens your own mail")) { model.write() } }
            }
        }
        .environment(\.paint, .page)
        .modifier(PicksMaps(model: model))
        .modifier(PicksReminders(model: model, isUp: $showsReminders))
    }
    private func open(_ page: RootView.Page) { pages.wrappedValue.append(page) }
}

/// Whose account it is, over everything it's for.
private struct MyAccountCard: View {
    let model: StallModel, go: @MainActor () -> Void
    var body: some View {
        let since = model.words.account(model.stall, now: model.now)
        Button(action: go) {
            HStack(spacing: 14) {
                Face(photo: model.photo).frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.called).font(.system(.title3, design: .rounded, weight: .black))
                    Text(since).font(.system(.callout, design: .rounded, weight: .medium))
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.system(.body, weight: .black)).accessibilityHidden(true)
            }
            .padding(18).onCard(.box, corner: Corner.tile).contentShape(.rect(cornerRadius: Corner.tile, style: .continuous))
        }
        .buttonStyle(.plain).accessibilityLabel([say("My account"), model.called, since].aloud)
    }
}

/// What steers the suggestions, a row for each question from setup. Each says what's set, and leads to a page of its own.
private struct Suggesting: View {
    let model: StallModel
    @Environment(\.pages) private var pages

    var body: some View {
        let stall = model.stall, words = model.words
        RowBox {
            RowButton(say("What gets me out"), words.list(stall)) { open(.joys) }
            RowButton(say("Instead of"), words.instead(stall.habits, paying: stall.rules.pay)) { open(.insteadOf) }
            RowButton(stall.rules.pay.kind.name, words.suits(stall.rules)) { open(.limits) }
            if model.hasPicks { RowButton(say("Better picks"), stall.getsHelp == true ? say("On") : say("Off")) { open(.picks) } }
            RowButton(say("Never recommend me"), words.never(stall)) { open(.never) }
        }
    }
    private func open(_ page: RootView.Page) { pages.wrappedValue.append(page) }
}

// MARK: - Reminders

/// Which of the three they get, on a card over the settings. Each can be on or off by itself, and the last is off until they turn it on.
private struct PicksReminders: ViewModifier {
    let model: StallModel
    @Binding var isUp: Bool
    func body(content: Content) -> some View {
        ZStack {
            content.isCovered(isUp).allowsHitTesting(!isUp).isAway(isUp)
            if isUp { WhichReminders(model: model) { isUp = false }.environment(\.hasBar, false).environment(\.goBack) { isUp = false }.transition(.handover) }
        }
        .animation(.quick, value: isUp)
    }
}
private struct WhichReminders: View {
    let model: StallModel, done: @MainActor () -> Void
    var body: some View {
        Raised(away: done) {
            PageTitle(say("REMINDERS"))
            RowBox {
                Toggle(isOn: Binding { model.stall.remindsBefore } set: { model.remind(before: $0) }) { Text(say("Ten minutes before you leave")) }
                Toggle(isOn: Binding { model.stall.remindsThere } set: { model.remind(there: $0) }) { Text(say("When you should be there")) }
                Toggle(isOn: Binding { model.tellsMe } set: { model.tellMe($0) }) { Text(say("When there's time for a walk, once a day at most")) }
            }
            .toggleStyle(PaintedSwitch())
            if let off = model.remindersOff { Text(off).aside() }
            Button(say("Done"), action: done).buttonStyle(OutlinedButton())
        }
    }
}

/// Asked after a yes to a walk, on a board of its own. iOS can only be asked once, so this says first what would come, and iOS hears only of a yes.
struct RemindMeBoard: View {
    let model: StallModel, done: @MainActor () -> Void
    @State private var picked = Reminds(before: true, there: true)
    @Environment(\.dynamicTypeSize) private var type
    static let paint = Paint.page
    var body: some View {
        Hoarding(least: 150) { SignText(say("WANT A"), say("REMINDER?"), spoken: say("Want a reminder?")) } panel: {
            VStack(alignment: .leading, spacing: 16) {
                Text(say("Pick one, both or neither.")).sentence()
                VStack(spacing: 10) {
                    Toggle(isOn: $picked.before) { row(-600, say("Ten minutes before you leave")) }
                    Toggle(isOn: $picked.there) { row(Double(model.stall.plan?.minutes ?? 0) * 60, say("When you should be there")) }
                }
                .toggleStyle(TickedRow())
                Button(model.words.remindMe(picked)) { let picked = picked; done(); Task { await model.remindMe(picked) } }.buttonStyle(PaintedButton())
                Text(say("You can change this in Settings.")).aside().multilineTextAlignment(.center).frame(maxWidth: .infinity)
            }
        }
        .environment(\.paint, .page)
    }
    /// When it would come, in large letters, and what for.
    @ViewBuilder private func row(_ after: TimeInterval, _ what: String) -> some View {
        let time = model.stall.plan.map { model.words.time($0.leave + after) } ?? ""
        Group {
            if type.isAccessibilitySize { VStack(alignment: .leading, spacing: 2) { Text(time).heading(); Text(what) } }
            else { HStack(spacing: 14) { TileSign(lines: [time], most: 40).frame(width: 96); Text(what) } }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel([time, what].aloud)
    }
}
