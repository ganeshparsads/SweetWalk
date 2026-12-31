import SweetWalkCore
import SweetWalkDesign
import SwiftUI

// A card with something on both sides. It turns over where it lies, about its own upright middle, and nothing around it takes part.
// A suggestion is one, and so is what stands between the bar and the menu on a board that's a single sign.

/// How the card on a board lies. `Turning` says it once for the whole board, and only the card in front goes by it.
struct Turned: Equatable {
    var isOver = false
    /// How far it has turned by itself, to show that it has another side.
    var peek = 0.0
    /// Its back is there before anybody turns it, so the streets on its map are in by then.
    var keeps = false
    /// What the button says that turns it back.
    var turnsBack: String?
}
/// Which side something stands on. The foot of a card is the same on both, and goes by this.
struct Side: Equatable {
    var isBack = false
    /// Whether it faces them, or is about to.
    var isUp = true
    var turnsBack: String?
}
extension EnvironmentValues {
    @Entry var turned = Turned()
    @Entry var side = Side()
    /// A card that stands still partway round, for a picture of it. 0 is the front and 1 is the back.
    @Entry var stopsAt: Double? = nil
    /// How wide the decision is where it stands beside the letters. Nil where it stands under them.
    @Entry var across: CGFloat? = nil
    /// Where the button that turns a card has its words, in the room it takes for both of its names.
    @Entry var turnsAt = Alignment.leading
}

extension Animation {
    /// How long `turn` takes.
    static let turns = 0.7
}

struct TwoSided<Front: View, Back: View>: View {
    let lies: Turned
    /// How far in from the edges of all this the card is. A sign has more round it than the card it turns into.
    var inset = EdgeInsets()
    let turnOver: @MainActor () -> Void
    @ViewBuilder let front: Front
    @ViewBuilder let back: Back
    /// It's still on its way round. A second tap turns it back again, wherever that lands.
    @State private var isMoving = false
    /// Its back was up, so that's there until it has turned away.
    @State private var wasOver = false
    @Environment(\.calm) private var calm
    @Environment(\.stopsAt) private var stopsAt
    @Environment(\.isBehind) private var isBehind
    private struct Way: Equatable { let isOver, isMoving: Bool }

    var body: some View {
        let isOver = lies.isOver, turned = isOver ? stopsAt ?? 1 - lies.peek : lies.peek
        front
            .environment(\.side, Side(isUp: !isOver, turnsBack: lies.turnsBack))
            .isCovered(isOver).isAway(isOver).allowsHitTesting(!isOver)
            .modifier(Flip(turned: calm ? 0 : turned, isBack: false, inset: inset))
            // With less motion nothing turns: the back fades in over it, and it's only gone once it's covered.
            .opacity(calm && isOver ? 0 : 1).animation(.linear(duration: 0.01).delay(isOver ? 0.25 : 0), value: calm && isOver)
            .overlay {
                if lies.keeps || isOver || wasOver && !isBehind {
                    back
                        .environment(\.side, Side(isBack: true, isUp: isOver, turnsBack: lies.turnsBack))
                        .isCovered(!isOver).isAway(!isOver).allowsHitTesting(isOver)
                        .modifier(Flip(turned: calm ? 1 : turned, isBack: true, inset: inset))
                        .opacity(calm ? isOver ? stopsAt ?? 1 : 0 : 1).transition(.identity)
                }
            }
            .animation(calm ? .easeInOut(duration: 0.25) : .turn, value: isOver)
            // Halfway round neither side is where a finger thinks it is, so all of it takes the tap. So does the back, wherever it has no button of its own.
            .contentShape(.rect).gesture(TapGesture().onEnded { turnOver() }, isEnabled: isOver || isMoving)
            .onChange(of: isOver, initial: true) { was, now in if was != now { isMoving = true }; if now { wasOver = true } }
            .task(id: Way(isOver: isOver, isMoving: isMoving)) {
                guard isMoving, (try? await Task.sleep(for: .seconds(calm ? 0.25 : Animation.turns))) != nil else { return }
                isMoving = false; wasOver = isOver
            }
    }
}

