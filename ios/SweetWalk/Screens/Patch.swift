import SweetWalkCore
import SweetWalkDesign
import MapKit
import SwiftUI

/// Everywhere they've been, on the streets they took to get there.
struct PlacesPage: View {
    let model: StallModel
    @Environment(\.goHome) private var goHome
    @Environment(\.pages) private var pages

    var body: some View {
        let places = model.places
        LongBoard(spacing: 18) {
            PageTitle(say("MY PLACES"))
            if places.isEmpty {
                RingMap(model: model)
                Text(say("Your walks get painted here.")).sentence()
                Button(say("Find my first walk")) { goHome?() }.buttonStyle(PaintedButton())
            } else {
                PlacesMap(model: model, says: say("A map of the streets you've been down. The same places are listed below."), height: 320, wide: 420, margin: 40, foot: 50, open: open)
                RowBox { ForEach(places) { place in
                    SmallCard(minutes: place.visits[0].minutes, paint: place.purpose.paint, name: place.name, detail: model.words.met(place)) { open(place) }
                        // The rays say it to everybody else.
                        .accessibilityValue(say("\(place.visits[0].minutes) minutes"))
                } }
            }
            ClosedPlaces(model: model)
        }
        .environment(\.paint, .page)
        .task { await model.findMe() }
    }
    private func open(_ place: Place) { pages.wrappedValue.append(.place(place.id)) }
}

/// What has closed for good, and who says so. Whoever knows better about one of them says that here.
private struct ClosedPlaces: View {
    let model: StallModel
    var body: some View {
        let closed = model.stall.closed.prefix(20)
        if !closed.isEmpty {
            Part(title: say("Closed for good"), text: say("None of these comes up any more. Tap the arrow if one is open after all.")) {
                VStack(spacing: 0) { ForEach(closed) { one in
                    let who = model.words.whoClosed(one)
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(one.name).font(.system(.body, design: .rounded, weight: .semibold))
                            Text(who).font(.system(.footnote, design: .rounded, weight: .medium))
                        }
                        .fixedSize(horizontal: false, vertical: true).readsAsOne([one.name, who])
                        Spacer(minLength: 0)
                        Button { withAnimation(.quick) { model.isClosed(one.id, false) } } label: { Image(systemName: "arrow.uturn.backward").font(.title3).frame(width: 48, height: 48).contentShape(.rect) }
                            .buttonStyle(.plain).accessibilityLabel(say("\(one.name) is open after all"))
                    }
                    .padding(.vertical, 2)
                } }
            }
        }
        // They're named wherever their list is used, and that's here even while nothing has closed.
        ListCredit()
    }
}

/// Every way they've gone is painted, in the colors of what it was for.
private struct PlacesMap: View {
    let model: StallModel, says: String, height: CGFloat
    var wide: CGFloat?
    let margin, foot: Double
    /// What a tap on a place does, on a map that can be moved. Without it the map stands still, and its places are smaller.
    var open: ((Place) -> Void)?
    /// What a tap anywhere does, on one that stands still.
    var tap: (() -> Void)?
    @Environment(\.paint) private var board

    var body: some View {
        let places = model.places
        if places.contains(where: { $0.at != nil }) {
            AppleMap(says: says, height: height, wide: wide, moves: open != nil, tap: tap) { Camera(everywhere: places, width: $0.width, height: $0.height, margin: margin, foot: foot) } told: { model.unfold(around: nil) } marks: { _ in
                ForEach(model.stall.crate) { s in if let trail = s.trail { MapPolyline(trail.dots).stroke(s.purpose.paint.ink(on: board), style: StrokeStyle(lineWidth: 5.5, lineCap: .round, lineJoin: .round)).mapOverlayLevel(level: .aboveLabels) } }
                ForEach(places) { place in if let at = place.at { Annotation("", coordinate: at.onEarth) { pin(place) } } }
            }
        }
    }
    /// VoiceOver goes past the pins to the list below. Whatever else gets to one, such as a switch or somebody's voice, hears which place it is.
    @ViewBuilder private func pin(_ place: Place) -> some View {
        let pin = Pin(minutes: place.visits[0].minutes, paint: place.purpose.tile)
        if let open { Button { open(place) } label: { pin.padding(6).contentShape(.circle) }.buttonStyle(.plain).accessibilityLabel(place.name) } else { pin.scaleEffect(0.8) }
    }
}

// MARK: - One place

struct PlacePage: View {
    let id: String
    let model: StallModel
    @State private var forgetting = false
    @Environment(\.pages) private var pages

