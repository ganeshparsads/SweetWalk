import SweetWalkCore
import SweetWalkDesign
import SwiftUI

// How somebody gets around in the app, whatever board is up: the bar at the foot, and the finger that goes back.

/// The four parts of the app, a tap each, at the foot of the board. It's quiet: it has the board's own two colors, with one line over it, and only the picture of the part you're in is printed the other way round.
/// It stays where it is while boards change behind it, so a finger finds it without looking. Where somebody is asked something, during a walk and on the first screens it isn't there.
struct Tabs: View {
    enum Tab: CaseIterable {
        case home, friends, profile, settings
        var name: String { switch self { case .home: say("Home"); case .friends: say("Friends"); case .profile: say("Profile"); case .settings: say("Settings") } }
        var icon: String { switch self { case .home: "house.fill"; case .friends: "person.2.fill"; case .profile: "person.fill"; case .settings: "slider.horizontal.3" } }
        /// The first page says which part of the app this is, however deep you've gone since.
        init(under page: RootView.Page?) {
            switch page {
            case .friends?, .people?, .friend?, .letGo?, .addFriend?, .me?, .signIn(.friends)?: self = .friends
            case .you?, .editMe?, .calendar?, .walks?, .goals?, .places?, .place?, .wishes?, .wish?, .labels?, .label?, .newLabels?: self = .profile
            case .settings?, .account?, .limits?, .privacy?, .receipt?, .errands?, .joys?, .insteadOf?, .never?, .helper?, .budget?, .practice?, .advance?, .gets?, .picks?, .walked?, .healthHelp?: self = .settings
            default: self = .home
            }
        }
    }
    static let height: CGFloat = 64
    /// What it takes from the board. Below it there's only the line a phone without a button has at the bottom, and the bar's color goes on under that.
    static func room(above line: CGFloat) -> CGFloat { height }
    /// How thick the line over it is.
    private static let rim: CGFloat = 2

    let here: Tab
    let go: @MainActor (Tab) -> Void
    @Environment(\.hasFriends) private var hasFriends
    @Environment(\.paint) private var board

    var body: some View {
        // In a copy that has nobody to keep friends there are three.
        HStack(spacing: 2) { ForEach(Tab.allCases.filter { $0 != .friends || hasFriends }, id: \.self) { tab in
            Button { go(tab) } label: { VStack(spacing: 2) { picture(tab, isHere: tab == here); Text(tab.name).fontWeight(tab == here ? .black : .bold) } }
                .buttonStyle(TabButton(isHere: tab == here))
                .modifier(ShowsLarge(name: tab.name, icon: tab.icon))
        } }
        .padding(.horizontal, 12).frame(maxWidth: 520).frame(maxWidth: .infinity).frame(height: Self.height)
        .foregroundStyle(board.paintColor)
        // The board scrolls away under it, so it has a ground of its own, all the way down.
        .background { board.groundColor.ignoresSafeArea(edges: .bottom) }
        .overlay(alignment: .top) { board.paintColor.frame(height: Self.rim) }
    }
    private func picture(_ tab: Tab, isHere: Bool) -> some View {
        Image(systemName: tab.icon).font(.system(size: 19, weight: .bold)).accessibilityHidden(true)
            .foregroundStyle(isHere ? board.groundColor : board.paintColor)
            .frame(width: 58, height: 32).background(isHere ? board.paintColor : .clear, in: .capsule)
    }
}
private struct TabButton: ButtonStyle {
    let isHere: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.footnote, design: .rounded, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
            // A quarter of the board is all a word has here, so it grows a little and then shows large at a long press, like the buttons of iOS's own bars.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(.horizontal, 2).frame(maxWidth: .infinity, minHeight: 56, maxHeight: 56)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .accessibilityAddTraits(isHere ? .isSelected : [])
    }
}

/// A board that's in the middle of something, or that asks something, takes the whole screen. Most of them `RootView` knows. Practice has to say so itself.
struct AloneKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// A finger that comes in from the left edge does what the chevron does. Every board gets it in the one place that puts up the chevron, and both read the same `goBack`, so neither is ever there without the other.
/// It only listens to a finger that lands in the margin, where nothing of ours lies. A card that's pushed aside is touched further in and never hears of this one, and a page that's scrolled goes up and down.
struct EdgeDrag: UIGestureRecognizerRepresentable {
    /// How far in it may begin. The margin is 24 on the narrowest board, and that's where the first card starts.
    static let edge: CGFloat = 22
    let go: (@MainActor () -> Void)?

    final class Rules: NSObject, UIGestureRecognizerDelegate {
        var go: (@MainActor () -> Void)?
        /// A long pull counts, and so does a short quick one. Whoever changes their mind and lets go near the edge stays where they are.
        func pulled(_ way: CGPoint, speed: CGPoint) { if way.x > abs(way.y), speed.x > -100, way.x > 80 || way.x > 24 && speed.x > 400 { go?() } }
        func gestureRecognizer(_ ours: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool { touch.location(in: nil).x < EdgeDrag.edge }
        func gestureRecognizerShouldBegin(_ ours: UIGestureRecognizer) -> Bool { (ours as? UIPanGestureRecognizer).map { let way = $0.velocity(in: nil); return way.x > abs(way.y) } ?? false }
        /// The page waits until this one knows that it's not meant, which takes a finger that goes up or down no time at all.
        func gestureRecognizer(_ ours: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool { other is UIPanGestureRecognizer }
    }
    /// So a test can tell it from iOS's own.
    final class Pull: UIPanGestureRecognizer {}
    func makeCoordinator(converter: CoordinateSpaceConverter) -> Rules { Rules() }
    func makeUIGestureRecognizer(context: Context) -> Pull { let it = Pull(); it.maximumNumberOfTouches = 1; it.delegate = context.coordinator; hand(it, context); return it }
    func updateUIGestureRecognizer(_ it: Pull, context: Context) { hand(it, context) }
    private func hand(_ it: Pull, _ context: Context) { it.isEnabled = go != nil; context.coordinator.go = go }
    func handleUIGestureRecognizerAction(_ it: Pull, context: Context) { if it.state == .ended { context.coordinator.pulled(it.translation(in: nil), speed: it.velocity(in: nil)) } }
}
