import SweetWalkCore
import SwiftUI
import Testing
@testable import SweetWalk

/// What moves by itself, and what mustn't: with Reduce Motion nothing travels, and nothing that comes up by itself gets under a finger.
/// These watch the real board and look at the pictures in between.
@Suite(.serialized) @MainActor struct MotionTests {
    @Test func withReduceMotionTheyFadeWhereTheyAre() async throws {
        let stage = try Rig("offer", still: true); defer { stage.close() }
        for (move, make) in [("yes", { await $0.yes() }), ("leaving", { $0.setOff() }), ("arriving", { $0.arrive() }), ("a new board", { $0.say(.sweet) })] as [(String, (StallModel) async -> Void)] {
            let seen = try await stage.watch(make)
            #expect(seen.travel < 20 && !seen.between.isEmpty, "\(move): \(seen.travel) out of place at \(seen.place), in \(seen.between.count) pictures")
        }
    }
}

extension MotionTests {
    @Test func withReduceMotionAFirstScreenFadesIn() async throws {
        let stage = try Rig("first", still: true); defer { stage.close() }; try await Task.sleep(for: .seconds(1.6))
        let before = stage.look(); try stage.press("Get started"); let seen = try await stage.film(1.6).map(\.picture)
        #expect(Rig.Seen(before: before, between: seen, after: try #require(seen.last), buttons: stage.buttons()).travel < 20); #expect(seen.last != before, "it's there")
    }
    /// The finger on "How it works" and the rays of YOU'RE READY move by themselves. With Reduce Motion they don't, and the rays are all there from the start. The last board stands still once it's done.
    @Test(arguments: ["how", "how2", "how3", "ready"], [false, true]) func whatMovesByItselfStandsStillWithReduceMotion(_ scene: String, _ still: Bool) async throws {
        let stage = try Rig(scene, still: still); defer { stage.close() }; try await Task.sleep(for: .seconds(0.7))
        let seen = try await stage.film(2.4).map(\.picture); #expect(seen.contains { $0 != seen[0] } != still, "\(scene)")
        if scene == "ready" { let after = try await stage.film(0.6).map(\.picture); #expect(after.allSatisfy { $0 == after[0] }, "one burst, and then it's still") }
    }
}

/// The bar at the foot goes to a part of the app at once.
extension MotionTests {
    @Test(arguments: [false, true]) func aTabIsJustThere(_ still: Bool) async throws {
        let stage = try Rig("start", still: still); defer { stage.close() }; try await Task.sleep(for: .seconds(1.6))
        func far(_ a: Rig.Picture, _ b: Rig.Picture) -> Int { a.points.indices.count { let d = a.points[$0] &- b.points[$0]; return max(abs(d.x), abs(d.y), abs(d.z)) > 24 } }
        for tab in ["Settings", "Home"] {
            let before = stage.look(); try stage.press(tab); let seen = try await stage.film(1).map(\.picture), last = try #require(seen.last)
            #expect(far(before, last) > 400, "\(tab) is there")
            // The words in the field on Home change by themselves, so a few points may differ.
            #expect(seen.allSatisfy { far($0, before) < 250 || far($0, last) < 250 }, "\(tab): nothing in between")
        }
    }
}

/// The first suggestion ever shows that it has another side.
extension MotionTests {
    /// It turns a little and back by itself, once. Not under a finger, and not with Reduce Motion.
    /// Its back does the same, once, so people know that it turns back.
    @Test(arguments: [false, true]) func andSoDoesItsBack(_ still: Bool) async throws {
        let stage = try Rig("offer", "-peek", still: still); defer { stage.close() }; try await Task.sleep(for: .seconds(1.2)); try stage.press("What's there?"); try await Task.sleep(for: .seconds(1.2)); #expect(stage.model.stall.mayShowTheWayBack)
        let seen = try await stage.film(Moment.still + 2.4), last = try #require(seen.last).picture
        let most = seen.map { shot in shot.picture.points.indices.count { far(shot.picture.points[$0], last.points[$0]) } }.max() ?? 0
        if still { #expect(most < 250 && stage.model.stall.mayShowTheWayBack, "\(most) points moved") } else { #expect(most > 400, "it never turned: \(most)"); #expect(!stage.model.stall.mayShowTheWayBack); let after = try await stage.film(1.5).map(\.picture); #expect(after.allSatisfy { $0 == last }, "once") }
    }
    @Test(arguments: ["alone", "touched", "still", "again"]) func theFirstCardEverTurnsALittle(_ how: String) async throws {
        let stage = try Rig("offer", how == "again" ? "-still" : "-peek", still: how == "still"); defer { stage.close() }; try await Task.sleep(for: .seconds(1.2)); let mayShow = stage.model.stall.mayShowItsBack
        if how == "touched" {
            func ears(_ view: UIView) -> [UIGestureRecognizer] { (view.gestureRecognizers ?? []) + view.subviews.flatMap(ears) }
            let ear = try #require(ears(stage.window).first { $0 is Touched.Ear }, "nothing hears a finger"); #expect(ear.isEnabled); ear.touchesBegan([UITouch()], with: UIEvent())
        }
        let seen = try await stage.film(Moment.still + 2.4), last = try #require(seen.last).picture
        /// How much of the board is somewhere else.
        let moved = seen.map { shot in shot.picture.points.indices.count { i in let d = shot.picture.points[i] &- last.points[i]; return max(abs(d.x), abs(d.y), abs(d.z)) > 40 } }, most = moved.max() ?? 0
        #expect(mayShow == (how != "again"))
        if how == "alone" { #expect(most > 400, "it never turned: \(most)"); #expect(!stage.model.stall.mayShowItsBack, "and it's not the first any more"); let after = try await stage.film(1.5).map(\.picture); #expect(after.allSatisfy { $0 == last }, "once") }
        else { #expect(most < 250, "\(how): \(most) points moved"); #expect(stage.model.stall.mayShowItsBack == mayShow, "\(how)") }
    }
}

/// A card turns over where it lies.
extension MotionTests {
    private func far(_ a: SIMD3<Int16>, _ b: SIMD3<Int16>) -> Bool { let d = a &- b; return max(abs(d.x), abs(d.y), abs(d.z)) > 24 }
    /// Some of them look for something first, once the app is opened. A map comes up once its board hangs still.
    private func isUp(_ stage: Rig) async throws { await stage.model.wake(); for _ in 0..<80 where stage.buttons().isEmpty { try await Task.sleep(for: .milliseconds(100)) }; try await Task.sleep(for: .seconds(2.4)) }
    /// While it's on its way round nothing else moves or changes its color: not the bar at the top, not the menu, and not the dots under a row of cards. The board shows on both sides of it. With Reduce Motion it fades, and its edge stays where it was.
    @Test(arguments: ["two-fit", "offer", "going"], [false, true]) func onlyTheCardIsOnItsWayRound(_ scene: String, _ still: Bool) async throws {
        let stage = try Rig(scene, still: still); defer { stage.close() }; try await isUp(stage); let before = stage.look(), high = stage.size.high
        // The button that turns it is under the last solid one, and the card ends right below that.
        let foot = Int(try #require(stage.buttons().map(\.maxY).max())) + 20, around = Array(0..<34 * 120) + Array(foot * 120..<high * 120)
        try stage.press("What's there?"); let seen = try await stage.film(1.3).map(\.picture), last = try #require(seen.last), moved = seen.map { shot in around.count { far(shot.points[$0], before.points[$0]) } }
        #expect(moved.max() ?? 0 < 12, "\(moved.max() ?? 0) points round it changed")
        // How much of the line under the top of the card isn't what's behind it. Both sides have their color there, and no words.
        let ground = scene == "two-fit" ? [16, 8, 0].map { Int16(Paint.brand.ground >> $0 & 255) } : (0..<3).map { before.points[34 * 120 + 1][$0] }, y = high * 45 / 100, whole = (0..<120).count { far(last.points[y * 120 + $0], SIMD3(ground)) }
        #expect(whole > 90, "the back is \(whole) of 120 wide"); if still { #expect(seen.contains { $0 != before && $0 != last }, "it fades") }
        // Where it begins on the left. How much of that line is painted says nothing here: a place with a long name has letters on it, in the board's own color.
        func edge(_ shot: Rig.Picture) -> Int { (0..<120).first { far(shot.points[y * 120 + $0], SIMD3(ground)) } ?? 120 }
        if scene == "two-fit" { let start = edge(before), edges = seen.map(edge); if still { #expect(edges.allSatisfy { abs($0 - start) <= 1 }, "it began at \(start) and got narrower: \(edges)") } else { #expect(edges.contains { $0 > start + 10 }, "one that turns has to move it: \(start), then \(edges)") } }
    }
    /// Said from the back, a yes spreads over the back. The front doesn't come up for a moment first.
    @Test(arguments: ["two-fit", "offer"]) func aYesFromTheBackSpreadsOverIt(_ scene: String) async throws {
        let stage = try Rig(scene); defer { stage.close() }; try await isUp(stage); try stage.press("What's there?"); try await Task.sleep(for: .seconds(1.2)); _ = try #require(stage.place(of: "I'll go"), "no yes on the back"); let name = scene
        let seen = try await stage.watch { await $0.yes() }, before = seen.before.points; #expect(seen.between.count > 2, "\(name): \(seen.between.count) pictures in between")
        // Near the top of the card, where there are no words: what was there, what comes, or some of each at the edge of the paint.
        let spot = 40 * 120 + 12, was = before[spot], now = seen.after.points[spot], odd = seen.between.map { $0.points[spot] }.filter { c in !(0...20).contains { n in (0..<3).allSatisfy { abs(Int(c[$0]) - (Int(was[$0]) * (20 - n) + Int(now[$0]) * n) / 20) < 14 } } }
        #expect(odd.isEmpty, "\(name): something else came up first: \(odd), between \(was) and \(now)")
    }
}

/// Saying sweet to a friend.
extension MotionTests {
    /// With Reduce Motion it fades in over what the walk was for, and the card stays as tall as it was, or the button would slip away from under the finger.
    @Test func withReduceMotionSweetFadesInWhereItIs() async throws {
        let stage = try Rig("start", still: true); defer { stage.close() }; try await Task.sleep(for: .seconds(1.6)); try stage.press("Friends"); try await Task.sleep(for: .seconds(2))
        let before = stage.look(); try stage.press("Say sweet!"); let after = try #require(try await stage.film(1.8).last).picture
        // Two things on the board change: the letters on the card, and under them what the button says.
        let rows = (0..<stage.size.high).filter { y in (0..<120).contains { x in let d = before.points[y * 120 + x] &- after.points[y * 120 + x]; return max(abs(d.x), abs(d.y), abs(d.z)) > 24 } }
        let blocks = rows.reduce(into: [ClosedRange<Int>]()) { all, y in if let last = all.last, y <= last.upperBound + 3 { all[all.count - 1] = last.lowerBound...y } else { all.append(y...y) } }
        #expect(blocks.count == 2, "these rows changed: \(blocks)")
    }
}

/// What goes with the moments and is in none of the pictures.
extension MotionTests {
    /// iOS asks about reminders right across the screen. So it waits until the rays have gone round and the plan is still, and whoever has set off by then isn't asked at all.
    @Test(arguments: [false, true]) func remindersAreAskedAboutOnceThePlanIsStill(_ leaves: Bool) async throws {
        let stage = try Rig("offer"), clock = ContinuousClock(); defer { stage.close() }
        try await Task.sleep(for: .seconds(1.2)); await stage.model.yes(); let said = clock.now
        if leaves { stage.model.setOff() }
        while !stage.model.hasAskedToRemind, clock.now - said < .seconds(4) { try await Task.sleep(for: .milliseconds(30)) }
        #expect(stage.model.hasAskedToRemind != leaves)
        if !leaves { #expect(clock.now - said > .seconds(Moment.going.lasts + 0.7), "it came \(clock.now - said) after \u{201C}I'll go\u{201D}") }
    }
    /// "Invite a friend" can turn into "Have it ready" under a finger that was on its way. So a button that has just changed takes no taps for half a second, and one that was there from the start takes them at once.
    @Test func aButtonThatHasJustChangedTakesNoTaps() async throws {
        let offer = Offer(), clock = ContinuousClock(); var seen: [(takesTaps: Bool, at: ContinuousClock.Instant)] = []
        let window = UIWindow(windowScene: try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)); defer { window.isHidden = true }
        window.rootViewController = UIHostingController(rootView: Changing(offer: offer) { seen.append(($0, clock.now)) }); window.makeKeyAndVisible()
        func wait(for n: Int) async throws { let end = clock.now + .seconds(5); while seen.count < n, clock.now < end { try await Task.sleep(for: .milliseconds(20)) } }
        try await wait(for: 1); try await Task.sleep(for: .seconds(0.7)); #expect(seen.map(\.takesTaps) == [true])
        offer.price = 1200; try await wait(for: 3); try #require(seen.map(\.takesTaps) == [true, false, true], "\(seen.map(\.takesTaps))")
        #expect(seen[2].at - seen[1].at > .seconds(Moment.steady - 0.05))
    }
}
@MainActor @Observable private final class Offer { var price: Int? }
private struct Changing: View {
    let offer: Offer, seen: (Bool) -> Void
    var body: some View { Inside(seen: seen).steady(offer.price) }
    private struct Inside: View {
        let seen: (Bool) -> Void
        @Environment(\.isEnabled) private var takesTaps
        var body: some View { Color.clear.onChange(of: takesTaps, initial: true) { seen(takesTaps) } }
    }
}

/// The app in a window of its own, photographed small.
@MainActor private final class Rig {
    /// Red, green and blue for every point.
    struct Picture: Equatable {
        var points: [SIMD3<Int16>]
    }
    struct Seen {
        var before: Picture, between: [Picture], after: Picture
        /// Where the buttons are once it's up, in points of the picture, and the bar at the foot if it has only just come up.
        var buttons: [CGRect]
        /// Points that are neither what was there before, nor what comes after, nor a blend of the two, in the picture that has the most.
        /// A button that has just come up takes no taps yet, and until it does, it's painted another way with the board's two colors. So where it will be, and a point round it, any blend of those two is right.
        /// A bar at the foot that wasn't there before fades in over a board that's fading in itself, so that board shows through. One that was there already has to change with it.
        var astray: [Int] {
            let ground = after.points[122]; var low = before.points.indices.map { pointwiseMin(before.points[$0], after.points[$0]) }, high = before.points.indices.map { pointwiseMax(before.points[$0], after.points[$0]) }
            for button in buttons {
                let paint = after.points[Int(button.midY) * 120 + Int(button.minX) + 2]
                for y in max(0, Int(button.minY) - 1)...min(low.count / 120 - 1, Int(button.maxY) + 1) { for i in (y * 120 + max(0, Int(button.minX) - 1))...(y * 120 + min(119, Int(button.maxX) + 1)) {
                    low[i] = pointwiseMin(low[i], pointwiseMin(ground, paint)); high[i] = pointwiseMax(high[i], pointwiseMax(ground, paint))
                } }
            }
            return between.map { p in p.points.indices.filter { any(p.points[$0] .< low[$0] &- 24) || any(p.points[$0] .> high[$0] &+ 24) } }.max { $0.count < $1.count } ?? []
        }
        var travel: Int { astray.count }
        /// Roughly where they are, in a picture 120 points wide.
        var place: String {
            guard let first = astray.first, let last = astray.last else { return "nowhere" }
            let xs = astray.map { $0 % 120 }
            return "x \(xs.min()!) to \(xs.max()!), y \(first / 120) to \(last / 120)"
        }
    }
    let model: StallModel, window: UIWindow, size: (wide: Int, high: Int)
    private static var watched = 0

    init(_ scene: String, _ extra: String..., still: Bool = false) throws {
        model = try #require(Staged.model(["-staged", scene] + extra))
        window = UIWindow(windowScene: try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene))
        let host = UIHostingController(rootView: RootView(model: model, still: still))
        window.rootViewController = host; host.view.backgroundColor = .magenta; window.backgroundColor = .magenta
        window.makeKeyAndVisible(); window.layoutIfNeeded()
        size = (120, Int(120 * window.bounds.height / window.bounds.width))
    }
    func close() { window.isHidden = true }

    func look() -> Picture {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let frame = CGRect(x: 0, y: 0, width: size.wide, height: size.high)
        let image = UIGraphicsImageRenderer(bounds: frame, format: format).image { _ in window.drawHierarchy(in: frame, afterScreenUpdates: false) }.cgImage!
        var bytes = [UInt8](repeating: 0, count: size.wide * size.high * 4)
        let page = CGContext(data: &bytes, width: size.wide, height: size.high, bitsPerComponent: 8, bytesPerRow: size.wide * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        page.draw(image, in: frame)
        return Picture(points: stride(from: 0, to: bytes.count, by: 4).map { SIMD3(Int16(bytes[$0]), Int16(bytes[$0 + 1]), Int16(bytes[$0 + 2])) })
    }
    /// Photographs the board for so many seconds, whatever it does.
    func film(_ seconds: Double) async throws -> [(at: Double, picture: Picture)] {
        var all: [(at: Double, picture: Picture)] = []; let start = Date.now
        while Date.now < start + seconds { all.append((Date.now.timeIntervalSince(start), look())); try await Task.sleep(for: .milliseconds(16)) }
        return all
    }
    /// Presses a button by its name, the way VoiceOver does.
    func press(_ name: String) throws {
        func find(_ node: NSObject) -> NSObject? {
            if node.accessibilityElementsHidden { return nil }
            if node.isAccessibilityElement, node.accessibilityTraits.contains(.button), node.accessibilityLabel == name { return node }
            return ((node.accessibilityElements ?? []) + ((node as? UIView)?.subviews ?? [])).lazy.compactMap { ($0 as? NSObject).flatMap(find) }.first
        }
        #expect(try #require(find(window), "no button called \(name)").accessibilityActivate())
    }
    /// Every painted button on the board, as wide as the board is.
    func buttons() -> [CGRect] { places { $0.accessibilityFrame.width > window.bounds.width / 2 } }
    /// The button whose name begins like that.
    func place(of name: String) -> CGRect? { places { $0.accessibilityLabel?.hasPrefix(name) == true }.first }
    /// The bar at the foot, with its rim, on a board that has one.
    func bar() -> [CGRect] {
        let all = places { ["Home", "Friends", "Profile", "Settings"].contains($0.accessibilityLabel) && $0.accessibilityFrame.midY > window.bounds.height / 2 }, rim = 4 * 120 / window.bounds.width
        return all.first.map { [all.reduce($0) { $0.union($1) }.insetBy(dx: -rim, dy: -rim)] } ?? []
    }
    /// Where the buttons are that this is true of, in points of the picture.
    private func places(_ isOne: (NSObject) -> Bool) -> [CGRect] {
        var all: [CGRect] = []; let small = 120 / window.bounds.width, open = CGRect(x: 0, y: 0, width: 119, height: CGFloat(size.high - 1)), corner = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).origin
        func look(_ node: NSObject) {
            if node.accessibilityElementsHidden { return }
            if node.isAccessibilityElement, node.accessibilityTraits.contains(.button), isOne(node) { all.append(node.accessibilityFrame.offsetBy(dx: -corner.x, dy: -corner.y).applying(.init(scaleX: small, y: small)).intersection(open)) }
            ((node.accessibilityElements ?? []) + ((node as? UIView)?.subviews ?? [])).forEach { ($0 as? NSObject).map(look) }
        }
        look(window); return all.filter { !$0.isEmpty }
    }
    /// Lets the board settle, makes one change, and photographs it until it settles again.
    /// With TEST_RUNNER_SHOTS set to a folder, every picture is kept there too, to look at.
    func watch(_ change: (StallModel) async -> Void, name: String = #function) async throws -> Seen {
        try await Task.sleep(for: .seconds(1.6))
        let before = look(), hadBar = !bar().isEmpty
        await change(model)
        var pictures: [Picture] = [], frames: [UIImage] = []
        let start = Date.now, keeps = ProcessInfo.processInfo.environment["SHOTS"].map { URL(filePath: $0).appending(path: "motion") }
        while Date.now < start + 1.6 {
            pictures.append(look())
            if keeps != nil { let small = CGRect(x: 0, y: 0, width: 400, height: 400 * window.bounds.height / window.bounds.width); frames.append(UIGraphicsImageRenderer(bounds: small).image { _ in window.drawHierarchy(in: small, afterScreenUpdates: false) }) }
            try await Task.sleep(for: .milliseconds(16))
        }
        if let keeps {
            Self.watched += 1; try FileManager.default.createDirectory(at: keeps, withIntermediateDirectories: true)
            for (i, frame) in frames.enumerated() { try frame.pngData()?.write(to: keeps.appending(path: "\(Self.watched)-\(name.prefix { $0.isLetter })-\(String(format: "%02d", i)).png")) }
        }
        let after = try #require(pictures.last)
        return Seen(before: before, between: pictures.filter { $0 != before && $0 != after }, after: after, buttons: buttons() + (hadBar ? [] : bar()))
    }
}
