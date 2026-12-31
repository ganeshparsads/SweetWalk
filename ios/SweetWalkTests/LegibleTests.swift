import SweetWalkCore
import SwiftUI
import Testing
import UIKit
import Vision
@testable import SweetWalk

/// Whether everything there is to read can be read, on every board: no two texts on the same ground, and no words outside of their button.
/// They're looked at on two sizes of phone, and with the largest text there is. It takes long, so it's run by its name, after anything that changes how a board is laid out.
@Suite(.serialized) @MainActor struct LegibleTests {
    /// Every board with a suggestion on it, as it comes up.
    static let offers = ["offer", "lemons", "results", "ways", "now", "close-by", "next-time", "after-dark", "heads-up", "went-anyway", "not-now", "next-walk", "all-known", "nobody-knows", "without-it", "all-shut", "open-instead", "show-tonight", "show-next", "show-day", "no-times"].map { [$0] } + ["dumplings", "pond", "climbing", "live music", "bread"].map { ["offer", "-want", $0] }
    static let sides = ["offer", "lemons", "results", "going", "early", "walking", "paid", "nobody-knows", "no-times", "all-known"]
    /// The last look before an order: at a shop that's paid there, at a real restaurant with something else on its menu, and where their week has no room for it.
    static let lastLooks = [["-runner", "plain"], ["-runner", "square-theirs", "-week", "60"], ["-runner", "plain", "-spent", "10"]].map { ["going", "-want", "dumplings"] + $0 + ["-page", "lastlook"] }
    /// Walks that are planned for them, one yes for what there is to get ready, and in a copy that sells it what the plan costs. Without one there's no way to that board.
    static let planned = [["start", "-runner", "plain", "-rhythm", "3", "-page", "planned"], ["going", "-want", "dumplings", "-runner", "plain", "-rhythm", "3", "-page", "yestoall"]] + ["new", "used", "play", "silent", "paid"].map { ["start", "-shop", $0, "-page", "plus"] }
    /// Each scene in Staged.swift, the other side of each that has one, every page, and practice.
    static var boards: [[String]] {
        Staged.scenes.map { [$0] } + sides.map { [$0, "-turned"] } + lastLooks + planned + Staged.pages.keys.sorted().filter { !["lastlook", "yestoall", "plus"].contains($0) }.map { ["start", "-page", $0] + (["account", "deleteaccount"].contains($0) ? ["-account", "in"] : Staged.signing.contains($0) ? ["-account", "out"] : []) } + ["place", "share", "start"].map { ["start", "-page", $0] } + Staged.practices.map { ["start", "-practice", $0] } + ["you", "settings", "walked"].map { ["start", "-page", $0, "-health", "unasked"] } + ["you", "settings", "friends", "privacy", "helper"].map { ["start", "-page", $0, "-account", "out", "-friends", "nobody"] } + [["start", "-account", "out", "-unasked"], ["better", "-account", "out"], ["early", "-account", "out"]]
    }
    /// Two names nobody has a shop by. Behind the one that's there they make it three lines long beside the ring, and four or more.
    static let endings = ["Garden Kitchen", "Bakery, Garden & Vintage Kettle Repair"]
    /// The same board, for places with a longer name.
    static func named(_ stall: Stall, _ ending: String) throws -> Stall {
        var saved = String(decoding: try JSONEncoder().encode(stall), as: UTF8.self)
        for name in Set(([stall.current].compactMap(\.self) + stall.others).map(\.spot.name)) { saved = saved.replacing("\"name\":\"\(name)\"", with: "\"name\":\"\(name) \(ending)\"") }
        return try JSONDecoder().decode(Stall.self, from: Data(saved.utf8))
    }

