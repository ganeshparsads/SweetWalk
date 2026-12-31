import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// "Change of plan" always asks this first. Keeping it is the large one, and cancelling is red because the walk is gone with it.
struct ChangePlan: View {
    let outing: Outing, model: StallModel
    static let paint = Paint.page
    var body: some View {
        Plainly(trouble: model.words.changing(outing, of: model.stall.plans.count, now: model.now)) {
            Button(say("Keep it")) { model.keepThePlan() }.buttonStyle(PaintedButton())
            Button(say("Replace it")) { model.replaceWalk() }.buttonStyle(OutlinedButton())
            Button(say("Cancel walk")) { model.cancelWalk() }.buttonStyle(RedButton())
        }
        .environment(\.paint, Self.paint).environment(\.goBack) { model.keepThePlan() }
    }
}

/// The helper holds a table or a spot, and that's gone with the walk.
struct GiveUpSeat: View {
    let run: Run, model: StallModel
    var body: some View {
        Plainly(trouble: model.words.givingUp(run).until(model)) { AnywayOrKeep(matter: .seat, model: model) }
            .environment(\.paint, ChangePlan.paint).environment(\.goBack) { model.backFromTheQuestion() }
    }
}

/// The two answers to the second question.
struct AnywayOrKeep: View {
    let matter: StallModel.Matter
    /// What the first one says when it does more than that.
    var says: String?
    let model: StallModel
    @MainActor static func words(_ model: StallModel) -> String { model.isToBeReplaced ? say("Replace it anyway") : say("Cancel walk anyway") }
    var body: some View {
        Button(says ?? Self.words(model)) { model.agree(to: matter) }.buttonStyle(PaintedButton())
        Button(say("Keep it")) { model.keepThePlan() }.buttonStyle(OutlinedButton())
    }
}

extension Words.Trouble {
    /// With another walk to come in its place nothing is lost yet, and that's said too.
    @MainActor func until(_ model: StallModel) -> Self { var it = self; if model.isToBeReplaced { it.text += " " + model.words.untilThen }; return it }
}
