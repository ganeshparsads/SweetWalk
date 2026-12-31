import SweetWalkCore
@testable import SweetWalkDesign
import MapKit
import SwiftUI
import Testing
import UIKit
import os
@testable import SweetWalk

/// The receipt and the map come in the same breath, so whoever looks a moment later finds both. This counts the maps while the receipt is being written.
@MainActor private final class FirstMap {
    private let hands: MacHands
    /// How many maps there were when the first one was written down.
    private(set) var maps: Int?
    init(_ hands: MacHands) { self.hands = hands }
    var told: [String] { hands.model?.stall.receipt.filter { $0.sent.contains("a map of the streets") }.map { "\($0.to): \($0.sent)" } ?? [] }
    func watch() { withObservationTracking { _ = told } onChange: { MainActor.assumeIsolated { self.written(with: self.hands.allMaps.count) } } }
    /// The receipt has it a moment after it says that it's changing, and other lines are none of this one's business.
    private func written(with there: Int) { Task { if told.isEmpty { watch() } else if maps == nil { maps = there } } }
}

/// Every journey, taken inside the app's own window in an iPhone simulator: on the usual size, on the smallest, and with the largest text. Things are found and pressed the way VoiceOver does it, so this also
/// shows that VoiceOver can. And whatever is pressed has to be somewhere a finger could press it.
/// Wherever a picture could be taken, the board is measured too: its margins, its heights and what it hides. See `measure`.
/// With TEST_RUNNER_SHOTS set to a folder, pictures of the phone are kept there: that's how docs/screens.sh makes them.
/// A size takes half an hour, so test/app.mjs shares its journeys out over several runs of the app. See `Journey.taken`.
@Suite(.serialized) @MainActor struct JourneyTests {
    @Test(arguments: Journey.taken) func onAPhone(_ journey: Journey) async throws { try await go(journey, .phone) }
    @Test(arguments: Journey.taken) func onTheSmallestPhone(_ journey: Journey) async throws { try await go(journey, .small) }
    /// The boards are laid out differently when text is set very large. Whether every word still fits is looked at in LegibleTests.
    @Test(arguments: Journey.taken) func laidOutForLargeText(_ journey: Journey) async throws { try await go(journey, .large) }

