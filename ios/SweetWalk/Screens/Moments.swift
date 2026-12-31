import SweetWalkCore
import SweetWalkDesign
import SwiftUI

extension EnvironmentValues {
    /// Where a moment stands still to have its picture taken, from 0 to 1. Nil when it moves by itself, as it always does outside a staged board.
    @Entry var at: Double? = nil
    /// The footsteps and the logo are over the board, so what it does by itself waits until somebody can see it. See `Opening`.
    @Entry var isOpening = false
}

extension Animation {
    /// The board turning over under "I'll go", before the rays light up.
    static let going = Animation.timingCurve(0.32, 0.72, 0, 1, duration: Moment.going.lasts * Moment.turning)
    /// The rays lighting up, one after another, all in the same time.
    static let lighting = Animation.linear(duration: Moment.going.lasts * (1 - Moment.turning)).delay(Moment.going.lasts * Moment.turning)
}

extension Moment {
    /// How far something that eases out has got, for a frame that stands still.
    static func eased(_ share: Double) -> Double { UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.32, y: 0.72), endControlPoint: UnitPoint(x: 0, y: 1)).value(at: share) }
    /// In the hand. Reduce Motion is about the eyes, so these stay.
    var feel: SensoryFeedback {
        switch tap {
        case .tick: .selection
        case .soft: .impact(flexibility: .soft)
        case .firm: .impact(weight: .medium)
        case .strongest: .impact(weight: .heavy, intensity: 1)
        }
    }
}

extension View {
    /// The moment's own tap in the hand, whenever this turns into something that is one.
    func feels<Trigger: Equatable>(_ moment: Moment, on trigger: Trigger, when isOne: @escaping (Trigger, Trigger) -> Bool = { _, _ in true }) -> some View {
        sensoryFeedback(moment.feel, trigger: trigger, condition: isOne)
    }
    /// For a button that can turn into another one by itself, as "Invite a friend" does when the shop turns out to take orders.
    /// It takes no taps for the first half second, because the finger was on its way to the one before.
    func steady<Meaning: Equatable>(_ meaning: Meaning) -> some View { modifier(Steady(meaning: meaning)) }
}
private struct Steady<Meaning: Equatable>: ViewModifier {
    let meaning: Meaning
    @State private var known: Meaning?
    func body(content: Content) -> some View {
        content.disabled(known.map { $0 != meaning } ?? false)
            .task(id: meaning) {
                if known != nil, (try? await Task.sleep(for: .seconds(Moment.steady))) == nil { return }
                known = meaning
            }
    }
}

/// Letters with rays out from behind them, to the edges of the screen.
struct Shouted<Letters: View>: View {
    let rays: Int
    /// How tall the letters come out.
    let tall: CGFloat
    var grown = 1.0
    /// Where they set off by themselves: how long the board has been up.
    var since = Burst.settled
    let size: CGSize
    @ViewBuilder let letters: Letters
    @Environment(\.margin) private var margin
    var body: some View {
        ZStack {
            ShoutShape(rays: rays, word: tall, grown: grown, since: since).frame(width: size.width + margin * 2, height: size.height + 60)
            letters.frame(width: size.width, height: tall)
        }
        .frame(width: size.width, height: size.height)
    }
}

/// Words that paint themselves, a line at a time, whenever they change.
struct Painted: View {
    let lines: [String]
    let spoken: String
    var body: some View {
        ZStack { Strokes(lines: lines).id(lines).transition(.asymmetric(insertion: .identity, removal: .opacity.animation(.linear(duration: 0.01)))) }
            .accessibilityElement().accessibilityLabel(spoken).accessibilityAddTraits(.isHeader)
    }
}
private struct Strokes: View {
    let lines: [String]
    @Environment(\.calm) private var calm
    @Environment(\.at) private var at
    @State private var share = 0.0
    var body: some View {
        GeometryReader { space in
            let plan = Board.plan(lines, width: space.size.width, height: space.size.height, priced: false)
            SignShape(plan).mask { if calm { Rectangle().opacity(share) } else { StrokesShape(plan, share: at ?? share) } }
        }
        .onAppear { withAnimation(calm ? .easeInOut(duration: 0.25) : .easeOut(duration: Moment.picked.lasts)) { share = 1 } }
    }
}

