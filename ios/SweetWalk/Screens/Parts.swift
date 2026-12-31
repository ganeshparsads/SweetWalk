import SweetWalkCore
import SweetWalkDesign
import SwiftUI

extension EnvironmentValues {
    @Entry var paint = Paint.page
    /// The color of the walk a page is about, on its title, its rays and its main button. The rest of the page stays peach. A card has colors of its own, so nothing on one goes by this.
    @Entry var lead: Paint?
    /// Whether a board has buttons at the top. The app's mark is there without them too.
    @Entry var hasBar = false
    /// Whether the way to the other parts of the app is at the foot of the board. See `Tabs`.
    @Entry var hasTabs = false
    /// Whether a button of its own stays at the bottom of the board.
    @Entry var isFooted = false
    /// Whether this is the side of a sign that's kept ready and can't be seen yet.
    @Entry var isBehind = false
    /// Stays put while the page scrolls, so it only grows so far with the text.
    @Entry var isPinned = false
    /// What the board is about, said across from Back.
    @Entry var barTitle: String? = nil
    /// Opens what the colors mean, from the question mark beside the mark.
    @Entry var barKey: (@MainActor () -> Void)? = nil
    /// Tapping that changes it, on a board where it can be changed.
    @Entry var barAction: (@MainActor () -> Void)? = nil
    @Entry var barHint: String? = nil
    /// The coach's shoe before the title.
    @Entry var barShoe = false
    /// How far along the first screens this is, for the blocks beside Back.
    @Entry var progress: HowFar? = nil
    /// What the small Skip at the top does, on a board of the first screens that has one.
    @Entry var skip: Skip? = nil
    /// The pages that are open, the one in front last. Emptying it goes back to the day's own board.
    @Entry var pages: Binding<[RootView.Page]> = .constant([])
    /// What the logo at the top does.
    @Entry var goHome: (@MainActor () -> Void)? = nil
    /// How far the board goes on past its words, on both sides.
    @Entry var margin: CGFloat = 24
    /// How far it is from the words to the edge of the board. On a wide board that's more than the margin, because the words stop long before the board does.
    @Entry var beside: CGFloat = 24
    /// What Back does on this board. Nil on boards with nothing to go back to.
    @Entry var goBack: (@MainActor () -> Void)? = nil
    /// Reduce Motion is on, so things fade where they are and nothing travels.
    @Entry var calm = false
    /// This copy has somebody to keep friends. Without that there's no way to them at the foot of a board either.
    @Entry var hasFriends = false
    /// Moves the board up until the part with this name is all in sight.
    @Entry var reveal: (@MainActor (String) -> Void)? = nil
    /// The same, but only for as long as it's still wanted: once a finger has the page, it isn't.
    @Entry var keepInSight: (@MainActor (String) -> Void)? = nil
    /// The board belongs to practice. It says so at the top, and leaves out what only a real shop has.
    @Entry var isPractice = false
    /// Whether what there is to read is a step larger. See `Roomy`.
    @Entry var isRoomy = false
    /// Whether the screen is as low as the smallest phone's. The letters and the gaps take less of it there, so no button ends up behind the bar at the foot.
    @Entry var isShort = false
    /// What a field does when somebody starts to type in it.
    @Entry var begins: (@MainActor () -> Void)? = nil
    /// Whether this is a row in a `RowBox`, which has the color and the corners for all of them.
    @Entry var isInABox = false
}

extension Animation {
    /// Everything eases out and stops. Nothing bounces. It's a curve and not a spring because a spring is still a few points off long after it looks finished.
    static let turn = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.7)
    /// One of the first screens coming up over the last. It's off faster and lands longer.
    static let board = Animation.timingCurve(0.22, 0.9, 0.3, 1, duration: boarded)
    static let boarded = 0.75
    static let quick = Animation.smooth(duration: 0.3)
    static let gone = Animation.easeOut(duration: 0.15)
}

extension AnyTransition {
    /// Each new board is hung over the last, which stays up until it's covered. When calm, the new one fades in over it.
    static func hung(calm: Bool, over lasts: Double = 0.7) -> AnyTransition {
        .asymmetric(insertion: calm ? .fade : .move(edge: .bottom), removal: .opacity.animation(.linear(duration: 0.01).delay(calm ? 0.3 : lasts)))
    }
    /// Old words leave before new ones arrive, so they're never on top of each other.
    static var handover: AnyTransition { .asymmetric(insertion: .fade.animation(.easeOut(duration: 0.25).delay(0.15)), removal: .fade.animation(.gone)) }
    /// Fades as one picture. Plain opacity fades letters and the board behind them separately, so even things that stay the same flicker.
    static var fade: AnyTransition { .modifier(active: Fade(amount: 0), identity: Fade(amount: 1)) }
}
/// Gives every board that goes up an identity of its own. The one before it stays until it's covered. If the next one in that time had the same name, SwiftUI would bring the old one back, with what was on it, then take it away, and only then show the new one.
@MainActor final class Hangings {
    private var name: AnyHashable?, count = 0
    func id(for new: some Hashable) -> Int { if name != AnyHashable(new) { name = AnyHashable(new); count += 1 }; return count }
}
private struct Fade: ViewModifier {
    var amount: Double
    func body(content: Content) -> some View { content.compositingGroup().opacity(amount) }
}

struct PaintedButton: ButtonStyle {
    /// As large as the others and only outlined, for a no that counts as much as the yes.
    var quiet = false
    @Environment(\.paint) private var paint
    @Environment(\.lead) private var lead
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isPinned) private var isPinned
    @ScaledMetric(relativeTo: .title3) private var letters: CGFloat = 18
    private var fill: UInt32 { lead?.ground ?? paint.paint }
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: letters, weight: .black, design: .rounded))
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(quiet || !isEnabled ? paint.paintColor : paint.groundColor)
            .padding(.horizontal, 20).padding(.vertical, 12)
            .atLeast(58, maxWidth: .infinity)
            .background(quiet ? .clear : !isEnabled ? paint.fadedColor : Color(hex: configuration.isPressed ? Paint.pressed(fill) : fill), in: Corner.button)
            .overlay { if quiet { Corner.button.strokeBorder(isEnabled ? paint.paintColor : paint.fadedColor, lineWidth: 2) } }
            .contentShape(Corner.button)
            .opacity(quiet && configuration.isPressed ? 0.7 : 1)
            .animation(.quick, value: configuration.isPressed)
            .modifier(ShowsLarge(when: isPinned))
    }
}

struct OutlinedButton: ButtonStyle {
    @Environment(\.paint) private var paint
    var chosen = false
    var wide = true
    /// A chip: a little lower, with less room at the sides, for several in a row.
    var tight = false
    /// One of two on a card, with smaller words.
    var small = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(small ? .subheadline : .body, design: .rounded, weight: .bold))
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(chosen ? paint.groundColor : paint.paintColor)
            .padding(.horizontal, tight ? (wide ? 6 : 16) : 18).padding(.vertical, 10)
            .atLeast(tight ? 44 : 50, minWidth: wide ? nil : 44, maxWidth: wide ? .infinity : nil)
            .background { Corner.button.fill(paint.paintColor.opacity(chosen ? 1 : 0)) }
            .overlay { Corner.button.strokeBorder(paint.paintColor, lineWidth: 2) }
            .contentShape(Corner.button)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// What can't be had back: red, under the button that keeps it.
struct RedButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .rounded, weight: .bold)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(Paint.stop.paintColor).padding(.horizontal, 20).padding(.vertical, 10).atLeast(50, maxWidth: .infinity)
            .background(Paint.stop.groundColor, in: Corner.button).contentShape(Corner.button).opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// A switch in the board's own two colors. The system's is white on gray, which all but disappears on paper.