    /// Every board with a suggestion or a plan on it, for places with long names. However many lines a name takes, "Home by" stands under it and the big words over it, and no two of them share any ground.
    /// A name of three lines was printed right over "Home by", and none of the frames showed it. On the smallest phone two lines were enough.
    @Test(arguments: Glass.all) func nothingIsPrintedOverAnythingElse(_ glass: Glass) async throws {
        let few = [["offer"], ["offer", "-want", "dumplings"], ["nobody-knows"], ["results"], ["going"], ["going", "-want", "dumplings"]], all = Self.offers + Staged.scenes.filter { !Self.offers.contains([$0]) && !["looking", "found"].contains($0) }.map { [$0] }
        for tongue in Tongue.allCases {
            let screen = Screen(glass, tongue); defer { screen.close() }; var lines: [Bool: Set<Int>] = [:]
            for board in glass.isSmall ? few : all {
                let name = "\(glass), \(tongue), \(board.joined(separator: " "))"; try await screen.open(board)
                for _ in 0..<40 where Self.offers.contains(board) && screen.model?.stall.current == nil { try await Task.sleep(for: .milliseconds(50)) }
                guard let usual = screen.model?.stall, let first = usual.current else { continue }; let isPlan: Bool; switch usual.phase { case .offer: isPlan = false; case .going: isPlan = true; default: continue }
                for ending in Self.endings {
                    // Each in a file of its own, so what the last one still saves doesn't end up here.
                    let keep = UUID().uuidString, file = URL.temporaryDirectory.appending(path: "\(keep).json"); defer { try? FileManager.default.removeItem(at: file) }
                    Vault(url: file).save(try Self.named(usual, ending)); try await screen.open(board + ["-keep", keep]); let drawn = try await screen.rest()
                    for wrong in drawn.clashes() + drawn.spills() { Issue.record("\(name), \(ending): \(wrong)") }
                    lines[isPlan, default: []].insert(screen.lines(of: "\(first.spot.name) \(ending)"))
                }
            }
            // How many lines a name comes to is known for the usual text.
            guard !glass.isLarge else { continue }; #expect(lines.count == 2)
            for (isPlan, lines) in lines { #expect(lines.contains(3) && lines.contains { $0 > 3 }, "\(glass), \(tongue), \(isPlan ? "plans" : "suggestions"): names came out at \(lines.sorted()) lines") }
        }
    }

    /// "A book-shop", "Satur-day" and "Bookshelve/s" stood on the boards at the largest text. The words are read off the picture here, on a suggestion, a plan, the other side and STAY IN, for a place with a long word in its name.
    @Test(arguments: Glass.all) func noWordIsBrokenInTwo(_ glass: Glass) async throws {
        var looked = 0
        for tongue in Tongue.allCases {
            let screen = Screen(glass, tongue); defer { screen.close() }
            for board in [["offer"], ["offer", "-turned"], ["next-time"], ["next-time", "-turned"], ["all-known", "-turned"], ["nobody-knows"], ["nobody-knows", "-turned"], ["going"], ["stay-in"]] {
                try await screen.open(board); for _ in 0..<40 where Self.offers.contains([board[0]]) && screen.model?.stall.current == nil { try await Task.sleep(for: .milliseconds(50)) }
                let keep = UUID().uuidString, file = URL.temporaryDirectory.appending(path: "\(keep).json"), ending = "Neighborhood Bookshelves"; defer { try? FileManager.default.removeItem(at: file) }
                if let usual = screen.model?.stall, usual.current != nil { Vault(url: file).save(try Self.named(usual, ending)); try await screen.open(board + ["-keep", keep]) }
                if board.contains("-turned") { try await Task.sleep(for: .milliseconds(700)) }
                let read = try await screen.rest().read(ending); looked += read.lines; for wrong in read.halves { Issue.record("\(glass), \(tongue), \(board.joined(separator: " ")): \(wrong)") }
            }
        }
        #expect(looked > 60, "only \(looked) lines could be read")
    }

    /// At the largest text "I'll go Saturday at 10:00" went on past its button above and below, so it couldn't be read whole anywhere. A button grows with its words, on every board there is.
    /// And nothing on one is read out with two marks in a row. Somebody heard "home by 14:41., Wet and 55°.", with a comma that iOS had put behind the full stop.
    @Test(arguments: Glass.all.filter { !$0.isSmall }) func everyButtonHoldsItsWords(_ glass: Glass) async throws {
        #expect(Self.boards.count > 90, "the scan is looking in the right place"); var held = 0, heard = 0
        for tongue in Tongue.allCases {
            let screen = Screen(glass, tongue); defer { screen.close() }
            for board in Self.boards {
                try await screen.open(board); if board.contains("-turned") || board.contains("-page") { try await Task.sleep(for: .milliseconds(700)) }
                let drawn = try await screen.rest(); held += drawn.held; for wrong in drawn.spills() { Issue.record("\(glass), \(tongue), \(board.joined(separator: " ")): \(wrong)") }
                // Three dots are three, and "p.m." has a full stop of its own.
                for said in screen.heard { heard += 1; if said.replacing(#/\.\.\.|[ap]\.\s?m\./#, with: "").contains(#/[.!?\u{2026}:;,]["\u{201D}\u{00BB})]?\s*[,;:.!?]/#) { Issue.record("\(tongue), \(board.joined(separator: " ")): two marks in a row in \u{201C}\(said)\u{201D}") } }
            }
        }
        #expect(held > 400, "only \(held) texts in buttons and on cards were looked at")
        #expect(heard > 1000, "only \(heard) things to hear were found")
    }
}

/// What a board is looked at on. It says so in the name of the test.
struct Glass: Sendable, CustomTestStringConvertible, CustomStringConvertible {
    let description: String, device: Device
    var isSmall: Bool { device.name == Device.small.name }
    var isLarge: Bool { device.text.isAccessibilitySize }
    var testDescription: String { description }
    static let all = [Glass(description: "a phone", device: .phone), Glass(description: "the smallest phone", device: .small), Glass(description: "the largest text", device: .large)]
}

/// One staged board after the other, the way the journeys open them.
@MainActor final class Screen {
    private let hands: MacHands
    init(_ glass: Glass, _ tongue: Tongue) { hands = MacHands(glass.device); hands.tongue = tongue }
    private var window: UIWindow? { hands.window }
    var model: StallModel? { hands.model }
    func open(_ board: [String]) async throws { try await hands.open(board[0], with: Array(board.dropFirst())) }
    func close() { hands.close() }
    func lines(of name: String) -> Int { hands.lines(of: name) }
    /// Everything there is to hear, with what each thing is set to.
    var heard: [String] { hands.things.flatMap { [$0.name, $0.value] } }
    /// The board once nothing on it moves any more, or after three seconds where something always does.
    func rest() async throws -> Drawn {
        try await Task.sleep(for: .milliseconds(300)); var drawn = Drawn(try #require(window)), same = 0
        for _ in 0..<45 where same < 3 { try await Task.sleep(for: .milliseconds(60)); let now = Drawn(try #require(window)); same = now.places == drawn.places ? same + 1 : 0; drawn = now }
        return drawn
    }
}

/// What a window really shows, by the layers it's drawn on. What VoiceOver hears about where words are is only the room they were given, and words that need more are drawn on past it. So it's the ink that's looked at.
/// All of a page is there, also what has to be scrolled to.
@MainActor struct Drawn {
    private struct Piece { let layer: CALayer, at: CGRect, isText: Bool, isOnPage: Bool }
    private let window: UIWindow
    /// The page in front and what stays put over it, in the order they're drawn. Left out is what nobody sees: a side that's turned away, and a page with another one over it.
    private let pieces: [Piece]
    /// During a walk the other side is kept ready with nothing on it yet, and looks like the page in front. Whoever knows which page a finger gets says so.
    init(_ window: UIWindow, on known: UIScrollView? = nil) {
        self.window = window; var all: [(layer: CALayer, page: UIScrollView?, card: CALayer?)] = []
        func look(_ layer: CALayer, _ page: UIScrollView?, _ card: CALayer?) {
            // The plan is ready under a suggestion, cut down to nothing until they say yes.
            guard !layer.isHidden, layer.opacity > 0.05, !layer.masksToBounds || layer.bounds.width > 1 && layer.bounds.height > 1 else { return }
            // What scrolls inside a card, in a page that has the card on it, ends above the card's foot. The rest of it isn't drawn.
            let its = page != nil && layer.delegate is UIScrollView ? layer : card, page = page ?? layer.delegate as? UIScrollView; all.append((layer, page, its)); layer.sublayers?.forEach { look($0, page, its) }
        }
        look(window.layer, nil, nil); func at(_ layer: CALayer) -> CGRect { layer.convert(layer.bounds, to: window.layer) }
        let middle = CGPoint(x: window.bounds.midX, y: window.bounds.midY), front = known ?? all.last { $0.page.map { at($0.layer).contains(middle) } ?? false }?.page
        pieces = all.drop { front != nil && $0.page !== front }.filter { ($0.page == nil || $0.page === front) && $0.layer.sublayers?.isEmpty != false && ($0.card.map { [it = at($0.layer)] in at($0).contains(CGPoint(x: it.midX, y: it.midY)) } ?? true) }
            .map { Piece(layer: $0.layer, at: at($0.layer), isText: "\(type(of: $0.layer))" == "CGDrawingLayer", isOnPage: $0.page != nil) }
    }
    var places: [CGRect] { pieces.map(\.at) }

    /// What's on a layer: each half point that has any ink on it.
    private struct Paper {
        let dots: [UInt8], wide, high: Int
        init(_ layer: CALayer) {
            let box = layer.bounds, wide = max(1, Int(box.width.rounded(.up)) * 2), high = max(1, Int(box.height.rounded(.up)) * 2); var dots = [UInt8](repeating: 0, count: wide * high)
            dots.withUnsafeMutableBytes { dots in
                guard let paper = CGContext(data: dots.baseAddress, width: wide, height: high, bitsPerComponent: 8, bytesPerRow: wide, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return }
                paper.translateBy(x: 0, y: CGFloat(high)); paper.scaleBy(x: 2, y: -2); paper.translateBy(x: -box.minX, y: -box.minY); layer.render(in: paper)
            }
            (self.dots, self.wide, self.high) = (dots, wide, high)
        }
        func has(_ x: Int, _ y: Int) -> Bool { dots[y * wide + x] > 60 }
        var rows: [Bool] { (0..<high).map { y in (0..<wide).contains { has($0, y) } } }
        var columns: [Bool] { (0..<wide).map { x in (0..<high).contains { has(x, $0) } } }
        /// Something with four sides, filled or only outlined: a button, a chip or a card. Letters and rays aren't.
        var isGround: Bool {
            let x = wide / 2, y = high / 2, near = 0..<min(8, wide, high)
            return near.contains { has($0, y) } && near.contains { has(wide - 1 - $0, y) } && near.contains { has(x, $0) } && near.contains { has(x, high - 1 - $0) }
        }
    }
    /// Where its ink is in the window.
    private func ink(_ piece: Piece) -> CGRect {
        let paper = Paper(piece.layer), rows = paper.rows, columns = paper.columns, box = piece.layer.bounds
        guard let top = rows.firstIndex(of: true), let end = rows.lastIndex(of: true), let left = columns.firstIndex(of: true), let right = columns.lastIndex(of: true) else { return .null }
        return piece.layer.convert(CGRect(x: box.minX + CGFloat(left) / 2, y: box.minY + CGFloat(top) / 2, width: CGFloat(right - left + 1) / 2, height: CGFloat(end - top + 1) / 2), to: window.layer)
    }
    private func says(_ ink: CGRect) -> String { "the text at \(Int(ink.minX)) to \(Int(ink.maxX)) and \(Int(ink.minY)) to \(Int(ink.maxY))" }
    /// How many lines the text at this point has, by the rows with nothing on them.
    func lines(at point: CGPoint) -> Int { pieces.first { $0.isText && $0.at.contains(point) }.map { let rows = Paper($0.layer).rows; return rows.indices.count { rows[$0] && ($0 == 0 || !rows[$0 - 1]) } } ?? 0 }
    /// How tall the letters are of the widest text in this part, on its tallest line: from the top of a b to the foot of a p. What a text is drawn on can be a little larger than the text.
    func letters(in part: CGRect) -> CGFloat? {
        pieces.filter { $0.isText && part.insetBy(dx: -8, dy: -8).contains($0.at) }.max { $0.at.width < $1.at.width }.map { piece in var most = 0, run = 0; for hasInk in Paper(piece.layer).rows { run = hasInk ? run + 1 : 0; most = max(most, run) }; return CGFloat(most) / 2 }
    }
    /// Where the ink of the big words ends above this height. They can have more room than they fill.
    func painted(above y: CGFloat) -> CGFloat? { pieces.filter { !$0.isText && $0.isOnPage && $0.at.width > 200 && $0.at.height > 40 && $0.at.minY < y }.map { ink($0).maxY }.filter { $0 <= y }.max() }

    /// Whatever is printed across something else there is to read: two texts on the same ground, or one that begins on the painted letters or on a card and goes on past their edge.
    func clashes() -> [String] {
        var found: [String] = []
        for isOnPage in [true, false] {
            let here = pieces.filter { $0.isOnPage == isOnPage }, texts = here.filter(\.isText), shapes = here.filter { !$0.isText && $0.at.width > 200 && $0.at.height > 40 }
            if isOnPage, texts.isEmpty { found.append("no words were found at all") }
            for (i, one) in texts.enumerated() {
                for other in texts[(i + 1)...] where one.at.intersects(other.at) { let a = ink(one), b = ink(other); if a.intersects(b) { found.append("\(says(a)) and \(says(b))") } }
                for shape in shapes where shape.at.intersects(one.at) && !shape.at.contains(one.at) { let a = ink(one), b = ink(shape); if a.intersects(b), !b.contains(a) { found.append("\(says(a)) and what's painted at \(Int(b.minY)) to \(Int(b.maxY))") } }
            }
        }
        return found
    }
    /// How many lines can be read, and the words that are printed in two pieces: a line that ends in a hyphen nobody wrote, or one that goes on in the middle of a word of this name.
    func read(_ name: String) -> (lines: Int, halves: [String]) {
        let words = Set(name.lowercased().split(separator: " ").map(String.init)); var count = 0, halves: [String] = []
        for piece in pieces where piece.isText {
            let lines = Self.lines(on: piece.layer); count += lines.count
            for (line, next) in zip(lines, lines.dropFirst()) {
                let end = line.split(separator: " ").last.map(String.init) ?? "", start = next.split(separator: " ").first.map(String.init) ?? ""
                if end.count > 1 && end.hasSuffix("-") || words.contains((end + start).lowercased()) { halves.append("\(end) | \(start)") }
            }
        }
        return (count, halves)
    }
    /// What somebody could read on a layer, from the top down.
    static func lines(on layer: CALayer) -> [String] {
        let paper = UIGraphicsImageRenderer(size: CGSize(width: layer.bounds.width + 24, height: layer.bounds.height + 24)).image { page in
            UIColor.white.setFill(); page.fill(CGRect(origin: .zero, size: layer.bounds.insetBy(dx: -12, dy: -12).size))
            // The letters are as light as their board asks for. Here they're black on white.
            let ink = UIGraphicsImageRenderer(size: layer.bounds.size).image { layer.render(in: $0.cgContext) }.withTintColor(.black, renderingMode: .alwaysTemplate); UIColor.black.set(); ink.draw(at: CGPoint(x: 12, y: 12))
        }
        return paper.cgImage.map { lines(in: $0) } ?? []
    }
    /// The same on a picture.
    static func lines(in image: CGImage) -> [String] {
        let request = VNRecognizeTextRequest(); request.usesLanguageCorrection = false
        try? VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? []).sorted { $0.boundingBox.midY > $1.boundingBox.midY }.compactMap { $0.topCandidates(1).first?.string }
    }
    /// The smallest things a text lies on, first.
    private func under(_ text: Piece) -> [Piece] { let middle = CGPoint(x: text.at.midX, y: text.at.midY); return pieces.filter { !$0.isText && $0.isOnPage == text.isOnPage && min($0.at.width, $0.at.height) >= 40 && $0.at.contains(middle) }.sorted { $0.at.width * $0.at.height < $1.at.width * $1.at.height } }
    /// How many texts there are that lie on something.
    var held: Int { pieces.count { $0.isText && !under($0).isEmpty } }
    /// Words that go on past the button or the card they're on.
    func spills() -> [String] {
        pieces.filter(\.isText).compactMap { text in
            for shape in under(text) {
                if shape.at.contains(text.at) { return nil }
                let words = ink(text); if words.isNull || shape.at.insetBy(dx: -1, dy: -1).contains(words) { return nil }
                if Paper(shape.layer).isGround { return "\(says(words)) goes on past what it's on, at \(Int(shape.at.minX)) to \(Int(shape.at.maxX)) and \(Int(shape.at.minY)) to \(Int(shape.at.maxY))" }
            }
            return nil
        }
    }
}