/// Plays one of the three big moments once, and says when it's over. What's drawn gets how far it is, from 0 to 1. See `Cheer`.
struct Plays<Content: View>: View {
    let done: @MainActor () -> Void
    @ViewBuilder let content: (Double) -> Content
    @State private var began: Date?
    var body: some View {
        TimelineView(.animation) { time in content(began.map { min(1, max(0, time.date.timeIntervalSince($0) / Cheer.lasts)) } ?? 0) }
            .onAppear { began = .now }
            .task { if (try? await Task.sleep(for: .seconds(Cheer.lasts))) != nil { done() } }
    }
}

/// Where the painted word and today stand on the board after a walk, for its color to come from the one and go to the other.
enum Landmark: Hashable { case word, today }
struct Landmarks: PreferenceKey {
    static var defaultValue: [Landmark: Anchor<CGRect>] { [:] }
    static func reduce(value: inout [Landmark: Anchor<CGRect>], nextValue: () -> [Landmark: Anchor<CGRect>]) { value.merge(nextValue()) { $1 } }
}
extension View {
    func marks(_ landmark: Landmark, when isIt: Bool = true) -> some View { anchorPreference(key: Landmarks.self, value: .bounds) { isIt ? [landmark: $0] : [:] } }
}

/// After every walk: its color fills the screen behind the word, and then shrinks into today in the week.
struct Spills: View {
    let share: Double, purpose: Purpose, word: Board.Plan
    /// Where the word is, and today. Without today in sight the color only fades.
    let from: CGRect, to: CGRect?
    var body: some View {
        GeometryReader { space in
            let all = CGRect(origin: .zero, size: space.size), far = hypot(all.width, all.height), shrunk = Cheer.shrunk(share), own = purpose.paint
            // On pastel yellow, rays of a lighter yellow couldn't be seen.
            let rays = purpose == .walk ? Paint.block.groundColor.opacity(0.55) : Paint.afterAWalk.groundColor.opacity(0.45)
            ZStack(alignment: .topLeading) {
                own.groundColor
                AroundShape(clear: CGSize(width: from.width * 1.06, height: from.height * 1.7), reach: far, grown: Cheer.grown(share)).fill(rays).frame(width: 1, height: 1).position(x: from.midX, y: from.midY).opacity(1 - shrunk)
                SignShape(word).fill(own.paintColor).frame(width: from.width, height: from.height).offset(x: from.minX, y: from.minY).opacity(1 - min(1, shrunk * 2))
            }
            .clipShape(Spill(all: all, from: CGPoint(x: from.midX, y: from.midY), filled: Cheer.filled(share) * far, to: to, shrunk: shrunk))
            .opacity(to == nil ? 1 - shrunk : 1)
        }
        .accessibilityHidden(true)
    }
    /// A circle that grows until it's past every corner, and then the whole screen on its way to one small day.
    private struct Spill: Shape {
        let all: CGRect, from: CGPoint, filled: CGFloat, to: CGRect?, shrunk: Double
        func path(in rect: CGRect) -> Path {
            guard shrunk > 0, let to else { return Path(ellipseIn: CGRect(x: from.x - filled, y: from.y - filled, width: filled * 2, height: filled * 2)) }
            let now = CGRect(x: lerp(all.minX, to.minX, shrunk), y: lerp(all.minY, to.minY, shrunk), width: lerp(all.width, to.width, shrunk), height: lerp(all.height, to.height, shrunk))
            return Path(roundedRect: now, cornerRadius: lerp(44, to.width * 0.24, shrunk), style: .continuous)
        }
    }
}

