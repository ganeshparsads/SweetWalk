import SweetWalkCore
import SwiftUI
import Testing
import UIKit
@testable import SweetWalk

/// "What's there?" turns a card over like a flashcard, and nothing round it takes part.
@Suite(.serialized) @MainActor struct FlipTests {
    /// Where a card is on its way round: within its own place the whole way, and as thin as a card in the middle of it.
    @Test func aCardTurnsAboutItsOwnMiddle() {
        for size in [CGSize(width: 354, height: 560), CGSize(width: 394, height: 700), CGSize(width: 1100, height: 640)] {
            /// The four corners, once it has turned this far.
            func corners(_ by: Double) -> [CGPoint] { let it = Turns(by: by).effectValue(size: size); return [CGPoint.zero, CGPoint(x: size.width, y: 0), CGPoint(x: 0, y: size.height), CGPoint(x: size.width, y: size.height)].map { $0.applying(it) } }
            #expect(corners(0) == [.zero, CGPoint(x: size.width, y: 0), CGPoint(x: 0, y: size.height), CGPoint(x: size.width, y: size.height)], "it lies where it lay")
            var before = size.width
            for step in 1...50 {
                let by = Double(step) / 100, it = corners(by), wide = abs(it[1].x - it[0].x), near = max(it[2].y - it[0].y, it[3].y - it[1].y), far = min(it[2].y - it[0].y, it[3].y - it[1].y), what = "\(Int(size.width)) wide, at \(step) %"
                #expect(it.allSatisfy { $0.x > -0.01 && $0.x < size.width + 0.01 && $0.y > -0.01 && $0.y < size.height + 0.01 }, "\(what): it leaves its place: \(it)")
                #expect(abs(near - size.height) < 0.01 && far < near && far > size.height * 0.5, "\(what): the near edge is \(near) tall and the far one \(far)")
                #expect(wide <= before + 0.01 && wide > Turns.edge * 0.75, "\(what): \(wide) wide, after \(before)"); before = wide
                #expect(CGPoint(x: size.width / 2, y: size.height / 2).applying(Turns(by: by).effectValue(size: size)).x == size.width / 2, "\(what): its middle moved")
                // The back comes from the other side, the right way round, and lies over the same ground when the one takes the place of the other.
                let back = corners(by - 1), its = [back[1], back[0], back[3], back[2]]; if step == 50 { #expect(zip(it, its).allSatisfy { abs($0.y - $1.y) < 0.01 && abs($0.x - $1.x) <= Turns.edge + 0.01 }, "\(what): the front is at \(it), and the back at \(back)") }
                let late = corners(-by); #expect(step == 50 || late[0].x < late[1].x, "\(what): the back is the wrong way round")
            }
            #expect(before < Turns.edge + 2, "in the middle it's \(before) wide")
        }
    }
}

extension FlipTests {
    /// A board with one, by what it's opened with, how its yes begins, and what turns it back. On a suggestion that's the arrow at the top, so there `shows` is what only its back has. The first is a card in a row of them, and the others are one sign each.
    struct Card: Sendable, CustomStringConvertible { let scene: [String], yes, back: String; var isInARow = false, hasBar = true; var isOffer: Bool { back == "Back" }; var shows: String { isOffer ? "Save it to Want to go" : back }; var description: String { scene.joined(separator: " ") } }
    nonisolated static let cards = [
        Card(scene: ["two-fit"], yes: "I'll go", back: "Back", isInARow: true), Card(scene: ["offer"], yes: "I'll go", back: "Back"), Card(scene: ["going"], yes: "Leave now", back: "Back to the plan"),
        Card(scene: ["walking"], yes: "I'm there", back: "Back to the plan", hasBar: false), Card(scene: ["paid"], yes: "Done", back: "Got it", hasBar: false),
    ]
    private static func corner(_ hands: MacHands) throws -> CGPoint { let window = try #require(hands.window); return UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).origin }
    /// What can be found, by its name, and where it is.
    private func found(_ hands: MacHands) async throws -> [(name: String, isButton: Bool, at: CGRect)] {
        _ = try await hands.places(); let corner = try Self.corner(hands)
        return hands.things.filter { !$0.isGroup && $0.frame.width > 1 }.map { ($0.name, $0.traits.contains(.button), $0.frame.offsetBy(dx: -corner.x, dy: -corner.y)) }
    }
    private func same(_ a: CGRect, _ b: CGRect) -> Bool { max(abs(a.minX - b.minX), abs(a.minY - b.minY), abs(a.maxX - b.maxX), abs(a.maxY - b.maxY)) < 1 }
    /// With TEST_RUNNER_SHOTS set to a folder, what was looked at is kept there.
    private func keep(_ hands: MacHands, _ name: String) async throws {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS"].map({ URL(filePath: $0).appending(path: "cards") }) else { return }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true); try await hands.look().pngData()?.write(to: folder.appending(path: "\(name).png"))
    }
    /// Where the card is, going by its color.
    private func card(_ photo: Photo, _ ink: Color, on: Device, from top: CGFloat, to foot: CGFloat) -> CGRect? {
        // Beside round corners and above any words, and just inside its left edge.
        let y = stride(from: top, to: foot, by: 0.5), x = stride(from: 0, to: on.size.width, by: 0.5), middle = (top + foot) / 2
        guard let left = x.first(where: { photo.isPainted(ink, $0, middle) }), let right = Array(x).last(where: { photo.isPainted(ink, $0, middle) && $0 < on.size.width - 13 }) else { return nil }
        guard let above = y.first(where: { photo.isPainted(ink, left + 40, $0) }), let below = Array(y).last(where: { photo.isPainted(ink, left + 40, $0) }) else { return nil }
        return CGRect(x: left, y: above, width: right - left, height: below - above)
    }

    /// The bar at the top with its words, the dots, what else there is, and the menu are where they were and look as they did, and so does the card beside it. On a plan its yes and the button that turns it stand at the same spot on both sides. A suggestion has its yes on both, and on the back the list to save it to in place of what else there could be.
    /// The whole screen used to turn over, and all of that went with it.
    @Test(arguments: [Device.phone, .small], FlipTests.cards) func onlyTheCardTurnsOver(_ on: Device, _ one: Card) async throws {
        let hands = MacHands(on); defer { hands.close() }; let what = "\(on.name), \(one)", strip = on.clock + (one.hasBar ? Bar.height : 0)
        try await hands.open(one.scene[0], with: Array(one.scene.dropFirst())); try await hands.see("What's there?"); try await hands.rest()
        // On the smallest phone some boards are taller than the screen. What stands at the foot is where it stays once they've been scrolled to their end.
        for page in pages(try #require(hands.window), at: strip + 70) where page.contentSize.height > page.bounds.height - page.adjustedContentInset.top - page.adjustedContentInset.bottom + 1 { page.setContentOffset(CGPoint(x: page.contentOffset.x, y: page.contentSize.height + page.adjustedContentInset.bottom - page.bounds.height), animated: false) }
        let front = try await found(hands), before = try await hands.photo(); try await keep(hands, "\(on.name)-\(one.scene[0])-front"); let model = try #require(hands.model), outing = try #require(model.stall.current)
        try await hands.tap("What's there?"); try await hands.see(one.shows); let back = try await found(hands), after = try await hands.photo(); try await keep(hands, "\(on.name)-\(one.scene[0])-back")
        let tabs = hands.tabs ?? on.size.height - on.bar, yes = try #require(front.first { $0.isButton && $0.name.hasPrefix(one.yes) }, "\(what): no \(one.yes)")
        // Round it.
        // What has been scrolled away at the top isn't there to see.
        func isAbove(_ at: CGRect) -> Bool { at.minY > -1 && at.maxY <= strip + 1 }
        let around = front.filter { isAbove($0.at) || $0.at.minY > tabs }; #expect(around.count > (one.hasBar ? 5 : -1), "\(what): \(around)")
        for it in around + (one.isInARow ? front.filter { $0.isButton && $0.at.minY > yes.at.maxY + 50 } : []) { #expect(back.contains { $0.name == it.name && $0.isButton == it.isButton && same($0.at, it.at) }, "\(what): \(it.name) was at \(it.at), and now there's \(back.filter { other in other.name == it.name }.map(\.at))") }
        #expect(back.count { isAbove($0.at) } == around.count { isAbove($0.at) }, "\(what): the bar has something new on it")
        #expect(before.differs(from: after, in: CGRect(x: 0, y: 0, width: on.size.width, height: strip)) < 12, "\(what): the bar at the top changed"); #expect(before.differs(from: after, in: CGRect(x: 0, y: tabs + 6, width: on.size.width, height: on.size.height - tabs - 6)) < 12, "\(what): the menu changed")
        let edges = [CGRect(x: 0, y: strip, width: 3, height: tabs - strip), CGRect(x: on.size.width - (one.isInARow ? 13 : 3), y: strip, width: one.isInARow ? 13 : 3, height: tabs - strip)]
        // After a walk the line through their days comes in from the left edge. It's on the card, so it turns over with it.
        let line = one.scene[0] == "paid" ? 24 : 0
        for edge in edges { #expect(before.differs(from: after, in: edge) < 12 + (edge.minX == 0 ? line : 0), "\(what): \(before.differs(from: after, in: edge)) points beside the card changed, at \(edge)") }
        // On it.
        if one.isOffer { #expect(back.count { $0.name == yes.name } == 1 && !back.contains { other in other.name == "What's there?" || other.name == "Something else" && !front.contains { $0.name == other.name && same($0.at, other.at) } }, "\(what): \(back.map(\.name))") } else {
        let turn = try #require(front.first { $0.name == "What's there?" }).at, again = try #require(back.first { $0.name == one.back }).at; #expect(same(turn, again), "\(what): one thumb turns it there, at \(turn), and back, at \(again)")
        #expect(back.contains { $0.name == yes.name && same($0.at, yes.at) }, "\(what): the yes was at \(yes.at), and now it's at \(back.filter { $0.name == yes.name }.map(\.at))")
        let onBoth = front.filter { $0.isButton && $0.at.minY > yes.at.minY - 1 && $0.name != "What's there?" }; for it in onBoth { #expect(back.count { $0.name == it.name && $0.isButton } == 1 && back.contains { $0.name == it.name && same($0.at, it.at) }, "\(what): \(it.name) was at \(it.at), and now it's at \(back.filter { other in other.name == it.name }.map(\.at))") }
        }
        // The card itself, in the color of what the walk is for on both sides.
        let paint = outing.paint.standing(on: one.scene == ["going"] ? outing.paint : .page), its = try #require(card(after, paint.groundColor, on: on, from: strip, to: tabs), "\(what): there's no card in the walk's colors")
        for (x, y) in [(its.minX + 4, its.minY + 4), (its.maxX - 4, its.minY + 4), (its.minX + 4, its.maxY - 4)] { #expect(!after.isPainted(paint.groundColor, x, y), "\(what): its corner at \(Int(x)), \(Int(y)) isn't round") }
        if one.isInARow {
            let own = try #require(card(before, outing.paint.groundColor, on: on, from: strip, to: tabs), "\(what): no card in front"); #expect(same(own, its), "\(what): the front is at \(own), and the back at \(its)")
        } else { #expect(its.minY > strip && its.maxY < tabs && its.minX >= 3 && its.maxX <= on.size.width - 3, "\(what): the card at \(its) lies on the bar or the menu") }
        // And back again it's what it was.
        try await hands.tap(one.back); try await hands.see("What's there?"); let last = try await found(hands); #expect(last.map(\.name) == front.map(\.name) && zip(last, front).allSatisfy { same($0.at, $1.at) }, "\(what): \(last.map(\.name))")
    }

    /// Said from the back it's the same yes: the same plan, whoever has turned the card or hasn't. And the plan comes up on its face.
    @Test(arguments: ["two-fit", "offer"]) func aYesFromTheBackIsTheSameYes(_ scene: String) async throws {
        let hands = MacHands(.phone); defer { hands.close() }; var plans: [[String]] = []
        for isOver in [false, true] {
            try await hands.open(scene); try await hands.see("What's there?"); if isOver { try await hands.tap("What's there?"); try await hands.see("Save it to Want to go") }
            let lead = try #require(hands.model?.stall.current); _ = try await hands.tap(beginning: "I'll go"); try await hands.see("See you out there"); let buttons = try await hands.buttons(), plan = try #require(hands.model?.stall.current); guard case .going = hands.model?.stall.phase else { Issue.record("\(scene): there's no plan"); continue }
            #expect(buttons.contains("What's there?") && !buttons.contains("Back to the plan") && !buttons.contains("Save it to Want to go"), "\(scene): \(buttons)"); plans.append(buttons.filter { $0 != plan.spot.name })   // two that fit are as good as each other, and either can lead
            #expect(plan.id == lead.id && plan.spot.name == lead.spot.name && plan.leave == lead.leave && plan.home == lead.home, "\(scene): they said yes to \(lead.spot.name) at \(lead.leave), and the plan is \(plan.spot.name) at \(plan.leave)")
        }
        #expect(plans.count == 2 && plans.first == plans.last, "\(scene): \(plans)")
    }

    /// Whatever is on the back can be brought above what stands at its foot, on every size of phone and in the largest words, and an end that goes on says so. In the largest words, or where the foot is too tall, all of it goes along.
    @Test(arguments: [Device.small, .smallLarge, .large, .phone]) func allOfTheBackCanBeRead(_ on: Device) async throws {
        let hands = MacHands(on); defer { hands.close() }; var long = 0
        for one in Self.cards + [["offer", "-want", "climbing"], ["offer", "-want", "dumplings"]].map({ Card(scene: $0, yes: "I'll go", back: "Back", isInARow: false) }) + [Card(scene: ["all-known"], yes: "I'll go", back: "Back"), Card(scene: ["nobody-knows"], yes: "I'll go", back: "Back")] {
            let what = "\(on.name), \(one)"; try await hands.open(one.scene[0], with: Array(one.scene.dropFirst()) + ["-turned"]); try await hands.see(one.shows)
            // Until it's known what's worth it there, the row says only how often they've been, and it has another name after that.
            #expect(await hands.wait { !hands.things.contains { $0.name == "First visit" } }, "\(what): it never found out"); let all = try await found(hands), window = try #require(hands.window)
            let tabs = hands.tabs ?? on.size.height - on.bar, strip = on.clock + Bar.height, under = pages(window, at: strip + 60), page = try #require(under.first, "\(what): nothing scrolls on it"), frame = page.convert(page.bounds, to: window)
            func ends(_ it: UIScrollView) -> (top: CGFloat, foot: CGFloat) { let top = -it.adjustedContentInset.top; return (top, max(top, it.contentSize.height + it.adjustedContentInset.bottom - it.bounds.height)) }
            // In the largest words a card in a row can be taller than what's in sight, and then the board goes along as well.
            let board = under.dropFirst().first { $0.contentSize.width <= $0.bounds.width + 1 && ends($0).foot > ends($0).top + 1 }
            #expect(page.contentSize.width <= page.bounds.width + 1, "\(what): it goes to the side as well"); #expect(frame.minY >= strip - 1 && (frame.maxY <= tabs + 1 || board != nil && on.text.isAccessibilitySize), "\(what): it's at \(frame)")
            let foot = all.filter { $0.isButton && ($0.name.hasPrefix(one.yes) || $0.name == one.shows) }; #expect(foot.count == 2, "\(what): \(foot)")
            let (top, most) = ends(page), start = CGPoint(x: page.contentOffset.x, y: top); if most - top > 40 { long += 1 }
            var left = Set(all.filter { frame.minX - 1 <= $0.at.minX && $0.at.maxX <= frame.maxX + 1 && $0.at.minY > strip && $0.at.minY < frame.minY + page.contentSize.height + 1 && !MacHands.tabs.contains($0.name) }.map(\.name)); let every = left; #expect(every.count > 3, "\(what): \(every)")
            /// What takes up more than half of what's in sight is read a part at a time.
            var begun: Set<String> = [], ended: Set<String> = [], seen: [String: CGRect] = [:]
            for (moves, by) in [page, board].compactMap(\.self).flatMap({ it in Array(stride(from: ends(it).top, to: ends(it).foot, by: 40)).map { (it, $0) } + [(it, .infinity)] }) {
                // What comes in late makes it longer, so where it ends is looked up once it's there.
                moves.setContentOffset(CGPoint(x: moves.contentOffset.x, y: min(by, ends(moves).foot)), animated: false); try await Task.sleep(for: .milliseconds(60)); let corner = try Self.corner(hands), now = page.convert(page.bounds, to: window), low = max(now.minY, strip) - 1, high = min(now.maxY, tabs) + 1
                for it in hands.things where left.contains(it.name) {
                    let at = it.frame.offsetBy(dx: -corner.x, dy: -corner.y), hasTop = at.minY >= low && at.minY <= high, hasFoot = at.maxY >= low && at.maxY <= high; seen[it.name] = at
                    if at.height > (high - low) / 2 { if hasTop { begun.insert(it.name) }; if hasFoot { ended.insert(it.name) }; if begun.contains(it.name), ended.contains(it.name) { left.remove(it.name) } } else if hasTop, hasFoot { left.remove(it.name) }
                    // What stays at the foot is in sight the whole time.
                    if at.minY > now.maxY - 1, at.maxY <= tabs + 1, most == top || page.contentOffset.y > top + 1 && (moves === board || all.contains { $0.name == it.name && same($0.at, at) }) { left.remove(it.name) }
                }
            }
            board.map { $0.setContentOffset(CGPoint(x: $0.contentOffset.x, y: ends($0).top), animated: false) }
            if one.scene.count == 1 { page.setContentOffset(CGPoint(x: start.x, y: top), animated: false); try await keep(hands, "\(on.name)-\(one.scene[0])-back-top") }
            #expect(left.isEmpty, "\(what): nobody can read \(left.sorted().map { "\($0) at \(seen[$0] ?? .zero)" }), of \(every.count), on \(frame) down to \(tabs)")
        }
        if on.name == Device.small.name || on.text.isAccessibilitySize { #expect(long > 1, "all of it fits, so this looks at nothing") }
    }
    /// What a finger there would move, the innermost first.
    private func pages(_ window: UIWindow, at y: CGFloat) -> [UIScrollView] { sequence(first: window.hitTest(CGPoint(x: window.bounds.midX - 40, y: y), with: nil) ?? window, next: \.superview).compactMap { $0 as? UIScrollView } }
    private func reading(_ window: UIWindow, at y: CGFloat) -> UIScrollView? { pages(window, at: y).first }

    /// Half a map isn't all there is, so the end says that it goes on, until it doesn't.
    @Test func theBackSaysThatItGoesOn() async throws {
        let on = Device.small, hands = MacHands(on); defer { hands.close() }; try await hands.open("offer", "-turned"); try await hands.see("Save it to Want to go"); _ = try await hands.places()
        let window = try #require(hands.window), page = try #require(reading(window, at: on.clock + Bar.height + 60)), frame = page.convert(page.bounds, to: window), tab = CGRect(x: frame.midX - 28, y: frame.maxY - 15, width: 56, height: 14), whole = CGRect(x: frame.minX, y: 0, width: frame.width, height: on.size.height)
        /// How much of the tab is the card's own color. All of it is where nothing is painted.
        func bare() -> Double { Photo(window, size: on.size, page: whole).bare(in: tab) }
        let first = bare(); #expect(first > 0.5 && first < 0.99, "\(first) of the tab is bare")
        // Whatever is cut off there, the row about their visits here, is cut straight. A round corner took a bite out of the first letter of a line.
        let visits = try #require(hands.things.first { $0.name.contains("visit") }, "\(hands.things.map(\.name))").frame.offsetBy(dx: 0, dy: -UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).minY)
        page.setContentOffset(CGPoint(x: page.contentOffset.x, y: page.contentOffset.y + visits.midY - (frame.maxY - GoesOn.tall - 3)), animated: false); try await Task.sleep(for: .milliseconds(300))
        let start = Photo(window, size: on.size, page: whole).bare(in: CGRect(x: frame.minX + 21, y: frame.maxY - GoesOn.tall - 5, width: 6, height: 4)); #expect(start < 0.5, "\(start) of where a line begins is covered")
        page.setContentOffset(CGPoint(x: page.contentOffset.x, y: page.contentSize.height - page.bounds.height), animated: false); try await Task.sleep(for: .milliseconds(700)); let last = bare(); #expect(last > 0.99, "at the end \(last) of it is bare")
    }

    /// A finger that goes up or down on the back moves what's to be read there, and never the row.
    @Test func whatScrollsOnTheBackMovesNothingRoundIt() async throws {
        let on = Device.small, hands = MacHands(on); defer { hands.close() }; try await hands.open("two-fit"); try await hands.see("What's there?"); let front = Set(try await found(hands).map(\.name)); try await hands.tap("What's there?"); try await hands.see("Save it to Want to go"); let before = try await found(hands), window = try #require(hands.window), lead = hands.model?.stall.current?.id
        let page = try #require(reading(window, at: on.clock + Bar.height + 60)), row = try #require(sequence(first: page as UIView, next: \.superview).dropFirst().lazy.compactMap { $0 as? UIScrollView }.first { $0.contentSize.width > $0.bounds.width + 1 }, "the card isn't in a row"), at = row.contentOffset
        #expect(page.contentSize.height > page.bounds.height + 40, "all of it fits, so this looks at nothing"); page.setContentOffset(CGPoint(x: 0, y: page.contentSize.height - page.bounds.height), animated: false); try await Task.sleep(for: .milliseconds(400))
        #expect(row.contentOffset == at && hands.model?.stall.current?.id == lead); let after = try await found(hands)
        // What's further down on the back does move. What stands under it stays, and so does all that's round the card.
        // Their website is among what's to be read there, so it goes along.
        let stays = before.filter { $0.name != "Their website" && ($0.name == "Save it to Want to go" || front.contains($0.name)) && $0.isButton && $0.at.minY > page.convert(page.bounds, to: window).maxY - 1 }; #expect(stays.count > 5, "\(stays)")
        for it in stays { #expect(after.contains { $0.name == it.name && same($0.at, it.at) }, "\(it.name) moved") }
    }

    /// Whoever changes their mind on the way round doesn't have to wait for it.
    @Test(arguments: ["two-fit", "offer", "going"]) func aSecondTapDuringTheTurnIsTaken(_ scene: String) async throws {
        let hands = MacHands(.phone), back = scene == "going" ? "Back to the plan" : "Back", shows = scene == "going" ? back : "Save it to Want to go"; defer { hands.close() }; try await hands.open(scene); try await hands.see("What's there?"); let front = try await found(hands)
        func press(_ name: String) throws { #expect(try #require(hands.things.first { $0.name == name && $0.traits.contains(.button) }, "no \(name) among \(hands.things.map(\.name))").node.accessibilityActivate()) }
        try press("What's there?"); try await Task.sleep(for: .milliseconds(220)); try press(back); let now = try await found(hands); #expect(now.map(\.name) == front.map(\.name) && zip(now, front).allSatisfy { same($0.at, $1.at) }, "\(scene): \(now.map(\.name))")
        for name in ["What's there?", back, "What's there?"] { try press(name); try await Task.sleep(for: .milliseconds(180)) }; try await hands.see(shows); let last = try await found(hands); #expect(!last.contains { $0.name == "What's there?" } && last.contains { $0.name == "Show the way" }, "\(scene): \(last.map(\.name))")
    }

    /// Stopped on its way, it's within its own place: a card on its edge in the middle, and nothing round it has moved.
    @Test(arguments: [["two-fit"], ["offer"], ["going"]]) func onItsWayRoundItStaysInItsPlace(_ scene: [String]) async throws {
        let on = Device.phone, hands = MacHands(on); defer { hands.close() }; let strip = on.clock + Bar.height
        try await hands.open(scene[0]); try await hands.see("What's there?"); let before = try await hands.photo(), foot = try #require(hands.things.filter { $0.name == "What's there?" || $0.name.hasPrefix("I'll go") || $0.name.hasPrefix("Leave now") }.map(\.frame.maxY).max()) - (try Self.corner(hands)).y + 10; var wide: [CGFloat] = []
        for part in ["0.25", "0.5", "0.75"] {
            try await hands.open(scene[0], "-turned", part); try await Task.sleep(for: .seconds(1.6)); let now = Photo(try #require(hands.window), size: on.size, page: CGRect(origin: .zero, size: on.size)), what = "\(scene[0]) at \(part)"; try await keep(hands, "\(on.name)-\(scene[0])-\(part)")
            for edge in [CGRect(x: 0, y: 0, width: on.size.width, height: strip), CGRect(x: 0, y: foot, width: on.size.width, height: on.size.height - foot)] { #expect(before.differs(from: now, in: edge) < 12, "\(what): \(before.differs(from: now, in: edge)) points round it changed, at \(edge)") }
            // How much of a line across its middle isn't the bare board.
            let y = (strip + foot) / 2 + 3, ground = scene == ["going"] ? try #require(hands.model?.stall.current).paint.groundColor : Paint.page.groundColor
            wide.append(CGFloat(stride(from: 20.0, to: on.size.width - 20, by: 0.5).count { !now.isPainted(ground, $0, y) }) / 2)
        }
        #expect(wide[1] < 8 && wide[1] > 1, "on its edge it's \(wide[1]) wide"); #expect([wide[0], wide[2]].allSatisfy { $0 > 120 && $0 < on.size.width - 60 }, "a quarter of the way it's \(wide[0]) and \(wide[2]) wide")
    }
}
