import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// "What gets you out?" Six tiles. A tap on one picks any of it and opens it, a chip narrows that down, and their own words fit into any of them. What's picked is painted across the tile, and once it closes it moves to the top.
/// All of it is on their list the moment it's tapped, and what the tiles show is read back from there. So it's one page, wherever it comes up.
struct TilesPage: View {
    enum Asks {
        /// At setup.
        case first
        /// Once more, right after the first walk that was worth it.
        case more
        /// Behind their own page, for good.
        case always
    }
    struct Own: Hashable { let chip: Lure.Chip, lure: Lure }
    let model: StallModel
    var asks = Asks.first
    @Binding var own: [Own]
    /// What was on their list when it came up. Only what they put on top of that is an answer.
    var had: Set<UUID> = []
    @State var open: Lure?
    var next: @MainActor () -> Void = {}
    @State private var typed = ""
    /// Nothing moves while somebody's picking, so they're only sorted when one opens or closes.
    @State private var order = Lure.allCases
    /// The one that was open before.
    @State private var shown: Lure?
    private struct Whole: Hashable { let lure: Lure }
    /// A finger has had the page since one opened or closed, so it doesn't move by itself any more.
    @State private var isTheirs = false
    @Environment(\.calm) private var calm
    @Environment(\.goBack) private var goBack
    @Environment(\.hasBar) private var hasBar

    /// What they typed themselves has a chip of its own on the tile it goes with, and so does whatever was offered somewhere else.
    static func own(in stall: Stall, _ asks: Asks) -> [Own] { stall.tiles().flatMap { lure, picks in picks.filter { !offered(on: lure, asks).contains($0) }.map { Own(chip: $0, lure: lure) } } }
    private static func offered(on lure: Lure, _ asks: Asks) -> [Lure.Chip] { asks == .first ? lure.choices : lure.allChoices }
    private func chips(on lure: Lure) -> [Lure.Chip] { lure.offers(Self.offered(on: lure, asks), and: own.filter { $0.lure == lure }.map(\.chip)) }
    private var count: Int { model.stall.list.count { !had.contains($0.id) } }
    private var tiles: [Lure: [Lure.Chip]] { model.stall.tiles(typed: Dictionary(own.map { ($0.chip.words.lowercased(), $0.lure) }) { $1 }) }