struct PaintedSwitch: ToggleStyle {
    @Environment(\.paint) private var paint
    @Environment(\.isInABox) private var isInABox
    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        Button { withAnimation(.quick) { configuration.isOn.toggle() } } label: {
            HStack(spacing: 14) {
                configuration.label.font(.system(.body, design: .rounded, weight: .semibold)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Capsule().fill(paint.paintColor.opacity(on ? 1 : 0))
                    .overlay { Capsule().strokeBorder(paint.paintColor, lineWidth: 2) }
                    .overlay(alignment: on ? .trailing : .leading) { Circle().fill(on ? paint.groundColor : paint.paintColor).padding(7) }
                    .frame(width: 62, height: 36)
            }
            .modifier(InARow(isInABox: isInABox)).contentShape(.rect)
        }
        .buttonStyle(.plain)
        // VoiceOver still meets a real switch.
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

/// A switch as large as a button, filled while it's on, with a tick at the end of it.
struct TickedRow: ToggleStyle {
    @Environment(\.paint) private var paint
    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        Button { withAnimation(.quick) { configuration.isOn.toggle() } } label: {
            HStack(spacing: 14) {
                configuration.label.font(.system(.body, design: .rounded, weight: .bold)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: on ? "checkmark.circle" : "circle").font(.system(.title, design: .rounded, weight: .medium)).accessibilityHidden(true)
            }
            .foregroundStyle(on ? paint.groundColor : paint.paintColor).environment(\.paint, on ? paint.turned : paint)
            .padding(.horizontal, 18).padding(.vertical, 12).atLeast(68)
            .background { Corner.button.fill(paint.paintColor.opacity(on ? 1 : 0)) }.overlay { Corner.button.strokeBorder(paint.paintColor, lineWidth: 2) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // VoiceOver still meets a real switch.
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

struct PlainButton: ButtonStyle {
    @Environment(\.paint) private var paint
    var wide = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .rounded, weight: .semibold))
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(paint.paintColor)
            .padding(.vertical, 8)
            .atLeast(48, minWidth: 44, maxWidth: wide ? .infinity : nil)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension View {
    /// At least this tall, and taller as soon as its words are. A `frame` with only a least height gives in where a board is short: then a button was smaller than its own words, and a name was printed over the line below it. So nothing that holds words has one of its own.
    func atLeast(_ height: CGFloat?, minWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, alignment: Alignment = .center) -> some View { frame(minWidth: minWidth, maxWidth: maxWidth, minHeight: height, alignment: alignment).fixedSize(horizontal: false, vertical: true) }
    func sentence() -> some View { modifier(Worded(usual: .sentence, roomy: .largeSentence)) }
    /// A sentence that explains the one above it.
    func aside() -> some View { modifier(Worded(usual: .aside, roomy: .largeAside)) }
    func heading() -> some View { font(.heading).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader) }
}
/// The same letters by name, for words that must stay in one piece. See `Whole`.
extension Font {
    static let sentence = Font.system(.title3, design: .rounded, weight: .medium), aside = Font.system(.body, design: .rounded, weight: .medium), heading = Font.system(.title2, design: .rounded, weight: .black)
    /// What somebody says about a place, and who that is.
    static let said = Font.system(.body, design: .rounded, weight: .bold), small = Font.system(.footnote, design: .rounded, weight: .medium)
    /// The first two a step larger, as the name of a place is on an iPad.
    static let largeSentence = Font.system(.title, design: .rounded, weight: .medium), largeAside = Font.system(.title3, design: .rounded, weight: .medium)
}
/// On an iPad a board with little on it has letters as wide as the screen, and a line or two under them that looked lost in a corner. So there what's to be read is a step larger. A phone and an iPad that's shared with another app have no room to spare.
struct Roomy: ViewModifier {
    /// Whether this is one of those boards.
    let when: Bool
    @Environment(\.margin) private var margin
    func body(content: Content) -> some View { content.environment(\.isRoomy, when && margin > 24) }
}
private struct Worded: ViewModifier {
    let usual, roomy: Font
    @Environment(\.isRoomy) private var isRoomy
    private var font: Font { isRoomy ? roomy : usual }
    func body(content: Content) -> some View { content.font(font).fixedSize(horizontal: false, vertical: true) }
}
/// The same for words that stay in one piece.
struct Told: View {
    let words: String
    var usual = Font.sentence, roomy = Font.largeSentence
    @Environment(\.isRoomy) private var isRoomy
    var body: some View { Whole(words, isRoomy ? roomy : usual) }
}

/// Lettering that breaks and cuts itself to fit whatever space it's given.
struct SignText: View {
    var words: [String]
    var spoken: String?
    /// One thing said in these lines, and not a list with a line for each. Where they'd get too small to reach both edges, it breaks another way.
    private var flows = false
    init(_ words: String..., spoken: String? = nil) { self.words = words; self.spoken = spoken; flows = words.count > 1 }
    /// Somebody's own words, which can be a single short one.
    private var typed = false
    init(lines: [String], spoken: String, typed: Bool = false) { words = lines; self.spoken = spoken; self.typed = typed }
    init(flowing lines: [String]) { words = lines; flows = true }
    var body: some View {
        GeometryReader { SignShape(plan(in: $0.size)) }
            .accessibilityElement()
            .accessibilityLabel(spoken ?? words.joined(separator: " ").lowercased().capitalizedFirst)
            .accessibilityAddTraits(.isHeader)
    }
    private func plan(in size: CGSize) -> Board.Plan {
        var plan = Board.plan(words, width: size.width, height: size.height, priced: false); plan.typed = typed
        guard flows, Board(plan, width: size.width, height: size.height).lines.contains(where: { $0.width < size.width * 0.97 }) else { return plan }
        return Board.plan([words.joined(separator: " ")], width: size.width, height: size.height, priced: false)
    }
}

/// The words at the top of a page.
struct PageTitle: View {
    private let sign: WideSign, spoken: String
    init(_ lines: String..., spoken: String? = nil) { sign = WideSign(lines: lines); self.spoken = spoken ?? lines.joined(separator: " ").lowercased().capitalizedFirst }
    /// A name, broken however fills the page best.
    init(breaking name: String, tallest: CGFloat = 0.36) { sign = WideSign(breaking: [name.uppercased()], tallest: tallest); spoken = name }
    var body: some View { sign.accessibilityElement().accessibilityLabel(spoken).accessibilityAddTraits(.isHeader) }
}

/// Chips that wrap onto new lines.
struct Wrap: Layout {
    var spacing: CGFloat = 10
    /// Between rows, if that should be different.
    var rows: CGFloat?
    /// When there's room for all of them on one row, they share it out.
    var shares = false
    /// This many to a row, all equally wide, or all of them on one where that leaves each as wide as a finger.
    var across: Int?
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = place(subviews, in: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? rows.map(\.maxX).max() ?? 0, height: rows.map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, spot) in zip(subviews, place(subviews, in: bounds.width)) { view.place(at: CGPoint(x: bounds.minX + spot.minX, y: bounds.minY + spot.minY), proposal: ProposedViewSize(spot.size)) }
    }
    private func place(_ subviews: Subviews, in width: CGFloat) -> [CGRect] {
        var spots: [CGRect] = [], x: CGFloat = 0, y: CGFloat = 0, tall: CGFloat = 0
        if shares, width.isFinite, let (widths, gap) = share(width, among: subviews.map { $0.sizeThatFits(.unspecified).width.rounded(.up) }, apart: [spacing, spacing - 2, spacing - 4]) {
            for (view, wide) in zip(subviews, widths) { spots.append(CGRect(origin: CGPoint(x: x, y: 0), size: CGSize(width: wide, height: view.sizeThatFits(ProposedViewSize(width: wide, height: nil)).height))); x += wide + gap }
            return spots
        }
        if let across, width.isFinite {
            func each(_ n: Int) -> CGFloat { (width - spacing * CGFloat(n - 1)) / CGFloat(n) }
            let across = each(subviews.count) >= 44 ? subviews.count : across, wide = each(across), sizes = subviews.map { $0.sizeThatFits(.unspecified) }, tall = sizes.map(\.height).max() ?? 0
            if sizes.allSatisfy({ $0.width <= wide }) { return sizes.indices.map { CGRect(x: CGFloat($0 % across) * (wide + spacing), y: CGFloat($0 / across) * (tall + (rows ?? spacing)), width: wide, height: tall) } }
        }
        for view in subviews {
            var size = view.sizeThatFits(.unspecified)
            if size.width > width { size = view.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            if x > 0, x + size.width > width { x = 0; y += tall + (rows ?? spacing); tall = 0 }
            spots.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing; tall = max(tall, size.height)
        }
        return spots
    }
}

/// What every board has in common: its color, the buttons at the top, and a way to scroll when there's more than fits.
private struct Backing<Content: View, Other: View>: View {
    /// How wide what's on it gets.
    var widest: CGFloat = .infinity
    /// Over another board, which stays in sight, only darker. So nothing is painted in this one's color beside what's on it.
    var isOver = false
    @ViewBuilder var content: (_ size: CGSize, _ margin: CGFloat) -> Content
    /// What's on the back of all that lies between the bar and the menu, and what turns it over. Those two and the ground stay where they are.
    var other: Other
    var turnOver: @MainActor () -> Void
    @Environment(\.paint) private var paint
    @Environment(\.hasBar) private var hasBar
    @Environment(\.hasTabs) private var hasTabs
    @Environment(\.isFooted) private var isFooted
    @Environment(\.goBack) private var goBack
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isBehind) private var isBehind
    @Environment(\.calm) private var calm
    @Environment(\.turned) private var turned
    @State private var isScrolled = false
    /// Whether there's more than what's in sight. The room that every page leaves at its end isn't.
    @State private var goesOn = false
    /// The part that has to be in sight, and how often that was asked, so the same one can be asked for again.
    private struct Wanted: Hashable { let part: String, turn: Int }
    @State private var wanted: Wanted?

    var body: some View {
        GeometryReader { space in
            let margin: CGFloat = space.size.width > 600 ? 48 : 24
            ScrollViewReader { board in
                ScrollView { content(space.size, margin).environment(\.margin, margin).environment(\.beside, max(margin, (space.size.width - widest) / 2)).environment(\.reveal) { wanted = Wanted(part: $0, turn: (wanted?.turn ?? 0) + 1) }.environment(\.keepInSight) { if let had = wanted, had.part == $0 { wanted = Wanted(part: $0, turn: had.turn + 1) } } }
                    // What just came up needs its place first, and iOS is still bringing the field above the keyboard.
                    .task(id: wanted) {
                        guard let part = wanted?.part, (try? await Task.sleep(for: .seconds(calm ? 0.05 : 0.3))) != nil else { return }
                        // Clear of the strip with the arrow, where there can be one.
                        withAnimation(calm ? nil : .quick) { board.scrollTo(part, anchor: isFooted ? UnitPoint(x: 0.5, y: 1 - GoesOn.tall / max(space.size.height, GoesOn.tall * 2)) : .bottom) }
                    }
                    // The keyboard can come up after that was asked, or go away and come back, and either way it covers what was in sight. A device that's turned gets wider or narrower too.
                    .onChange(of: space.size) { was, now in if let wanted, now.height < was.height, now.width == was.width { self.wanted = Wanted(part: wanted.part, turn: wanted.turn + 1) } }
                    // Once a finger has the page, it stays where they leave it until they type again. It used to go back to the field by itself, a moment after the last letter and with every row the keyboard got.
                    .onScrollPhaseChange { if $1 == .interacting { wanted = nil } }
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                    .scrollEdgeEffectHidden(true, for: .top)
                    .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 1 } action: { isScrolled = $1 }
                    .onScrollGeometryChange(for: Bool.self) { $0.contentSize.height + $0.contentInsets.bottom - $0.visibleRect.maxY > 40 } action: { goesOn = $1 }
                    .modifier(TurnsOnItsBoard(other: other, size: space.size, margin: margin, turnOver: turnOver))
                    .modifier(EndsUnderTheBar(isOn: isOver, isScrolled: isScrolled, beside: max(besideACard(margin), (space.size.width - widest) / 2)))
                    .overlay(alignment: .top) {
                        ZStack(alignment: .top) {
                            // Words that scroll up go behind this, so they never show through the clock or the buttons.
                            if isScrolled, !isOver {
                                Color.clear.frame(height: Bar.height).background(paint.groundColor, ignoresSafeAreaEdges: .top)
                                    .overlay(alignment: .bottom) { Brink(beyond: isOneSign ? margin : 12).rotation(.degrees(180)).fill(paint.groundColor).brink(widest, margin, .bottom).givesWay(to: showsBack) }
                            }
                            // Where a card has no way back of its own up there, the board under it has the mark already.
                            if hasBar || !isOver { Bar().environment(\.margin, margin) }
                        }
                    }
                    // And whatever goes on past the end goes behind this, so nothing shows through beside the bar at the foot. What stays at the bottom of a page brings its own.
                    .overlay(alignment: .bottom) {
                        if isFooted { GoesOn(widest: widest, margin: margin).opacity(goesOn ? 1 : 0).animation(.quick, value: goesOn).givesWay(to: showsBack) } else if hasTabs, !isOver { Color.clear.frame(height: 0).background(paint.groundColor, ignoresSafeAreaEdges: .bottom).overlay(alignment: .top) { Brink().fill(paint.groundColor).brink(widest, margin, .top).givesWay(to: showsBack) } }
                    }
            }
        }
        .foregroundStyle(paint.paintColor)
        .background((isOver ? Color.black.opacity(0.62) : paint.groundColor).ignoresSafeArea())
        // Wherever the chevron is, a drag from the edge does the same.
        .gesture(EdgeDrag(go: hasBar && isEnabled && !isBehind ? goBack : nil))
    }
    /// A row of cards lies on a board that turns nothing itself.
    private var showsBack: Bool { isOneSign && turned.isOver }
    /// Nothing looks in from the side there, so what goes right across the board can go out of sight right across it too.
    private var isOneSign: Bool { Other.self != EmptyView.self }
}
private extension Backing where Other == EmptyView {
    init(widest: CGFloat = .infinity, isOver: Bool = false, @ViewBuilder content: @escaping (_ size: CGSize, _ margin: CGFloat) -> Content) { self.init(widest: widest, isOver: isOver, content: content, other: EmptyView()) {} }
}
/// A board that's one sign and no card turns over as one all the same. What's between the bar and the menu is its front, and its back lies on the board like any other card. That one goes out so far that its words, and what's at its foot, stand right where the front has them.
private struct TurnsOnItsBoard<Other: View>: ViewModifier {
    let other: Other, size: CGSize, margin: CGFloat
    let turnOver: @MainActor () -> Void
    @Environment(\.turned) private var turned
    func body(content: Content) -> some View {
        if Other.self == EmptyView.self { content } else {
            let inset = EdgeInsets(top: Bar.height + 4, leading: margin - 20, bottom: Arrangement.foot(margin) - 8, trailing: margin - 20), wide = Arrangement.isWide(size)
            TwoSided(lies: turned, inset: inset, turnOver: turnOver) { content } back: {
                other.environment(\.margin, margin).environment(\.beside, margin).environment(\.across, wide ? Arrangement.across(size.width - margin * 2, wide: wide) : nil).padding(inset)
            }
        }
    }
}
private extension View {
    /// The ends of what scrolls in front are out of the way for as long as the card shows its back.
    func givesWay(to showsBack: Bool) -> some View { opacity(showsBack ? 0 : 1).animation(.linear(duration: 0.01).delay(showsBack ? 0 : Animation.turns), value: showsBack) }
}

/// The board most screens use: the lettering, then one decision.
/// Wide screens put the decision beside the lettering. When text is very large, the whole thing scrolls.
struct Hoarding<Letters: View, Panel: View, Notice: View, Other: View>: View {
    /// The least height the lettering can shrink to before the board starts to scroll.
    var least: CGFloat = 210
    /// Where it starts, below the buttons at the top.
    var top: CGFloat = 66
    /// Turns all of this over, on a board that has another side.
    var turnOver: @MainActor () -> Void = {}
    @ViewBuilder var letters: Letters
    @ViewBuilder var panel: Panel
    /// Something that can't wait goes over it all, on a card of its own, and the rest of the board makes room for it.
    @ViewBuilder var notice: Notice
    /// What's on that other side. See `TwoSided`.
    @ViewBuilder var other: Other
    @Environment(\.isShort) private var isShort

