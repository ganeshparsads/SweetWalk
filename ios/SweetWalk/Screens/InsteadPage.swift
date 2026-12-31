import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// The habits a walk could take the place of, and when each of them usually starts: suggestions come up for that moment. Whatever they tap counts at once, so there's nothing to lose on the way back.
struct InsteadPage: View {
    let model: StallModel
    /// The chips, from when the page opened. One that's taken off stays where it is, so another tap puts it back.
    @State private var names: [String]
    /// The hours they've said, so one that's put back starts when it did.
    @State private var hours: [String: [Int]]
    /// The one the sign is about.
    @State private var shown: String?
    @State private var isTyping = false
    @State private var own = ""
    /// They'd said yes to the dark before they came here, so there's nothing to ask.
    private let knowsTheDark: Bool
    @Environment(\.pages) private var pages

    init(model: StallModel) {
        let theirs = model.stall.habits
        self.model = model; knowsTheDark = model.stall.rules.afterDark
        _names = State(initialValue: Swap.habits + theirs.map(\.habit).filter { !Swap.habits.contains($0) })
        _hours = State(initialValue: Dictionary(theirs.map { ($0.habit, $0.hours) }) { a, _ in a })
    }

    var body: some View {
        let theirs = model.stall.habits, one = theirs.first { $0.habit == shown } ?? theirs.first
        Hoarding(least: 140) { sign(one?.habit) } panel: {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.stall.rules.pay.insteadOfWhat).heading()
                    Text(say("Pick as many as you like.")).aside()
                }
                habits(theirs)
                if !theirs.isEmpty {
                    ForEach(theirs, id: \.habit) { times($0, isOnly: theirs.count == 1) }
                    Text(say("We'll suggest a walk right before then.")).sentence()
                    if theirs.contains(where: \.isLate), !knowsTheDark {
                        Toggle(isOn: Binding { model.stall.rules.afterDark } set: { new in model.change { $0.afterDark = new } }) { Text(say("After dark is fine")) }.toggleStyle(PaintedSwitch())
                    }
                }
                VStack(spacing: 4) {
                    Button(say("Swap it")) { close() }.buttonStyle(PaintedButton()).disabled(theirs.isEmpty)
                    Button(say("Nothing, just get me out")) { model.trade([]); close() }.buttonStyle(PlainButton())
                }
            }
        }
        .environment(\.paint, .page)
        .sensoryFeedback(.selection, trigger: theirs)
    }
    private func close() { _ = pages.wrappedValue.popLast() }

    @ViewBuilder private func sign(_ habit: String?) -> some View {
        if let habit {
            let words = Swap.said(habit)
            SignText(lines: [say("INSTEAD OF"), words.uppercased(with: model.words.locale)], spoken: say("Instead of \(words)"))
        } else { SignText(say("INSTEAD"), say("OF WHAT?")) }
    }

    @ViewBuilder private func habits(_ theirs: [Swap]) -> some View {
        let picked = theirs.map(\.habit)
        Wrap(spacing: 8) {
            ForEach(names, id: \.self) { name in
                let isOn = picked.contains(name)
                chip(Swap.said(name).capitalizedFirst, isOn) { if isOn { model.trade(picked.filter { $0 != name }) } else { pick(name) } }
            }
            chip(say("Something else"), isTyping) { isTyping.toggle() }
        }
        if isTyping {
            VStack(alignment: .leading, spacing: 16) {
                PillField(label: say("Something else it could take the place of"), example: say("Type anything"), text: $own, done: add)
                if Want(own, .place) != nil { Button(say("Add it"), action: add).buttonStyle(OutlinedButton()) }
            }
            .staysAboveTheKeyboard("own", while: own)
        }
    }
    private func chip(_ words: String, _ isOn: Bool, tap: @escaping () -> Void) -> some View {
        Button(words) { withAnimation(.quick) { tap() } }
            .buttonStyle(OutlinedButton(chosen: isOn, wide: false, tight: true)).accessibilityAddTraits(isOn ? .isSelected : [])
    }
    private func pick(_ name: String) {
        model.trade(model.stall.habits.map(\.habit) + [name]); shown = model.stall.habits.last?.habit
        if let hours = hours[name] { model.expect(name, around: hours) }
    }
    /// It finishes "instead of …", so the capital a keyboard starts with goes. One we know in either language is that one.
    private func add() {
        guard let words = Want.typed(own, .place)?.words else { return }
        withAnimation(.quick) {
            pick(words)
            names += model.stall.habits.map(\.habit).filter { !names.contains($0) }
            own = ""; isTyping = false
        }
    }

    /// With more than one, each says which it is. Some start twice a day, so as many times can be on as there are.
    @ViewBuilder private func times(_ one: Swap, isOnly: Bool) -> some View {
        let name = Swap.said(one.habit).capitalizedFirst
        VStack(alignment: .leading, spacing: 8) {
            // What they typed has no question of its own, so with more than one it says which it is.
            if !isOnly, !Swap.habits.contains(one.habit) { Text(name).font(.system(.body, design: .rounded, weight: .bold)).accessibilityHidden(true) }
            Text(one.askedWhen).heading()
            Choices(label: one.askedWhen, values: Swap.Moment.allCases, fits: true, spoken: { "\(name), \($0.name)" }, name: \.name, isChosen: one.moments.contains) {
                let new = one.tapped($0).hours; hours[one.habit] = new; model.expect(one.habit, around: new)
            }
        }
    }
}
