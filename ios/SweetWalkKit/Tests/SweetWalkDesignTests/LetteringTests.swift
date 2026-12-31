import CoreGraphics
import SwiftUI
import Testing
@testable import SweetWalkDesign

struct LetteringTests {
    /// iPhone, large iPhone, iPad.
    static let boards: [(CGFloat, CGFloat)] = [(345, 380), (392, 440), (900, 620)]
    static let signs = ["PHO", "MAYA", "BREAD", "LEMONS", "DUMPLINGS", "STRAWBERRIES", "THE POND", "ICE CREAM WITH ZOË", "A PARK I'VE NEVER SEEN", "CRÈME BRÛLÉE", "ПЕЛЬМЕНИ", "餃子"]

    @Test(arguments: signs, boards) func lettersReachBothEdgesAndStayOnTheBoard(_ sign: String, _ size: (CGFloat, CGFloat)) {
        let plan = Board.plan([sign], width: size.0, height: size.1, priced: true), b = Board(plan, width: size.0, height: size.1, price: 1)
        #expect(plan.lines.joined(separator: " ") == sign)
        #expect(b.height <= size.1 * 1.01)
        for (i, line) in b.lines.enumerated() {
            let box = line.path.boundingBoxOfPath, last = i == b.lines.count - 1
            let edge = last && !plan.below ? size.0 - line.height * 1.12 : size.0
            #expect(abs(box.minX) < 0.5)
            #expect((box.maxX > edge * 0.98 || !Ruler.stretches(plan.lines[i])) && box.maxX < edge * 1.02, "\(sign), line \(i) of \(plan): \(box.maxX) of \(edge)")
        }
    }
    @Test(arguments: signs, boards) func thePriceIsBigAndClearOfTheLetters(_ sign: String, _ size: (CGFloat, CGFloat)) {
        let plan = Board.plan([sign], width: size.0, height: size.1, priced: true), b = Board(plan, width: size.0, height: size.1, price: 1)
        #expect(b.price.width >= 58 && b.price.maxX <= size.0 + 0.5 && b.price.maxY <= size.1 * 1.01, "\(sign): \(b.price)")
        for line in b.lines { #expect(!b.price.insetBy(dx: 1, dy: 1).intersects(line.path.boundingBoxOfPath.offsetBy(dx: 0, dy: line.baseline)), "\(sign)") }
    }
    @Test func aListKeepsItsLines() { #expect(Board.plan(["LEMONS", "BASIL", "PASTA"], width: 345, height: 380, priced: true).lines == ["LEMONS", "BASIL", "PASTA"]) }
    @Test(arguments: [46.0, 62, 86, 134]) func whatsOnATileNeverGetsTallerThanTheTile(most: CGFloat) {
        for lines in [["GOOD", "FOOD"], ["NOODLES"], ["LIVE SHOWS"], ["COFFEE", "BAKERIES", "NOODLES"]] {
            for width in [130.0, 268, 520] { let size = WideSign(lines: lines, upTo: most).sizeThatFits(ProposedViewSize(width: width, height: nil)); #expect(size.height <= most * 1.02 && size.width == width, "\(lines) at \(width)") }
        }
    }
}

/// Chips side by side on a row.
struct RowTests {
    @Test func aRowIsSharedOutEvenly() { #expect(share(316, among: [40, 60, 50], apart: [8, 6])! == ([100, 100, 100], 8)) }
    /// "Nothing", $15, $25 and $40 on a smaller iPhone. It used to say "Noth-ing".
    @Test func aLongerWordGetsTheRoomItNeeds() {
        #expect(share(287, among: [74, 42, 42, 42], apart: [8, 6])! == ([74, 63, 63, 63], 8))
        #expect(share(300, among: [140, 110, 20])! == ([140, 110, 50], 0))
    }
    /// "10 min", 15, 25 and 40 on the smallest one. 40 was on a row by itself.
    @Test func theyMoveCloserTogetherBeforeOneGetsARowOfItsOwn() { #expect(share(287, among: [66, 66, 66, 66], apart: [8, 6, 4])! == ([67.25, 67.25, 67.25, 67.25], 6)) }
    /// "Show the way", "What's there?" and "Change of plan" on a walk. On an iPad the middle one stood alone in the middle of an empty line under the other two.
    @Test func aThirdChoiceStandsBetweenTheOthersWhereThereIsRoom() {
        #expect(lines(of: [115, 138, 126], between: [1], in: 620) == [[0, 1, 2]]); #expect(lines(of: [115, 138, 126], between: [1], in: 354) == [[0, 2], [1]], "on a phone they'd read as one sentence")
        #expect(lines(of: [115, 138, 126], between: [1], in: 443) == [[0, 1, 2]] && lines(of: [115, 138, 126], between: [1], in: 442) == [[0, 2], [1]]); #expect(lines(of: [310, 420, 380], between: [1], in: 354) == [[0], [2], [1]], "in very large text each has a line, and the two that were there first stay first")
    }
    @Test func twoShareALineOrEachHasOne() { #expect(lines(of: [100, 80], in: 196) == [[0, 1]] && lines(of: [100, 80], in: 195) == [[0], [1]]); #expect(lines(of: [100], in: 90) == [[0]]) }
    @Test func whatDoesNotFitIsNeverSquashed() { #expect(share(100, among: [60, 50], apart: [8, 4]) == nil); #expect(share(118, among: [60, 50], apart: [8, 4])! == ([60, 50], 8)) }
}