    var body: some View {
        Backing(content: { size, margin in
            let foot = Arrangement.foot(margin), wide = Arrangement.isWide(size)
            Arrangement(height: max(0, size.height - top - foot), least: least, wide: wide, gap: isShort ? 16 : 24) {
                VStack(alignment: .leading, spacing: 0) { notice }.zIndex(1)
                letters
                VStack(alignment: .leading, spacing: 0) { panel }
            }
            .padding(.horizontal, margin)
            .padding(.top, top).padding(.bottom, foot)
        }, other: other, turnOver: turnOver)
    }
}
extension Hoarding where Notice == EmptyView, Other == EmptyView {
    init(least: CGFloat = 210, top: CGFloat = 66, @ViewBuilder letters: () -> Letters, @ViewBuilder panel: () -> Panel) { self.init(least: least, top: top, letters: letters, panel: panel) { EmptyView() } other: { EmptyView() } }
}

/// A board with more to say than one decision. It reads from the top down.
struct LongBoard<Content: View>: View {
    var spacing: CGFloat = 22
    /// Whether the first thing on it is a `TopRow`.
    var hasTopRow = false
    @ViewBuilder var content: Content
    @Environment(\.goBack) private var goBack

    var body: some View {
        Backing(widest: 640) { size, margin in
            VStack(alignment: .leading, spacing: spacing) { content }
                // As tall as it needs to be. Otherwise the lettering would shrink to fit the screen, and stop short of the right-hand edge.
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 640, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, margin)
                .padding(.top, hasTopRow && goBack == nil ? 0 : 72).padding(.bottom, 32)
                .frame(minHeight: size.height, alignment: .top)
                // On a wide board the words stop long before the board does.
                .environment(\.margin, max(margin, (size.width - 640) / 2))
        }
    }
}

/// A board with something in the middle that takes whatever height the words leave over. When text is very large, the whole thing scrolls.
struct FullBoard<Content: View>: View {
    var spacing: CGFloat = 16
    var widest: CGFloat = 640
    /// Where it starts, below the buttons at the top.
    var top: CGFloat = 72
    @ViewBuilder var content: Content

    var body: some View {
        Backing(widest: widest) { size, margin in
            VStack(alignment: .leading, spacing: spacing) { content }
                .frame(maxWidth: widest, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, margin)
                .padding(.top, top).padding(.bottom, margin > 24 ? 32 : 10)
                .frame(minHeight: size.height)
        }
    }
}

/// A card with a question that comes up from the foot over the board it's about. Whoever taps beside it, or on Back, has that board again.
struct Raised<Content: View>: View {
    var paint = Paint.panel
    let away: @MainActor () -> Void
    @ViewBuilder var content: Content
    var body: some View {
        Backing(widest: 640, isOver: true) { size, margin in
            VStack(spacing: 0) {
                Spacer(minLength: 72).frame(maxWidth: .infinity).contentShape(.rect).onTapGesture(perform: away).accessibilityHidden(true)
                Placard(paint: paint, foot: 10, spacing: 14) { content }
            }
            .frame(maxWidth: 640).frame(maxWidth: .infinity)
            .padding(.horizontal, besideACard(margin)).padding(.bottom, margin > 24 ? 32 : 10)
            .frame(minHeight: size.height)
        }
    }
}
/// How far such a card stays from the sides of the screen.
private func besideACard(_ margin: CGFloat) -> CGFloat { margin > 24 ? margin : 10 }
/// A card over another board that's taller than what the keyboard leaves scrolls up as far as the buttons at the top, and ends there with round corners. Under them is the other board, so no color can cover it there.
private struct EndsUnderTheBar: ViewModifier {
    let isOn: Bool, isScrolled: Bool, beside: CGFloat
    func body(content: Content) -> some View {
        if isOn { content.mask { Below(top: isScrolled ? Bar.height : nil, beside: beside) }.overlay(alignment: .top) { if isScrolled { Color.clear.frame(height: Bar.height).contentShape(.rect).accessibilityHidden(true) } } } else { content }
    }
    private struct Below: Shape {
        let top: CGFloat?, beside: CGFloat
        func path(in rect: CGRect) -> Path {
            // The page goes on behind the clock and down to the edge of the screen, and this only knows what's between.
            let all = rect.insetBy(dx: -200, dy: -200); guard let top else { return Path(all) }
            return UnevenRoundedRectangle(topLeadingRadius: Corner.tile, topTrailingRadius: Corner.tile, style: .continuous).path(in: CGRect(x: rect.minX + beside, y: rect.minY + top, width: max(0, rect.width - beside * 2), height: all.maxY - rect.minY - top))
        }
    }
}

