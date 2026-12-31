import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// The card after the last plan, when there are fewer than three to pick from: NO OTHER MATCHES RIGHT NOW. On its other side is what else was looked into, and what was in the way. "A museum: shut at that time." With three plans there's nothing to explain.
/// It isn't a plan, so it has no color of its own and nothing on it says yes.
struct DidntFit: View {
    /// What stands for this one among the cards, which go by the plan on them.
    static let id = UUID()
    let fell: [(what: String, why: String)], isFront: Bool
    @State private var isTurned = false
    @Environment(\.paint) private var board
    var body: some View {
        TwoSided(lies: Turned(isOver: isTurned, keeps: true, turnsBack: say("Turn it back")), turnOver: turn) {
            VStack(alignment: .leading, spacing: 16) {
                SignText(lines: [say("NO OTHER"), say("MATCHES"), say("RIGHT NOW")], spoken: say("No other matches right now"))
                    .frame(maxHeight: 260)
                Spacer(minLength: 0)
                why
            }
            .padding(20).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).modifier(ItsEdge(paint: board))
        } back: {
            Reverse(paint: board) {
                Whole(say("What didn't fit"), .heading).accessibilityAddTraits(.isHeader).hearsItTurn(onTheBack: true)
                ForEach(fell, id: \.what) { one in
                    VStack(alignment: .leading, spacing: 2) { Whole(one.what, .sentence.weight(.heavy)); Whole("\(one.why.capitalizedFirst).", .sentence) }
                        .accessibilityElement(children: .ignore).accessibilityLabel("\(one.what): \(one.why).").accessibilityAddTraits(.isStaticText)
                }
            } foot: { why.padding(.bottom, 12) }.modifier(ItsEdge(paint: board))
        }
        .contentShape(.rect).onTapGesture(perform: turn)
        .allowsHitTesting(isFront).isAway(!isFront)
        // Whoever comes back to it finds the side they'd see first.
        .onChange(of: isFront) { if !$1 { isTurned = false } }
    }
    private var why: some View { TurnsOver(words: say("See why"), turn: turn).buttonStyle(OutlinedButton()).environment(\.turnsAt, .center) }
    private func turn() { isTurned.toggle() }
}
/// It's as plum as the page, so a line shows where the card ends.
private struct ItsEdge: ViewModifier {
    let paint: Paint
    func body(content: Content) -> some View { content.overlay { RoundedRectangle(cornerRadius: Corner.card, style: .continuous).strokeBorder(paint.paintColor.opacity(0.6), lineWidth: 2).allowsHitTesting(false).accessibilityHidden(true) } }
}
