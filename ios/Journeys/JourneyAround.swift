import Foundation

/// Getting around: the bar at the foot, the way back, the settings and what lies behind them.
extension Journey {
    @MainActor func around(_ i: some Hands) async throws {
        switch self {
        case .fourParts: try await fourParts(i)
        case .backFromAPlan: try await backFromAPlan(i)
        case .pullingBack: try await pullingBack(i)
        case .wishing: try await wishing(i)
        case .intoHealth: try await intoHealth(i)
        case .notIntoHealth: try await notIntoHealth(i)
        case .healthOnceMore: try await healthOnceMore(i)
        case .stepsAndCalories: try await stepsAndCalories(i)
        case .healthKeepsThem: try await healthKeepsThem(i)
        default: throw Missed("Nobody goes around in \(rawValue)")
        }
    }

    private static let health = (asks: "Put your walks in Apple Health?", says: "Other apps can count a walk once it's in Apple Health.", flips: "Put my walks in Apple Health")
    /// The end of a walk, as far as the board after it. With Health in this copy that's the question about it, and nobody has to look for it on Profile.
    @MainActor private func done(_ i: some Hands, health: String? = nil, keep: String = UUID().uuidString) async throws {
        if let health { try await i.open("paid", "-nowhere", "-health", health, "-keep", keep) } else { try await i.open("paid", "-nowhere") }
        try await i.see("How was it?"); try await i.never("Apple Health"); try await i.never("on this walk"); try await i.tap("Done"); if Self.aSeasonStarts { try await i.tap("Nice") }; try await i.see(health == nil ? "Goals" : Self.health.asks)
    }
    /// After a finished walk there's one question, on a board of its own, and it says what it's good for. iOS asks after the yes, and from then on there's only a switch.
    @MainActor func intoHealth(_ i: some Hands) async throws {
        let (asks, says, flips) = Self.health
        try await done(i, health: "unasked"); try await i.see(says); try await i.see("Not now"); try await i.see("You can change this in Settings."); try await hasNoBar(i); try await i.miss("Back"); try await i.picture("320-into-health"); try await i.tap("Put them in"); try await i.see("Get me moving"); try await i.never(asks)
        try await i.tap("Profile"); try await i.see("Goals"); try await i.never(asks); try await i.tap("Settings"); try await i.see("Saves your walks"); try await i.tap(beginning: "Apple Health"); try await i.show(flips); try await i.see(says); guard try await i.isOn(flips) else { throw Missed("They've said yes, and the switch is off") }; try await i.picture("321-the-switch")
        for one in ["Steps", "Calories"] { guard try await !i.isOn(one) else { throw Missed("\(one) came on with it") } }
        // Off again, and what's in there stays.
        try await i.show(flips); try await i.flip(flips); try await i.see("The walks that are in there stay."); guard try await !i.isOn(flips) else { throw Missed("It can't be switched off") }
        // They've said no to iOS. The app goes on, nothing says that walks are saved, and only Health's own app can change that.
        try await done(i, health: "refuses"); try await i.tap("Put them in"); try await i.see("Get me moving"); try await i.tap("Settings"); try await i.see("What we suggest"); try await i.never("Saves your walks"); try await i.tap(beginning: "Apple Health"); try await i.show(flips); try await i.see("Health isn't taking walks from Sweet Walk."); try await i.never(says); try await i.picture("322-health-says-no")
    }
    /// A no is a no. Whoever thinks better of it has the switch. Where there's no Health nothing says so.
    @MainActor func notIntoHealth(_ i: some Hands) async throws {
        let (asks, says, flips) = Self.health, keep = UUID().uuidString
        try await done(i, health: "unasked", keep: keep); try await i.tap("Not now"); try await i.see("Get me moving"); try await i.never(asks); try await i.tap("Profile"); try await i.see("Goals"); try await i.never(asks)
        try await i.tap("Settings"); try await i.tap(beginning: "Apple Health"); try await i.show(flips); guard try await !i.isOn(flips) else { throw Missed("They've said no, and the switch is on") }; try await i.see(says); try await i.never("The walks that are in there")
        try await i.open("paid", "-nowhere", "-health", "unasked", "-keep", keep); try await i.see("Get me moving"); try await i.never(asks)
        try await i.tap("Settings"); try await i.tap(beginning: "Apple Health"); try await i.show(flips); try await i.flip(flips); guard try await i.isOn(flips) else { throw Missed("It can't be switched on") }
        // The next walk is worked out already, and it isn't offered right after that question.
        try await i.open("paid", "-health", "unasked"); try await i.tap("Done"); if Self.aSeasonStarts { try await i.tap("Nice") }; try await i.see(asks); try await i.tap("Not now"); try await i.see("Get me moving"); try await i.never("See you soon")
        // What they found is worth a label, and that comes first. Home leads on from there and not past the question.
        try await i.open("paid", "-want", "bread", "-health", "unasked"); try await i.goOn(); try await i.write("a cat asleep in the window", in: "Something else you found"); try await i.tap("Done"); try await i.see("You found it at Crumb & Sons."); try await i.never(asks); try await i.tap("Home"); try await i.see(asks); try await i.tap("Not now"); try await i.see("Get me moving")
        try await done(i); try await i.never("Apple Health"); try await i.tap("Settings"); try await i.see("What we suggest"); try await i.never("Apple Health")
    }
    /// The app is closed on that board. The next time it's up again, once, and from then on the question waits on Profile.
    @MainActor func healthOnceMore(_ i: some Hands) async throws {
        let asks = Self.health.asks, keep = UUID().uuidString
        try await done(i, health: "unasked", keep: keep); try await i.open("paid", "-nowhere", "-health", "unasked", "-keep", keep); try await i.see(asks); try await hasNoBar(i); try await i.picture("320b-once-more")
        try await i.open("paid", "-nowhere", "-health", "unasked", "-keep", keep); try await i.see("Get me moving"); try await i.never(asks); try await i.tap("Profile"); try await i.show(asks); try await i.picture("320c-on-profile"); try await i.tap("Not now"); try await i.miss("Put them in"); try await i.never(asks)
    }
    /// Steps and calories are nowhere until somebody turns them on. Then they're on Profile and on the board after a walk, and on a picture only when they're added to it.
    @MainActor func stepsAndCalories(_ i: some Hands) async throws {
        try await i.open("paid", "-nowhere", "-health", "yes", "-page", "walked"); try await i.see("Turn on one, both or neither."); for one in ["Steps", "Calories"] { guard try await !i.isOn(one) else { throw Missed("\(one) is on by itself") } }; try await i.picture("324-steps-and-calories")
        try await i.flip("Steps"); try await i.show("Show me where"); try await i.tap("Show me where"); try await i.see("Privacy & Security"); try await i.picture("325-where-ios-has-it"); try await i.tap("Got it"); try await i.show("Calories"); try await i.flip("Calories")
        try await i.tap("Profile"); try await i.show("Walked on Sweet Walk"); try await i.see("This week, from"); try await i.picture("326-on-profile")
        // On a phone that lets nothing be read, or before there's anything, there's no card and no line.
        try await i.open("paid", "-nowhere", "-health", "yes", "-shows", "both"); try await i.see("on this walk."); try await i.picture("327-there"); try await i.tap("Share it"); try await i.never(" steps"); try await i.tap("On the poster"); try await i.flip("Steps"); try await i.flip("Calories"); try await i.tap("Done"); try await i.see(" steps, "); try await i.picture("328-shared"); for look in ["Portrait", "Square", "Wide"] { try await i.tap(look); try await i.see(" steps, "); try await i.picture("329-shared-\(look.lowercased())") }
        // Friends are shown none of it, and the next time nothing is picked.
        try await i.tap("My friends"); try await i.see("This is all they see"); try await i.never(" steps"); try await i.tap("Back"); try await i.tap("Back"); try await i.tap("Share it"); try await i.see("On the poster"); try await i.never(" steps")
    }
    /// Whoever erases everything hears that Health keeps what's in there, and how to take it out. Before anything went in there's nothing to say.
    @MainActor func healthKeepsThem(_ i: some Hands) async throws {
        let stays = "Your walks in Apple Health stay there.", erase = "Erase everything it learned"
        func knows() async throws { try await i.tap("Settings"); try await i.tap(beginning: "My data"); try await i.show(erase) }
        try await done(i, health: "unasked"); try await i.tap("Not now"); try await knows(); try await i.never(stays)
        try await done(i, health: "unasked"); try await i.tap("Put them in"); try await i.see("Get me moving"); try await knows(); try await i.see(stays); try await i.see("delete its data"); try await i.picture("323-health-keeps-them")
        try await i.tap(erase); try await i.see(stays); try await i.tap("Erase it all"); try await i.see(erase); try await i.never(stays)
    }