extension View {
    /// Keeps the way on in sight at the bottom of a board while the rest scrolls behind it. Like the bars, it only grows so far with the text, or there'd be no room for the rest. A long press shows it large.
    func footed<Foot: View>(@ViewBuilder _ foot: () -> Foot) -> some View { modifier(Footed(isOn: true, foot: foot())) }
    /// The same only where the way on would be out of sight, with nothing to say that there's more: when the text is very large, or on the smallest phone with a lot to say.
    func footed<Foot: View>(when isTight: Bool, @ViewBuilder _ foot: () -> Foot) -> some View { modifier(Footed(isOn: isTight, foot: foot())) }
}
private struct Footed<Foot: View>: ViewModifier {
    /// Without a foot the board stays the same one. What moves on it goes on moving.
    let isOn: Bool
    let foot: Foot
    @Environment(\.paint) private var paint
    @Environment(\.isShort) private var isShort
    @Environment(\.turned) private var turned
    func body(content: Content) -> some View {
        content.environment(\.isFooted, isOn).safeAreaInset(edge: .bottom, spacing: 0) { if isOn { bar } }
    }
    private var bar: some View {
        VStack(spacing: 4) { foot }.environment(\.isPinned, true).dynamicTypeSize(...DynamicTypeSize.accessibility1).frame(maxWidth: 640).padding(.horizontal, 24).padding(.vertical, isShort ? 6 : 10).frame(maxWidth: .infinity)
            .background(paint.groundColor)
            .overlay(alignment: .top) { Brink().fill(paint.groundColor).brink(640, 24, .top).givesWay(to: turned.isOver) }
    }
}

private extension View {
    /// Right where something goes out of sight. A card ends there the way it does everywhere else, and not with a straight cut.
    func brink(_ widest: CGFloat, _ margin: CGFloat, _ edge: VerticalEdge) -> some View {
        frame(maxWidth: widest).frame(height: Corner.tile).padding(.horizontal, margin).offset(y: edge == .top ? -Corner.tile : Corner.tile).allowsHitTesting(false).accessibilityHidden(true)
    }
}
/// What's left over beside the two lower corners of a card.
struct Brink: Shape {
    /// How far it covers what's beside the card. In a row the next card looks in there, and that stays.
    var beyond: CGFloat = 12
    func path(in rect: CGRect) -> Path {
        Path(rect.insetBy(dx: -beyond, dy: 0)).subtracting(UnevenRoundedRectangle(bottomLeadingRadius: Corner.tile, bottomTrailingRadius: Corner.tile, style: .continuous).path(in: rect))
    }
}

/// An arrow over what stays at the foot, for as long as there's more behind it. A card ends there with round corners like everywhere else, so one with its buttons cut in half looked as if that was all of it.
/// The arrow has a strip to itself from one side to the other, and whatever scrolls ends above that. On a tab of its own it lay on the last words.
struct GoesOn: View {
    static let tall: CGFloat = 26
    /// How wide what scrolls can get, and what it leaves at each side.
    var widest: CGFloat = .infinity
    let margin: CGFloat
    /// Cards end in round corners there. Where plain words start right at the margin, that would take a bite out of their first letter.
    var rounds = true
    @Environment(\.paint) private var paint
    var body: some View {
        Image(systemName: "chevron.down").font(.system(.callout, design: .rounded, weight: .black)).dynamicTypeSize(.large)
            .foregroundStyle(paint.paintColor).frame(maxWidth: .infinity).frame(height: Self.tall)
            .background(paint.groundColor).overlay(alignment: .top) { if rounds { Brink().fill(paint.groundColor).brink(widest, margin, .top) } }
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// How round the corners are of something that lies on a board.
enum Corner {
    static let card: CGFloat = 34, tile: CGFloat = 26
    /// A button with one line in it is round at both ends. A taller one keeps the corners of a card: if it went on getting rounder, large words would stick out of it.
    static let button = RoundedRectangle(cornerRadius: card, style: .continuous)
}

/// A rounded board that lies on another one, in colors of its own. Its words take whatever height the rest leaves over.
struct Card<Top: View, Rest: View>: View {
    let paint: Paint
    /// What the words can shrink to before the board starts to scroll.
    var least: CGFloat = 112
    /// Around what's on it, and between that.
    var inside: CGFloat = 20, spacing: CGFloat = 14
    @ViewBuilder var top: Top
    @ViewBuilder var rest: Rest

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            VStack(alignment: .leading, spacing: 8) { top }.frame(minHeight: least, maxHeight: .infinity)
            rest
        }
        .padding(inside)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .onCard(paint)
        .accessibilityElement(children: .contain)
    }
}
extension View {
    /// Lays this on a rounded card, in two colors of its own. Whatever has other colors than its board lies on one: nothing runs into the edges of the screen with square corners.
    func onCard(_ paint: Paint, corner: CGFloat = Corner.card) -> some View {
        modifier(OnCard(paint: paint, corner: corner))
    }
    /// Soft plum hardly shows on plum. Whoever has asked iOS for more contrast gets a line round it.
    func outlinedIfAsked(_ paint: Paint, corner: CGFloat) -> some View { modifier(OutlinedIfAsked(paint: paint, corner: corner)) }
}
private struct OnCard: ViewModifier {
    let paint: Paint, corner: CGFloat
    func body(content: Content) -> some View {
        content.foregroundStyle(paint.paintColor).background(paint.groundColor, in: .rect(cornerRadius: corner, style: .continuous)).outlinedIfAsked(paint, corner: corner).environment(\.paint, paint).environment(\.lead, nil)
    }
}
private struct OutlinedIfAsked: ViewModifier {
    let paint: Paint, corner: CGFloat
    @Environment(\.colorSchemeContrast) private var contrast
    func body(content: Content) -> some View {
        content.overlay { if contrast == .increased, paint == .box || Paint.goalRows.contains(paint) { RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(paint.paintColor, lineWidth: 2).allowsHitTesting(false) } }
    }
}

/// Lettering on a tile or a card, no taller than this. It's sized by its board and not by the reader's text size, like every sign.
struct TileSign: View {
    let lines: [String]
    let most: CGFloat
    /// Each time this changes, the last line is painted again, a letter at a time.
    var turn = 0
    var body: some View {
        KeyframeAnimator(initialValue: 1.0, trigger: turn) { shown in
            WideSign(lines: lines, upTo: most, shown: shown)
        } keyframes: { _ in
            MoveKeyframe(0.0)
            LinearKeyframe(1.0, duration: 0.09 + 0.048 * Double(lines.last?.count ?? 0))
        }
    }
}

/// Tiles, two to a row. Some have a row to themselves, and the next small one fills any gap that leaves.
struct Tiles: Layout {
    var spacing: CGFloat = 12
    struct IsWide: LayoutValueKey { static let defaultValue = false }

    private func frames(_ views: Subviews, _ width: CGFloat) -> [CGRect] {
        var rows: [[Int]] = [], gap: Int?
        for i in views.indices {
            if views[i][IsWide.self] { rows.append([i]) } else if let row = gap { rows[row].append(i); gap = nil } else { gap = rows.count; rows.append([i]) }
        }
        var spots = [CGRect](repeating: .zero, count: views.count), y: CGFloat = 0
        for row in rows {
            let wide = views[row[0]][IsWide.self] ? width : max(0, (width - spacing) / 2)
            let tall = row.map { views[$0].sizeThatFits(ProposedViewSize(width: wide, height: nil)).height }.max() ?? 0
            for (column, i) in row.enumerated() { spots[i] = CGRect(x: CGFloat(column) * (wide + spacing), y: y, width: wide, height: tall) }
            y += tall + spacing
        }
        return spots
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 342
        return CGSize(width: width, height: frames(subviews, width).map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, spot) in zip(subviews, frames(subviews, bounds.width)) { view.place(at: CGPoint(x: bounds.minX + spot.minX, y: bounds.minY + spot.minY), proposal: ProposedViewSize(spot.size)) }
    }
}

/// A card that's as tall as what's on it, on a board that reads from the top down.
struct Placard<Content: View>: View {
    let paint: Paint
    /// Less under buttons that have room of their own.
    var foot: CGFloat = 20
    var spacing: CGFloat = 20
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: spacing) { content }
            .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, foot)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onCard(paint)
    }
}