    var body: some View {
        if asks == .always { page } else {
            page.footed {
                // What's being typed takes the place of "Any of it".
                let coming = Want.items(in: typed).count, any = open.flatMap { tiles[$0]?.first }.flatMap { $0.isAny ? model.stall.listed($0.words) : nil }
                let all = count + coming - (coming > 0 && any.map { !had.contains($0.id) } == true ? 1 : 0)
                if all == 0 { Button(asks == .first ? say("Skip for now") : say("Later"), action: next).buttonStyle(PaintedButton(quiet: true)) }
                else { Button(all == 1 ? say("That gets me out") : say("Those get me out")) { add(); next() }.buttonStyle(PaintedButton()).disabled(Lure.isTooLong(typed)) }
            }
        }
    }
    private var page: some View {
        let tiles = tiles, isIdle = asks != .always && open == nil && count == 0
        return ScrollViewReader { scroll in
            LongBoard(spacing: 14) {
                title(isIdle)
                Tiles {
                    ForEach(order, id: \.self) { lure in
                        let picked = tiles[lure] ?? []
                        LureTile(lure: lure, picked: picked, chips: chips(on: lure), isOpen: open == lure, isIdle: isIdle, typed: $typed, kinds: asks == .always ? model : nil, tap: { show(open == lure ? nil : lure) }, choose: { choose($0, on: lure) }, add: { withAnimation(.quick) { add() } })
                            // All of it that has to be in sight, and room for the buttons at the top.
                            .background { Color.clear.id(Whole(lure: lure)).padding(.top, -64).padding(.bottom, -14).allowsHitTesting(false) }
                            .layoutValue(key: Tiles.IsWide.self, value: open == lure || !picked.isEmpty)
                    }
                }
            }
            // Once it has all its height: just far enough to see the whole of the one that opened, or where the one that closed went with its picks.
            .task(id: open) {
                let last = shown; shown = open; isTheirs = false
                guard let lure = open ?? last, open != nil || tiles[lure] != nil, (try? await Task.sleep(for: .seconds(calm ? 0.05 : 0.3))) != nil, !isTheirs else { return }
                withAnimation(calm ? nil : .quick) { scroll.scrollTo(Whole(lure: lure)) }
            }
            .onScrollPhaseChange { if $1 == .interacting { isTheirs = true } }
        }
        .environment(\.hasBar, hasBar || open != nil).environment(\.goBack, stepBack)
        // A staged board opens one the way a finger would.
        .onAppear { if let first = open { open = nil; show(first) } else { sort() } }
    }
    /// Back closes an open tile first, and it's there for that even where there's nothing to go back to.
    private var stepBack: (@MainActor () -> Void)? {
        if open == nil { return goBack }
        return { show(nil) }
    }
    @ViewBuilder private func title(_ isIdle: Bool) -> some View {
        if asks == .always { PageTitle(say("WHAT GETS"), say("ME OUT"), spoken: say("What gets me out")) } else {
            let asked = asks == .first ? say("What gets you out?") : say("What else gets you out?")
            Tag(asks == .first ? say("For our suggestions") : say("That one worked"))
            if isIdle { WideSign(lines: Lure.halves(asked.uppercased(with: Tongue.current.locale)), tallest: 0.43).accessibilityElement().accessibilityLabel(asked).accessibilityAddTraits(.isHeader) }
            else { Text(asked).font(.system(.title, design: .rounded, weight: .black)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader) }
        }
    }
    /// What was being typed on the one that closes is kept. A tile nothing was picked on yet counts as picked the moment it opens.
    private func show(_ lure: Lure?) {
        withAnimation(calm ? nil : .quick) {
            add(); sort()
            if let lure, (tiles[lure] ?? []).isEmpty { put(lure.first, on: lure) }
            open = lure
        }
    }
    private func sort() { let tiles = tiles; order = order.filter { tiles[$0] != nil } + Lure.allCases.filter { tiles[$0] == nil } }
    private func choose(_ chip: Lure.Chip, on lure: Lure) {
        let (off, goesOn) = model.stall.tapped(chip, among: tiles[lure] ?? [])
        for want in off { model.takeOff(want) }
        if goesOn { put(chip, on: lure) }
    }
    private func put(_ chip: Lure.Chip, on lure: Lure) {
        // Typed on another tile before, it's on this one now.
        own.removeAll { $0.lure != lure && $0.chip.isSame(as: chip) }
        if !Self.offered(on: lure, asks).contains(where: chip.isSame), !own.contains(where: { $0.chip.isSame(as: chip) }) { own.append(Own(chip: chip, lure: lure)) }
        model.put(chip.words, as: chip.typed)
    }
    private func add() {
        guard let open else { return }; if Lure.isTooLong(typed) { return TooLong.isHeard() }
        for chip in open.chips(for: typed) where !(tiles[open] ?? []).contains(where: chip.isSame) { choose(chip, on: open) }
        typed = ""
    }
}

private struct LureTile: View {
    let lure: Lure, picked: [Lure.Chip], chips: [Lure.Chip], isOpen, isIdle: Bool
    @Binding var typed: String
    /// Only on their own page: where what's picked takes them can be narrowed down further.
    let kinds: StallModel?
    let tap: @MainActor () -> Void, choose: @MainActor (Lure.Chip) -> Void, add: @MainActor () -> Void
    /// Goes up with each new pick, so its letters go up one at a time.
    @State private var turn = 0
    /// What they've typed so far, as of the last pause.
    @State private var painted = ""
    @Environment(\.paint) private var page
    @Environment(\.calm) private var calm

