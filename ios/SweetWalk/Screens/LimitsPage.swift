import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// What suits you. What it puts first keeps to these, unless there's nothing that does, and then it says so.
struct LimitsPage: View {
    let model: StallModel
    /// From when the page opened, so the letters don't change size over the finger that's choosing.
    @State private var sign: [String]
    init(model: StallModel) { self.model = model; _sign = State(initialValue: model.stall.rules.pay.kind.sign) }

    var body: some View {
        LongBoard(spacing: 14) {
            PageTitle(sign[0], sign[1])
            Open(title: say("Walking, running or biking?")) {
                Choices(label: say("Walking, running or biking?"), values: Pay.allCases, name: \.name, isChosen: { $0 == model.stall.rules.pay }, choose: { new in model.change { $0.pay = new } })
            }
            LimitsPicker(model: model)
            WhenFree(model: model)
        }
        .environment(\.paint, .page)
    }
}

/// How far, what time and what weather. Setup asks the same, but not walking or biking: the start board does that every time.
struct LimitsPicker: View {
    let model: StallModel
    /// Setup says here, once, what seeing their calendar is good for.
    var saysWhy = false
    private var rules: Rules { model.stall.rules }

    var body: some View {
        Open(title: say("How far")) {
            Slide(say("Most minutes to get there"), Scale.minutes, at: rules.longestWalk, shown: { say("Up to \($0) minutes") }, typed: Scale.minutes(in:)) { new in model.change { $0.longestWalk = new } }
        }
        Open(title: say("What time")) {
            Slide(from: say("From"), to: say("Home by"), Rules.hours, between: rules.out, shown: model.words.hour, typed: Rules.read) { new in model.change { $0.out = new } }
            // Two parts of the day with one left out between them don't fit on one line. It's still so, until they move an end.
            if rules.skipsTheAfternoon { Text(say("Not in the afternoon, as you've said before.")).aside() }
            row(say("After dark"), [false, true], name: { $0 ? say("Fine") : say("No") }, now: rules.afterDark) { new in model.change { $0.afterDark = new } }
        }
        if saysWhy, let why = model.why { Part { Text(why).aside() } }
        Open(title: say("What weather")) {
            row(say("Rain"), [false, true], name: { $0 ? say("Fine") : say("Dry only") }, now: rules.comfort.rainIsFine) { new in model.change { $0.comfort.rainIsFine = new } }
            Slide(from: say("Coldest"), to: say("Hottest"), Comfort.scale(model.degrees), between: rules.comfort.between(model.degrees), shown: { "\($0)°" }, typed: { typed, _ in Degrees.read(typed) }) { new in model.change { $0.comfort.keep(new, in: model.degrees) } }
            Text(say("When it's worse than that, or there's a weather warning, it tells you to stay in. You can go anyway, unless the warning is extreme.")).aside()
        }
    }
    private func row<Value: Hashable>(_ label: String, _ values: [Value], name: @escaping (Value) -> String, now: Value, choose: @escaping (Value) -> Void) -> some View {
        Sharing(gap: 28) { Text(label).font(.system(.body, design: .rounded, weight: .bold)); chips(label, values, name, now, choose) }
    }
    private func chips<Value: Hashable>(_ label: String, _ values: [Value], _ name: @escaping (Value) -> String, _ now: Value, _ choose: @escaping (Value) -> Void) -> some View {
        Choices(label: label, values: values, fits: true, spoken: { "\(label), \(name($0))" }, name: name, isChosen: { $0 == now }, choose: choose)
    }
}

/// Their day as the app sees it, and finding the gap in it by itself: how that's going, or the one thing it still needs. No other board brings it up.
struct WhenFree: View {
    let model: StallModel
    @Environment(\.startIn) private var startIn
    var body: some View {
        if model.lets != nil {
            Open(title: say("When you're free")) {
                TheirDay(model: model, start: startIn)
                WhatItSees(model: model, leadsOn: true)
                if let needs = model.needs { WhatItNeeds(needs: needs, model: model) }
            }
        }
    }
}
/// One sentence and the button that goes with it. iOS asks about each of these things only once, so after a no the button leads to where it can be changed.
struct WhatItNeeds: View {
    let needs: Words.Needs, model: StallModel
    @Environment(\.openURL) private var openURL
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(needs.text).aside()
            if needs.button != nil { button.buttonStyle(OutlinedButton()).padding(.top, 6) }
        }
        // The next question takes the place of the one before, right where the finger is.
        .steady(needs)
    }
    @ViewBuilder private var button: some View {
        switch needs.button {
        case .tellMe: Button(say("Tell me")) { model.tellMe(true) }
        case .notices: Button(say("Tell me")) { Task { await model.askToRemind() } }
        case .settings: Button(say("Open Settings")) { openURL(InSettings.ours.url) }
        case .switches: Button(say("Open Settings")) { openURL(InSettings.notifications.url) }
        case nil: EmptyView()
        }
    }
}