    var body: some View {
        LongBoard(spacing: 14) { if let place = model.place(id) { about(place) } }.environment(\.paint, .page).modifier(PicksMaps(model: model))
    }
    @ViewBuilder private func about(_ place: Place) -> some View {
        PageTitle(breaking: place.name)
        Text(model.words.known(place, place.name)).sentence()
        let spot = place.at.map { Spot(name: place.name, latitude: $0.latitude, longitude: $0.longitude, minutes: 1) }
        if let spot, let trail = place.trail { WayThere(model: model, trail: trail, to: spot.at, name: place.name, minutes: place.visits.first { $0.trail != nil }?.minutes ?? 10, paint: place.purpose.paint, height: 280) { model.show(spot) } }
        VStack(spacing: 10) {
            if let spot { Button(say("Show the way")) { model.showTheWay(spot) } }
            if !model.stall.wants.contains(where: { $0.words == place.name }) { Button(say("Put it on my list")) { withAnimation(.quick) { model.wantAgain(place) } } }
        }
        .buttonStyle(OutlinedButton())
        Part(title: say("What you went for")) { VStack(alignment: .leading, spacing: 14) { ForEach(place.visits.prefix(20)) { visit($0) } } }
        if !place.spotted.isEmpty || !place.own.isEmpty {
            Part(title: say("What you found")) { VStack(alignment: .leading, spacing: 10) {
                ForEach(place.spotted) { SaidLine(text: model.words.found($0), source: model.words.source($0, now: model.now), read: model.reading(Origin($0, site: place.site))) }
                ForEach(place.own, id: \.self) { SaidLine(text: $0.capitalizedFirst, source: say("Your own find")) }
                if place.spotted.contains(where: { $0.source == .map }) { MapCredit() }
            } }
        }
        Open(title: say("Had enough of it?"), text: forgetting ? say("This takes it off your map and out of your streak, with everything that says you were there.") : nil) {
            RowBox {
            Toggle(isOn: Binding { model.stall.avoided.contains(place.id) } set: { model.avoid(place, $0) }) { Text(say("Never send me here again")) }.toggleStyle(PaintedSwitch())
            Toggle(isOn: Binding { model.stall.closed.contains { $0.id == place.id } } set: { model.isClosed(place.id, $0) }) { Text(say("It's closed for good")) }.toggleStyle(PaintedSwitch())
            }
            if forgetting { AreYouSure(yes: say("Forget it"), no: say("Keep it")) { if $0 { model.forget(place); _ = pages.wrappedValue.popLast() } else { forgetting = false } } }
            else { Button(say("Forget this place")) { forgetting = true }.buttonStyle(OutlinedButton()) }
        }
    }
    private func visit(_ s: Stall.Slice) -> some View {
        let day = model.words.date(s.when), way = s.spot?.way ?? .foot, what = s.with.map { $0 == s.words ? s.words.capitalizedFirst : say("\(s.words.capitalizedFirst) with \($0)") } ?? s.words.capitalizedFirst
        let how = "\(day), \(way == .bike ? say("\(s.minutes) min by bike") : way == .run ? say("\(s.minutes) min running") : say("\(s.minutes) min on foot"))\(s.shout.map { ". \($0.name)" } ?? "")"
        return HStack(spacing: 14) {
            DayTile("\(s.minutes)", minutes: s.minutes, paint: s.purpose.tile).frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 1) {
                Text(what).font(.system(.body, design: .rounded, weight: .bold))
                Text(how).font(.system(.footnote, design: .rounded, weight: .medium))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .readsAsOne([what, how])
        // The number has to fit its rays.
        .modifier(ShowsLarge(name: say("\(s.minutes) minutes")))
    }
}

/// The way somewhere, one mark for every minute.
struct WayThere: View {
    let model: StallModel
    /// Nil while somebody is still looking it up. Until it comes the map has where it starts and where it goes.
    let trail: Trail?
    var from: Dot?
    let to: Dot
    let name: String
    let minutes: Int
    let paint: Paint
    let height: CGFloat
    /// Opens the place in their maps app.
    let open: () -> Void
    @Environment(\.paint) private var board

