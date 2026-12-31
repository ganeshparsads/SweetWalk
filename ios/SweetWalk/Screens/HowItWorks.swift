import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// Three things to know before the first question, side by side. A finger slides from one to the next and back, and the button slides on by itself. With Reduce Motion on they fade instead.
struct HowItWorks: View {
    let model: StallModel
    @Binding var step: Setup
    let next: @MainActor () -> Void
    @Environment(\.calm) private var calm
    @Environment(\.dynamicTypeSize) private var type
    /// Where the finger took hold, and how far it has moved the board since.
    @State private var from: CGFloat?
    @State private var by: CGFloat = 0
    /// The one of the three that's up. Once the step is past them this board is on its way out, and it stays where it was until the next one has covered it.
    private var up: Setup { Setup.sideBySide.contains(step) ? step : last }
    @State private var last = Setup.start

    var body: some View {
        GeometryReader { space in
            let wide = space.size.width + space.safeAreaInsets.leading + space.safeAreaInsets.trailing
            ZStack {
                ForEach(Setup.sideBySide, id: \.self) { board in
                    if !calm || board == up {
                        HowBoard(part: board, isUp: board == up, model: model, next: next)
                            .environment(\.paint, Welcome.paint(for: board)).environment(\.progress, board.howFar())
                            .offset(x: calm ? 0 : CGFloat(board.rawValue - up.rawValue) * wide + by)
                            // The two that wait have a way back at the top as well, and iOS finds one that shows large even when it's hidden.
                            .isCovered(board != up).isAway(board != up).transition(.fade)
                    }
                }
            }
            .gesture(Sideways { x in
                let start = from ?? x; from = start
                // Where there's nothing further that way, it only gives a little.
                let away = x - start; by = calm ? 0 : step.landing(after: away < 0 ? -1 : 1) == step ? away / 4 : away
                moved = away / wide
            } ends: { slide(moved) })
            // The same with three fingers, for whoever listens.
            .accessibilityScrollAction { edge in switch edge { case .leading: slide(1); case .trailing: slide(-1); default: break } }
        }
        // One for all three, so the two that wait beside this one have no button that could be found.
        .footed(when: type.isAccessibilitySize) { Onward(part: up, next: next) }
        .onChange(of: step, initial: true) { if Setup.sideBySide.contains($1) { last = $1 } }
    }
    @State private var moved = 0.0
    private func slide(_ share: Double) {
        let to = step.landing(after: share); from = nil; moved = 0
        if to == step { withAnimation(.quick) { by = 0 } } else { by = 0; step = to }
    }
}

/// One of them: what it says, and under that the app's own boards doing it on a small phone.
/// The phone is only a picture. Somebody who taps it by mistake shouldn't think they've answered something.
private struct HowBoard: View {
    let part: Setup
    /// The others wait beside this one, and nothing moves on them.
    let isUp: Bool
    let model: StallModel
    let next: @MainActor () -> Void
    @Environment(\.dynamicTypeSize) private var type

