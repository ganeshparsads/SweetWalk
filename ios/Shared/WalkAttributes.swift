import ActivityKit
import Foundation

/// What the lock screen shows during a walk.
struct WalkAttributes: ActivityAttributes {
    /// `line` is what to say at the counter, for something they've paid for on the way. Nobody has to open the app there for it.
    struct ContentState: Codable, Hashable { var start, end: Date; var line: String? }
    var words, place: String
    /// Said by the app, in the language picked there. The card is drawn by a separate program that doesn't know it.
    var coming, late, there: String
    var minutes: Int
    var ground, paint: UInt32
}