/// One side of a card on its way round. Each shows only while it's the one that faces you, so nothing is ever read through it or the wrong way round.
struct Flip: ViewModifier, Animatable {
    /// 0 is the front, 1 is the back.
    var turned: Double
    let isBack: Bool
    var inset = EdgeInsets()
    nonisolated var animatableData: Double { get { turned } set { turned = newValue } }
    func body(content: Content) -> some View {
        content
            // It darkens as it comes away from the light, and a sign in the color of its board can be seen to be a card.
            .overlay { RoundedRectangle(cornerRadius: Corner.card, style: .continuous).fill(.black).opacity(0.3 * sin(.pi * min(1, max(0, turned)))).padding(inset).allowsHitTesting(false).accessibilityHidden(true) }
            .modifier(Turns(by: isBack ? turned - 1 : turned))
            .opacity((turned > 0.5) == isBack ? 1 : 0)
    }
}
/// What a card looks like that has turned about its own upright middle: the far edge gets lower, and the near one is as tall as the card and never taller. So it stays within its place the whole way, and covers nothing beside it.
struct Turns: GeometryEffect {
    /// In half turns. 0 faces you.
    var by: Double
    /// How thick it is, so there's still a card to be seen halfway round.
    static let edge: CGFloat = 3
    /// How near the eye is. 0 would be so far away that both edges stay as tall as each other.
    private static let depth = 0.55
    nonisolated func effectValue(size: CGSize) -> ProjectionTransform {
        guard by != 0, size.width > 0, size.height > 0 else { return ProjectionTransform() }
        let angle = by * .pi, x = size.width / 2, y = size.height / 2, thin = min(1, Self.edge / size.width)
        let across = max(abs(cos(angle)), thin) * (cos(angle) < 0 ? -1 : 1), away = sin(angle) * Self.depth / max(size.width, size.height), near = 1 - x * abs(away)
        var it = ProjectionTransform()
        it.m11 = x * away + near * across; it.m12 = y * away; it.m13 = away
        it.m21 = 0; it.m22 = near; it.m23 = 0
        it.m31 = x - x * it.m11; it.m32 = y - y * near - x * y * away; it.m33 = 1 - x * away
        return it
    }
}

/// The back of a card: as much to read as there's room for, the rest a scroll away, and at the foot what stands there in front, at the very same spot.
struct Reverse<Reading: View, Foot: View>: View {
    let paint: Paint
    /// Between the edge of the card and what's on it. None on a card that has no color of its own.
    var inside: CGFloat = 20
    @ViewBuilder let reading: Reading
    @ViewBuilder let foot: Foot
    @State private var tall: CGFloat = 0
    /// Whether there's more to read than what's in sight.
    @State private var goesOn = false
    @State private var position = ScrollPosition(edge: .top)
    @Environment(\.across) private var across
    @Environment(\.side) private var side
    @Environment(\.calm) private var calm
    /// What the foot has to leave to be read. Where it can't, it goes along with the rest: with very large words, or with a whole day to pick a time from.
    private static var least: CGFloat { 140 }
    private static var under: CGFloat { 8 }