    static let parts = ["Home", "Friends", "Profile", "Settings"]
    /// Which part of the app this is, by the one that's filled in the bar at the foot.
    @MainActor func isIn(_ part: String, _ i: some Hands, of all: [String] = parts) async throws { for one in all { try await i.see(one, filled: one == part) } }
    @MainActor private func hasNoBar(_ i: some Hands) async throws { for part in Self.parts { try await i.miss(part) } }

    /// Every part of the app is one tap away, from today's board and from however deep in another part.
    @MainActor func fourParts(_ i: some Hands) async throws {
        try await i.open("start"); try await isIn("Home", i); try await i.miss("Calendar"); try await i.tap("Profile"); try await i.tap(beginning: "See "); try await i.see("See them as a list"); try await isIn("Profile", i); try await i.see("Back"); try await i.picture("250-calendar")
        // The list of them is a tap from the week too, and a part of Profile as well.
        try await i.open("start"); try await i.tap("Profile"); try await i.tap("My walks"); try await i.see("My walks"); try await i.miss("See them as a list"); try await isIn("Profile", i); try await i.tap("Back"); try await i.see("Goals")
        let before = i.taps; try await i.tap("Friends"); try await i.see("Say sweet!"); try await isIn("Friends", i); try await i.tap("Profile"); try await i.see("Goals"); try await isIn("Profile", i); try await i.tap("Settings"); try await i.see("What we suggest"); try await isIn("Settings", i); try await i.miss("Back"); try await i.tap("Home"); try await i.see("Get me moving"); try within(before + 4, i)
        // Two pages deep it's still the same part, and one tap leads out of it. The part you're in leads to its own first page.
        try await i.open("start", "-page", "place"); try await i.see("What you went for"); try await i.tap("Settings"); try await i.see("What we suggest"); try await i.tap("Profile"); try await i.tap(beginning: "My places"); try await i.see("times so far"); try await isIn("Profile", i); try await i.tap("Profile"); try await i.see("Goals"); try await i.miss("Back")
        // A plan stays where it is, whichever way somebody goes.
        try await i.open("going"); try await isIn("Home", i); for part in ["Settings", "Friends", "Profile"] { try await i.tap(part) }; try await i.see("Goals"); try await i.tap("Home"); try await i.see("Get me moving"); try await i.tap(beginning: "Corner Market"); try await i.see("Leave at 12:30")
        // Where nobody keeps friends there are three.
        try await i.open("start", "-nofriends"); try await isIn("Home", i, of: ["Home", "Profile", "Settings"]); try await i.miss("Friends"); try await i.picture("251-three-parts")
        // The first screens, a walk, and whatever asks something have the board to themselves.
        for scene in ["first", "out", "walking", "paid", "asking"] { try await i.open(scene); _ = try await i.buttons(); try await hasNoBar(i) }
        try await i.open("ready", "-runner", "plain", "-page", "gets"); try await i.see("This is all it would get:"); try await hasNoBar(i)
        for scene in ["door", "guest", "picks", "extras"] { try await i.open(scene); _ = try await i.buttons(); try await hasNoBar(i) }
        // Signing in later on is a page like any other, so the bar is the way out of it.
        try await i.open("start", "-account", "out", "-page", "signin"); try await i.see("Continue with Apple"); try await isIn("Home", i); try await i.tap("Stay a guest"); try await i.see("Get me moving"); try await isIn("Home", i)
    }