/// A walk in a row: the rays of the way there in the color of what it's for, a name, and what there is to say about it. A tap leads on. By itself it's a quiet box, and in a `RowBox` one of its rows.
/// The other suggestions look like this, and so does every place they've been to.
struct SmallCard: View {
    let minutes: Int, paint: Paint
    let name, detail: String
    /// It's from the coach, so it has the shoe at its end.
    var isCoached = false
    let go: @MainActor () -> Void
    @Environment(\.paint) private var board
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.isInABox) private var isInABox

    var body: some View {
        let tile = DayTile("\(minutes)", minutes: minutes, paint: paint).frame(width: 48, height: 48).accessibilityHidden(true)
        let chevron = HStack(spacing: 12) { if isCoached { Shoe(36) }; Image(systemName: "chevron.right").font(.system(.body, weight: .black)).accessibilityHidden(true) }
        let words = VStack(alignment: .leading, spacing: 1) { Whole(name, .system(.body, design: .rounded, weight: .heavy)); Whole(detail, .system(.subheadline, design: .rounded, weight: .semibold)) }
        Button(action: go) {
            // Between the rays and the chevron there's no room for a long word in very large letters. So the words get the whole card then, and the two stand under them: a card that's half in sight says what it is, and not only how many minutes.
            Group {
                if type.isAccessibilitySize { VStack(alignment: .leading, spacing: 8) { words; HStack { tile; Spacer(); chevron } } }
                else { HStack(spacing: 12) { tile; words; chevron } }
            }
            .padding(.leading, 14).padding(.trailing, 20).padding(.vertical, 10)
            .atLeast(68)
            .modifier(OwnBox(paint: isInABox ? nil : board.part))
            .contentShape(.rect(cornerRadius: isInABox ? 0 : Corner.tile, style: .continuous))
        }
        .buttonStyle(.plain).accessibilityLabel([name, detail, isCoached ? say("From coach") : nil].aloud)
        // The number has to fit its rays.
        .modifier(ShowsLarge(name: say("\(minutes) minutes")))
    }
}

/// The way back and the app's mark, on every board in the same corner, and what the board is about across from them. Every board carries its own, so they turn and move along with it.
/// Where nothing at the top may be pressed, during a walk or while you're asked something, there's only the mark.
/// The box of a row that stands by itself.
private struct OwnBox: ViewModifier {
    let paint: Paint?
    func body(content: Content) -> some View { if let paint { content.onCard(paint, corner: Corner.tile) } else { content } }
}

/// What a part of the app begins with, in the row with the mark: the switch on Home, the chips on Friends and the name on Profile. So whatever is large on them starts equally high on all of them, and nothing jumps from one to the next.
/// Where Back is in that row, it stands under it.
struct TopRow<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.goBack) private var goBack
    var body: some View {
        if goBack == nil {
            // The mark is on the right of it, 48 points wide. With large letters the row gets as tall as it needs.
            content.padding(.trailing, 56).frame(maxWidth: .infinity, minHeight: Bar.height, alignment: .leading)
        } else { content }
    }
}

struct Bar: View {
    static let height: CGFloat = 56
    @Environment(\.hasBar) private var hasBar
    @Environment(\.hasTabs) private var hasTabs
    @Environment(\.goBack) private var goBack
    @Environment(\.goHome) private var goHome
    @Environment(\.barTitle) private var title
    @Environment(\.barKey) private var key
    @Environment(\.barAction) private var change
    @Environment(\.barHint) private var hint
    @Environment(\.barShoe) private var hasShoe
    @Environment(\.progress) private var progress
    @Environment(\.skip) private var skip
    @Environment(\.margin) private var margin
    @Environment(\.isPractice) private var isPractice
    @Environment(\.isBehind) private var isBehind
    /// On a side that's kept ready it's a picture of itself, so it looks the same while the side turns. The bar lies over the page and not in it, and there iOS found every button on it, whatever the side around it said.
    var body: some View { if isBehind { PaintedBar { bar }.transition(.identity) } else { bar.transition(.identity) } }
    private var bar: some View {
        HStack(spacing: 14) {
            if hasBar, let goBack { back(goBack) }
            // The words come first, and the blocks take what's left.
            if hasBar, !isPractice, let progress { Blocks(progress: progress).layoutPriority(-1) } else { Spacer(minLength: 0) }
            if hasBar { if isPractice { practice } else { about } }
            mark.layoutPriority(2)
        }
        .lineLimit(1)
        .buttonStyle(BarButton()).padding(.horizontal, margin)
        // With nothing but Back in it, iOS made one thing of the bar and the page under it. Then Back was as large as the screen, and nobody who listens got to the rest.
        // And without this iOS made every button on it anew with the first news after the board had turned over, and whoever was on one of them lost their place.
        .accessibilityElement(children: .contain)
    }
    private func back(_ go: @escaping @MainActor () -> Void) -> some View {
        Button(action: go) { Image(systemName: "arrow.left").font(.system(.title3, design: .rounded, weight: .black)) }.buttonStyle(BarButton(at: .leading)).layoutPriority(2)
            .accessibilityLabel(say("Back")).modifier(ShowsLarge(name: say("Back"), icon: "arrow.left"))
    }
    /// The last thing on the bar, at the right on every board. A tap goes home. In practice, and beside Back where somebody is asked something, Back is the only way out: there it's a picture, and whoever listens isn't stopped by it.
    @ViewBuilder private var mark: some View {
        let sun = LogoMark(.small).frame(width: 34, height: 34)
        if hasBar, !isPractice, goBack == nil || hasTabs, let goHome {
            Button(action: goHome) { sun }.buttonStyle(BarButton(at: .trailing))
                .accessibilityLabel("Sweet Walk").accessibilityHint(say("Goes to the start"))
        } else { sun.atLeast(48, minWidth: 48, alignment: .trailing).accessibilityHidden(true) }
    }
    /// On every board of it, whatever else is there. Whoever listens hears it before anything else.
    private var practice: some View { Tag(say("PRACTICE")).dynamicTypeSize(...DynamicTypeSize.accessibility1).modifier(ShowsLarge()).accessibilityLabel(say("Practice")).accessibilitySortPriority(1) }
    @ViewBuilder private var about: some View {
        if let key { Button(action: key) { Image(systemName: "questionmark.circle").font(.system(.title2, design: .rounded, weight: .bold)) }.accessibilityLabel(say("What the colors mean")).modifier(ShowsLarge(name: say("What the colors mean"), icon: "questionmark.circle")) }
        if let skip { Button(action: skip.go) { Text(skip.words).underline() } }
        if let title, let change {
            // The line under it takes no height of its own. Under a name on two lines it did, and pushed Back down by a point.
            Button(action: change) { name(title).overlay(alignment: .bottom) { Rectangle().frame(height: 2).offset(y: 3) }.atLeast(48).contentShape(.rect) }
                .buttonStyle(.plain).accessibilityHint(hint ?? "")
        } else if let title { name(title) }
    }
    private func name(_ title: String) -> some View { HStack(spacing: 8) { if hasShoe { Shoe(30) }; words(title) }.layoutPriority(1) }
    private func words(_ title: String) -> some View { OneLineOrTwo { Text(title).font(.system(.title2, design: .rounded, weight: .black)).lineLimit(2).minimumScaleFactor(0.5).multilineTextAlignment(.trailing).accessibilityAddTraits(.isHeader) }.dynamicTypeSize(...DynamicTypeSize.accessibility1).modifier(ShowsLarge()).layoutPriority(1) }
}
/// A picture of the bar, as wide as the board. Nothing on a canvas can be found, heard or tapped, also not what it was painted from.
private struct PaintedBar<It: View>: View {
    @ViewBuilder let it: It
    var body: some View {
        GeometryReader { space in
            Canvas { paper, _ in if let it = paper.resolveSymbol(id: 0) { paper.draw(it, in: CGRect(origin: .zero, size: it.size)) } } symbols: { it.frame(width: space.size.width).tag(0) }
        }
        // A name on two lines makes it taller.
        .frame(height: 112).accessibilityHidden(true).allowsHitTesting(false)
    }
}
/// Past a board, or past a few of them. It says what's passed.
struct Skip { let words: String, go: @MainActor () -> Void }
/// How far along the first screens are: a block for each part. The ones behind are full, and this one as far as it's got.
private struct Blocks: View {
    let progress: HowFar
    @Environment(\.paint) private var paint
    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...max(1, progress.of), id: \.self) { i in
                Capsule().strokeBorder(paint.paintColor, lineWidth: 2).background { Filled(share: progress.share(of: i)).fill(paint.paintColor).clipShape(.capsule) }.frame(height: 10)
            }
        }
        // As high as the buttons beside it, so a finger that feels its way along the top finds it too.
        .frame(maxWidth: .infinity).frame(height: 48).contentShape(.rect)
        .accessibilityElement().accessibilityLabel(progress.spoken)
    }
}
/// So much of a shape, from the side where reading starts.
private struct Filled: Shape {
    let share: Double
    func path(in rect: CGRect) -> Path { Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width * share, height: rect.height)) }
}

/// What a page is for, in a word or two above its title.
struct Tag: View {
    let text: String
    init(_ text: String) { self.text = text }
    @Environment(\.paint) private var paint
    var body: some View {
        Text(text).font(.system(.callout, design: .rounded, weight: .black)).fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(paint.groundColor)
            .padding(.horizontal, 14).padding(.vertical, 5)
            // Round at the ends while it's one line, and no rounder than that when large text takes two.
            .background(paint.paintColor, in: .rect(cornerRadius: 15, style: .continuous))
    }
}

