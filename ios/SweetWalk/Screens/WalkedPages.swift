import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// What Sweet Walk does with Apple Health: which numbers it shows, and whether finished walks go in there. Everything on it is off until somebody turns it on.
struct WalkedPage: View {
    let model: StallModel
    @Environment(\.pages) private var pages

    var body: some View {
        let shows = model.stall.shows, words = model.words
        LongBoard(spacing: 20) {
            PageTitle(say("STEPS AND"), say("CALORIES"))
            Text(say("See what you walk on Sweet Walk. Turn on one, both or neither.")).sentence()
            Part {
                ForEach(Figure.allCases, id: \.self) { figure in
                    Toggle(isOn: Binding { shows.contains(figure) } set: { on in Task { await model.show(figure, on) } }) { Text(figure.name) }.toggleStyle(PaintedSwitch())
                }
                if model.hasNoNumbers {
                    // iOS never says that somebody has said no, so this doesn't either.
                    Text(say("No numbers yet")).heading()
                    Text(say("Your \(words.device) may not be letting us read them.")).aside()
                    Button(say("Show me where to check"), action: showWhere).buttonStyle(PlainButton(wide: false))
                } else { Text(say("Only walks you take with Sweet Walk count. Your whole day is in Apple Health. Calories are an estimate.")).aside() }
            }
            VStack(alignment: .leading, spacing: 9) {
                Text(say("What we do with them")).heading()
                MarkedList(lines: [say("Add up your walks on Sweet Walk"), say("Let you add them to a picture you share, if you want")], mark: "checkmark")
            }
            VStack(alignment: .leading, spacing: 9) {
                Text(say("What we don't do")).heading()
                MarkedList(lines: [say("Change what we suggest, your goals or your streak"), say("Put them on anything unless you add them yourself"), say("Send them to our servers, or keep a copy")], mark: "xmark")
            }
            if !shows.isEmpty, !model.hasNoNumbers {
                VStack(alignment: .leading, spacing: 4) {
                    Text(say("Turning these off hides the numbers. To stop us reading them, use your \(words.device)'s settings.")).aside()
                    Button(say("Show me where"), action: showWhere).buttonStyle(PlainButton(wide: false))
                }
            }
            IntoHealth(model: model)
        }
        .environment(\.paint, .page)
        .animation(.quick, value: model.hasNoNumbers)
        .task { await model.count() }
    }
    private func showWhere() { pages.wrappedValue.append(.healthHelp) }
}

/// Asked after a finished walk, on a board of its own. iOS can only be asked once, so this says first what goes in there, and iOS hears only of a yes.
/// It stays until iOS has its answer too, so whoever closes the app on iOS's own sheet is asked again.
struct ToHealthBoard: View {
    let model: StallModel, done: @MainActor () -> Void
    @State private var isAnswered = false
    static let paint = Paint.page
    var body: some View {
        Hoarding(least: 150) { SignText(say("PUT YOUR"), say("WALKS IN"), say("APPLE HEALTH?"), spoken: say("Put your walks in Apple Health?")) } panel: {
            VStack(alignment: .leading, spacing: 16) {
                Text(model.words.whatHealthGets).sentence()
                VStack(spacing: 4) {
                    Button(say("Put them in")) { answer(true) }.buttonStyle(PaintedButton())
                    Button(say("Not now")) { answer(false) }.buttonStyle(PlainButton())
                }
                .disabled(isAnswered)
                Text(say("You can change this in Settings.")).aside().multilineTextAlignment(.center).frame(maxWidth: .infinity)
            }
        }
        .environment(\.paint, Self.paint)
        .onAppear { model.healthCameUp() }
    }
    private func answer(_ yes: Bool) { isAnswered = true; Task { if await model.putInHealth(yes) { done() } else { isAnswered = false } } }
}

/// One switch: finished walks go into Apple Health, or they don't. The question after a walk is the same one, see `ToHealthBoard`.
struct IntoHealth: View {
    let model: StallModel
    var body: some View {
        Part(title: say("Save your walks"), text: model.words.health(model.stall, model.healthLeave)) {
            Toggle(isOn: Binding { model.stall.putsInHealth } set: { on in Task { await model.putInHealth(on) } }) { Text(say("Put my walks in Apple Health")) }.toggleStyle(PaintedSwitch())
        }
    }
}

/// Where iOS keeps what this app may read. No app can open that page or ask what's on it, so this only says the way.
struct HealthHelpPage: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        LongBoard(spacing: 24) {
            PageTitle(breaking: say("In your \(model.words.device)'s settings"), tallest: 0.62)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array([say("Privacy & Security"), say("Health"), "Sweet Walk"].enumerated()), id: \.offset) { i, name in
                    HStack(spacing: 14) {
                        Text("\(i + 1)").font(.system(.title3, design: .rounded, weight: .black)).frame(minWidth: 24, alignment: .leading)
                        Text(name).font(.system(.title3, design: .rounded, weight: .black)).fixedSize(horizontal: false, vertical: true)
                    }
                    .readsAsOne(["\(i + 1)", name])
                }
            }
            Text(say("Turn on what you want us to read, or turn it all off.")).sentence()
            Text(say("Apple doesn't tell us which you chose, so we can't check for you.")).aside()
        }
        .footed { Button(say("Got it")) { _ = pages.wrappedValue.popLast() }.buttonStyle(PaintedButton()) }
        .environment(\.paint, .page)
    }
}

/// This week's numbers on Profile, one under the other. There's no card at all while both are off, or while there's nothing to put on it.
struct WalkedCard: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        if let week = model.walkedThisWeek {
            Open {
                Beside {
                    Text(model.words.about(week)).heading().frame(maxWidth: .infinity, alignment: .leading)
                    Button(say("Change")) { pages.wrappedValue.append(.walked) }.buttonStyle(PlainButton(wide: false)).accessibilityLabel(say("Change what's shown from Apple Health"))
                }
                Beside(spacing: 24) { ForEach(Figure.allCases.filter { week.figures[$0] != nil }, id: \.self) { figure in
                    let n = model.words.number(week.figures[figure] ?? 0), name = figure == .calories ? say("Calories, roughly") : figure.name
                    VStack(alignment: .leading, spacing: 1) {
                        Text(n).font(.system(.title2, design: .rounded, weight: .black))
                        Text(name).font(.system(.subheadline, design: .rounded, weight: .semibold))
                    }
                    .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    .readsAsOne([n, name])
                } }
                .padding(20).onCard(.box, corner: Corner.tile)
                Text(model.words.thisWeek(week)).aside()
            }
        }
    }
}
