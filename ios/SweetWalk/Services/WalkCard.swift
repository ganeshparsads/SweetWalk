import ActivityKit
import SweetWalkCore
import Foundation

/// Puts the walk on the lock screen, so the phone can stay in a pocket.
enum WalkCard {
    /// What to say at the counter goes on it too, once that's known. See `Words.inPocket`.
    @MainActor static func show(_ o: Outing, from start: Date, saying line: String? = nil) {
        hide()
        let card = card(for: o)
        Errand.run {
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            let end = start + Double(o.minutes) * 60
            _ = try? Activity.request(attributes: card, content: ActivityContent(state: .init(start: start, end: end, line: line), staleDate: end + 1800))
        }
    }
    /// Said by the app, because by the time it's shown the language may have changed.
    static func card(for o: Outing) -> WalkAttributes {
        let colors = o.paint.turned
        return WalkAttributes(words: o.words.capitalizedFirst, place: o.spot.name, coming: Words.coming(o), late: say("You should be at \(o.spot.name) by now."), there: say("There"), minutes: o.minutes, ground: colors.ground, paint: colors.paint)
    }
    /// The card that's up says this too from now on.
    @MainActor static func add(_ line: String) {
        Errand.run { Task { for card in Activity<WalkAttributes>.activities { await card.update(ActivityContent(state: .init(start: card.content.state.start, end: card.content.state.end, line: line), staleDate: card.content.staleDate)) } } }
    }
    @MainActor static func hide() {
        Errand.run {
            let running = Activity<WalkAttributes>.activities.map(\.id)
            Task { for a in Activity<WalkAttributes>.activities where running.contains(a.id) { await a.end(nil, dismissalPolicy: .immediate) } }
        }
    }
}