/// You, in a circle: your photo, or an icon until there is one.
struct Face: View {
    let photo: UIImage?
    /// You're on your own page. An icon is printed the other way round, and a photo gets a thicker ring.
    var isFilled = false
    @Environment(\.paint) private var paint
    var body: some View {
        GeometryReader { space in
            let size = min(space.size.width, space.size.height)
            ZStack {
                Circle().fill(paint.paintColor.opacity(isFilled ? 1 : 0))
                if let photo { Image(uiImage: photo).resizable().scaledToFill().frame(width: size, height: size).clipShape(.circle) }
                else { Image(systemName: "person.fill").font(.system(size: size * 0.5, weight: .bold)).foregroundStyle(isFilled ? paint.groundColor : paint.paintColor) }
                Circle().strokeBorder(paint.paintColor, lineWidth: photo != nil && isFilled ? 4 : 2)
            }
            .frame(width: size, height: size)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
/// What's asked for, beside the way back. It's one line for as long as that costs no more than a quarter of its size, and two after that, so the end is never cut off: that's where it says when.
private struct OneLineOrTwo: Layout {
    private func room(_ proposal: ProposedViewSize, for words: LayoutSubview) -> ProposedViewSize {
        let line = words.sizeThatFits(.unspecified), wide = proposal.width ?? line.width
        return ProposedViewSize(width: wide, height: wide >= line.width * 0.75 ? line.height : Bar.height - 8)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { subviews[0].sizeThatFits(room(proposal, for: subviews[0])) }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) { subviews[0].place(at: bounds.origin, proposal: room(proposal, for: subviews[0])) }
}
private struct BarButton: ButtonStyle {
    @Environment(\.paint) private var paint
    /// The side its picture lies on. One at the end of the bar reaches the margin, and the rest of what a finger can hit is on the inside of it.
    var at = Alignment.center
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .rounded, weight: .bold))
            // Bars don't grow with text. A long press shows the item large instead.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .modifier(ShowsLarge())
            .foregroundStyle(paint.paintColor)
            .padding(.horizontal, at == .center ? 6 : 0)
            .atLeast(48, minWidth: 48, alignment: at)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Words that may have a `Words.newLine` in them. iOS wants a point more room for a line with others after it, and a sentence that just fits would break. So that point is taken back after the last letter, where nobody sees it.
struct Lines: View {
    let text: String
    @ScaledMetric(relativeTo: .body) private var end: CGFloat = 1
    init(_ text: String) { self.text = text }
    var body: some View {
        var all = AttributedString(text)
        for at in all.characters.indices.dropFirst() where String(all.characters[at]) == Words.newLine { all[all.characters.index(before: at)..<at].swiftUI.kern = -end }
        return Text(all)
    }
}

/// Whatever can't grow with the text shows large while a finger rests on it: what stays put while a page scrolls, and a number that has to fit its square.
/// Not on a side that's kept ready: hidden or not, iOS would find it there too, and then can't always say which of the two a finger is on.
struct ShowsLarge: ViewModifier {
    /// What to show for a picture, or for a number that says little by itself.
    var name: String?
    /// Over the name, for a button that's only an icon.
    var icon: String?
    /// Whatever grows with the text all the way has no need of it.
    var when = true
    @Environment(\.isBehind) private var isBehind
    /// Goes on along with it and nowhere else, so the tests by touch can ask whether something shows large. Nobody hears it.
    static let mark = "shows-large"
    func body(content: Content) -> some View {
        if isBehind || !when { content.transition(.identity) }
        else if let name { content.accessibilityShowsLargeContentViewer { if let icon { Label(name, systemImage: icon) } else { Text(name) } }.accessibilityIdentifier(Self.mark).transition(.identity) }
        else { content.accessibilityShowsLargeContentViewer().accessibilityIdentifier(Self.mark).transition(.identity) }
    }
}

/// Words get whatever height the decision leaves over, and the notice over them, if there is one. All three are laid out in one go. When the board heard of the notice's height a moment later, every button jumped up and back as one came or went.
struct Arrangement: Layout {
    var height, least: CGFloat
    var wide: Bool
    var gap: CGFloat = 24
    /// Whether the panel stands beside the letters, how wide it is, and how far above the foot of the board it ends. The back of a sign goes by the same.
    static func isWide(_ size: CGSize) -> Bool { size.width > size.height * 1.05 && size.width > 700 }
    static func across(_ width: CGFloat, wide: Bool) -> CGFloat { wide ? min(400, width * 0.36) : min(620, width) }
    static func foot(_ margin: CGFloat) -> CGFloat { margin > 24 ? 32 : 10 }

    private func frames(_ views: Subviews, _ width: CGFloat) -> (all: [CGRect], height: CGFloat) {
        let across = Self.across(width, wide: wide)
        let notice = views[0].sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        let panel = views[2].sizeThatFits(ProposedViewSize(width: across, height: nil)).height
        let over = CGRect(x: 0, y: 0, width: width, height: notice), top = notice > 0 ? notice + 20 : 0, room = max(0, height - top)
        if wide {
            let tall = max(room, panel)
            return ([over, CGRect(x: 0, y: top, width: width - across - 56, height: tall), CGRect(x: width - across, y: top + tall - panel, width: across, height: panel)], top + tall)
        }
        let letters = max(least, room - panel - gap)
        return ([over, CGRect(x: 0, y: top, width: width, height: letters), CGRect(x: 0, y: top + letters + gap, width: across, height: panel)], top + letters + gap + panel)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        return CGSize(width: width, height: frames(subviews, width).height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, frames(subviews, bounds.width).all) { view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size)) }
    }
}

/// The small choices under a big one, always in the same places: the first at the left edge and the last at the right. When the words are too large to share a line, each gets one.
/// A third one can stand `between` the two. Where that would be a squeeze, it has a line of its own under them: in the middle on a phone, and at the left like everything else on an iPad, where it looked lost.
struct Pair<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.margin) private var margin
    var body: some View { Edges(isAtTheLeft: margin > 24) { content }.buttonStyle(PlainButton(wide: false)) }
}
extension View {
    func between() -> some View { modifier(Between()) }
}
private struct Between: ViewModifier {
    @Environment(\.margin) private var margin
    func body(content: Content) -> some View { content.environment(\.turnsAt, margin > 24 ? .leading : .center).layoutValue(key: Edges.IsBetween.self, value: true) }
}
private struct Edges: Layout {
    struct IsBetween: LayoutValueKey { static let defaultValue = false }
    /// Where one stands that has a line of its own under the others.
    let isAtTheLeft: Bool
    private let under: CGFloat = 4

    private func frames(_ views: Subviews, _ width: CGFloat) -> [CGRect] {
        let needs = views.map { $0.sizeThatFits(.unspecified).width }, between = Set(views.indices.filter { views[$0][IsBetween.self] })
        let sizes = zip(views, needs).map { $0.sizeThatFits($1 > width ? ProposedViewSize(width: width, height: nil) : .unspecified) }
        var spots = [CGRect](repeating: .zero, count: views.count), y: CGFloat = 0
        for row in lines(of: needs, between: between, in: width) {
            let isUnder = y > 0 && views[row[0]][IsBetween.self]; if isUnder { y += under }
            // The first at the left edge, the last at the right, and one by itself in the middle.
            let free = width - row.reduce(0) { $0 + sizes[$1].width }; var x = row.count > 1 || isUnder && isAtTheLeft ? 0 : free / 2
            for i in row { spots[i] = CGRect(origin: CGPoint(x: x, y: y), size: sizes[i]); x += sizes[i].width + free / CGFloat(max(1, row.count - 1)) }
            y += row.map { sizes[$0].height }.max() ?? 0
        }
        return spots
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? subviews.reduce(0) { $0 + $1.sizeThatFits(.unspecified).width }
        return CGSize(width: width, height: frames(subviews, width).map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, spot) in zip(subviews, frames(subviews, bounds.width)) { view.place(at: CGPoint(x: bounds.minX + spot.minX, y: bounds.minY + spot.minY), proposal: ProposedViewSize(spot.size)) }
    }
}

/// What else there is to do about what's on a card: one or two outlined buttons, as wide as each other. Very large words get a line for each.
struct OnACard<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout { content }.buttonStyle(OutlinedButton(tight: true, small: true))
    }
}
/// Side by side, or one under the other when the words are too large to share a line.
struct Beside<Content: View>: View {
    var spacing: CGFloat = 14
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: spacing))
        layout { content }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A few words and the chips that go with them: on one line if all of it fits there as it is. Words that need two lines stay beside the chips as well, as long as they're no taller than those. Otherwise the chips go under the words.
/// Either way they're the same words. As two versions to choose from, one went and another came whenever the text size changed, so VoiceOver lost its place, and to Apple's check the words that went had stopped growing and were cut off.
struct Sharing: Layout {
    /// The least there is between them on one line.
    var gap: CGFloat
    private let under: CGFloat = 8

    private func across(_ views: Subviews) -> CGFloat { views.reduce(CGFloat(views.count - 1) * gap) { $0 + $1.sizeThatFits(.unspecified).width } }
    /// What's left for the words beside the chips, where they're on two lines there.
    private func beside(_ views: Subviews, _ width: CGFloat) -> CGFloat? {
        guard views.count == 2, width.isFinite else { return nil }
        let chips = views[1].sizeThatFits(.unspecified), left = width - chips.width - gap
        return left > 96 && views[0].sizeThatFits(ProposedViewSize(width: left, height: nil)).height <= chips.height ? left : nil
    }
    private func shape(_ views: Subviews, _ width: CGFloat) -> (isOneRow: Bool, all: [ProposedViewSize]) {
        if across(views) <= width { return (true, views.map { _ in .unspecified }) }
        if let left = beside(views, width) { return (true, [ProposedViewSize(width: left, height: nil), .unspecified]) }
        return (false, views.map { _ in ProposedViewSize(width: width, height: nil) })
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let shape = shape(subviews, proposal.width ?? .infinity), all = zip(subviews, shape.all).map { $0.sizeThatFits($1).height }
        return CGSize(width: proposal.width ?? across(subviews), height: shape.isOneRow ? all.max() ?? 0 : all.reduce(CGFloat(all.count - 1) * under, +))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (shares, all) = shape(subviews, bounds.width), sizes = zip(subviews, all).map { $0.sizeThatFits($1) }, free = bounds.width - sizes.reduce(0) { $0 + $1.width }
        var x = bounds.minX, y = bounds.minY
        for (i, view) in subviews.enumerated() {
            view.place(at: CGPoint(x: x, y: shares ? bounds.midY : y), anchor: shares ? .leading : .topLeading, proposal: all[i])
            if shares { x += sizes[i].width + free / CGFloat(max(1, subviews.count - 1)) } else { y += sizes[i].height + under }
        }
    }
}

