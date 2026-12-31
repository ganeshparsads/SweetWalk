import Foundation

/// How the price is paid. A run goes along the same streets as a walk, only faster.
public enum Way: String, Codable, CaseIterable, Sendable, Blank {
    case foot, run, bike
    public static let blank = Way.foot
    /// Meters of street a minute, at an easy pace. A run at this one leaves breath to talk: six and a half minutes for a kilometer.
    public var street: Double { switch self { case .foot: 75; case .run: 155; case .bike: 250 } }
    /// Meters away in a straight line for each minute. Streets are never straight.
    public var metersPerMinute: Double { street * (self == .bike ? 0.8 : 0.85) }
    public var how: String { switch self { case .foot: say("on foot"); case .run: say("running"); case .bike: say("by bike") } }
    /// The same in one word, painted under the minutes in their ring.
    public var sign: String { switch self { case .foot: say("WALK"); case .run: say("RUN"); case .bike: say("BIKE") } }
}

/// What someone answers when a sign asks how they pay.
public enum Pay: String, Codable, CaseIterable, Sendable, Blank {
    case foot, run, bike, either
    public static let blank = Pay.foot
    public var ways: [Way] { switch self { case .foot: [.foot]; case .run: [.run]; case .bike: [.bike]; case .either: [.foot, .bike] } }
    /// For a button. "Ride" can mean a car, so nothing says that. "Any" stands beside three others, and still means on foot or by bike: nobody is made to run who hasn't said so.
    public var name: String { switch self { case .foot: say("Walk"); case .run: say("Run"); case .bike: say("Bike"); case .either: say("Any") } }
    /// Over the minutes, which end the sentence: "Walk for up to 25 minutes each way".
    public var goesFor: String { switch self { case .foot: say("Walk for up to"); case .run: say("Run for up to"); case .bike: say("Bike for up to"); case .either: say("Go for up to") } }
    public var how: String { switch self { case .foot: Way.foot.how; case .run: Way.run.how; case .bike: Way.bike.how; case .either: say("on foot or by bike") } }
    /// The page about how far, what time and what weather is about what they do. Setup shows it as well, before anybody has said, and then it's a walk.
    public var kind: (name: String, sign: [String]) {
        switch self {
        case .foot, .either: (say("My kind of walk"), [say("MY KIND"), say("OF WALK")])
        case .run: (say("My kind of run"), [say("MY KIND"), say("OF RUN")])
        case .bike: (say("My kind of biking"), [say("MY KIND"), say("OF BIKING")])
        }
    }
    /// The question about their habits.
    public var insteadOfWhat: String { switch self { case .foot, .either: say("What could a walk take the place of?"); case .run: say("What could a run take the place of?"); case .bike: say("What could biking take the place of?") } }
}
