import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// How something gets ordered, where somebody pays for it, and who takes the money. It's under the budget, and on the helper's page in practice. It only has the ways there are.
struct HowPaying: View {
    let model: StallModel
    @Environment(\.isPractice) private var isPractice

    var body: some View {
        Part(title: say("How paying works")) {
            VStack(alignment: .leading, spacing: 12) {
                way(say("One yes, one order"), say("You see what it is and what it costs, and your yes is to exactly that."))
                way(say("Order without asking each time"), inAdvance)
                // A yes in advance is to orders and never to a call, whatever its limit is.
                way(say("At the counter"), say("After a call to order ahead you pay there, when you pick it up. For now only the made-up shop in practice can be called.") + " " + say("Each call takes a yes of its own."))
                way(say("At Square"), say("You pay on the place's own page at Square. Only you can press pay."))
            }
        }
    }
    /// Its limit and how long it's good for while there is one, and before that what it would be.
    private var inAdvance: String {
        (isPractice || model.permit == nil ? nil : model.words.lets(model.stall, now: model.now)) ?? say("With one yes in advance it orders by itself, up to the amount you set for an order, for 30 days or until you turn it off.")
    }
    private func way(_ name: String, _ text: String) -> some View { VStack(alignment: .leading, spacing: 0) { Whole(name, .system(.callout, design: .rounded, weight: .black)); Text(text).aside() }.readsAsOne([name, text]) }
}