/// Pick one of a few. They share the row, or wrap onto more rows when the words are large.
struct Choices<Value: Hashable>: View {
    var label: String
    var values: [Value]
    /// Chips as wide as their words, instead of sharing out the whole row.
    var fits = false
    /// So many to a row, for more short ones than a row has room for.
    var across: Int?
    /// What VoiceOver says, when the chip alone is too short to make sense.
    var spoken: ((Value) -> String)? = nil
    var name: (Value) -> String
    var isChosen: (Value) -> Bool
    var choose: (Value) -> Void
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let wraps = across == nil && (fits || size >= .xxLarge)
        Wrap(spacing: 8, shares: !wraps && across == nil, across: across) {
            ForEach(values, id: \.self) { value in
                Button(name(value)) { withAnimation(.quick) { choose(value) } }
                    .buttonStyle(OutlinedButton(chosen: isChosen(value), wide: !wraps, tight: true))
                    .accessibilityLabel(spoken?(value) ?? name(value))
                    .accessibilityAddTraits(isChosen(value) ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain).accessibilityLabel(label)
    }
}

/// How far along something is, one mark at a time.
struct Tally: View {
    var done, of: Int
    var height: CGFloat = 26
    @Environment(\.paint) private var paint
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<of, id: \.self) { i in
                Capsule().fill(paint.paintColor.opacity(i < done ? 1 : 0)).overlay { Capsule().strokeBorder(paint.paintColor, lineWidth: 1.5) }.frame(width: height * 0.27, height: height)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A field and the button for what's in it, in sight above the keyboard with some air under them, from the moment they start to type. iOS itself only looks after the letters.
private struct AboveTheKeyboard: ViewModifier {
    let part: String, words: String, painted: String
    @Environment(\.reveal) private var reveal
    @Environment(\.keepInSight) private var keepInSight
    func body(content: Content) -> some View {
        content.background { Color.clear.id(part).padding(.bottom, -14).allowsHitTesting(false) }
            .environment(\.begins) { reveal?(part) }
            .onChange(of: words) { reveal?(part) }
            // The large letters come a moment later and push all this down. By then a finger may have the page.
            .onChange(of: painted) { keepInSight?(part) }
    }
}
extension View { func staysAboveTheKeyboard(_ part: String, while words: String, painted: String = "") -> some View { modifier(AboveTheKeyboard(part: part, words: words, painted: painted)) } }

/// One line to type in.
struct PillField: View {
    var label, example: String
    @Binding var text: String
    var isName = false
    /// An email address or a code, where that's what belongs in it. The keyboard goes by that, and so does what iOS offers to fill in.
    enum Takes { case email, code }
    var takes: Takes?
    /// Room kept clear at the end, for a button.
    var tail: CGFloat = 20
    /// The keyboard's own button does what the main one does, so it says Go.
    var goes = false
    /// The keyboard comes up along with the board.
    var opens = false
    /// Where these words are painted large. That waits until they pause or leave the field, so the letters up there don't change their size with every key.
    var painted: Binding<String>?
    var done: () -> Void
    @Environment(\.paint) private var paint
    @Environment(\.begins) private var begins
    @FocusState private var typing: Bool
    /// On plum it's a soft one, and peach as soon as somebody's in it or has filled it. On anything bright it's an outline.
    private var isOnPlum: Bool { paint == .page || paint == .panel }
    private var own: Paint { !isOnPlum ? paint : typing || !text.isEmpty ? .block : .box }
    var body: some View {
        TextField(label, text: $text, prompt: Text(example).foregroundStyle(own.paintColor.opacity(0.8)))
            .font(.system(.title3, design: .rounded, weight: .semibold))
            .focused($typing)
            .submitLabel(goes ? .go : .done)
            .onAppear { if opens { typing = true } }
            .onChange(of: typing) { if typing { begins?() } else { painted?.wrappedValue = text } }
            .task(id: text) {
                guard let painted, painted.wrappedValue != text else { return }
                if typing, !text.isEmpty { guard (try? await Task.sleep(for: .seconds(0.5))) != nil else { return } }
                painted.wrappedValue = text
            }
            .onSubmit { typing = false; done() }
            .autocorrectionDisabled(isName || takes != nil).textInputAutocapitalization(takes == nil ? nil : .never)
            .keyboardType(takes == .email ? .emailAddress : takes == .code ? .numberPad : .default).textContentType(takes == .email ? .emailAddress : takes == .code ? .oneTimeCode : nil)
            // Otherwise it's called by the example in it.
            .accessibilityLabel(label)
            .padding(.leading, 20).padding(.trailing, tail)
            .atLeast(56)
            .foregroundStyle(own.paintColor)
            .background(isOnPlum ? own.groundColor : .clear, in: .capsule)
            .overlay { if !isOnPlum { Capsule().strokeBorder(paint.paintColor, lineWidth: 2) } }.outlinedIfAsked(own, corner: 28)
            .tint(own.paintColor)
            .animation(.quick, value: own)
    }
}

/// Nothing they type is cut off without a word: this stands under a field with more in it than there's room for, and the way on is shut until it fits.
struct TooLong: View {
    private static var words: String { say("That's a bit long. A few words will do.") }
    var body: some View { Text(Self.words).aside() }
    /// For the keyboard's own button, which can't be shut.
    @MainActor static func isHeard() { AccessibilityNotification.Announcement(words).post() }
}

/// The round button at the end of a field: go and look for what's in it.
struct ArrowButton: ButtonStyle {
    @Environment(\.paint) private var paint
    @Environment(\.isEnabled) private var isEnabled
    /// A field on plum is peach by the time this can be pressed, so there it's plum.
    private var own: Paint { paint == .page || paint == .panel ? .block : paint }
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.title3, design: .rounded, weight: .black)).dynamicTypeSize(...DynamicTypeSize.xLarge)
            .foregroundStyle(isEnabled ? own.groundColor : paint.paintColor)
            .atLeast(46, minWidth: 46)
            .background(isEnabled ? own.paintColor : paint.fadedColor, in: .circle)
            .contentShape(.circle)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// A way to another page, or to put something else first: what it is, a line about it, and an arrow.
struct RowButton: View {
    let title, detail: String
    let go: @MainActor () -> Void
    @Environment(\.isInABox) private var isInABox
    /// The part of the title that has the letters they've typed. It has a line under it.
    private let marks: Range<String.Index>?
    /// What it has at its end: a chevron leads on, a plus adds something.
    private let sign: String
    /// A picture of what it does, in front of the words. Most rows need none.
    private let leads: String?
    init(_ title: String, _ detail: String, marks: Range<String.Index>? = nil, sign: String = "chevron.right", leads: String? = nil, go: @escaping @MainActor () -> Void) { self.title = title; self.detail = detail; self.marks = marks; self.sign = sign; self.leads = leads; self.go = go }
    private var name: Text { if let marks { Text("\(Text(title[..<marks.lowerBound]))\(Text(title[marks]).underline())\(Text(title[marks.upperBound...]))") } else { Text(title) } }
    var body: some View {
        Button(action: go) {
            HStack(spacing: 14) {
                if let leads { Image(systemName: leads).font(.system(.title3, weight: .bold)).accessibilityHidden(true) }
                VStack(alignment: .leading, spacing: 1) {
                    name.font(.system(.body, design: .rounded, weight: .heavy))
                    if !detail.isEmpty { Text(detail).font(.system(.subheadline, design: .rounded, weight: .semibold)) }
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: sign).font(.system(.body, weight: .black)).accessibilityHidden(true)
            }
            .modifier(InARow(isInABox: isInABox)).contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// How tall a row is, and in a box how far its words are from the edge.
struct InARow: ViewModifier {
    var isInABox = true
    func body(content: Content) -> some View { content.padding(.horizontal, isInABox ? 20 : 0).padding(.vertical, isInABox ? 8 : 0).atLeast(58) }
}

/// Rows that belong together, in one quiet box with a thin line between each two. Settings and every page that leads to others are made of these.
struct RowBox<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.paint) private var page
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    if row.id != rows.first?.id { Rectangle().fill(page.part.paintColor.opacity(0.25)).frame(height: 1).padding(.horizontal, 20).accessibilityHidden(true) }
                    row
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.isInABox, true)
        .onCard(page.part, corner: Corner.tile)
    }
}