    private var isGuest: Bool { model.stall.isHeldBack }
    /// A guest reads what they get, and nothing about friends in the app.
    private var title: String { switch part { case .walk: isGuest ? say("SUGGESTIONS CLOSE TO YOU") : say("WE FIND THE WALK"); case .after: isGuest ? say("SHOW SOMEONE") : say("TELL YOUR FRIENDS"); default: say("SAY WHAT YOU'D LIKE") } }
    private var text: String {
        switch part {
        case .walk: isGuest ? say("Places that are open, with time to get home before dark. Pick the one you like.") : say("Somewhere real, close by, home before dark.")
        case .after: isGuest ? say("Say how it was, and send it as a picture if you like.") : say("Say how it was, and share it if you like.")
        default: say("How many minutes you have, what you're in the mood for, or both. One button finds the walk.")
        }
    }
    var body: some View {
        FullBoard {
            Tag(say("How it works"))
            WideSign(lines: Lure.halves(title), tallest: 0.37).accessibilityElement().accessibilityLabel(title.lowercased().capitalizedFirst).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 16) {
                Text(text).sentence().goesRoundBoth()
                Film(part: part, isUp: isUp, model: model).frame(maxWidth: .infinity)
            }
            .isOneThing()
            HStack(spacing: 9) {
                ForEach(Setup.sideBySide, id: \.self) { Circle().strokeBorder(lineWidth: 2).background(Circle().opacity($0 == part ? 1 : 0)).frame(width: 11, height: 11) }
            }
            .frame(maxWidth: .infinity).accessibilityHidden(true)
            if !type.isAccessibilitySize { Onward(part: part, next: next) }
        }
    }
}
private struct Onward: View {
    let part: Setup, next: @MainActor () -> Void
    var body: some View { Button(part == .after ? say("Got it, my turn") : say("Next"), action: next).buttonStyle(PaintedButton()) }
}

/// A finger works the boards the way a person would. It plays twice, then rests. With Reduce Motion on, nothing moves.
private struct Film: View {
    let part: Setup
    let isUp: Bool
    let model: StallModel
    @Environment(\.calm) private var calm
    @State private var touch = Touch()
    @State private var draft = Draft()
    @State private var minutes: Int? = Self.from
    /// What the slider is on when it begins, and where the finger takes it. It ends at the longest walk, which is this on the first screens.
    private static let from = Rules().longestWalk, to = 15
    /// The board over the two cards is up, once the button under them has been tapped.
    @State private var asked = false
    @State private var shout = Shout.sweet

    var body: some View {
        SmallPhone(paint: part == .walk ? sample.paint : part == .after ? .afterAWalk : .page, touch: touch) {
            switch part {
            case .walk: found
            case .after: told
            default: cards
            }
        }
        // From the top whenever it comes up, and back at the top once it's out of sight.
        .task(id: isUp) {
            if !isUp { guard (try? await Task.sleep(for: .seconds(Animation.boarded))) != nil else { return } }
            touch = Touch(); draft = Draft(); minutes = Self.from; asked = false; shout = .sweet
            for step in calm || !isUp ? [] : film {
                guard (try? await Task.sleep(for: .seconds(step.after))) != nil else { return }
                withAnimation(calm ? nil : step.by) { step.does() }
            }
        }
    }

