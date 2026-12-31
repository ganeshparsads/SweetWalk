import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// What never comes up, whatever else goes with it. They type it, or pick what they keep skipping. A place that got "Never send me here again" stands here too, and the x takes any of them off again.
struct NeverPage: View {
    let model: StallModel
    @State private var typed = ""
    private var isBlank: Bool { typed.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        let stall = model.stall, places = stall.avoided, skipped = stall.keepsSkipping
        LongBoard(spacing: 18) {
            PageTitle(say("NEVER"), say("RECOMMEND ME"))
            Text(say("We learn from what you skip. This list is for what you never want to see.")).sentence()
            ZStack(alignment: .trailing) {
                PillField(label: say("A place, a food, a thing to do"), example: say("A place, a food, a thing to do"), text: $typed, tail: 62, goes: true, done: add)
                Button(action: add) { Image(systemName: "plus").accessibilityLabel(say("Add it")) }.buttonStyle(ArrowButton()).padding(.trailing, 6).disabled(isBlank)
            }
            .staysAboveTheKeyboard("never", while: typed)
            if stall.nevers.isEmpty, places.isEmpty { Text(say("Nothing here yet.")).sentence() } else {
                RowBox {
                    ForEach(stall.nevers, id: \.self) { words in Line(name: words, detail: say("You added it")) { model.never(words, false) } }
                    ForEach(places, id: \.self) { id in
                        // The key of a place begins with its name.
                        Line(name: model.place(id)?.name ?? String(id.prefix { $0 != "@" }), detail: say("You said never again")) { model.avoid(id: id, false) }
                    }
                }
            }
            if !skipped.isEmpty {
                Open(title: say("You keep skipping")) {
                    RowBox {
                        ForEach(skipped) { want in
                            Beside {
                                Text(want.words.capitalizedFirst).font(.system(.body, design: .rounded, weight: .heavy)).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                                Button(say("Never")) { withAnimation(.quick) { model.never(want.words, true) } }.buttonStyle(OutlinedButton(wide: false, tight: true)).accessibilityLabel(say("Never recommend \(want.words)"))
                            }
                            .modifier(InARow())
                        }
                    }
                }
            }
        }
        .environment(\.paint, .page)
    }
    private func add() {
        guard !isBlank else { return }
        withAnimation(.quick) { model.never(typed, true) }; typed = ""
    }

    private struct Line: View {
        let name, detail: String, off: @MainActor () -> Void
        var body: some View {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) { Text(name).font(.system(.body, design: .rounded, weight: .heavy)); Text(detail).font(.system(.subheadline, design: .rounded, weight: .semibold)) }
                    .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).readsAsOne([name, detail])
                Button { withAnimation(.quick) { off() } } label: { Image(systemName: "xmark").font(.system(.body, weight: .black)).frame(width: 44, height: 44).contentShape(.rect) }
                    .buttonStyle(.plain).padding(.trailing, -12).accessibilityLabel(say("Take off \(name)"))
            }
            .modifier(InARow())
        }
    }
}