/// Lines with a mark in front.
struct MarkedList: View {
    let lines: [String]
    /// What each is about, in bold before it. As many as there are lines, or none.
    var leads: [String] = []
    let mark: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { ForEach(Array(lines.enumerated()), id: \.element) { i, line in
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: mark).font(.system(.footnote, weight: .black)).frame(width: 18).accessibilityHidden(true)
                Group { if leads.indices.contains(i) { Text("\(Text(leads[i]).bold()) \(line)") } else { Text(line) } }.aside()
            }
        } }
    }
}

/// One part of a page that says several things. It's a quiet box, and that's what tells it from the next one.
struct Part<Content: View>: View {
    var title: String?
    var text: String?
    @ViewBuilder var content: Content
    @Environment(\.paint) private var page
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title { Whole(title, .heading).accessibilityAddTraits(.isHeader) }
            if let text { Whole(text, .aside) }
            content
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        .onCard(page.part, corner: Corner.tile)
    }
}

/// A part of a page with no box of its own: a heading, a line about it, and what's to set or to read there. Rows in it bring their `RowBox`.
struct Open<Content: View>: View {
    var title: String?
    var text: String?
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title { Whole(title, .heading).accessibilityAddTraits(.isHeader) }
            if let text { Whole(text, .aside) }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The question before something is gone: what would go, what that means, and the two answers, the one that keeps it first. The tap that brings it up takes nothing away yet.
/// Whatever can't be had back with another tap in the same place is asked about like this and in no other way. A test knows every button that takes something away, and which of them don't have to ask.
struct AreYouSure: View {
    /// What's asked. It's left out where the board has asked already.
    var asks: String?
    /// What becomes of it, and what doesn't.
    var means: String?
    var yes, no: String
    /// Whether it's red. What can be begun again, such as a friendship or a plan, is only outlined.
    var isFinal = true
    var answer: (Bool) -> Void
    var body: some View {
        if let asks { Whole(asks, .heading).accessibilityAddTraits(.isHeader) }
        if let means { Whole(means, .aside) }
        VStack(spacing: 10) {
            Button(no) { answer(false) }.buttonStyle(PaintedButton())
            if isFinal { Button(yes) { answer(true) }.buttonStyle(RedButton()) } else { Button(yes) { answer(true) }.buttonStyle(OutlinedButton()) }
        }
    }
}

/// The big words say the minutes too, so for VoiceOver they go on over the ring below them. What stands beside that ring has names of its own, and one of them is a button: all of that is left out, or a finger that feels for the place only ever hears the words again.
struct OverTheRing: Shape {
    /// All of the picture, what's beside the ring, and the ring where it lies in the middle of that.
    let all: CGSize, facts: CGRect, ring: CGRect?
    func path(in rect: CGRect) -> Path {
        let words = Path(CGRect(origin: .zero, size: all)).subtracting(Path(facts))
        // In two pieces it would be taken for everything around both. So a line down the edge holds them together.
        return ring.map { words.union(Path(CGRect(x: 0, y: 0, width: 1, height: $0.maxY))).union(Path($0)) } ?? words
    }
}
/// Some pictures say what the words next to them say: the ring beside the facts, a stamp for every pass, the small phone under a sentence. VoiceOver says it once, with the words, and its frame goes round both.
/// So a finger that feels its way over the picture finds the words as well, and nothing on the board is out of reach.
private struct GoesRound: ViewModifier {
    static let both = "both"
    @State private var frame: CGRect?
    private struct Whole: Shape { let frame: CGRect?; func path(in rect: CGRect) -> Path { Path(frame ?? rect) } }
    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect?.self) { $0.bounds(of: .named(Self.both)) } action: { frame = $0 }.contentShape(.accessibility, Whole(frame: frame))
    }
}
extension View {
    /// Out of VoiceOver's way for as long as `away` is true, along with everything in it.
    /// In a container of its own, because a plain "not hidden" out here wins over "hidden" further in. That brought back what's hidden for good, such as a drawn edge with no name.
    /// While it's away the container says that nothing is in it. That's enough for what's on the page. The bar over it and Apple's map on it look at `isBehind` themselves, because on an iPhone both could still be found one by one.
    func isAway(_ away: Bool) -> some View { accessibilityElement(children: away ? .ignore : .contain).accessibilityHidden(away) }
    /// Kept ready under another side or board. What this is part of may be covered itself, and then it stays so, whatever is said in here. Set outright, a plan's suggestion had its buttons again under the plan.
    func isCovered(_ covered: Bool) -> some View { transformEnvironment(\.isBehind) { if covered { $0 = true } } }
    /// Goes on the words. What holds them and their picture gets `isOneThing()`.
    func goesRoundBoth() -> some View { modifier(GoesRound()) }
    func isOneThing() -> some View { coordinateSpace(.named(GoesRound.both)) }
}

extension View {
    /// Several lines that VoiceOver stops at once for, as a sentence after a sentence. Left to itself iOS puts a comma behind each of them, also behind a full stop: "home by 1:18., Wet and 55°."
    /// What's drawn beside them has no name of its own here. A line that's a heading says so by itself.
    func readsAsOne(_ lines: [String?], isHeading: Bool = false) -> some View { accessibilityElement(children: .ignore).accessibilityLabel(lines.aloud).accessibilityAddTraits(isHeading ? [.isStaticText, .isHeader] : .isStaticText) }
}

/// The ring, where it is, and when they're home.
struct Price: View {
    let minutes: Int
    var way = Way.foot
    let place: String
    let facts: [String]
    var body: some View {
        VStack(spacing: 16) {
            MinutesRing(minutes: minutes, way: way).frame(width: 150, height: 150)
            Facts(place: place, isCentered: true, facts: facts).goesRoundBoth()
        }
        .frame(maxWidth: .infinity)
        .isOneThing()
    }
}

/// What goes with the minutes: the name of the place, larger than anything but the painted words, and under it one thing to a line. On a card and on a plan all of that stands in the middle under the ring, and the things are one sentence after another.
struct Facts: View {
    var place: String?
    /// Off to their maps with it. Nil for a place that's made up.
    var go: (@MainActor () -> Void)?
    /// Where the words are too large to stand beside the minutes, those go under the name.
    var ring: (minutes: Int, way: Way, size: CGFloat)?
    /// Where that ring is, in the picture both are part of.
    var ringIs: ((CGRect) -> Void)?
    var isCentered = false
    let facts: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: isCentered ? 0 : ring == nil ? 4 : 14) {
            if let place, let go { Button(action: go) { PlaceName(name: place, leadsOut: true, isCentered: isCentered) }.buttonStyle(.plain).accessibilityLabel(place).accessibilityHint(say("Opens it in your maps app")) } else if let place { PlaceName(name: place, isCentered: isCentered) }
            if let ring { MinutesRing(minutes: ring.minutes, way: ring.way).frame(width: ring.size, height: ring.size).onGeometryChange(for: CGRect.self) { $0.frame(in: .named(GoesRound.both)) } action: { ringIs?($0) } }
            VStack(alignment: .leading, spacing: 3) { if isCentered { Whole(facts.aloud, .aside, isCentered: true) } else { ForEach(facts, id: \.self) { Whole($0, .aside) } } }.readsAsOne(facts)
        }
        .modifier(ReadsOn(name: go == nil ? place : nil, facts: facts))
    }
    /// With nothing to tap in it, the name and the facts are one thing to listen to. Otherwise each is there by itself.
    private struct ReadsOn: ViewModifier {
        let name: String?, facts: [String]
        func body(content: Content) -> some View { if let name { content.readsAsOne([name] + facts) } else { content.accessibilityElement(children: .contain) } }
    }
}
/// A place by its name, as large as it can be with every word in one piece and no more than two lines or so.
struct PlaceName: View {
    let name: String
    /// A tap on it leaves the app, and the arrow says so. Everywhere else on the card a tap only turns it over.
    var leadsOut = false
    /// Under the ring, in the middle. There it has the whole width, and smaller letters are enough.
    var isCentered = false
    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 30
    @Environment(\.margin) private var margin
    @Environment(\.fontResolutionContext) private var context
    @Environment(\.isShort) private var isShort
    @State private var width = CGFloat.infinity
    private var font: Font {
        let most = (margin > 24 ? size * 1.4 : size) * (isCentered ? 0.8 : 1), font = Font.system(size: most, weight: .black, design: .rounded), full = font.resolve(in: context).ctFont
        // On the smallest phone a second line for "Fold" pushed the last button out of sight. So a name that fits on one line in letters that are a little smaller gets just one.
        if isShort {
            let one = Whole.size(of: name.replacing(" ", with: "\u{00A0}"), in: full, width: width, tail: leadsOut ? Self.arrow : 0, least: most * 0.7)
            if one > most * 0.7 { return font.pointSize(one) }
        }
        // The arrow never stands on a line of its own, so the last word needs room for it as well.
        return font.pointSize(Whole.size(of: name, in: full, most: max(most * 0.7, width * 2 / (Whole.wide(name, full) / most)), width: width, tail: leadsOut ? Self.arrow : 0, least: 18))
    }
    /// How wide the space and the arrow are, next to how large the letters are.
    private static let arrow: CGFloat = 1.1
    var body: some View {
        Group { if leadsOut { Text("\(Text(verbatim: name))\u{00A0}\(Image(systemName: "arrow.up.right"))").imageScale(.small) } else { Text(name) } }
            .font(font).multilineTextAlignment(isCentered ? .center : .leading).fixedSize(horizontal: false, vertical: true)
            .atLeast(leadsOut ? 44 : nil, maxWidth: .infinity, alignment: isCentered ? .center : .leading).contentShape(.rect)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}