    /// Shared out, none of them is left behind and none is taken twice.
    @Test func everyJourneyIsInOnePart() {
        for all in 1...20 { let parts = (0..<all).map { Journey.part($0, of: all) }; #expect(parts.flatMap(\.self).sorted { $0.rawValue < $1.rawValue } == Journey.allCases.sorted { $0.rawValue < $1.rawValue } && !parts.contains(where: \.isEmpty), "in \(all) parts") }
    }

    /// A map fetches its streets as soon as it's up, and they take a moment. So it's made behind the suggestion once that hangs still, and the streets are there when somebody turns it round. The receipt has each before it's there: once for every place, however often somebody looks.
    @Test func theReceiptHasAMapBeforeItsUp() async throws {
        let hands = MacHands(.phone); defer { hands.close() }
        try await hands.open("lemons"); try await hands.see("What's there?"); let first = FirstMap(hands); #expect(first.told.isEmpty && hands.allMaps.isEmpty, "the board is still on its way"); let clock = ContinuousClock(), up = clock.now
        first.watch(); while first.maps == nil, clock.now - up < .seconds(6) { try await Task.sleep(for: .milliseconds(5)) }
        #expect(first.told == ["Apple Maps: Asked for a map of the streets around Corner Market"] && first.maps == 0, "the receipt has it first: \(first.told), and there were \(first.maps.map(String.init) ?? "no") maps"); #expect(clock.now - up < .seconds(3), "it took \(clock.now - up), and nobody had turned it round")
        try await hands.tap("What's there?"); try await hands.see("A map of the way there."); _ = try await hands.look(); #expect(hands.allMaps.count == 1); try await hands.tap("Back"); try await hands.tap("What's there?"); try await hands.see("Show the way"); _ = try await hands.look(); #expect(first.told.count == 1)
        // Among several it's only made for the one in front. Apple isn't told about the others before anybody looks at them.
        try await hands.open("two-fit"); try await hands.see("What's there?"); try await Task.sleep(for: .seconds(3)); #expect(hands.model?.stall.others.isEmpty == false && hands.allMaps.count == 1 && first.told.count == 1, "\(hands.allMaps.count) maps for one card, and \(first.told)")
        try await hands.open("start", "-page", "places"); try await hands.see("A map of the streets you've been down."); _ = try await hands.look(); #expect(first.told == ["Apple Maps: Asked for a map of the streets around your places, and wherever you move it"])
    }
    /// Apple's streets come over the net, and nothing here waits for them. What's ours is on the ground without them too: a mark for every minute, where it starts and where it goes.
    @Test func theWayIsThereWithoutTheStreets() async throws {
        let hands = MacHands(.phone); defer { hands.close() }
        for (want, extra) in [("pond", []), ("bread", [])] as [(String, [String])] {
            try await hands.open("start", with: ["-page", "place", "-want", want] + extra); try await hands.see("A map of the way there."); _ = try await hands.look(); let model = try #require(hands.model), map = try #require(hands.allMaps.first)
            let place = try #require(model.places.first { $0.usual.contains(want) }), minutes = place.visits[0].minutes
            #expect(map.overlays.count == minutes, "\(want): the way in minutes, and nothing else over the ground"); #expect(map.annotations.count == 2 && hands.isDrawn(map))
        }
        #expect(hands.faults.isEmpty, "\(hands.faults)")
    }

    /// The large letters used to change their size with every key. Now they wait until somebody pauses for half a second or leaves the field, and then change once (S06).
    @Test func largeLettersWaitForAPause() async throws {
        let hands = MacHands(.phone); defer { hands.close() }
        func tile() throws -> CGFloat { try #require(hands.things.first { $0.name == "Good food" && $0.traits.contains(.button) }).frame.height }
        func says(_ words: String) -> Bool { hands.things.contains { $0.name == words && $0.traits.contains(.header) } }
        try await hands.open("tiles", "-tile", "food"); try await hands.see("Good food"); try await Task.sleep(for: .seconds(1)); let had = try tile(); var seen: Set<Int> = []
        for letter in "ramen" { try await hands.press(String(letter), in: "Type your own"); seen.insert(Int(try tile().rounded())) }
        #expect(seen == [Int(had.rounded())], "the tile was \(had) tall, and while they typed \(seen)")
        try await Task.sleep(for: .seconds(1)); let after = try tile(); #expect(after > had + 10, "after a pause it has a line more: \(had) and \(after)")
        try await hands.open("start", "-page", "mood"); try await hands.see("Anything?"); for letter in "soup" { try await hands.press(String(letter), in: "What you're in the mood for"); #expect(says("Anything?") && !says("sou")) }
        try await hands.see("Find soup"); #expect(await hands.wait(for: { says("soup") })); #expect(!says("Anything?"))
    }
    /// A sentence was cut off at the start board, and nobody said so. Now the field says that it's too long, and nothing is looked for until it fits.
    @Test func whatIsTooLongIsSaidInTheField() async throws {
        let hands = MacHands(.phone), long = "somewhere quiet by the water with a bench and hot cocoa", field = "What you're in the mood for", note = "That's a bit long. A few words will do."; defer { hands.close() }
        func isShut(_ name: String) -> Bool { hands.things.contains { $0.name == name && $0.traits.contains(.notEnabled) } }
        for board in [["start"], ["start", "-page", "mood"]] {
            try await hands.open(board[0], with: Array(board.dropFirst())); try await hands.see(field); #expect(!hands.things.contains { $0.name == note })
            try await hands.press(long, in: field); try await hands.see(note)
            // On the start board the button is behind the panel, and it waits there too.
            if board.count == 1 { try await hands.tap("Close") }; #expect(isShut("Find a walk"), "\(board)")
        }
    }
    /// Whoever can't see a slider hears what it's called and what it's on, with its unit, and moves it a step by swiping up or down (S14, S15). A phone in Celsius has its own numbers on it.
    @Test func slidersAreHeardAndMovedWithoutLooking() async throws {
        let hands = MacHands(.phone); defer { hands.close() }
        func now(_ name: String) throws -> MacHands.Thing { try #require(hands.things.first { $0.name == name }, "no \(name)") }
        /// `whose` is what it says about a number they haven't touched yet. Once they have, it's theirs, and that goes.
        func moves(_ name: String, _ unit: String, whose: String = "") async throws {
            let was = try now(name); #expect(was.traits.contains(.adjustable) && was.traits.contains(.button) && was.value.contains(unit) && was.value.hasSuffix(whose), "\(name): \(was.value)")
            was.node.accessibilityIncrement(); try await Task.sleep(for: .milliseconds(200)); let more = try now(name).value; try now(name).node.accessibilityDecrement(); try await Task.sleep(for: .milliseconds(200)); let less = try now(name).value
            #expect(more != less && less + whose == was.value && more.contains(unit), "\(name) went from \(was.value) to \(more) and back to \(less)")
        }
        try await hands.open("start"); try await hands.see("Get me moving")
        // It starts at their longest walk, and that's where it ends.
        let most = try now("Minutes to get there"); most.node.accessibilityIncrement(); try await Task.sleep(for: .milliseconds(200)); #expect(try now("Minutes to get there").value == most.value); try now("Minutes to get there").node.accessibilityDecrement(); try await Task.sleep(for: .milliseconds(200)); try await moves("Minutes to get there", "minutes")
        // The earliest they'd leave tomorrow is heard as that. A step is a quarter of an hour, and the card says what comes of it.
        try await hands.open("start", "-page", "when"); try await hands.see("When?"); try await hands.tap("Tomorrow"); try await hands.see(Journey.tomorrow); let first = try now(Journey.slider); #expect(first.value == Journey.eight); try await moves(Journey.slider, Journey.eight.hasSuffix("M") ? String(Journey.eight.suffix(2)) : ":")
        first.node.accessibilityIncrement(); try await hands.see("Tomorrow. \(Journey.clock(8, 15, saysHalf: true)) at the earliest. Leave between \(Journey.clock(8, 15)) and ")
        try await hands.open("start", "-page", "limits"); try await hands.see("What weather")
        hands.model?.change { $0.comfort.coldest = 32; $0.comfort.hottest = 86; $0.longestWalk = 40 }; try await Task.sleep(for: .milliseconds(200))
        // An hour is said the way this device's clock has it: with the half of the day it's in, or counted up to 24.
        let isHalved = [.oneToTwelve, .zeroToEleven].contains(Locale.current.hourCycle)
        for (name, unit) in [("Most minutes to get there", "minutes"), ("From", isHalved ? "AM" : "08:"), ("Home by", isHalved ? "PM" : "20:"), ("Coldest", "32°"), ("Hottest", "86°")] { try await moves(name, String(unit.suffix(unit.hasSuffix("°") ? 1 : unit.count))); if unit.hasSuffix("°") { #expect(try now(name).value == unit) } }
        hands.model?.degrees = .celsius; try await Task.sleep(for: .milliseconds(300)); #expect(try now("Coldest").value == "0°" && now("Hottest").value == "30°"); try await moves("Coldest", "°"); #expect(hands.model?.stall.rules.comfort.coldest == 32)
    }
    /// Whoever listens hears that it's practice before anything else, on every board of it.
    @Test func practiceIsSaidFirst() async throws {
        let hands = MacHands(.phone); defer { hands.close() }
        for name in Staged.practices {
            try await hands.open("start", "-practice", name); try await hands.see("Practice"); let all = try await hands.places()
            #expect(all.first?.name == "Practice" && all.first?.isButton == false, "\(name): \(all.map(\.name).joined(separator: " | "))")
        }
    }

    /// A page with more on it than there's room for over the keyboard goes where a finger takes it, to its end and back, and stays there until somebody types again (S05).
    /// It used to go back to the field by itself: a moment after the last letter, and each time the keyboard got a row more.
    @Test(arguments: [["out", "-tile", "food"], ["asking", "-tile", "food"], ["start", "-page", "joys"]]) func thePageStaysWhereAFingerLeavesIt(_ scene: [String]) async throws {
        let hands = MacHands(.phone); defer { hands.close() }
        try await hands.open(scene[0], with: Array(scene.dropFirst())); if scene[0] == "start" { try await hands.tap("Good food") }
        let ends = try await hands.pullAfterTyping("hi, yo, pie, tea", in: "Type your own")
        for end in ends { #expect(abs(end.at - end.left) < 2, "\(end.when): left at \(Int(end.left)), and a moment later it was at \(Int(end.at))") }
        #expect(ends.count == 5)
    }

    private func go(_ journey: Journey, _ device: Device) async throws {
        let hands = MacHands(device); defer { hands.close() }
        // What was measured on the way there is worth knowing too when it didn't get to the end.
        var missed: (any Error)?; do { try await journey.go(hands) } catch { missed = error }
        if !hands.unreachable.isEmpty { Issue.record("\(hands.unreachable.joined(separator: "; "))") }
        for fault in hands.faults { Issue.record("\(fault)") }
        if let missed { throw missed }
    }
}

extension Journey {
    /// What this run of the app takes: every journey, or with TEST_RUNNER_PART=2/8 one part of them, or with TEST_RUNNER_JOURNEYS=cards,wishing only those. A name nobody knows stops the run, so it can't pass without having done anything.
    static let taken: [Journey] = {
        let told = ProcessInfo.processInfo.environment
        if let names = told["JOURNEYS"] { return names.split(separator: ",").map { name in allCases.first { "\($0)" == name } ?? { fatalError("There's no journey called \(name)") }() } }
        guard let part = told["PART"] else { return allCases }
        let numbers = part.split(separator: "/").compactMap { Int($0) }; guard numbers.count == 2, (0..<numbers[1]).contains(numbers[0]) else { fatalError("\(part) isn't a part") }
        return Journey.part(numbers[0], of: numbers[1])
    }()
    /// Every so-manieth, counted from zero, so that long ones that stand side by side are spread out.
    static func part(_ n: Int, of all: Int) -> [Journey] { allCases.enumerated().filter { $0.offset % all == n }.map(\.element) }
}

/// How big the screen is, and what the app is told it's running on.
struct Device: Sendable {
    var name: String, size: CGSize, clock: CGFloat, bar: CGFloat, text = DynamicTypeSize.large
    static let phone = Device(name: "iPhone", size: CGSize(width: 402, height: 874), clock: 62, bar: 34)
    static let small = Device(name: "small", size: CGSize(width: 375, height: 667), clock: 20, bar: 0)
    static let large = Device(name: "large", size: CGSize(width: 402, height: 874), clock: 62, bar: 34, text: .accessibility5)
    static let smallLarge = Device(name: "small-large", size: small.size, clock: 20, bar: 0, text: .accessibility5)
    /// How much of the screen its keyboard covers.
    var keys: CGFloat { size.height < 700 ? 260 : 370 }
}

/// A board that keeps changing its own size never gets done, and whoever waits for it waits for ever. This notices, says what came before it, and ends the run.
private enum Pulse {
    private static let state = OSAllocatedUnfairLock(initialState: (missed: 0, last: "the start"))
    private static let watch: Void = Thread.detachNewThread {
        while true {
            Thread.sleep(forTimeInterval: 1); DispatchQueue.main.async { state.withLock { $0.missed = 0 } }
            // It counts and doesn't look at the clock, so a Mac that was asleep for a while is no reason to stop.
            let now = state.withLock { $0.missed += 1; return $0 }
            if now.missed > 40 { print("FROZEN: the app hasn't answered for 40 seconds. What came last was \(now.last)"); fflush(stdout); fatalError("The app hasn't answered since \(now.last)") }
        }
    }
    static func after(_ step: String) { _ = watch; state.withLock { $0.last = step } }
}

@MainActor final class MacHands: Hands {
    private let on: Device
    /// What was pressed where no finger could have.
    private(set) var unreachable: [String] = []
    private(set) var window: UIWindow?
    private(set) var model: StallModel?
    private(set) var taps = 0
    let device = "phone"
    init(_ device: Device) { on = device }

    /// What it's opened in.
    var tongue = Tongue.english
    /// Hears of every page outside of the app that a tap leads to, and then none of them opens.
    var leadsTo: (@MainActor (URL) -> Void)?
    func open(_ scene: String, _ extra: String...) async throws { try await open(scene, with: extra) }
    func open(_ scene: String, with extra: [String]) async throws {
        close(); Pulse.after(([scene] + extra).joined(separator: " "))
        guard UserDefaults.standard.bool(forKey: "ApplicationAccessibilityEnabled") else { throw Missed("The app won't say what's on its screen. Start this with npm run test:app, which switches that on") }
        // A simulator that has only just been switched on can have the tests going before the app has a screen.
        _ = await wait(60, for: { UIApplication.shared.connectedScenes.contains { $0 is UIWindowScene } })
        guard let place = UIApplication.shared.connectedScenes.first as? UIWindowScene else { throw Missed("The app has no screen") }
        guard let model = Staged.model(["-staged", scene] + extra, tongue: tongue, degrees: .fahrenheit) else { throw Missed("No scene called \(scene)") }
        model.isPad = false
        let window = UIWindow(windowScene: place), board = UIHostingController(rootView: Staged.root(model, ["-staged", scene] + extra).environment(\.locale, tongue.locale).dynamicTypeSize(on.text).transformEnvironment(\.openURL) { [leadsTo] in if let leadsTo { $0 = OpenURLAction { leadsTo($0); return .handled } } })
        // What it's running on, and how large its text should be.
        window.traitOverrides.userInterfaceIdiom = .phone
        window.traitOverrides.horizontalSizeClass = .compact; window.traitOverrides.verticalSizeClass = .regular
        window.rootViewController = board
        window.frame = CGRect(origin: .zero, size: on.size); window.makeKeyAndVisible(); window.layoutIfNeeded()
        // The clock at the top and the bar at the bottom, less what the simulator's own screen takes.
        let own = board.view.safeAreaInsets
        board.additionalSafeAreaInsets = UIEdgeInsets(top: on.clock - own.top, left: 0, bottom: on.bar - own.bottom, right: 0)
        self.window = window; self.model = model; taps = 0
        // What's up while the phone looks is gone by the time it's found something, so nobody waits for that. Nor for a forecast that's meant to be late.
        if ["looking", "found"].contains(scene) || extra.contains("late") { Task { await model.wake() } } else { await model.wake() }
    }
    /// The board goes first, and then the window. A window that's only dropped keeps its map and everything it stood on for as long as the tests run: fifty megabytes for each, and ten gigabytes in an hour.
    func close() { window?.isHidden = true; window?.rootViewController = nil; window?.windowScene = nil; window = nil }

    /// Every page is a board in the one window. Only what stands in for Apple's browser hangs over that.
    private var front: UIViewController? { window?.rootViewController.map { $0.presentedViewController ?? $0 } }

    // MARK: What's on the screen

    struct Thing { let node: NSObject, name: String, value: String, traits: UIAccessibilityTraits, frame: CGRect
        /// Several things under one name, like the chips of a question. Its frame goes round them all.
        @MainActor var isGroup: Bool { !node.isAccessibilityElement }
    }
    /// Everything VoiceOver could stop at on the board in front.
    var things: [Thing] { find(under: false) }
    /// The same for a tool that asks for what's in there one by one, as Apple's own do on an iPhone. Being hidden only stops it at a view, not at something SwiftUI has drawn: there it still finds what's inside.
    var reachable: [Thing] { find(under: true) }
    private func find(under covers: Bool) -> [Thing] {
        var found: [Thing] = [], seen: Set<ObjectIdentifier> = []
        func look(_ any: Any) {
            guard let node = any as? NSObject, seen.insert(ObjectIdentifier(node)).inserted else { return }
            if let view = node as? UIView, view.isHidden || view.alpha == 0 { return }
            // What's kept from VoiceOver is kept from it with everything in it.
            if node.accessibilityElementsHidden {
                if covers, !(node is UIView), !node.isAccessibilityElement { node.accessibilityElements?.forEach(look) }
                return
            }
            if let name = node.accessibilityLabel, !name.isEmpty {
                found.append(Thing(node: node, name: name, value: node.accessibilityValue ?? "", traits: node.accessibilityTraits, frame: node.accessibilityFrame))
            }
            // What VoiceOver stops at is one thing to it, whatever that's made of.
            if node.isAccessibilityElement || node.accessibilityTraits.contains(.button) { return }
            node.accessibilityElements?.forEach(look)
            (node as? UIView)?.subviews.forEach(look)
        }
        if let view = front?.view { look(view) }
        return found
    }
    /// What a test by touch is offered on an iPhone, and any other tool that goes by that list. SwiftUI hands out what lies over a page there too, also from a side that says it's hidden with everything in it.
    var offered: [Thing] {
        var found: [Thing] = [], seen: Set<ObjectIdentifier> = []
        func look(_ any: Any) {
            guard let node = any as? NSObject, seen.insert(ObjectIdentifier(node)).inserted else { return }
            if let name = node.accessibilityLabel, !name.isEmpty { found.append(Thing(node: node, name: name, value: "", traits: node.accessibilityTraits, frame: node.accessibilityFrame)) }
            (node.automationElements ?? node.accessibilityElements)?.forEach(look)
            if !(node is MKMapView) { (node as? UIView)?.subviews.forEach(look) }
        }
        if let window { look(window) }
        return found
    }
    /// How many lines a name takes up. None when it isn't there.
    func lines(of name: String) -> Int {
        guard let window, let thing = things.first(where: { $0.name == name }) else { return 0 }
        let corner = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).origin; return Drawn(window).lines(at: CGPoint(x: thing.frame.minX + 12 - corner.x, y: thing.frame.midY - corner.y))
    }
    /// Every map in the window, also where nobody sees it yet.
    var allMaps: [MKMapView] { all(MKMapView.self, in: window) }
    /// Whether whatever we put on it is there. Apple's pins come a moment after the map.
    func isDrawn(_ map: MKMapView) -> Bool { map.annotations(in: map.visibleMapRect).allSatisfy { ($0.base as? any MKAnnotation).flatMap(map.view)?.isHidden == false } }
    /// How many of our pins would say nothing about themselves to whoever gets to them past VoiceOver.
    private func nameless(on map: MKMapView) -> Int {
        var found = 0, seen: Set<ObjectIdentifier> = []
        func look(_ any: Any) {
            guard let node = any as? NSObject, seen.insert(ObjectIdentifier(node)).inserted else { return }
            if node.accessibilityTraits.contains(.button) { found += node.accessibilityLabel?.isEmpty == false ? 0 : 1; return }
            node.accessibilityElements?.forEach(look); (node as? UIView)?.subviews.forEach(look)
        }
        map.annotations.compactMap { map.view(for: $0) }.flatMap(\.subviews).forEach(look); return found
    }
    /// Each card that says it's a map, as far as it's on the screen, with the map that's on it once that's up.
    private var maps: [(card: CGRect, map: MKMapView?)] {
        guard let window else { return [] }
        let corner = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).origin, all = allMaps
        return things.filter { $0.name.hasPrefix("A map of") }.map { $0.frame.offsetBy(dx: -corner.x, dy: -corner.y) }.filter { $0.intersects(CGRect(origin: .zero, size: on.size)) }.map { card in (card, all.first { $0.convert($0.bounds, to: nil).intersects(card) }) }
    }
    private var hasMaps: Bool { maps.allSatisfy { $0.map.map(isDrawn) ?? false } }
    func wait(_ seconds: Double = 8, for what: () -> Bool) async -> Bool {
        let end = ContinuousClock.now + .seconds(seconds)
        while !what() { if ContinuousClock.now > end { return false }; try? await Task.sleep(for: .milliseconds(60)) }
        return true
    }
    private func button(_ fits: (String) -> Bool) -> Thing? { things.first { $0.traits.contains(.button) && fits($0.name) } }
    private func says(_ words: String) -> Thing? { things.first { $0.name.contains(words) || $0.value.contains(words) } }
    private func names() -> String { things.map(\.name).joined(separator: " | ") }
    private func all<V: UIView>(_ kind: V.Type, in view: UIView?) -> [V] { view.map { view in ((view as? V).map { [$0] } ?? []) + view.subviews.flatMap { all(kind, in: $0) } } ?? [] }
    /// The page a finger would move. The plan and the other side of the board are kept ready behind it, and either can be the taller one.
    private func scrollView(in page: UIView) -> UIScrollView? {
        // On the smallest phone the foot of a card can be in the middle, and what there is to read on it is over that.
        for share in [0.5, 0.35, 0.25] {
            var under = page.hitTest(CGPoint(x: page.bounds.midX, y: page.bounds.height * share), with: nil)
            while let view = under {
                if let it = view as? UIScrollView, it.contentSize.height + it.adjustedContentInset.top + it.adjustedContentInset.bottom > it.bounds.height + 1 { return it }
                under = view.superview
            }
        }
        return nil
    }

    // MARK: Hands

    private func press(_ what: String, _ fits: @escaping (String) -> Bool) async throws -> String {
        Pulse.after("the button \(what)")
        guard await wait(for: { button(fits) != nil }) else { throw Missed("No button \(what), only: \(names())") }
        // A board that's leaving has its buttons until it's covered. The one to press is on the board that stays. And one that has only just changed takes no taps yet.
        _ = await wait(1.2, for: { let all = things.filter { $0.traits.contains(.button) && fits($0.name) }; return all.count == 1 && !all[0].traits.contains(.notEnabled) })
        // On a busy Mac that can take longer.
        _ = await wait(for: { button(fits)?.traits.contains(.notEnabled) != true })
        guard let thing = button(fits) else { throw Missed("\(what) went away, and left: \(names())") }
        guard !thing.traits.contains(.notEnabled) else { throw Missed("\(thing.name) can't be pressed") }
        try await reach(thing.name)
        guard thing.node.accessibilityActivate() else { throw Missed("\(thing.name) didn't react") }
        taps += 1; try await Task.sleep(for: .milliseconds(120))
        return thing.name
    }
    /// Brings a button into view if it isn't. Whatever would still keep a finger from pressing it two seconds later is written down.
    private func reach(_ name: String) async throws {
        var trouble: [String] = []
        for _ in 0..<20 {
            trouble = try await whatsInTheWay(of: name)
            if trouble.isEmpty { return }
            try await Task.sleep(for: .milliseconds(100))
        }
        unreachable += trouble
    }
    private func whatsInTheWay(of name: String) async throws -> [String] {
        guard let window else { return [] }
        func find() -> (thing: Thing, at: CGRect)? {
            let corner = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).origin
            return button { $0 == name }.map { ($0, $0.frame.offsetBy(dx: -corner.x, dy: -corner.y)) }
        }
        let open = CGRect(x: 0, y: 0, width: on.size.width, height: Self.tabs.contains(name) ? on.size.height - on.bar : tabs ?? on.size.height - on.bar).insetBy(dx: -1, dy: -1)
        // The buttons at the top have the board's own color behind them, and what scrolls goes under that. What's behind the one at the bottom is a scroll away too.
        func over(_ thing: Thing) -> [String] {
            let middle = CGPoint(x: thing.frame.midX, y: thing.frame.midY)
            return Self.frame.contains(name) ? [] : things.filter { $0.traits.contains(.button) && $0.name != name && $0.frame.contains(middle) && !$0.frame.contains(thing.frame) }.map(\.name)
        }
        if let now = find(), !open.contains(now.at) || !over(now.thing).isEmpty { try await see(name); try await bring(name) }
        guard let (thing, at) = find() else { return [] }
        var trouble: [String] = []
        if !open.contains(at) { trouble.append("\(name) is at \(at), outside \(open)") }
        if at.width < 43.5 || at.height < 43.5 { trouble.append("\(name) is only \(at.size)") }
        // Something kept ready behind the board, and not hidden, is read out a second time by VoiceOver.
        let twice = Dictionary(grouping: things.filter { $0.traits.contains(.button) }) { Self.frame.contains($0.name) ? "\u{201C}\($0.name)\u{201D} at the top or the foot" : "\u{201C}\($0.name)\u{201D} at \($0.frame.integral)" }.filter { $1.count > 1 }.keys.sorted()
        if !twice.isEmpty { trouble.append("There twice: \(twice.joined(separator: ", "))") }
        trouble += over(thing).map { "\(name) is under \($0)" }
        return trouble
    }
    func tap(_ name: String) async throws { _ = try await press("called \(name)") { $0 == name } }
    func tap(beginning: String) async throws -> String { try await press("beginning with \(beginning)") { $0.hasPrefix(beginning) } }
    func tapTwice(_ name: String) async throws {
        _ = await wait(1.2, for: { button { $0 == name }.map { !$0.traits.contains(.notEnabled) } ?? false })
        guard let thing = button({ $0 == name }), !thing.traits.contains(.notEnabled) else { throw Missed("No button called \(name)") }
        try await reach(name); _ = thing.node.accessibilityActivate(); _ = thing.node.accessibilityActivate(); taps += 2
    }
    func write(_ words: String) async throws {
        // The board that's leaving has its field until it's covered.
        try await Task.sleep(for: .seconds(0.8)); try await openTheField()
        guard await wait(for: { !all(UITextField.self, in: front?.view).isEmpty }), let field = all(UITextField.self, in: front?.view).first else { throw Missed("Nowhere to type") }
        field.becomeFirstResponder(); field.insertText(words); try await Task.sleep(for: .milliseconds(200))
    }
    /// The field on the start board only opens the one that's typed in. The number of a slider can be open meanwhile, and that's another field.
    private func openTheField(_ name: String = "What you're in the mood for") async throws { if field(name) == nil, button({ $0 == name }) != nil { try await tap(name); taps -= 1; try await Task.sleep(for: .seconds(0.6)) } }
    func write(_ words: String, in field: String) async throws {
        try await show(field); try await openTheField(field)
        // SwiftUI names the thing VoiceOver stops at, not the field it's drawn with, so it's the field in the same place.
        guard await wait(for: { self.field(field) != nil }), let it = self.field(field) else { throw Missed("No field called \(field)") }
        // The cursor goes behind the last letter, where a finger would put it.
        it.becomeFirstResponder(); it.selectedTextRange = it.textRange(from: it.endOfDocument, to: it.endOfDocument); it.insertText(words); try await Task.sleep(for: .milliseconds(200))
    }
    /// One more letter at the end of a field, as fast as somebody types.
    func press(_ letter: String, in name: String) async throws {
        try await openTheField(name)
        guard await wait(for: { field(name) != nil }), let it = field(name) else { throw Missed("No field called \(name)") }
        if !it.isFirstResponder { it.becomeFirstResponder(); try await Task.sleep(for: .milliseconds(100)) }
        it.insertText(letter); try await Task.sleep(for: .milliseconds(90))
    }
    /// A heading can say the same as the field under it, and it's the field they'd type into.
    private func field(_ name: String) -> UITextField? { things.lazy.filter { $0.name == name }.compactMap { [self] named in all(UITextField.self, in: front?.view).first { UIAccessibility.convertToScreenCoordinates($0.bounds, in: $0).insetBy(dx: -2, dy: -2).intersects(named.frame) } }.first }
    /// No keyboard comes up on a Mac, so the board gets as much less room, the way iOS does it. iOS brings the letters they type above the keyboard and nothing else, so that's where the field starts from here.
    /// The keyboard also goes away once and comes back, as it does when somebody has another look at the page.
    func write(_ words: String, in field: String, above button: String) async throws {
        try await show(field); try await openTheField(field)
        // While the board slides in, the two aren't in the same place yet.
        guard let board = window?.rootViewController, await wait(for: { self.field(field) != nil }), let it = self.field(field) else { throw Missed("No field called \(field)") }
        let own = board.additionalSafeAreaInsets.bottom, top = on.size.height - on.keys; defer { board.additionalSafeAreaInsets.bottom = own }
        func keys(_ up: Bool) async throws {
            board.additionalSafeAreaInsets.bottom = up ? own + on.keys - on.bar : own
            guard let scroll = front.flatMap({ scrollView(in: $0.view) }) else { return }
            let line = UIAccessibility.convertToScreenCoordinates(it.bounds, in: it).maxY - 8
            scroll.setContentOffset(CGPoint(x: 0, y: max(-scroll.adjustedContentInset.top, scroll.contentOffset.y + line - top)), animated: false)
        }
        // The oval round a field ends 16 points under its letters.
        func inSight(_ names: [String], _ when: String) async throws {
            try await Task.sleep(for: .seconds(1)); try await rest()
            for name in names {
                guard let thing = things.first(where: { $0.name == name }) else { throw Missed("There's no \(name) \(when), only: \(names)") }
                if thing.frame.maxY + (name == field ? 16 : 0) > top + 1 || thing.frame.minY < on.clock { throw Missed("\(name) is at \(Int(thing.frame.minY)) to \(Int(thing.frame.maxY)) \(when), and the keyboard starts at \(Int(top))") }
            }
        }
        it.becomeFirstResponder(); try await keys(true); try await inSight([field], "before the first letter")
        for letter in words { it.insertText(String(letter)); try await Task.sleep(for: .milliseconds(40)) }
        try await inSight([field, button], "while they type")
        // A busy Mac takes its time to lay the page out without a keyboard, and iOS never brings one up over a page that's still on its way.
        try await keys(false); try await Task.sleep(for: .milliseconds(600)); try await rest(); try await keys(true); try await inSight([field, button], "with the keyboard back")
    }
    /// Types this with the keyboard up, and then pulls the page to its end and back the way a finger does: where it was left, and where it is once whatever moves by itself has had its time. Typed again, the field comes back into sight.
    func pullAfterTyping(_ words: String, in name: String) async throws -> [(when: String, left: CGFloat, at: CGFloat)] {
        try await show(name); try await settle(); var ends: [(when: String, left: CGFloat, at: CGFloat)] = []
        guard let board = window?.rootViewController, let it = field(name) else { throw Missed("No field called \(name)") }
        let own = board.additionalSafeAreaInsets.bottom, keys = own + on.keys - on.bar; defer { board.additionalSafeAreaInsets.bottom = own }
        // The page the field is on. Over the keyboard, the middle of the screen is where the button at the foot is, and that doesn't move.
        func pulled() throws -> UIScrollView {
            var under = it.superview, sizes: [String] = []
            while let view = under {
                if let page = view as? UIScrollView { if page.contentSize.height + page.adjustedContentInset.top + page.adjustedContentInset.bottom > page.bounds.height + 1 { return page }; sizes.append("\(Int(page.contentSize.height)) of \(Int(page.bounds.height))") }
                under = view.superview
            }
            throw Missed("The page fits, so there's nothing to pull: \(sizes)")
        }
        func pull(_ when: String, toEnd: Bool) async throws {
            let page = try pulled(), from = page.contentOffset.y; page.delegate?.scrollViewWillBeginDragging?(page)
            for step in 1...12 {
                let to = toEnd ? page.contentSize.height + page.adjustedContentInset.bottom - page.bounds.height : -page.adjustedContentInset.top
                page.setContentOffset(CGPoint(x: 0, y: from + (to - from) * CGFloat(step) / 12), animated: false); try await Task.sleep(for: .milliseconds(16))
            }
            var goal = page.contentOffset; page.delegate?.scrollViewWillEndDragging?(page, withVelocity: .zero, targetContentOffset: &goal); page.delegate?.scrollViewDidEndDragging?(page, willDecelerate: false)
            let left = page.contentOffset.y; try await Task.sleep(for: .seconds(1.2)); ends.append((when, left, try pulled().contentOffset.y))
        }
        func write(_ words: String) async throws { for letter in words { it.insertText(String(letter)); try await Task.sleep(for: .milliseconds(60)) } }
        it.becomeFirstResponder(); board.additionalSafeAreaInsets.bottom = keys; try await Task.sleep(for: .seconds(1)); try await write(words)
        try await pull("to the end, right after the last letter", toEnd: true); try await pull("back to the top", toEnd: false); try await pull("to the end again", toEnd: true)
        board.additionalSafeAreaInsets.bottom = keys + 45; let left = try pulled().contentOffset.y; try await Task.sleep(for: .seconds(1.2)); ends.append(("the keyboard got a row more", left, try pulled().contentOffset.y))
        board.additionalSafeAreaInsets.bottom = keys; try await pull("to the top, with the row gone", toEnd: false)
        try await write("s"); try await Task.sleep(for: .seconds(1.2)); let edge = UIAccessibility.convertToScreenCoordinates(it.bounds, in: it)
        guard edge.minY > on.clock, edge.maxY < on.size.height - on.keys else { throw Missed("They typed again, and the field is at \(Int(edge.minY)) to \(Int(edge.maxY))") }
        return ends
    }
    func see(_ words: String) async throws { guard await wait(for: { says(words) != nil }) else { throw Missed("Never saw \u{201C}\(words)\u{201D}, only: \(names())") } }
    /// Brings something into sight, or says that it couldn't. A page that's still sliding in doesn't scroll yet, and then a journey would measure the top of it and call that fine.
    func show(_ words: String) async throws {
        try await see(words); try await rest(); try await bring(words)
        guard let window, let thing = says(words), UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).contains(CGPoint(x: thing.frame.midX, y: thing.frame.minY + 1)) else { throw Missed("\u{201C}\(words)\u{201D} never came into sight") }
    }
    private func bring(_ words: String) async throws {
        // A page that's still sliding in goes back to its top when it's done. So it has to be right a few times in a row.
        var right = 0
        for _ in 0..<30 {
            guard let page = front?.view, let thing = says(words), let scroll = scrollView(in: page) else { return }
            // Near the top, below the page's own buttons, unless the page ends first.
            let top = -scroll.adjustedContentInset.top, most = max(top, scroll.contentSize.height + scroll.adjustedContentInset.bottom - scroll.bounds.height)
            // A card begins below the bar already.
            let edge = UIAccessibility.convertToScreenCoordinates(scroll.bounds, in: scroll).minY, over: CGFloat = edge > on.clock + Bar.height - 1 ? 12 : max(80, on.clock + Bar.height + 12)
            let goal = min(most, max(top, thing.frame.minY - edge + scroll.contentOffset.y - over))
            right = abs(goal - scroll.contentOffset.y) < 2 ? right + 1 : 0
            if right > 3 { return }
            scroll.setContentOffset(CGPoint(x: 0, y: goal), animated: false)
            try await Task.sleep(for: .milliseconds(150))
        }
    }
    func seeNew(_ name: String) async throws {
        let began = ContinuousClock.now; var looked = began
        guard await wait(for: { if button({ $0 == name }) != nil { return true }; looked = .now; return false }), let new = button({ $0 == name }) else { throw Missed("Never saw the button \(name), only: \(names())") }
        // On a Mac that's busy with something else it can have been there for longer than nobody could press it.
        if .now - looked < .seconds(0.3), !new.traits.contains(.notEnabled) { throw Missed(looked == began ? "\(name) was up before anybody looked, and could be pressed. Either it takes taps at once, or this was asked too late: ask right after what brings it up" : "\(name) came up by itself, and could be pressed at once") }
    }
    func miss(_ beginning: String) async throws { guard await wait(for: { button { $0.hasPrefix(beginning) } == nil }) else { throw Missed("\(beginning) is still there") } }
    /// Nobody can put a finger on the screen from in here. So this asks what would hear one that lands there, whether that would take it, and hands it the way the finger went.
    func pullFromTheEdge() async throws {
        try await settle(); guard let window else { return }
        // Where iOS only makes the gesture for a real finger there's nothing to ask, and the chevron stands in for it. Both are handed the same `goBack` in the one place, which `look.test.mjs` holds them to. The same journey on a device has a finger.
        guard await Self.makesGestures(in: window) else {
            print("LIVE iOS makes no gesture here before a finger lands, so Back stands in for a pull from the edge")
            if button({ $0 == "Back" }) != nil { try await tap("Back") } else { taps += 1; try await Task.sleep(for: .milliseconds(120)) }; return
        }
        let middle = window.bounds.midY, heard = pulls(at: middle), started = heard.filter { $0.delegate?.gestureRecognizer?($0, shouldReceive: Touch(CGPoint(x: 5, y: middle), on: window)) == true }
        if heard.contains(where: { $0.delegate?.gestureRecognizer?($0, shouldReceive: Touch(CGPoint(x: 24, y: middle), on: window)) != false }) { faults.append("\(on.name): a finger on a card is taken for one from the edge") }
        if started.count > 1 { faults.append("\(on.name): \(started.count) boards would go back at once") }
        if started.isEmpty, button({ $0 == "Back" }) != nil {
            var under: [String] = [], view = window.hitTest(CGPoint(x: 5, y: middle), with: nil); while let it = view { under.append("\(type(of: it))"); view = it.superview }
            faults.append("\(on.name): there's a way back, and nobody hears a finger from the edge. It lands on \(under.joined(separator: " in "))")
        }
        for it in started { let rules = it.delegate as? EdgeDrag.Rules; rules?.pulled(CGPoint(x: 60, y: 90), speed: .zero); rules?.pulled(CGPoint(x: 40, y: 5), speed: .zero); rules?.pulled(CGPoint(x: 160, y: 12), speed: CGPoint(x: 90, y: 0)) }
        taps += 1; try await Task.sleep(for: .milliseconds(120))
    }
    /// Whether a gesture of ours can be found once its board is up. That has changed with nothing installed in between.
    private static func makesGestures(in window: UIWindow) async -> Bool {
        if let known = makes { return known }
        guard let place = window.windowScene else { return false }
        let probe = UIWindow(windowScene: place); defer { probe.isHidden = true }
        probe.rootViewController = UIHostingController(rootView: Color.clear.contentShape(.rect).gesture(EdgeDrag {})); probe.frame = CGRect(x: 0, y: 0, width: 200, height: 200); probe.isHidden = false; probe.layoutIfNeeded()
        try? await Task.sleep(for: .seconds(1)); var found = false
        func look(_ view: UIView) { found = found || view.gestureRecognizers?.contains { $0 is EdgeDrag.Pull } == true; view.subviews.forEach(look) }
        look(probe); makes = found; return found
    }
    private static var makes: Bool?
    /// Whatever would hear a pull that begins at the left edge, this far down.
    private func pulls(at y: CGFloat) -> [EdgeDrag.Pull] {
        var view = window?.hitTest(CGPoint(x: 5, y: y), with: nil), found: [EdgeDrag.Pull] = []
        while let it = view { found += (it.gestureRecognizers ?? []).compactMap { $0 as? EdgeDrag.Pull }.filter(\.isEnabled); view = it.superview }
        return found
    }
    /// How far from the left a finger takes hold for that. `Fingers` does it there too.
    static func grip(on: Bool, atTheSide: Bool, width: CGFloat) -> CGFloat { atTheSide ? on ? width * 0.97 : max(30, width * 0.05) : width * (on ? 0.85 : 0.25) }
    /// Whether this is a row that goes on to the side.
    static func slides(_ row: UIScrollView) -> Bool { row.contentSize.width + row.adjustedContentInset.left + row.adjustedContentInset.right > row.bounds.width + 1 }
    /// Whether a finger that takes hold here moves this row.
    static func gets(_ row: UIScrollView, from point: CGPoint, in window: UIWindow?) -> Bool { window?.hitTest(point, with: nil)?.isDescendant(of: row) == true }
    /// There's no finger here, so it's what three of them do for whoever listens. That lands on the same line as one that slides.
    func swipe(on: Bool, atTheSide: Bool) async throws {
        try await settle(); var around: [NSObject] = []
        // A row of cards goes on by itself until one is in the middle. It's sent there, and what comes to rest is the same.
        if let row = all(UIScrollView.self, in: front?.view).first(where: { $0.window != nil && Self.slides($0) }) {
            // A finger that takes hold beside the row gets nothing, and it looks as if nothing could be pulled at all. This is where the touch tests take hold.
            let size = self.on.size, hold = CGPoint(x: Self.grip(on: on, atTheSide: atTheSide, width: size.width), y: size.height * 0.35)
            guard Self.gets(row, from: hold, in: window) else { throw Missed("A finger at \(Int(hold.x)) of \(Int(size.width)) can't pull the cards: they can be pulled from \(row.convert(row.bounds, to: window))") }
            let inset = row.adjustedContentInset, card = row.bounds.width - inset.left - inset.right + 10, most = row.contentSize.width - row.bounds.width + inset.right
            let from = row.contentOffset.x, to = max(-inset.left, min(most, from + (on ? card : -card)))
            row.delegate?.scrollViewWillBeginDragging?(row)
            for step in 1...12 { row.setContentOffset(CGPoint(x: from + (to - from) * CGFloat(step) / 12, y: row.contentOffset.y), animated: false); try await Task.sleep(for: .milliseconds(16)) }
            var goal = CGPoint(x: to, y: row.contentOffset.y); row.delegate?.scrollViewWillEndDragging?(row, withVelocity: .zero, targetContentOffset: &goal); row.delegate?.scrollViewDidEndDragging?(row, willDecelerate: false)
            try await Task.sleep(for: .seconds(0.7)); return
        }
        for thing in things { var node: NSObject? = thing.node; while let one = node { if !around.contains(one) { around.append(one) }; node = (one as? UIView)?.superview ?? (one as? UIAccessibilityElement)?.accessibilityContainer as? NSObject ?? one.value(forKey: "accessibilityContainer") as? NSObject } }
        guard let onward = await Self.onward(in: window) else { throw Missed("iOS doesn't say which way is on") }
        let back: UIAccessibilityScrollDirection = onward == .left ? .right : .left
        guard around.contains(where: { $0.accessibilityScroll(on ? onward : back) }) else { throw Missed("Nothing here slides") }
        try await Task.sleep(for: .milliseconds(900))
    }
    /// Which of its two directions iOS takes for the way to the trailing edge. That was the left one in the morning and the right one at noon, with nothing installed in between. So a board of our own is asked first, and the app is only held to the edge.
    private static func onward(in window: UIWindow?) async -> UIAccessibilityScrollDirection? {
        guard let place = window?.windowScene else { return nil }
        final class Heard { var edge: Edge? }; let heard = Heard(), probe = UIWindow(windowScene: place); defer { probe.isHidden = true }
        probe.rootViewController = UIHostingController(rootView: Text(verbatim: "edge").accessibilityElement().accessibilityScrollAction { heard.edge = $0 }); probe.frame = CGRect(x: 0, y: 0, width: 200, height: 200); probe.isHidden = false; probe.layoutIfNeeded()
        for _ in 0..<40 {
            var all: [NSObject] = []; func look(_ any: Any) { guard let node = any as? NSObject, all.count < 60 else { return }; all.append(node); node.accessibilityElements?.forEach(look); (node as? UIView)?.subviews.forEach(look) }
            if let view = probe.rootViewController?.view { look(view) }
            for way in [UIAccessibilityScrollDirection.left, .right] where all.contains(where: { $0.accessibilityScroll(way) }) && heard.edge == .trailing { return way }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return nil
    }
    /// Some say what time it's about before what they're called.
    func flip(_ name: String) async throws {
        guard await wait(for: { things.contains { $0.name.hasSuffix(name) } }), let it = things.first(where: { $0.name == name }) ?? things.first(where: { $0.name.hasSuffix(name) }), it.node.accessibilityActivate() else { throw Missed("No switch called \(name) that can be turned") }
        try await Task.sleep(for: .milliseconds(300))
    }
    /// The page before stays under the new one until that has come in, and it goes on saying what it said. So what counts is what's there once nothing moves any more.
    func never(_ words: String) async throws {
        guard says(words) != nil else { return }; try await settle()
        if let it = says(words) { throw Missed("\u{201C}\(words)\u{201D} is there, and shouldn't be, in \u{201C}\(it.name)\u{201D}, among: \(names())") }
    }
    func isOn(_ name: String) async throws -> Bool {
        guard await wait(for: { things.contains { $0.name == name } }), let thing = things.first(where: { $0.name == name }) else { throw Missed("No switch called \(name)") }
        return thing.value == "1"
    }
    func see(_ chip: String, filled: Bool) async throws {
        guard await wait(for: { button({ $0 == chip })?.traits.contains(.selected) == filled }) else { throw Missed("\(chip) never got \(filled ? "filled" : "empty"), among: \(names())") }
    }
    /// Kept, so nothing new can have the number of something that's gone.
    private var had: [NSObject] = []
    func places() async throws -> [Placed] { try await settle(); had += things.map(\.node); return things.filter { !$0.isGroup && $0.frame.width > 1 }.map { .init(name: $0.name, at: $0.frame, isButton: $0.traits.contains(.button), which: ObjectIdentifier($0.node).hashValue, isInReach: heardInstead(of: $0) == nil) } }
    func buttons() async throws -> [String] { try await settle(); return things.filter { $0.traits.contains(.button) && !Self.frame.contains($0.name) }.map(\.name) }
    func picture(_ name: String) async throws {
        try await measure(name)
        guard let folder = ProcessInfo.processInfo.environment["SHOTS"].map({ URL(filePath: $0) }), on.name == "iPhone" || ProcessInfo.processInfo.environment["SHOTS_ALL"] != nil else { return }
        let place = on.name == "iPhone" ? folder : folder.appending(path: on.name)
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try await look().pngData()?.write(to: place.appending(path: "\(name).png"))
    }

    /// What's at the top of every board, and at its foot.
    static let top = ["Sweet Walk", "Back"], tabs = ["Home", "Friends", "Profile", "Settings"], frame = top + tabs
    /// Where the bar at the foot begins, on a board that has it. Everything else a finger can press ends above it.
    var tabs: CGFloat? { button { $0 == "Profile" }.map { $0.frame.minY - 4 - (window.map { UIAccessibility.convertToScreenCoordinates($0.bounds, in: $0).minY } ?? 0) } }

    // MARK: Measured, not judged by eye

    /// Whatever a board did that the design says none does.
    private(set) var faults: [String] = []
    /// How high the buttons at the top sit on each device, from the first board that had them. Every other board has to agree.
    private static var heights: [String: CGFloat] = [:]
    /// Where the times to pick from were before there was a forecast, and the words on them.
    private var cards: [[CGFloat]] = []

    private func measure(_ name: String) async throws {
        try await settle()
        guard let window, let front else { return }
        let page = CGRect(origin: .zero, size: on.size), margin: CGFloat = page.width > 600 ? 48 : 24, whole = CGRect(x: 0, y: 0, width: page.width, height: on.size.height - on.bar), open = CGRect(x: 0, y: 0, width: page.width, height: tabs ?? whole.maxY), isLarge = on.text.isAccessibilitySize
        let corner = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).origin
        let all = things.map { (it: $0, at: $0.frame.offsetBy(dx: -corner.x, dy: -corner.y)) }.filter { $0.at.width > 1 && page.intersects($0.at) && $0.it.name != "Toolbar" }.sorted { $0.at.minY < $1.at.minY }
        func wrong(_ what: String) { faults.append("\(on.name), \(name): \(what)") }
        let photo = Photo(window, size: on.size, page: page)

        // One margin. The strip at the top has a little less, and the rays round a word go out to the edges.
        // The bar at the foot goes from edge to edge. What a finger can hit there goes on up to 12 points from them, and the picture in its middle, 58 points wide, stands inside the margin like everything else.
        let strip = on.clock + Bar.height, shouts = Shout.allCases.map(\.name)
        for thing in all {
            let hasRays = shouts.contains(thing.it.name) && !thing.it.traits.contains(.button) || ["1-hello", "1b-first-with-apple", "1c-first-not-signed-in"].contains(name) && thing.it.name == "Sweet Walk" || thing.it.traits.contains(.header) && thing.it.name == "You're ready"
            // A dot for a card is small, and what a finger can hit goes on all round it. It's the dot that stands at the margin.
            let isDot = thing.it.traits.contains(.button) && thing.it.value.wholeMatch(of: /\d of \d/) != nil, isTab = thing.it.traits.contains(.button) && Self.tabs.contains(thing.it.name)
            // So does the arrow to the next question after a walk.
            let isNext = thing.it.traits.contains(.button) && thing.it.name == "Next question"
            if isTab, thing.at.minX < 11 || thing.at.maxX > page.maxX - 11 { wrong("\u{201C}\(thing.it.name)\u{201D} in the bar comes too close to the edge: \(thing.at.minX) to \(thing.at.maxX)") }
            let seen: CGFloat? = isDot ? 11 : isTab ? 58 : isNext ? 20 : nil, thing = (it: thing.it, at: seen.map { thing.at.insetBy(dx: max(0, (thing.at.width - $0) / 2), dy: 0) } ?? thing.at)
            let least: CGFloat = thing.at.maxY <= strip ? 20 : hasRays ? 0 : margin
            if thing.at.minX < least - 1 || thing.at.maxX > page.maxX - least + 1 { wrong("\u{201C}\(thing.it.name)\u{201D} sticks out of the margins: \(thing.at.minX) to \(thing.at.maxX), between \(least) and \(page.maxX - least)") }
        }
        // Whoever goes over the screen with a finger and listens finds everything there is to stop at. On a map that's for further down.
        let charts = maps.map(\.card)
        for thing in all where !thing.it.isGroup {
            let middle = CGPoint(x: thing.at.midX, y: thing.at.midY); guard open.contains(middle), !charts.contains(where: { $0.contains(middle) }), heardInstead(of: thing.it) != nil else { continue }
            // Behind the bar at the top, or the button at the foot, it's a scroll away. So it's brought out from there and listened for once more. Whatever stays where it is when the page moves is as silent as before.
            if let heard = try await heardInstead(of: thing.it, at: (strip + open.maxY) / 2) { wrong("a finger that listens on \u{201C}\(thing.it.name)\u{201D} hears \u{201C}\(heard)\u{201D}") }
        }
        // The mark is at the right on every board, and nothing else to press is there. What has scrolled up is behind the bar.
        func hasGone(_ it: UIScrollView) -> Bool { it.contentOffset.y + it.adjustedContentInset.top > 1 }
        let sun = CGRect(x: page.maxX - margin - 34, y: on.clock + 11, width: 34, height: 34), isUp = sequence(first: window.hitTest(CGPoint(x: page.midX, y: page.midY), with: nil) ?? window, next: \.superview).lazy.compactMap { $0 as? UIScrollView }.contains { hasGone($0) } || scrollView(in: front.view).map { hasGone($0) } == true
        if !isUp { for thing in all where thing.it.traits.contains(.button) && thing.it.name != "Sweet Walk" && thing.at.maxY <= strip + 4 && thing.at.intersects(sun) { wrong("\u{201C}\(thing.it.name)\u{201D} lies on the mark: \(thing.at)") } }
        // One height for the buttons at the top, however the board came up.
        if let y = all.first(where: { Self.top.contains($0.it.name) && $0.it.traits.contains(.button) })?.at.midY {
            let usual = Self.heights[on.name, default: y]; Self.heights[on.name] = usual
            if abs(y - usual) > 1 { wrong("the buttons at the top are at \(y), and on other boards at \(usual)") }
        }
        // A sign, with its decision, fits on the screen. A longer board may scroll. On the smallest phone a sign with a runner on it may too, and so may everything there is to say on arrival.
        let isSign = ["1-", "3-", "4b-", "6-", "11-", "12-", "13-", "30-", "31-", "42-", "43-", "53-", "55-", "56-", "57-", "60-", "61-", "180-", "181-", "182-", "183-"].contains { name.hasPrefix($0) } && !(name.hasPrefix("13-") && on.size.height < 700)
        // The start screen does too, both cards of it, from the 6.1-inch phones up. So does which of two walks to keep.
        if isSign || ["5-start", "305-pick-one"].contains(name) && on.size.height > 800, !isLarge {
            // The bar at the foot is what a board ends above. It's looked at further down.
            for thing in all where thing.it.traits.contains(.button) && !Self.tabs.contains(thing.it.name) {
                if !open.insetBy(dx: -1, dy: -1).contains(thing.at) { wrong("\u{201C}\(thing.it.name)\u{201D} is off the screen: \(thing.at.minY) to \(thing.at.maxY) of \(open.maxY)") }
                for other in all where !other.it.isGroup && other.it.node !== thing.it.node && other.at.intersection(thing.at).height > 1 && other.at.intersection(thing.at).width > 1 {
                    // The big words say the minutes as well, so for VoiceOver they go round the ring below them, and the name of the place stands beside that. Then nothing may be painted on it, and a finger that feels for it has to find it and not the words.
                    if other.it.traits.contains(.header), !other.it.traits.contains(.button), other.at.width > page.width / 2 {
                        let spots = [CGPoint(x: thing.at.midX, y: thing.at.midY), CGPoint(x: thing.at.minX + 4, y: thing.at.minY + 4), CGPoint(x: thing.at.maxX - 4, y: thing.at.maxY - 4)]
                        let heard = spots.map { (window.accessibilityHitTest($0, event: nil) as? NSObject)?.accessibilityLabel }; if heard.contains(where: { $0 != thing.it.name }) { wrong("VoiceOver on \u{201C}\(thing.it.name)\u{201D} hears \(heard.map { $0 ?? "nothing" })") }
                        for clash in Drawn(window).clashes() { wrong(clash) }
                        continue
                    }
                    wrong("\u{201C}\(thing.it.name)\u{201D} and \u{201C}\(other.it.name)\u{201D} are on top of each other")
                }
            }
        }
        // With the walk that's next on top there's more than one of these phones has room for. The line about it, all of "Get me moving" and the button are in sight, and what they're in the mood for is a scroll away.
        if name == "300-the-next-walk", on.size.height > 800, !isLarge {
            for part in ["Get me moving", "Minutes to get there", "Find a walk"] {
                guard let it = all.first(where: { $0.it.name == part }) else { wrong("no \u{201C}\(part)\u{201D}"); continue }
                if !open.insetBy(dx: -1, dy: -1).contains(it.at) { wrong("\u{201C}\(part)\u{201D} isn't in sight: \(it.at.minY) to \(it.at.maxY) of \(open.maxY)") }
            }
        }
        // The day that's open stands under the month, as large as it takes. All of the month is in sight, on every screen, and from the 6.1-inch phones up so is the beginning of the day: its first hours, down to where it is by now.
        if name == "301-calendar", !isLarge, let model {
            let month = Date.now.formatted(Date.FormatStyle(locale: Locale(identifier: "en_US")).month(.wide)), days = all.filter { $0.it.traits.contains(.button) && $0.it.name.hasPrefix(month + " ") }, first = all.filter { $0.it.name.hasPrefix("Room for a walk") || $0.it.name.hasPrefix("Lemons, ") || $0.it.name.hasPrefix("Good bread") }.map { $0.at.minY }.min() ?? .infinity
            if days.count < 28 { wrong("only \(days.count) days in the month") }; for day in days where !open.insetBy(dx: -1, dy: -1).contains(day.at) { wrong("\u{201C}\(day.it.name)\u{201D} isn't in sight") }
            // Every hour is as tall as the next, so where now is follows from where the first thing of theirs or the first gap stands.
            let day = model.look(of: model.now), starts = (day.open.map(\.leave.lowerBound) + day.lines.filter { !$0.isTheirs }.map(\.time.start)).min().map { day.place(of: $0) } ?? 0, top = all.first { $0.it.traits.contains(.header) && $0.it.name.hasPrefix(month + " ") }.map(\.at.maxY) ?? .infinity
            let now = top + (first - top) * (day.now.map { day.place(of: $0) } ?? 0) / max(starts, 0.01)
            if on.size.height > 800, !(now < open.maxY) { wrong("the day isn't in sight down to now: it begins at \(top), it's \(now) by now, and the board ends at \(open.maxY)") }
        }
        // On a smaller one all of "Get me moving", the button and the field are in sight.
        if name == "5-start", !isLarge {
            for part in ["Get me moving", "Minutes to get there", "Find a walk", "What you're in the mood for"] {
                guard let it = all.first(where: { $0.it.name == part }) else { wrong("no \u{201C}\(part)\u{201D}"); continue }
                if !open.insetBy(dx: -1, dy: -1).contains(it.at) { wrong("\u{201C}\(part)\u{201D} isn't in sight: \(it.at.minY) to \(it.at.maxY) of \(open.maxY)") }
            }
        }
        // What's known later about a time comes in on a line that was kept for it, on every screen and in words of any size.
        if ["187-no-forecast-yet", "188-and-with-it"].contains(name) {
            let now = all.filter { it in it.it.traits.contains(.button) && ["Right now. ", "Later today", "Tomorrow"].contains { it.it.name.hasPrefix($0) } }.map { [$0.at.minY, $0.at.maxY, photo.words(in: $0.at)] }
            if now.count < 3 { wrong("\(now.count) times to pick from") }
            if name == "187-no-forecast-yet" { cards = now } else if zip(cards.joined(), now.joined()).contains(where: { abs($0 - $1) > 1 }) { wrong("the forecast moved the times from \(cards) to \(now)") }
        }
        // A tile that opened below all the others came into sight by itself, down to its field.
        if name == "2-last-tile", !isLarge {
            let field = all.first { $0.it.name == "Type your own" }?.at ?? .zero, end = all.first { $0.it.name == "Those get me out" }?.at.minY ?? 0
            if field.minY < strip || field.maxY > end { wrong("the tile that opened isn't in sight: its field is at \(field.minY) to \(field.maxY), between \(strip) and \(end)") }
        }
        // What it costs is in sight together with the button that says yes to it, on every screen and in words of any size.
        if let words = ["360-last-look": ["$9.50 at "], "361-last-look-square": ["$9.50 at "], "362-last-look-real": ["$9.50 at "], "63-another-price": ["$10.50 at "], "363-last-look-practice": ["$1.50 at "], "365-two-of-them": ["$19 at "]][name] {
            // The first time it says what the yes gets them, and after a new price that this one is fine.
            guard let yes = all.first(where: { $0.it.traits.contains(.button) && $0.it.name.contains(#/^(Have it ready, \$|Yes, \$[\d.]+ is fine$)/#) }), let terms = all.last(where: { thing in words.allSatisfy { thing.it.name.contains($0) } }) else { return wrong("no price beside the button that says yes") }
            if yes.at.maxY - terms.at.minY > open.maxY - strip { wrong("the price and its button don't fit on one screen: \(terms.at.minY) to \(yes.at.maxY)") }
            if !isLarge, terms.at.minY < strip || yes.at.maxY > open.maxY + 1 { wrong("the price and its button aren't in sight: \(terms.at.minY) to \(yes.at.maxY)") }
        }
        // What came after the suggestion is in the place that was kept for it, on the other side.
        if name == "142-found-out", !isLarge, let lead = model?.stall.current, !lead.tips.isEmpty, !lead.tips.contains(where: { tip in all.contains { $0.it.name.contains(tip.line) } }) { wrong("what came late never came up, and it was \(lead.tips.map(\.line))") }
        let isYes = { (thing: (it: Thing, at: CGRect)) in thing.it.traits.contains(.button) && (["I'll go", "I'm in, ask ", "Let's go, ask "].contains { thing.it.name.hasPrefix($0) } || thing.it.name == "Let's go") && thing.it.name != "I'll go after all" }
        // What else there is about a suggestion may be a scroll away. Saying yes to it never is, until they've asked for something better.
        if name != "41-better", !isLarge, let yes = all.first(where: isYes), !open.insetBy(dx: -1, dy: -1).contains(yes.at) {
            wrong("\u{201C}\(yes.it.name)\u{201D} is off the screen: \(yes.at.minY) to \(yes.at.maxY) of \(open.maxY)")
        }
        // The only suggestion there is, with no card beside it that says why, has the board to itself. It's a card in its own color, with the decision at its foot. That's the yes with two rows under it at most, one right below the other, down to the edge every board has.
        if let model, case .offer(let o) = model.stall.phase, model.stall.others.isEmpty, (o.dropped ?? []).isEmpty, let yes = all.first(where: isYes) {
            // On both of its sides, and the board beside it is the same as everywhere.
            if !photo.isPainted(Paint.page.groundColor, 1.5, page.midY) || !stride(from: 2, to: max(40, yes.at.minX), by: 0.5).contains(where: { photo.isPainted(o.paint.groundColor, $0, page.midY) }) { wrong("the only suggestion isn't a card in its own color") }
            if !isLarge, name != "41-better" {
                // After "Another time" their day is under it, and the decision goes down to that. It begins with which of the two days.
                let hasDay = model.stall.wish == .badTime && model.lets != nil, day = hasDay ? all.filter { $0.it.traits.contains(.button) && ["Today", "Tomorrow"].contains($0.it.name) && $0.at.minY > yes.at.midY }.map(\.at.minY).min() : nil
                if hasDay, day == nil { wrong("their day isn't under it") }
                // What there is to read on the back goes on behind its foot, and isn't a part of that.
                var end = yes.at.maxY, rows = 0
                for thing in all.filter({ $0.it.traits.contains(.button) && !Self.frame.contains($0.it.name) && $0.at.minY > yes.at.midY && $0.at.minY < day ?? .infinity }).filter({ heardInstead(of: $0.it) == nil }).sorted(by: { $0.at.minY < $1.at.minY }) {
                    if thing.at.minY > end - 1 { rows += 1 }
                    if thing.at.minY - end > 12 { wrong("there's a hole of \(thing.at.minY - end) in the decision, above \u{201C}\(thing.it.name)\u{201D}") }
                    end = max(end, thing.at.maxY)
                }
                if rows > 2 { wrong("\(rows) rows under the yes to the only suggestion") }
                if let day { if day - end > 20 { wrong("their day begins \(day - end) under the decision") }; end = max(end, all.map(\.at.maxY).max() ?? 0) }
                if open.maxY - end > 40 { wrong("the only suggestion stops \(open.maxY - end) above the foot of the board") }
            }
        }
        // Nothing of the system's own in the way it looks.
        if self.all(UIStepper.self, in: front.view).contains(where: { $0.window != nil }) { wrong("the system's stepper") }
        if self.all(UINavigationBar.self, in: front.view).contains(where: { $0.window != nil && !$0.isHidden && $0.alpha > 0 && $0.bounds.height > 0 }) { wrong("the system's bar at the top") }

        // What stays at the foot while a page scrolls takes a quarter of the screen at most, however large the text is. A keyboard would count too.
        if !self.all(UIView.self, in: front.view).contains(where: \.isFirstResponder), let foot = self.all(UIScrollView.self, in: front.view).filter({ $0.window != nil }).map({ $0.adjustedContentInset.bottom - on.bar }).max(), foot > page.height / 4 { wrong("what stays at the foot takes \(foot) of \(page.height)") }
        // The bar at the foot covers nothing: a page ends above it, all four of its parts are whole and large enough for a finger, and it stays clear of the line at the bottom of the screen.
        if let top = tabs {
            let bar = all.filter { Self.tabs.contains($0.it.name) && $0.it.traits.contains(.button) }
            if bar.count != (model?.circle == nil ? 3 : 4) || bar.contains(where: { $0.at.width < 44 || $0.at.height < 44 || !whole.insetBy(dx: -1, dy: -1).contains($0.at) || abs($0.at.midY - bar[0].at.midY) > 1 }) { wrong("the bar at the foot is \(bar.map { "\($0.it.name) at \($0.at)" })") }
            // A row of cards is measured for as long as its board is the one that's up. Under a plan that has just covered it, it's still there for a moment. With very large words the cards are taller than the screen, and then it's the board that scrolls and ends above the bar.
            let scrolls = { (it: UIScrollView) in it.contentSize.height > it.bounds.height - it.adjustedContentInset.top - it.adjustedContentInset.bottom + 1 }
            let hasRow = things.contains { $0.traits.contains(.button) && $0.value.wholeMatch(of: /\d of \d/) != nil }, isRow = { (it: UIView) in sequence(first: it, next: \.superview).dropFirst().contains { ($0 as? UIScrollView).map { !hasRow || scrolls($0) } ?? false } }
            for page in self.all(UIScrollView.self, in: front.view) where page.window != nil && page.bounds.height > on.size.height / 2 && !isRow(page) { let end = page.convert(page.bounds, to: nil).maxY - page.adjustedContentInset.bottom; if end > top + 1 { wrong("the page ends at \(end), and the bar at the foot begins at \(top)") } }
        }
        // The ways to sign in stand one under the other, all as wide as each other and as tall while each has one line, and the way past them is on the same board, below them all.
        let ways = all.filter { $0.it.traits.contains(.button) && Member.Through.allCases.map(\.button).contains($0.it.name) }.map(\.at).sorted { $0.minY < $1.minY }
        if ways.count > 1, ways.count == model?.account?.shown.count, let first = ways.first, let last = ways.last {
            if ways.contains(where: { abs($0.minX - first.minX) > 1 || abs($0.width - first.width) > 1 || !isLarge && abs($0.height - first.height) > 1 }) || zip(ways, ways.dropFirst()).contains(where: { $0.maxY > $1.minY }) { wrong("the ways to sign in aren't the same size, one under the other: \(ways)") }
            if let past = all.first(where: { $0.it.traits.contains(.button) && ["Use as a guest", "Stay a guest"].contains($0.it.name) })?.at, past.minY < last.maxY - 1, !isLarge { wrong("the way past signing in is at \(past), and the last way in at \(last)") }
        }
        // Why it didn't work came into sight by itself, above the buttons that are the way on.
        // What somebody would miss as a guest is a board of its own. That one is about them, and no longer about what didn't work.
        if let words = model?.words, let failed = model?.account?.failed, !isLarge, !all.contains(where: { $0.it.name == "Continue as a guest" }) {
            let foot = all.filter { ["Try again", "Use as a guest", "Stay a guest"].contains($0.it.name) && $0.it.traits.contains(.button) }.map(\.at.minY).min() ?? open.maxY, said = all.first { $0.it.name == words.trouble(failed.why, failed.want, through: failed.through) }?.at ?? .zero
            if said.minY < strip || said.maxY > foot { wrong("why it didn't work isn't in sight: \(said.minY) to \(said.maxY), between \(strip) and \(foot)") }
        }
        // Every map is Apple's, and it fills its card. All that's on it is in sight, and Apple's logo and its link are whole, inside the round corners, with nothing of ours on them.
        for (was, map) in maps {
            guard let map else { wrong("a map that never came up"); continue }
            func at(_ view: UIView) -> CGRect { view.convert(view.bounds, to: nil) }
            // On the back of a card there may be so much to decide that the map goes on under the foot. Then it's brought up above that first, as a finger would.
            let own = sequence(first: map as UIView, next: \.superview).lazy.compactMap { $0 as? UIScrollView }.first { _ in true }, foot = own.map { at($0).maxY - $0.adjustedContentInset.bottom } ?? open.maxY, up = foot < open.maxY - 20 ? max(0, was.maxY - foot) : 0, card = was.offsetBy(dx: 0, dy: -up)
            func move(_ y: CGFloat) { if let own, up > 0 { own.setContentOffset(CGPoint(x: own.contentOffset.x, y: own.contentOffset.y + y), animated: false) } }
            move(up); defer { move(-up) }; if up > 0 { try await Task.sleep(for: .milliseconds(300)) }
            func part(_ name: String) -> UIView? { self.all(UIView.self, in: map).first { "\(type(of: $0))".contains(name) } }
            if abs(at(map).minX - card.minX) > 1 || abs(at(map).maxX - card.maxX) > 1 || abs(at(map).height - card.height) > 1 { wrong("the map at \(at(map)) doesn't fill its card at \(card)") }
            let pins = map.annotations.map { ($0 as any MKAnnotation).coordinate }.map { map.convert($0, toPointTo: nil) }.map { CGRect(x: $0.x, y: $0.y, width: 0, height: 0).insetBy(dx: -23, dy: -23) }
            // Apple itself only shows the link at half its strength.
            guard let link = part("AttributionLabel"), let logo = part("AppleLogo"), !link.isHidden, !logo.isHidden, link.alpha >= 0.5, logo.alpha == 1 else { wrong("a map without Apple's logo or its link"); continue }
            let shape = UIBezierPath(roundedRect: card, cornerRadius: Corner.tile)
            for (name, it) in [("logo", at(logo)), ("link", at(link))] {
                if ![CGPoint(x: it.minX, y: it.minY), CGPoint(x: it.minX, y: it.maxY), CGPoint(x: it.maxX, y: it.minY), CGPoint(x: it.maxX, y: it.maxY)].allSatisfy(shape.contains) { wrong("Apple's \(name) at \(it) is cut by the card at \(card)") }
                for pin in pins where pin.intersects(it) { wrong("a pin at \(pin) lies on Apple's \(name) at \(it)") }
            }
            for pin in pins where !card.contains(pin) { wrong("a pin at \(pin) is out of sight on the map at \(card)") }
            // VoiceOver hears what it's a map of and stops at Apple's link. The streets and the pins aren't gone through: what they say is beside it. A page goes on under the bar at the foot, and that isn't on the map.
            let stops = things.filter { card.contains($0.frame.offsetBy(dx: -corner.x, dy: -corner.y)) && !$0.name.hasPrefix("A map of") && !Self.frame.contains($0.name) }
            if stops.count != 1 || stops.first?.traits.contains(.link) != true { wrong("on a map VoiceOver stops at \(stops.map(\.name))") }
            if nameless(on: map) > 0 { wrong("\(nameless(on: map)) pins on a map don't say which place they are") }
            // The map itself hears a tap on its link. So nothing of ours may be between that and the finger, and our own taps leave that corner alone.
            let middle = CGPoint(x: at(link).midX, y: at(link).midY), taps = Taps.Ours()
            if open.contains(at(link)), middle.y > strip, window.hitTest(middle, with: nil)?.isDescendant(of: map) != true { wrong("a finger on Apple's link gets \(window.hitTest(middle, with: nil).map { "\(type(of: $0))" } ?? "nothing")") }
            // Whoever goes over the screen with a finger and listens hears what it's a map of, and nothing of ours in Apple's corner. What Apple says there is Apple's: a plain map of its own answers "Map", also on the link.
            func heard(_ x: CGFloat, _ y: CGFloat) -> NSObject? { window.accessibilityHitTest(CGPoint(x: x, y: y), event: nil) as? NSObject }
            if open.contains(at(link)), middle.y > strip, heard(middle.x, middle.y)?.accessibilityLabel?.hasPrefix("A map of") == true { wrong("VoiceOver on Apple's link hears what it's a map of") }
            if open.contains(card), card.midY > strip, heard(card.midX, card.midY)?.accessibilityLabel?.hasPrefix("A map of") != true { wrong("VoiceOver in the middle of a map hears \(heard(card.midX, card.midY).map { "\($0.accessibilityLabel ?? "") (\(type(of: $0)))" } ?? "nothing")") }
            for it in [link, logo] where [CGPoint(x: 1, y: 1), CGPoint(x: it.bounds.midX, y: it.bounds.midY), CGPoint(x: it.bounds.maxX - 1, y: it.bounds.maxY - 1)].contains(where: { taps.gestureRecognizer(UITapGestureRecognizer(), shouldReceive: Touch(it.convert($0, to: map), on: map)) }) { wrong("our taps take a finger on Apple's own corner of the map") }
            for (x, y) in [(0.5, 0.5), (0.03, 0.05), (0.97, 0.05), (0.97, 0.95)] where !taps.gestureRecognizer(UITapGestureRecognizer(), shouldReceive: Touch(CGPoint(x: map.bounds.width * x, y: map.bounds.height * y), on: map)) { wrong("a tap on the map at \(x), \(y) is nobody's") }
        }
    }
    /// What a finger that listens hears where something is, if that's anything else. Nil when it finds it.
    /// The big words go round the ring and the place's name on purpose, and say so with an area of their own. Their middle can be the name then, or nothing, so they're felt for all over that area.
    /// The name and the lines under it stand within the frame of the words. There a finger has to hear those, and each of them is listened for by itself.
    private func heardInstead(of thing: Thing) -> String? {
        guard let window else { return "nothing" }
        let corner = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).origin, at = thing.frame, middle = CGPoint(x: at.midX, y: at.midY); var spots = [middle]
        let within = !thing.traits.contains(.header) || thing.traits.contains(.button) || at.width < on.size.width / 2 ? [] : things.filter { $0.node !== thing.node && !$0.isGroup && at.contains($0.frame) }.map(\.frame)
        if let own = thing.node.accessibilityPath, !own.contains(middle) || within.contains(where: { $0.contains(middle) }) { spots = (1..<12).flatMap { x in (1..<12).map { CGPoint(x: at.minX + at.width * CGFloat(x) / 12, y: at.minY + at.height * CGFloat($0) / 12) } }.filter { spot in own.contains(spot) && !within.contains { $0.contains(spot) } } }
        guard !spots.isEmpty else { return "nothing" }
        for spot in spots {
            let heard = window.accessibilityHitTest(CGPoint(x: spot.x - corner.x, y: spot.y - corner.y), event: nil) as? NSObject
            if heard !== thing.node, heard?.accessibilityLabel != thing.name { return (heard?.accessibilityLabel ?? "nothing") + " at \(Int(spot.x - at.minX)), \(Int(spot.y - at.minY)) of \(Int(at.width)) by \(Int(at.height))" }
        }
        return nil
    }
    /// The same with the page moved until it's at that height, or as near to it as the page goes. After that the page is back where it was. With a keyboard up it's halfway down what that and the button over it leave of the page.
    private func heardInstead(of thing: Thing, at height: CGFloat) async throws -> String? {
        guard let window, let page = front?.view, let scroll = scrollView(in: page) else { return heardInstead(of: thing) }
        let part = scroll.convert(scroll.bounds, to: nil), height = min(height, (max(on.clock + Bar.height, part.minY) + part.maxY - scroll.adjustedContentInset.bottom) / 2)
        let was = scroll.contentOffset, top = -scroll.adjustedContentInset.top, most = max(top, scroll.contentSize.height + scroll.adjustedContentInset.bottom - scroll.bounds.height)
        let here = thing.frame.midY - UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).minY, way = min(most, max(top, was.y + here - height)) - was.y
        scroll.setContentOffset(CGPoint(x: was.x, y: was.y + way), animated: false); try await Task.sleep(for: .milliseconds(200))
        // A board that has just brought something into sight holds it there, until a finger has the page.
        if abs(scroll.contentOffset.y - was.y - way) > 1 { scroll.delegate?.scrollViewWillBeginDragging?(scroll); scroll.setContentOffset(CGPoint(x: was.x, y: was.y + way), animated: false); scroll.delegate?.scrollViewDidEndDragging?(scroll, willDecelerate: false); try await Task.sleep(for: .milliseconds(200)) }
        let now = things.first { $0.node === thing.node } ?? things.filter { $0.name == thing.name }.min { abs($0.frame.midY + way - thing.frame.midY) < abs($1.frame.midY + way - thing.frame.midY) }, heard = now.map { heardInstead(of: $0) } ?? "nothing, it's gone"
        scroll.setContentOffset(was, animated: false); try await Task.sleep(for: .milliseconds(200)); return heard
    }
    /// Until nothing has moved for a while.
    func rest() async throws {
        var before: [CGRect] = [], same = 0
        for _ in 0..<50 where same < 4 { let now = things.map(\.frame); same = now == before ? same + 1 : 0; before = now; try await Task.sleep(for: .milliseconds(80)) }
    }
    /// The same, once whatever was tapped has had the time to begin. And until the maps are up.
    private func settle() async throws {
        try await Task.sleep(for: .seconds(0.9)); try await rest()
        // A map comes up once its board hangs still.
        if await wait(20, for: { hasMaps }) { try await Task.sleep(for: .milliseconds(400)) }
    }
    /// The whole screen as it looks on the device, once everything has stopped moving and the maps are up. Apple's streets come over the net, so they're on it or they aren't.
    func look() async throws -> UIImage {
        guard let window else { throw Missed("Nothing is open") }
        try await Task.sleep(for: .seconds(1.2))
        guard await wait(60, for: { hasMaps }) else { throw Missed("The map never came") }
        try await Task.sleep(for: .milliseconds(300))
        let format = UIGraphicsImageRendererFormat(), screen = CGRect(origin: .zero, size: on.size); format.scale = 3
        return UIGraphicsImageRenderer(size: on.size, format: format).image { _ in window.drawHierarchy(in: screen, afterScreenUpdates: true) }
    }
    /// The same, to look at point by point.
    func photo() async throws -> Photo { _ = try await look(); return Photo(window!, size: on.size, page: CGRect(origin: .zero, size: on.size)) }
}

/// A finger on a map.
private final class Touch: UITouch {
    private let at: CGPoint, map: UIView
    init(_ at: CGPoint, on map: UIView) { self.at = at; self.map = map; super.init() }
    override var view: UIView? { map }
    override func location(in view: UIView?) -> CGPoint { map.convert(at, to: view) }
}

/// What's on the screen, point by point.
@MainActor struct Photo {
    private let bytes: [UInt8], wide: Int, high: Int
    /// The bare board or page: the commonest color there is in the left margin, where nothing is ever painted.
    private var ground = SIMD3<Int>.zero
    init(_ window: UIWindow, size: CGSize, page: CGRect) {
        wide = Int(size.width) * 2; high = Int(size.height) * 2
        let format = UIGraphicsImageRendererFormat(); format.scale = 2
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in window.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: true) }.cgImage!
        var bytes = [UInt8](repeating: 0, count: wide * high * 4)
        CGContext(data: &bytes, width: wide, height: high, bitsPerComponent: 8, bytesPerRow: wide * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!.draw(image, in: CGRect(x: 0, y: 0, width: wide, height: high))
        self.bytes = bytes
        ground = Dictionary(grouping: stride(from: page.minY + 60, to: page.maxY - 60, by: 3).map { color(page.minX + 12, $0) }) { $0 }.max { $0.value.count < $1.value.count }!.key
    }
    private func color(_ x: CGFloat, _ y: CGFloat) -> SIMD3<Int> {
        let i = (min(high - 1, max(0, Int(y * 2))) * wide + min(wide - 1, max(0, Int(x * 2)))) * 4
        return SIMD3(Int(bytes[i]), Int(bytes[i + 1]), Int(bytes[i + 2]))
    }
    /// How many points of this part look different in another picture.
    func differs(from other: Photo, in part: CGRect) -> Int {
        stride(from: part.minY, to: part.maxY, by: 1).reduce(0) { all, y in all + stride(from: part.minX, to: part.maxX, by: 1).count { x in let d = color(x, y) &- other.color(x, y); return max(abs(d.x), abs(d.y), abs(d.z)) > 40 } }
    }
    /// Whether that's the color it's all painted on.
    func isOn(_ hex: UInt32) -> Bool { let d = SIMD3(Int(hex >> 16 & 255), Int(hex >> 8 & 255), Int(hex & 255)) &- ground; return max(abs(d.x), abs(d.y), abs(d.z)) < 6 }
    /// Where the words on a card begin: the first row with something on it that isn't the card's own color.
    func words(in card: CGRect) -> CGFloat {
        let own = color(card.minX + 8, card.midY)
        return stride(from: card.minY + 4, to: card.maxY, by: 0.5).first { y in stride(from: card.minX + 24, to: card.minX + 90, by: 0.5).contains { let d = color($0, y) &- own; return max(abs(d.x), abs(d.y), abs(d.z)) > 40 } } ?? card.maxY
    }
    /// How much of this part has the board's own color, from 0 to 1.
    func bare(in part: CGRect) -> Double {
        let all = stride(from: part.minY + 0.5, to: part.maxY, by: 0.5).flatMap { y in stride(from: part.minX, to: part.maxX, by: 0.5).map { x in let d = color(x, y) &- ground; return max(abs(d.x), abs(d.y), abs(d.z)) < 12 } }
        return Double(all.count { $0 }) / Double(max(1, all.count))
    }
    /// Whether this point has that color.
    func isPainted(_ ink: Color, _ x: CGFloat, _ y: CGFloat) -> Bool {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0; UIColor(ink).getRed(&r, green: &g, blue: &b, alpha: nil)
        let d = color(x, y) &- SIMD3(Int(r * 255), Int(g * 255), Int(b * 255)); return max(abs(d.x), abs(d.y), abs(d.z)) < 12
    }
}
