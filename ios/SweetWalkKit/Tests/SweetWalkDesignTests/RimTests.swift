@testable import SweetWalkCore
@testable import SweetWalkDesign
import SwiftUI
import Testing

struct RimTests {
    /// Every mark, by the point it starts at.
    private func marks(_ minutes: Int, _ size: CGFloat) -> [CGPoint] {
        var starts: [CGPoint] = []; Rim(minutes: minutes).path(in: CGRect(x: 0, y: 0, width: size, height: size)).forEach { if case .move(let to) = $0 { starts.append(to) } }; return starts
    }
    @Test func thereIsAMarkForEveryMinute() {
        for minutes in 1...90 { for size in [40.0, 106, 340] as [CGFloat] {
            let all = marks(minutes, size); #expect(all.count == minutes && Set(all.map { "\(Int($0.x * 100)) \(Int($0.y * 100))" }).count == minutes, "\(minutes) at \(size)")
            let path = Rim(minutes: minutes).path(in: CGRect(x: 0, y: 0, width: size, height: size)); #expect(CGRect(x: 0, y: 0, width: size, height: size).contains(path.boundingRect) && !path.contains(CGPoint(x: size / 2, y: size / 2)), "it stays on the label, and off the words")
        } }
    }
    /// Two people read "8 MIN" in the ring and asked what takes eight minutes. So it says it's a walk, a run or a ride. Only where on foot and by bike are both fine nobody knows yet.
    @Test func theRingSaysWhatTheMinutesAre() {
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) {
            for (way, word) in [(Way.foot, tongue == .english ? "WALK" : "CAMINA"), (.run, tongue == .english ? "RUN" : "CORRE"), (.bike, tongue == .english ? "BIKE" : "BICI")] { #expect(MinutesNumber.lines(8, way).map(\.text) == ["8", "MIN", word]) }
            #expect(MinutesNumber.lines(8, nil).map(\.text) == ["8", "MIN"])
            // All of it stands in the middle, inside the rays.
            for minutes in [8, 25, 90] { for way in [nil] + Way.allCases.map(Optional.some) {
                let lines = MinutesNumber.lines(minutes, way), tall = lines.reduce(0) { $0 + $1.cap } + MinutesNumber.gap * Double(lines.count - 1); var top = -tall / 2
                for line in lines { let wide = SignFace.outline(line.text, cap: line.cap * 100, stretch: line.stretch).boundingBoxOfPath.width / 200, far = max(abs(top), abs(top + line.cap)); #expect(hypot(wide, far) < RingShape(minutes: minutes).inner / 2, "\(line.text) in \(tongue), \(minutes)"); top += line.cap + MinutesNumber.gap }
            } }
        } }
    }
}