    /// One made-up walk, the same on all three, on a day with nothing special about it. Otherwise it would say that shops may be shut on Christmas Day.
    private var sample: Outing {
        let leave = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 10, day: 6, hour: 11, minute: 30))!
        return Outing(want: Want(say("dumplings"), .food)!, spot: Spot(name: "Lucky Fold", latitude: 0, longitude: 0, minutes: 14), leave: leave, hour: Sky.Hour(start: leave, end: leave + 3600, tempF: 61, windMph: 5, rainPct: 5), dark: false)
    }
    private var cards: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 12) {
                WhosGoing(model: model)
                MoveCard(model: model, minutes: $minutes, what: model.asks(minutes, draft)) {}
                WantField(model: model, draft: $draft) {}
            }
            .padding(.horizontal, 16).padding(.bottom, 24)
            if asked { when.transition(.move(edge: .bottom)) }
        }
    }
    /// The board that comes after both of them, and all that's left to say is when.
    private var when: some View {
        let what = Ask.What.want(sample.want, within: Self.to), paint = WhenScreen.paint
        return VStack(alignment: .leading, spacing: 14) {
            Picked(what: what, model: model).frame(height: 180).padding(.top, 8)
            Text(say("When?")).heading()
            WhenCards(times: model.times(for: .minutes(sample.minutes), asOf: sample.leave - 5400), model: model, earliest: .constant(Earliest())) { _ in }
        }
        .padding(.horizontal, 24)
        .frame(maxHeight: .infinity, alignment: .top)
        .foregroundStyle(paint.paintColor).background { paint.groundColor.padding(.top, -60) }
        .environment(\.paint, paint)
    }
    private var found: some View {
        let now = sample.leave - 5400
        return VStack(alignment: .leading, spacing: 22) {
            WideSign(lines: model.words.sign(sample), tallest: 0.5)
            Price(minutes: sample.minutes, place: sample.spot.name, facts: model.words.facts(sample, now: now))
            Button(model.words.yes(sample, now: now)) {}.buttonStyle(PaintedButton()).landing("yes")
        }
        .padding(.horizontal, 24).padding(.top, 14)
    }
    private var told: some View {
        VStack(alignment: .leading, spacing: 14) {
            GeometryReader { space in
                let plan = Board.Plan(lines: shout.lines), tall = Board(plan, width: 250, height: space.size.height * 0.4).height
                ZStack {
                    ShoutShape(rays: sample.minutes, word: tall).frame(width: SmallPhone<EmptyView>.wide, height: space.size.height)
                    SignShape(plan).frame(width: 250, height: tall).id(shout).transition(.fade)
                }
                .frame(width: space.size.width, height: space.size.height)
            }
            .frame(height: 224)
            Text(say("How it was")).heading()
            Wrap(spacing: 8) { ForEach(Shout.allCases, id: \.self) { Button($0.name) {}.buttonStyle(OutlinedButton(chosen: $0 == shout, tight: true)).landing($0.name) } }
            Button(say("Share it")) {}.buttonStyle(PaintedButton()).landing("share")
        }
        .padding(.horizontal, 24)
    }

    // MARK: What the finger does

    /// Something that happens so many seconds after what came before, and how it moves.
    private struct Step { var after = 0.0, by: Animation?, does: @MainActor () -> Void = {} }

    private var film: [Step] { [Step(after: 0.9)] + round + round }
    private var round: [Step] {
        let own: [Step] = switch part {
        case .walk: [Step(after: 0.5)] + tap("yes") + [Step(after: 1.7)]
        case .after: [Shout.neededThat, .sweet].flatMap { next in tap(next.name) + [Step(by: .quick) { shout = next }, Step(after: 1.1)] } + tap("share") + [Step(after: 1.2)]
        default: slide + [Step(after: 0.5)] + tap("field") + typing + [Step(after: 0.6)] + tap("go", travel: 0.45) + board(after: 0.3, for: 1.4) + [Step { draft = Draft(); minutes = Self.from }]
        }
        return [Step { touch.isOn = true }] + own + [Step { touch.isOn = false }, Step(after: 1.4)]
    }
    /// The next board comes up, stays as long as it takes to read, and "Right now" is tapped. Then it goes again.
    private func board(after: Double, for seconds: Double) -> [Step] {
        [Step(after: after, by: .smooth(duration: 0.4)) { asked = true }, Step(after: seconds)] + tap("now") + [Step(after: 0.9, by: .smooth(duration: 0.4)) { asked = false }]
    }
    private var typing: [Step] {
        let craving = say("dumplings").capitalizedFirst
        return (1...craving.count).map { count in Step(after: 0.095) { draft.words = String(craving.prefix(count)) } } + [Step(after: 0.5)]
    }
    /// It takes hold of the handle and pulls it along.
    private var slide: [Step] {
        [Step(by: .smooth(duration: 0.52)) { touch.place = "handle" }, Step(after: 0.52, by: .gone) { touch.isDown = true }, Step(after: 0.2, by: .smooth(duration: 0.8)) { minutes = Self.to }, Step(after: 0.95, by: .gone) { touch.isDown = false }, Step(after: 0.25)]
    }
    private func tap(_ place: String, travel: Double = 0.52) -> [Step] {
        [Step(by: .smooth(duration: travel)) { touch.place = place }, Step(after: travel, by: .gone) { touch.isDown = true }, Step(after: 0.24, by: .gone) { touch.isDown = false }]
    }
}

