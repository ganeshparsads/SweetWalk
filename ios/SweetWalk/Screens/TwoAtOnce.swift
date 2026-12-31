import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// "PICK ONE" Two walks at the same time, each on a card with its place and its hours. The one they tap is the one they keep, and only then does anything happen to the other.
/// It only comes up when they really are at the same time, so nobody reads about a clash that isn't one.
struct TwoAtOnce: View {
    let torn: StallModel.Torn
    let model: StallModel
    static let paint = Paint.page
    var body: some View {
        Hoarding(least: 180) { SignText(say("PICK"), say("ONE"), spoken: say("Pick one")) } panel: {
            VStack(alignment: .leading, spacing: 18) {
                Text(model.words.eitherOr(torn.over.count + 1)).sentence()
                VStack(alignment: .leading, spacing: 10) {
                    ForEach([torn.new] + torn.over) { o in
                        let span = model.words.span(o, now: model.now)
                        VStack(alignment: .leading, spacing: 6) {
                            SmallCard(minutes: o.minutes, paint: o.paint, name: model.words.title(o).capitalizedFirst, detail: span) { model.choose(o.id) }.accessibilityLabel([model.words.spoken(o), span].aloud)
                            // What goes with it, if there's more to it than the walk.
                            if let costs = model.costs(o) { Text(costs).aside() }
                        }
                    }
                }
            }
        }
        .environment(\.paint, Self.paint)
        // Back is neither. Everything's the way it was.
        .environment(\.goBack) { model.keepThePlan() }
    }
}