    /// Soft plum until something on it is picked, and then the color of the walks it leads to.
    private var own: Paint { picked.isEmpty && !isOpen ? .box : lure.purpose.paint }
    private var sign: [String] { lure.sign(for: picked, typing: isOpen && !typed.isEmpty ? painted : "") }
    private var lines: [String] { !sign.isEmpty ? sign : isOpen ? [lure.sign.joined(separator: " ")] : lure.sign }
    /// More lines get more room, and each a little less than the last.
    private var most: CGFloat {
        guard !sign.isEmpty else { return isOpen ? 62 : isIdle ? 70 : 48 }
        return (isOpen ? [92, 134, 180, 214] : [62, 118, 168, 206])[min(sign.count, 4) - 1]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: tap) {
                TileSign(lines: lines, most: most, turn: turn)
                    .frame(maxWidth: .infinity, minHeight: sign.isEmpty && !isOpen ? most : nil)
                    .padding(18).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(lure.name).accessibilityValue(lure.state(picked, isOpen: isOpen)).accessibilityAddTraits(picked.isEmpty || isOpen ? [] : .isSelected)
            if isOpen {
                VStack(alignment: .leading, spacing: 16) {
                    Choices(label: lure.name, values: chips, fits: true, name: \.name, isChosen: isPicked, choose: pick)
                    VStack(alignment: .leading, spacing: 16) {
                        PillField(label: say("Type your own"), example: say("Or type your own"), text: $typed, isName: lure == .friend, painted: $painted, done: add)
                        if Lure.isTooLong(typed) { TooLong() } else if kinds != nil, !Want.items(in: typed).isEmpty { Button(say("Add it"), action: add).buttonStyle(OutlinedButton()) }
                    }
                    // What they type is painted on the tile, which makes it taller and pushes this down.
                    .staysAboveTheKeyboard("entry", while: typed, painted: painted)
                    if let kinds {
                        // A comedy club is all that comedy can be, so there's nothing to leave out.
                        let joys = picked.compactMap { kinds.joy($0.words) }.filter { $0.kinds.count != 1 || !$0.isReady }
                        if !joys.isEmpty { Text(say("Tap a kind to leave it out.")).aside(); ForEach(joys) { JoyKinds(joy: $0, model: kinds) } }
                    }
                }
                .padding([.horizontal, .bottom], 18)
                .transition(.fade)
            }
        }
        .foregroundStyle(own.paintColor)
        .background(own.groundColor, in: .rect(cornerRadius: Corner.tile, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if !picked.isEmpty, !isOpen {
                Image(systemName: "checkmark").font(.system(.subheadline, design: .rounded, weight: .black)).dynamicTypeSize(...DynamicTypeSize.large).foregroundStyle(page.groundColor)
                    .frame(width: 32, height: 32).background(page.paintColor, in: .circle).offset(x: 9, y: -9).transition(.fade).accessibilityHidden(true)
            }
        }
        .environment(\.paint, own)
    }
    private func isPicked(_ chip: Lure.Chip) -> Bool { picked.contains(where: chip.isSame) }
    private func pick(_ chip: Lure.Chip) {
        let goesOn = !isPicked(chip); choose(chip)
        if !calm, goesOn, sign.count < 4 { turn += 1 }
    }
}

// MARK: - Where it comes up again

/// Asked once, right after the first walk that was worth it, because then there's a reason to: what else would get them out. The next suggestion can be one of the answers.
struct Asking: View {
    let model: StallModel
    var tile: Lure?
    @State private var own: [TilesPage.Own]
    @State private var had: Set<UUID>

    init(model: StallModel, tile: Lure? = nil) {
        self.model = model; self.tile = tile
        _own = State(initialValue: TilesPage.own(in: model.stall, .more)); _had = State(initialValue: Set(model.stall.list.map(\.id)))
    }
    var body: some View {
        TilesPage(model: model, asks: .more, own: $own, had: had, open: tile) { model.doneAsking() }
            .environment(\.paint, .page).feels(.picked, on: model.stall.list.map(\.words))
    }
}

/// Behind their own page: everything they've ever said gets them out, and all of it can be taken back.
struct GetsYouOut: View {
    let model: StallModel
    var tile: Lure?
    @State private var own: [TilesPage.Own]

    init(model: StallModel, tile: Lure? = nil) { self.model = model; self.tile = tile; _own = State(initialValue: TilesPage.own(in: model.stall, .always)) }
    var body: some View {
        TilesPage(model: model, asks: .always, own: $own, open: tile)
            .environment(\.paint, .page).feels(.picked, on: model.stall.list.map(\.words))
    }
}

/// One thing to do, and the places where it's done. Tap one to leave it out.
struct JoyKinds: View {
    let joy: Joy
    let model: StallModel

    var body: some View {
        let taken = model.stall.taken(joy)
        VStack(alignment: .leading, spacing: 10) {
            Text(joy.words).heading()
            if model.scarce.contains(joy.id) { Text(say("The map found none of these within reach. They stay on your list, in case that changes.")).aside() }
            if joy.kinds.isEmpty { Text(say("Working out where that happens\u{2026}")).font(.system(.body, design: .rounded, weight: .semibold)).atLeast(48) }
            Wrap(spacing: 8) { ForEach(joy.kinds, id: \.self) { kind in
                let on = taken.contains(kind)
                Button(kind.onChip) { withAnimation(.quick) { model.take(joy, on ? taken.filter { $0 != kind } : taken + [kind]) } }
                    .buttonStyle(OutlinedButton(chosen: on, wide: false, tight: true))
                    .accessibilityAddTraits(on ? .isSelected : [])
            } }
        }
        .task { await model.open(joy) }   // if the app was closed before the answer came
    }
}
private extension Joy.Kind {
    /// The one spot that says what a kind is called on a chip.
    var onChip: String { words.capitalizedFirst }
}
