import CoreGraphics

/// How several things side by side share out a row: evenly, but one that needs more than that gets what it needs, so no word is broken in two.
/// They move closer together before one of them has to go onto a second row. Nil when that doesn't help either.
public func share(_ room: CGFloat, among needs: [CGFloat], apart gaps: [CGFloat] = [0]) -> (widths: [CGFloat], gap: CGFloat)? {
    let between = CGFloat(needs.count - 1), all = needs.reduce(0, +)
    guard let gap = gaps.first(where: { all + $0 * between <= room }) else { return nil }
    var widths = needs, left = room - gap * between, open = Array(needs.indices)
    while let most = open.max(by: { needs[$0] < needs[$1] }), needs[most] > left / CGFloat(open.count) { left -= needs[most]; open.removeAll { $0 == most } }
    for i in open { widths[i] = left / CGFloat(open.count) }
    return (widths, gap)
}

/// Which of several small choices share a line: all of them, or else those that stand `between` the others go onto lines of their own under them.
/// Three on a line need more air than two, or they read as one sentence. When not even the others fit beside each other, each gets a line.
public func lines(of needs: [CGFloat], between: Set<Int> = [], in room: CGFloat, air: CGFloat = 32, gap: CGFloat = 16) -> [[Int]] {
    func fit(_ line: [Int], _ gap: CGFloat) -> Bool { line.reduce(CGFloat(line.count - 1) * gap) { $0 + needs[$1] } <= room }
    let all = Array(needs.indices), others = all.filter { !between.contains($0) }
    if !between.isEmpty, fit(all, air) { return [all] }
    return (fit(others, gap) ? [others] : others.map { [$0] }) + between.sorted().map { [$0] }
}