    var body: some View {
        let ink = paint.ink(on: board), dots = trail?.dots ?? [from].compactMap(\.self)
        // Apple's logo takes the lowest 47 points, and a pin reaches 23 below where it points. On a phone's lower map one lay on the logo.
        AppleMap(says: say("A map of the way there."), height: height, tap: open, leads: say("Opens it in your maps app")) { Camera(fitting: dots + [to], width: $0.width, height: $0.height, margin: 28, foot: 72) } told: { model.unfold(around: name) } marks: { camera in
            let gap = 4 * camera.meters, marks = trail?.minutes(minutes, gap: gap, give: gap) ?? []
            ForEach(marks.indices, id: \.self) { MapPolyline(marks[$0]).stroke(ink, style: StrokeStyle(lineWidth: 10, lineCap: .butt, lineJoin: .round)).mapOverlayLevel(level: .aboveLabels) }
            if let start = dots.first { Annotation("", coordinate: start.onEarth) { Circle().strokeBorder(ink, lineWidth: 4).background(board.groundColor, in: .circle).frame(width: 18, height: 18) } }
            Annotation("", coordinate: to.onEarth) { Pin(minutes: minutes, paint: paint) }
        }
        // Somewhere else is another map, and the receipt hears of that one too.
        .id(to)
    }
}

/// A place on a map: the rays of the way there, in the colors of what it's for.
struct Pin: View {
    let minutes: Int, paint: Paint
    @Environment(\.paint) private var board
    var body: some View {
        let own = paint.against(board)
        RingShape(minutes: minutes, inner: 0.5).padding(4).foregroundStyle(own.paintColor).background(own.groundColor, in: .circle).frame(width: 46, height: 46)
    }
}

/// What's still on their list, each with a ring for how far it is, and where they are now. The list under it has the same places.
struct WishesMap: View {
    let model: StallModel, open: (SavedPlace) -> Void
    @Environment(\.paint) private var board
    var body: some View {
        let all = model.stall.wishesToGo, here = model.whereIAm
        // One that's a day's trip away would leave no street to be seen, so it's only in the list then.
        let near = here.map { here in all.filter { here.meters(to: $0.at) < 12_000 } } ?? all
        if !near.isEmpty {
            AppleMap(says: say("A map of the places on your list. The same places are listed below."), height: 280, wide: 380, moves: true) { Camera(fitting: near.map(\.at) + [here].compactMap(\.self), width: $0.width, height: $0.height, margin: 40, foot: 50) } told: { model.unfold(around: nil) } marks: { _ in
                if let here { Annotation("", coordinate: here.onEarth) { Circle().fill(board.paintColor).frame(width: 18, height: 18).overlay { Circle().strokeBorder(board.groundColor, lineWidth: 4) }.accessibilityHidden(true) } }
                ForEach(near) { place in Annotation("", coordinate: place.at.onEarth) {
                    Button { open(place) } label: { Pin(minutes: here.map { Stall.minutes(to: place, from: $0) } ?? 15, paint: place.paint).padding(6).contentShape(.circle) }.buttonStyle(.plain).accessibilityLabel(place.name)
                } }
            }
        }
    }
}

/// Before the first walk: where they are, and a mark for every minute of the longest walk they've said yes to, as far out as that goes.
struct RingMap: View {
    let model: StallModel
    @Environment(\.paint) private var board
    var body: some View {
        if let here = model.whereIAm {
            let far = Reach.meters(in: model.stall.rules.longestWalk), up = far / 111_320, across = up / max(0.1, cos(here.latitude * .pi / 180))
            AppleMap(says: say("A map of the streets around you, with a ring as far out as your longest walk"), height: 296) { Camera(fitting: [Dot(here.latitude + up, here.longitude), Dot(here.latitude - up, here.longitude), Dot(here.latitude, here.longitude + across), Dot(here.latitude, here.longitude - across)], width: $0.width, height: $0.height, margin: 12, foot: 12) } told: { model.unfold(around: nil) } marks: { camera in
                Annotation("", coordinate: here.onEarth) {
                    let size = 2 * far / camera.meters
                    ZStack {
                        Circle().fill(board.paintColor.opacity(0.13))
                        RingShape(minutes: model.stall.rules.longestWalk, inner: 0.86).foregroundStyle(board.paintColor.opacity(0.6))
                        Circle().fill(board.paintColor).frame(width: 26, height: 26).overlay { Circle().strokeBorder(board.groundColor, lineWidth: 5) }
                    }
                    .frame(width: size, height: size).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
        }
    }
}

// MARK: - Apple's map

/// How far Apple's logo and its link stay clear of the card's edge, so its round corners don't cut them.
private let edge: CGFloat = 8

/// Every map in the app is this one: Apple's own, quiet, with the board's color over its streets and our marks over its names. Wherever a place or a way came from Apple, Apple wants it shown on nothing else.
/// Its logo and the link to its terms are whole, and nothing of ours lies on them.
private struct AppleMap<Marks: MapContent>: View {
    /// What it's a map of, for whoever listens. Everything on it is said beside it too.
    let says: String
    let height: CGFloat
    /// On a wide page. Low and wide, it would take half a town to reach both sides.
    var wide: CGFloat?
    /// Whether a finger can move it. Two taps show everything again.
    var moves = false
    /// What one tap does, on a map that stands still, and how that's said to whoever can't see that it leads anywhere. Without a hint there's a button beside it that does the same.
    var tap: (() -> Void)?
    var leads: String?
    /// Where it looks, in the room that's left.
    let camera: (CGSize) -> Camera?
    /// Puts it on the receipt.
    let told: () -> Void
    @MapContentBuilder let marks: (Camera) -> Marks
    @State private var isUp = false
    /// Where somebody moved it. Nil shows everything.
    @State private var moved: MapCameraPosition?
    @State private var size = CGSize.zero
    @Environment(\.paint) private var board
    @Environment(\.margin) private var margin
    @Environment(\.calm) private var calm
    @Environment(\.isBehind) private var isBehind

    var body: some View {
        let card = RoundedRectangle(cornerRadius: Corner.tile, style: .continuous)
        ZStack {
            card.fill(board.groundColor).contentShape(.accessibility, OurPart()).accessibilityElement().accessibilityLabel(says).accessibilitySortPriority(1).modifier(Leads(hint: leads, tap: tap))
            if isUp, let camera = camera(CGSize(width: size.width - edge * 2, height: size.height - edge * 2)) { map(camera).transition(.opacity) }
        }
        // One step later. Told of a new size in the same breath, the map still works with the old one, and ends up too near or too far.
        .onGeometryChange(for: CGSize.self) { $0.size } action: { now in Task { size = now } }
        .frame(maxWidth: .infinity).frame(height: margin > 24 ? wide ?? height : height)
        .clipShape(card).overlay { card.strokeBorder(board.paintColor, lineWidth: 2).allowsHitTesting(false) }
        .accessibilityElement(children: .contain)
        // Streets take a moment to come, so it's made while the front of the board is still up, and they're there once somebody turns it. Apple hears which part of town is on it, and the receipt has that first.
        // Making one takes longer than a picture may, so it waits until the board hangs still.
        .task {
            guard !isUp, (try? await Task.sleep(for: .seconds(Animation.boarded))) != nil else { return }
            told(); withAnimation(.quick) { isUp = true }
        }
    }

    private func map(_ camera: Camera) -> some View {
        let world = MKMapSize.world, all = MapCameraPosition.rect(MKMapRect(x: camera.corner.x * world.width, y: camera.corner.y * world.height, width: camera.width * camera.scale * world.width, height: camera.height * camera.scale * world.height))
        // No farther out than a town and what's around it.
        // Nothing of ours covers the ground while the streets are on their way. It did once, in the board's color, and on a real phone it stayed: names on pink, and not one street.
        return MapKit.Map(position: Binding { moved ?? all } set: { moved = $0.positionedByUser ? $0 : nil }, bounds: moves ? MapCameraBounds(maximumDistance: 100_000) : nil, interactionModes: moves ? [.pan, .zoom] : []) {
            marks(camera)
        }
        .mapStyle(.standard(elevation: .flat, emphasis: .automatic, pointsOfInterest: .excludingAll)).mapControls {}
        .safeAreaPadding(edge)
        // Apple has one for the day and one for the night. The names are made to be read on one of them.
        .environment(\.colorScheme, Paint.isLight(board.ground) ? .light : .dark)
        .accessibilityHidden(true).background(alignment: .bottomLeading) { Neighbor(isBehind: isBehind).frame(width: OurPart.wide, height: OurPart.high) }
        .gesture(Taps(times: moves ? 2 : 1, act: isBehind ? nil : moves ? { withAnimation(calm ? nil : .quick) { moved = nil } } : tap))
    }
}
/// A map that one tap leads on from is a button to whoever listens.
private struct Leads: ViewModifier {
    let hint: String?, tap: (() -> Void)?
    func body(content: Content) -> some View { if let hint, let tap { content.accessibilityAddTraits(.isButton).accessibilityHint(hint).accessibilityAction { tap() } } else { content } }
}
/// What VoiceOver takes for the card: all of it but the corner with Apple's link. A finger that listens would hear what it's a map of there too, and take that for all there is.
private struct OurPart: Shape {
    /// Apple's corner.
    static let wide: CGFloat = 116, high: CGFloat = 34
    func path(in all: CGRect) -> Path {
        let x = all.minX + Self.wide, y = all.maxY - Self.high
        return Path { it in it.addLines([all.origin, CGPoint(x: all.maxX, y: all.minY), CGPoint(x: all.maxX, y: all.maxY), CGPoint(x: x, y: all.maxY), CGPoint(x: x, y: y), CGPoint(x: all.minX, y: y)]); it.closeSubpath() }
    }
}
private extension Dot { var onEarth: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) } }
private extension MapPolyline { init(_ dots: [Dot]) { self.init(coordinates: dots.map(\.onEarth)) } }

/// Lives in Apple's corner of the map, and does for it what SwiftUI can't: it says there what Apple's link says.
/// A map hands out its pins, and all it knows about where it looks, from the map itself, whatever is hidden in it. An iPhone read out "camera, altitude, 1148". So VoiceOver doesn't get the map at all, and only its link has to stay within reach.
private struct Neighbor: UIViewRepresentable {
    /// On a side that's kept ready neither the map nor its link is there for anybody.
    let isBehind: Bool
    final class Stand: UIView {
        var isBehind = false { didSet { keepToItself() } }
        private weak var map: MKMapView?
        /// What Apple keeps on a map besides the map: its logo, and the link.
        private var link: UIView? { map?.subviews.first { $0.frame != map?.bounds && $0.accessibilityTraits.contains(.link) } }
        private var reached: UIView? { isBehind ? nil : link }
        /// What a map offers a tool that asks for everything on it. It's never heard, and an empty list could be taken for none.
        private lazy var nothing = UIAccessibilityElement(accessibilityContainer: self)
        /// The map comes up a moment after this does.
        override func layoutSubviews() { super.layoutSubviews(); Task { [weak self] in self?.meet() } }
        private func meet() {
            func find(_ view: UIView) -> MKMapView? { view as? MKMapView ?? view.subviews.lazy.compactMap(find).first }
            var up = superview; while map == nil, let it = up { map = find(it); up = it.superview }
            if map != nil { keepToItself() }
        }
        /// Being hidden keeps VoiceOver out. The pins, the names of the streets and "camera, altitude" were still found by anything that asks for them one by one, so what the map has to offer is nothing.
        private func keepToItself() { map?.accessibilityElementsHidden = true; map?.automationElements = [nothing]; map?.isUserInteractionEnabled = !isBehind }
        override var isAccessibilityElement: Bool { get { reached != nil } set {} }
        override var accessibilityLabel: String? { get { reached?.accessibilityLabel } set {} }
        override var accessibilityTraits: UIAccessibilityTraits { get { .link } set {} }
        override var accessibilityFrame: CGRect { get { reached.map { UIAccessibility.convertToScreenCoordinates($0.bounds, in: $0) } ?? .zero } set {} }
        /// Nothing happens in here, so iOS touches the middle of the link instead. That's Apple's, and the map hears it.
        override func accessibilityActivate() -> Bool { false }
    }
    func makeUIView(context: Context) -> Stand { let it = Stand(); it.isUserInteractionEnabled = false; return it }
    func updateUIView(_ it: Stand, context: Context) { it.isBehind = isBehind }
}

/// Our taps on Apple's map: one on a small map, and two on one that moves, where Apple would zoom in. A finger on its logo or its link is Apple's.
struct Taps: UIGestureRecognizerRepresentable {
    let times: Int, act: (() -> Void)?
    final class Ours: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ ours: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var view = touch.view; while let it = view, !(it is MKMapView) { view = it.superview }
            guard let map = view as? MKMapView else { return true }
            return !map.subviews.contains { !$0.isHidden && $0.alpha > 0 && $0.frame != map.bounds && $0.frame.insetBy(dx: -edge, dy: -edge).contains(touch.location(in: map)) }
        }
        func gestureRecognizer(_ ours: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool { (other as? UITapGestureRecognizer)?.numberOfTapsRequired == 2 }
    }
    func makeCoordinator(converter: CoordinateSpaceConverter) -> Ours { Ours() }
    func makeUIGestureRecognizer(context: Context) -> UITapGestureRecognizer { let it = UITapGestureRecognizer(); it.numberOfTapsRequired = times; it.isEnabled = act != nil; it.delegate = context.coordinator; return it }
    func updateUIGestureRecognizer(_ it: UITapGestureRecognizer, context: Context) { it.isEnabled = act != nil }
    func handleUIGestureRecognizerAction(_ it: UITapGestureRecognizer, context: Context) { act?() }
}