    /// From wherever they are to the one walk that's planned: home, and there by its line, which says where and when.
    @MainActor func toThePlan(_ i: some Hands) async throws {
        try await i.tap("Home"); try await i.see("Get me moving")
        guard let line = try await i.buttons().first(where: { $0.contains(", Today at ") || $0.contains(", Tomorrow at ") }) else { throw Missed("No line about the walk that's planned") }
        try await i.tap(line); try await i.miss("Get me moving")
    }
    /// Whoever has said yes, for today or for tomorrow, gets back to the start, and finds the plan as it was. Looking around there changes nothing about it.
    @MainActor func backFromAPlan(_ i: some Hands) async throws {
        try await i.open("offer"); try await i.tap("I'll go at 12:30"); try await i.see("Leave at 12:30"); try await i.tap("Back"); try await i.see("Get me moving"); try await i.see("Corner Market"); try await i.never("takes the place of"); try await i.picture("252-back-from-a-plan")
        try await i.miss("Back"); try await i.goLooking(); try await i.see("When?"); try await i.tap("Back"); try await i.tap(beginning: "Corner Market"); try await i.see("Leave at 12:30"); try await i.see("See you out there")
        // The line about it is the one way back to it. So on the start board there's nothing for a drag to do, and the mark leads nowhere else either.
        try await i.pullFromTheEdge(); try await i.see("Get me moving"); try await i.pullFromTheEdge(); try await i.see("Get me moving"); try await i.tap("Sweet Walk"); _ = try await i.buttons(); try await i.see("Get me moving"); try await i.miss("Leave now"); try await i.tap(beginning: "Corner Market"); try await i.see("Leave at 12:30")
        try await i.open("start", "-way", "foot"); try await i.goLooking(); try await forTomorrow(i); try await saysTheDayOnce(i); try await i.tap(beginning: "I'll go at"); try await i.see("Change of plan"); try await i.tap("Back"); try await i.see("Get me moving"); try await i.see("minutes on foot"); try await i.miss("Show the way"); try await i.miss("Back"); try await toThePlan(i); try await i.see("Change of plan")
        // A suggestion that's still up isn't on that line, so the start board has a way back to it.
        try await i.open("offer"); try await i.tap("Sweet Walk"); try await i.see("Get me moving"); try await i.tap("Back"); try await i.see("I'll go at 12:30")
        // A walk that's under way has no way back. It ends when they're there, or when they say so.
        try await i.open("walking"); _ = try await i.buttons(); try await i.miss("Back")
    }