/// Where the finger is: over a button, by name.
private struct Touch: Equatable {
    var place: String?
    var isOn = false, isDown = false
}

/// A small screen in an outline of a phone that runs off the bottom. VoiceOver has no words of its own for it, because the ones above say the same, and they go for both.
private struct SmallPhone<Screen: View>: View {
    let paint: Paint
    let touch: Touch
    @ViewBuilder var screen: Screen
    /// Where the finger was last. The button under it goes away with its board, and the finger stays.
    @State private var last = CGPoint(x: 230, y: 300)
    static var wide: CGFloat { 390 }
    /// What there is to see of it: the switch, the block with its button and the field.
    private let tall: CGFloat = 700, rim: CGFloat = 8
    /// Peach like the words, so a plum screen stands out from the plum page behind it.
    private let shell = Paint.page.paintColor

    var body: some View {
        GeometryReader { space in
            let size = min(1, max(0.4, (space.size.height - rim) / tall)), height = max(0, space.size.height - rim)
            ZStack(alignment: .top) { screen }
                .padding(.top, 40)
                .frame(width: Self.wide, height: height / size, alignment: .top)
                .foregroundStyle(paint.paintColor).background(paint.groundColor)
                .environment(\.paint, paint).environment(\.isPicture, true).environment(\.margin, 24).environment(\.reveal, nil)
                .overlayPreferenceValue(Landings.self) { places in GeometryReader { finger(places, $0) } }
                .overlay(alignment: .top) { Capsule().fill(shell).frame(width: 96, height: 20).padding(.top, 12) }
                .scaleEffect(size, anchor: .topLeading)
                .frame(width: Self.wide * size, height: height, alignment: .topLeading)
                .clipShape(.rect(topLeadingRadius: 58 * size, topTrailingRadius: 58 * size, style: .continuous))
                .padding([.top, .horizontal], rim)
                .background(shell, in: .rect(topLeadingRadius: 58 * size + rim, topTrailingRadius: 58 * size + rim, style: .continuous))
                .frame(maxWidth: .infinity)
        }
        // On the smallest iPhone this is what's left of it, with the way on in sight.
        .frame(minHeight: 184, maxHeight: .infinity)
        // It goes on below, and that's cut off straight.
        .clipped()
        .dynamicTypeSize(.large)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    @ViewBuilder private func finger(_ places: [String: Anchor<CGRect>], _ space: GeometryProxy) -> some View {
        let spot = touch.place.flatMap { places[$0] }.map { space[$0] }, at = spot.map { CGPoint(x: $0.midX, y: $0.midY) }
        if touch.isDown, let spot { Capsule().stroke(.white, lineWidth: 4).frame(width: spot.width + 8, height: spot.height + 8).position(x: spot.midX, y: spot.midY) }
        Circle().fill(.white.opacity(0.72)).overlay { Circle().strokeBorder(shell, lineWidth: 3) }
            .frame(width: 46, height: 46).scaleEffect(touch.isDown ? 0.76 : 1)
            .position(at ?? last).onChange(of: at) { if let at { last = at } }
            .opacity(touch.isOn ? 1 : 0).animation(.easeInOut(duration: 0.25), value: touch.isOn)
    }
}

/// Where the things a finger could land on are, in a picture of a screen.
private struct Landings: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] { [:] }
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) { value.merge(nextValue()) { $1 } }
}
private struct Landing: ViewModifier {
    let name: String
    @Environment(\.isPicture) private var isPicture
    func body(content: Content) -> some View { content.anchorPreference(key: Landings.self, value: .bounds) { isPicture ? [name: $0] : [:] } }
}
extension EnvironmentValues {
    /// The board is only a picture of itself on the small phone.
    @Entry var isPicture = false
}
extension View {
    /// Lets the finger on "How it works" find this by name. Does nothing on a real board.
    func landing(_ name: String) -> some View { modifier(Landing(name: name)) }
}