/// Rays from behind a label to every edge of the screen. A new one has all five colors behind it, because a label's color means nothing, and then they turn soft plum. That's how they stay.
struct LabelRays: View {
    /// How large the label is.
    let label: CGFloat
    var share = 1.0
    /// How far below its middle they may reach. See `AroundShape`.
    var floor: CGFloat?
    var body: some View {
        let settled = Cheer.settled(share), clear = CGSize(width: label * 0.9, height: label * 0.9), grown = Cheer.grown(share)
        ZStack {
            AroundShape(clear: clear, reach: Self.reach, grown: grown, floor: floor).fill(Paint.box.groundColor).opacity(settled)
            if settled < 1 {
                ForEach(Array(Purpose.allCases.enumerated()), id: \.offset) { n, purpose in AroundShape(clear: clear, reach: Self.reach, turn: n, of: Purpose.allCases.count, grown: grown, floor: floor).fill(purpose.paint.groundColor) }.opacity(1 - settled)
            }
        }
        .frame(width: 1, height: 1).allowsHitTesting(false).accessibilityHidden(true)
    }
    /// Past the corners of the largest iPad.
    private static let reach: CGFloat = 1500
}

/// Opening the app: a right foot, a left foot, and then the logo lands, which is a right foot too. The board is ready behind it, and a tap goes straight there.
struct Opening: View {
    let model: StallModel, done: @MainActor () -> Void
    @State private var began: Date?
    @Environment(\.scenePhase) private var scenePhase
    /// In seconds.
    private static let lasts = 2.5

    /// Nobody waits for it during a walk, or while the screen is read to them.
    static func isDue(_ model: StallModel) -> Bool {
        guard model.isCheerful, !UIAccessibility.isVoiceOverRunning, !UIAccessibility.isReduceMotionEnabled else { return false }
        return Footsteps.mayPlay(over: model.stall.phase)
    }
    var body: some View {
        TimelineView(.animation(paused: began == nil)) { time in picture(began.map { max(0, time.date.timeIntervalSince($0)) } ?? 0) }
            .contentShape(.rect).onTapGesture { model.hush(.opens); done() }
            .accessibilityHidden(true)
            // iOS can start the app before anybody has opened it.
            .task(id: scenePhase) {
                guard scenePhase == .active, began == nil else { return }
                began = .now; model.chime(.opens)
                _ = try? await Task.sleep(for: .seconds(Self.lasts)); done()
            }
    }
    private func picture(_ now: Double) -> some View {
        func part(_ from: Double, _ to: Double) -> Double { Cheer.part(now, from: from, to: to) }
        return GeometryReader { space in
            let size = space.size, high = min(size.height * 0.4, 400), step = min(size.width * 0.3, 160), lands = part(0.62, 0.9), shines = lerp(high * 0.7, hypot(size.width, size.height) * 1.4, part(0.72, 1.3))
            ZStack {
                Paint.page.groundColor
                // The logo's own rays, so they begin right at the edge of the foot. They grow from there to past every corner.
                ZStack {
                    LogoShape(.opening, .rays).fill(Paint.box.groundColor).mask { Circle().frame(width: shines, height: shines) }
                    LogoShape(.opening).fill(Paint.page.paintColor)
                }
                .frame(width: high * 1.2, height: high * 1.2).scaleEffect(0.75 + 0.25 * lands).opacity(lands)
                // They're gone by the time the logo is there.
                foot(step, isLeft: false).position(x: size.width * 0.7, y: size.height * 0.76).opacity(now < 0.05 ? 0 : 1 - part(0.5, 0.75))
                foot(step, isLeft: true).position(x: size.width * 0.3, y: size.height * 0.64).opacity(now < 0.35 ? 0 : 1 - part(0.6, 0.85))
            }
        }
        .ignoresSafeArea().opacity(1 - part(2.15, Self.lasts))
    }
    private func foot(_ size: CGFloat, isLeft: Bool) -> some View {
        LogoShape(.alone).fill(Paint.page.paintColor).frame(width: size, height: size).scaleEffect(x: isLeft ? -1 : 1)
    }
}
