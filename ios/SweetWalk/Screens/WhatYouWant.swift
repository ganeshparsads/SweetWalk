import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// Something to pick under the field: what it's called, and where that comes from.
private struct Found: Identifiable {
    let draft: Draft, detail: String
    var id: String { draft.words }

    /// The last few things they put on their list, the way they said them, so what they've just added in the settings is there when they come back. Somebody without one gets three to start from, and each leads somewhere.
    @MainActor static func ready(_ model: StallModel) -> [Found] {
        let list = Array(model.ideas.prefix(3))
        return list.isEmpty ? [Draft(ready: say("good coffee"), .food), Draft(ready: say("Live music"), .toDo), Draft(ready: say("somewhere new"), .place)].map { Found(draft: $0, detail: $0.typed.name) } : list.map(from)
    }
    /// What goes with the letters so far: from their list first, and then from everything there is to tap elsewhere. Any word in it may begin that way.
    @MainActor static func like(_ words: String, _ model: StallModel) -> [Found] {
        let known = model.ideas.map(from), all = known + Typed.ready.filter { $0.typed != .person }.map { Found(draft: Draft(ready: $0.words, $0.typed), detail: $0.typed.name) }
        var seen: Set<String> = [words.trimmingCharacters(in: .whitespaces).lowercased()]
        return Array(all.filter { Self.part(of: $0.draft.words, like: words) != nil && seen.insert($0.draft.words.lowercased()).inserted }.prefix(3))
    }
    private static func from(_ want: Want) -> Found { Found(draft: Draft(want), detail: say("From your list")) }
    /// Where the letters they've typed are in it.
    static func part(of name: String, like words: String) -> Range<String.Index>? {
        let typed = words.trimmingCharacters(in: .whitespaces)
        return typed.isEmpty ? nil : name.ranges(of: typed, isLoose: true).first { $0.lowerBound == name.startIndex || !name[name.index(before: $0.lowerBound)].isLetter }
    }
}
private extension String {
    /// Every place where that is in it, whatever has a capital or an accent.
    func ranges(of words: String, isLoose: Bool) -> [Range<String.Index>] {
        var found: [Range<String.Index>] = [], from = startIndex
        while from < endIndex, let next = range(of: words, options: isLoose ? [.caseInsensitive, .diacriticInsensitive] : [], range: from..<endIndex) { found.append(next); from = index(after: next.lowerBound) }
        return found
    }
}

/// "Or tell me what you want": one quiet line under the block, with a sample from their list that changes now and then. A tap opens `TellIt` over the board. Once there's something in it, it's peach, the button in the block says so too, and the cross clears it.
struct WantField: View {
    let model: StallModel
    @Binding var draft: Draft
    let open: @MainActor () -> Void
    @Environment(\.calm) private var calm
    @Environment(\.isPicture) private var isPicture
    @State private var began = Date.now
    private var own: Paint { draft.isBlank ? .box : .block }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(draft.isBlank ? say("Or tell me what you want") : say("What you want")).heading()
            ZStack(alignment: .trailing) {
                Button(action: open) {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").font(.system(.body, weight: .bold)).accessibilityHidden(true)
                        if draft.isBlank { sample } else { Text(draft.words) }
                        Spacer(minLength: 0)
                    }
                    .font(.system(.body, design: .rounded, weight: draft.isBlank ? .semibold : .bold)).multilineTextAlignment(.leading)
                    .padding(.leading, 20).padding(.trailing, draft.isBlank ? 20 : 56).padding(.vertical, 10).atLeast(56)
                    .foregroundStyle(own.paintColor).background(own.groundColor, in: Corner.button).contentShape(Corner.button)
                }
                .buttonStyle(.plain).accessibilityLabel(say("What you're in the mood for")).accessibilityValue(draft.words)
                if !draft.isBlank { Clears(draft: $draft) }
            }
            .landing("field")
        }
        .animation(.quick, value: draft.isBlank)
    }
    /// It goes through its list once and stops at the first again. It stands still in a picture, and for whoever has asked for less to move.
    private var sample: some View {
        let all = Found.ready(model).map(\.id)
        return TimelineView(.explicit((0...max(1, all.count)).map { began + 4 * Double($0) })) { time in
            let turn = calm || isPicture ? 0 : max(0, Int((time.date.timeIntervalSince(began) / 4).rounded())) % max(1, all.count)
            Text(all.indices.contains(turn) ? all[turn] : say("Type anything")).contentTransition(.opacity).animation(calm ? nil : .quick, value: turn)
        }
    }
}
/// The cross at the end of a field.
private struct Clears: View {
    @Binding var draft: Draft
    var body: some View {
        Button { draft = Draft() } label: { Image(systemName: "xmark").font(.system(.body, weight: .black)).frame(width: 44, height: 44).contentShape(.rect) }
            .buttonStyle(.plain).foregroundStyle(Paint.block.paintColor).padding(.trailing, 8).accessibilityLabel(say("Clear what you want"))
    }
}

/// The field with the keyboard up, on a panel over the start board. Under it is what's on their list, or what goes with the letters so far. A tap on one of those fills it in and goes back to the board, where the button says it. Their own words go looking right away, like "Go" on the keyboard.
struct TellIt: View {
    let model: StallModel
    @Binding var draft: Draft
    let look: @MainActor () -> Void
    let away: @MainActor () -> Void
    /// They've stopped typing, and nobody can tell what kind of thing it is.
    @State private var isUnclear: Bool
    init(model: StallModel, draft: Binding<Draft>, look: @escaping @MainActor () -> Void, away: @escaping @MainActor () -> Void) {
        self.model = model; _draft = draft; self.look = look; self.away = away; _isUnclear = State(initialValue: draft.wrappedValue.isUnclear)
    }
    var body: some View {
        Raised(away: away) {
            HStack(spacing: 10) {
                Text(say("Or tell me what you want")).heading()
                Spacer(minLength: 0)
                Button(action: away) { Image(systemName: "xmark").font(.system(.body, weight: .black)).frame(width: 44, height: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(say("Close"))
            }
            ZStack(alignment: .trailing) {
                PillField(label: say("What you're in the mood for"), example: Found.ready(model).first?.id ?? say("Type anything"), text: $draft.words, isName: draft.typed == .person, tail: draft.isBlank ? 20 : 56, goes: true, opens: true, done: look)
                if !draft.isBlank { Clears(draft: $draft) }
            }
            if draft.isTooLong { TooLong() } else {
                if isUnclear { KindOfThing(draft: $draft) }
                RowBox {
                    if !draft.isBlank { RowButton(say("Look for \u{201C}\(draft.words)\u{201D}"), say("Your own words"), go: look) }
                    ForEach(draft.isBlank ? Found.ready(model) : Found.like(draft.words, model)) { one in
                        RowButton(one.draft.words, one.detail, marks: Found.part(of: one.draft.words, like: draft.words)) { draft = one.draft; away() }
                    }
                }
            }
        }
        // Halfway through a word nobody can tell, so that has to wait.
        .task(id: draft.words) {
            if draft.isUnclear, !isUnclear { guard (try? await Task.sleep(for: .seconds(0.7))) != nil else { return } }
            if draft.isUnclear != isUnclear { withAnimation(.quick) { isUnclear = draft.isUnclear } }
        }
    }
}