    /// A particular place goes on Want to go by its name. When it's open and in reach it comes up first and says where it's from, taking it off can be undone, and having been there ticks it off.
    @MainActor func wishing(_ i: some Hands) async throws {
        try await i.open("start"); try await i.tap("Profile"); try await i.show("Want to go"); try await i.tap(beginning: "Want to go"); try within(2, i); try await i.see("A place you've heard about"); try await i.miss("Close enough today"); try await i.picture("254-want-to-go")
        let field = "A place you've heard about"
        try await i.write("Nowhere", in: field); try await i.tap("Add it"); try await i.see("We couldn't find"); try await i.picture("254b-not-on-the-map"); try await i.tap("Back to my list")
        try await i.open("start", "-page", "wishes"); try await i.write("two scoops", in: field); try await i.tap("Add it"); try await i.see("Which one?"); try await i.picture("255-which-one"); try await i.tap(beginning: "Two Scoops"); try await i.see("Two Scoops is on your list."); try await i.see("Elm Street")
        // Once is enough.
        try await i.write("Two Scoops", in: field); try await i.tap("Add it"); try await i.tap(beginning: "Two Scoops"); try await i.see("Two Scoops is on your list already.")
        // It leads, whatever else there is, and says why. There are others beside it.
        try await i.tap("Back"); try await i.goLooking(); try await forTomorrow(i); try await i.see("I'll go"); try await i.see("It's on your Want to go list."); try await i.see("Two Scoops"); try await i.picture("256-from-want-to-go")
        // Not when it's too far for today.
        try await i.open("start", "-wishes"); try await i.set("Minutes to get there", to: "15"); try await i.goLooking(); try await forTomorrow(i); try await i.see("I'll go"); try await i.never("on your Want to go list")
        // A page of its own says how far it is, and taking it off can be undone.
        try await i.open("start", "-wishes", "-page", "you"); try await i.show("Want to go"); try await i.see("1 saved"); try await i.tap(beginning: "Want to go"); try await i.tap(beginning: "Two Scoops"); try await i.see("On your list since"); try await i.picture("257-one-place")
        try await i.tap("Take it off my list"); try await i.see("Two Scoops is off your list."); try await i.tap("Undo"); try await i.never("is off your list"); try await i.tap(beginning: "Two Scoops"); try await i.tap("Take it off my list"); try await i.see("Two Scoops is off your list.")
        try await i.tap("Back"); try await i.show("Want to go"); try await i.see("You've been to all of them")
        // Without the map nobody knows where that is, and it says so.
        try await i.open("start", "-signal", "60", "-page", "wishes"); try await i.write("Two Scoops", in: field); try await i.tap("Add it"); try await i.see("The map isn't answering.")
    }

    /// Wherever the arrow is, a finger from the left edge goes back as well, one board at a time, and out of an open tile first. Where there's nothing to go back to it does nothing.
    @MainActor func pullingBack(_ i: some Hands) async throws {
        for page in ["goals", "limits", "privacy", "receipt", "places", "wishes", "joys", "insteadof", "labels", "mood", "when", "share"] {
            try await i.open("start", "-page", page); try await i.see("Back"); try await i.pullFromTheEdge(); try await i.see("Get me moving"); try await i.miss("Back")
        }
        try await i.open("start", "-page", "place"); try await i.see("What you went for"); try await i.pullFromTheEdge(); try await i.see("times so far"); try await i.pullFromTheEdge(); try await i.see("Get me moving")
        try await i.open("start", "-page", "joys"); try await i.tap("Games & sport"); try await i.see("Type your own"); try await i.pullFromTheEdge(); try await i.miss("Climbing"); try await i.miss("Type your own"); try await i.see("Books & art"); try await i.pullFromTheEdge(); try await i.see("Get me moving")
        try await i.open("offer"); try await i.tap("What's there?"); try await i.see("Save it to Want to go"); try await i.pullFromTheEdge(); try await i.miss("Save it to Want to go"); try await i.see("What's there?")
        try await i.open("start"); try await i.tap("Profile"); try await i.tap(beginning: "See "); try await i.see("See them as a list"); try await i.pullFromTheEdge(); try await i.see("Goals")
        // Nothing to go back to: the parts of the app themselves, today's board, and a walk that's under way.
        try await i.pullFromTheEdge(); try await i.see("Goals"); try await i.open("start"); try await i.pullFromTheEdge(); try await i.see("Get me moving"); try await i.open("walking"); try await i.pullFromTheEdge(); try await i.see("I'm there")
    }
}