    var body: some View {
        GeometryReader { space in
            let high = space.size.height, isTight = across == nil ? high - tall - Self.under - 16 < Self.least : tall > high - Self.under - inside
            ZStack(alignment: .bottomTrailing) {
                if let across, !isTight {
                    page { reading }.padding(.trailing, across + 36)
                    measured.frame(width: across).padding(.trailing, inside).padding(.bottom, Self.under)
                } else {
                    VStack(spacing: 0) {
                        page { reading; if isTight { measured } }
                        if !isTight { measured.padding(.horizontal, inside).padding(.bottom, Self.under) }
                    }
                }
            }
            .frame(width: space.size.width, height: high)
        }
        .clipShape(.rect(cornerRadius: inside > 0 ? Corner.card : 0, style: .continuous)).onCard(paint)
    }
    private var measured: some View {
        foot.frame(maxWidth: across ?? 620, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tall = $0 }
    }
    private func page(@ViewBuilder _ words: () -> some View) -> some View {
        let words = words()
        return ScrollViewReader { board in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) { words }
                    // What was opened gets its room first, and then as much of it is brought into sight as there is.
                    .environment(\.reveal) { part in Task { try? await Task.sleep(for: .seconds(0.05)); withAnimation(calm ? nil : .quick) { board.scrollTo(part) } } }
                    .frame(maxWidth: 640, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading)
                    // The names under a map can be hit well below their words, and at the end all of that is in sight.
                    .padding(.horizontal, inside).padding(.top, max(8, inside)).padding(.bottom, 24)
            }
            .scrollPosition($position).scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden).scrollEdgeEffectHidden(true, for: .all)
            .onScrollGeometryChange(for: Bool.self) { $0.contentSize.height + $0.contentInsets.bottom - $0.visibleRect.maxY > 24 } action: { goesOn = $1 }
            // The same end that a page has above its button, so nobody takes half a map for all there is.
            .overlay(alignment: .bottom) { GoesOn(margin: inside, rounds: false).opacity(goesOn ? 1 : 0).animation(.quick, value: goesOn) }
            // Whoever turns it over again starts at the name.
            .onChange(of: side.isUp) { if $1 { position.scrollTo(edge: .top) } }
        }
    }
}

/// The button that turns the card round, with a mark that says so. It stands at the same spot on both sides and keeps room for both of its names, so whatever is beside it stays where it is too.
struct TurnsOver: View {
    let words: String
    /// Where they've arrived it's one of two plain ways on, and says so by its name alone.
    var hasMark = true
    let turn: @MainActor () -> Void
    @Environment(\.side) private var side
    @Environment(\.turnsAt) private var place
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        Button(action: turn) {
            // With very large words each of them has a line to itself, and stands in the middle of it.
            ZStack(alignment: type.isAccessibilitySize ? .center : place) {
                if let back = side.turnsBack { if side.isBack { name(back, "arrow.uturn.left") } else { name(back, "arrow.uturn.left").hidden() } }
                if side.isBack { front.hidden() } else { front }
            }
        }
        .hearsItTurn(onTheBack: false)
    }
    private var front: some View { name(words, hasMark ? "arrow.uturn.right" : nil) }
    private func name(_ words: String, _ mark: String?) -> some View { HStack(spacing: 7) { Text(words); if let mark { Image(systemName: mark).imageScale(.small).accessibilityHidden(true) } } }
}

extension View {
    /// Whoever hears the card instead of seeing it goes round with it: to the name on its back, and from there to the button they came from.
    func hearsItTurn(onTheBack: Bool) -> some View { modifier(HearsItTurn(isBack: onTheBack)) }
}
private struct HearsItTurn: ViewModifier {
    let isBack: Bool
    @State private var wasAway = false
    @AccessibilityFocusState private var isHeard: Bool
    @Environment(\.side) private var side
    func body(content: Content) -> some View {
        content.accessibilityFocused($isHeard)
            // It has only just come back into their reach, and iOS needs a moment to find it.
            .task(id: side.isUp) {
                guard side.isBack == isBack else { return }
                guard side.isUp else { wasAway = true; return }
                guard wasAway, (try? await Task.sleep(for: .seconds(0.1))) != nil else { return }
                wasAway = false; isHeard = true
            }
    }
}

/// What there is to do about a place besides turning its card.
enum Act: Hashable { case way, looksUp, asks, putsIn, saves }
/// Whatever of it stands at the foot of a card isn't on the back a second time.
struct ActsKey: PreferenceKey {
    static let defaultValue: Set<Act> = []
    static func reduce(value: inout Set<Act>, nextValue: () -> Set<Act>) { value.formUnion(nextValue()) }
}
extension View { func does(_ act: Act) -> some View { preference(key: ActsKey.self, value: [act]) } }
