import Foundation

/// Walks that are planned for them, and the paid plan that's for.
extension Journey {
    @MainActor func plannedForThem(_ i: some Hands) async throws {
        switch self {
        case .aWeekAhead: try await aWeekAhead(i)
        case .whatItCosts: try await whatItCosts(i)
        case .whenItsOver: try await whenItsOver(i)
        case .oneYesForAll: try await oneYesForAll(i)
        case .whoHasThemPlanned: try await whoHasThemPlanned(i)
        default: throw Missed("Nobody plans ahead in \(rawValue)")
        }
    }
    private static let door = "How often", button = "Start 3 days free"

    /// They say how often, start their free days, and the week is there. One tap brings another walk or none, and nothing is made of that.
    @MainActor func aWeekAhead(_ i: some Hands) async throws {
        try await i.open("start", "-few", "-shop", "new", "-calendar", "open"); try await i.tap("Settings"); try await i.show("Walks planned for you"); try await i.picture("350-in-settings"); try await i.tap(beginning: Self.door)
        try await i.see("On these days"); try await i.see("3 times a week"); try await i.picture("351-how-often")
        // All the way over is every day, and it's kept while they look at what that costs. What they type stands there as they've typed it.
        try await i.set(Self.door, to: "7"); try await i.tap("Plan my walks"); try await i.see("$4.99 a month"); try await i.tap("Not now"); try await i.show("A walk every day"); try await i.tap(beginning: Self.door); try await i.see("Every day"); try await i.set(Self.door, to: "3"); try await i.tap("Plan my walks")
        try await i.see("$4.99 a month"); try await i.see("Free until"); try await i.see("Cancel any time"); try await i.picture("352-what-it-costs"); try await i.tap(Self.button)
        try await i.see("Planned"); let first = try await i.tap(beginning: "Not that day: "), place = String(first.dropFirst("Not that day: ".count)); try await i.see(": off"); try await i.never("missed"); try await i.picture("353-the-week")
        try await i.tap("Put \(place) back"); try await i.miss("Put \(place) back"); try await i.show("3 walks a week"); try await i.tap(beginning: "Another one instead of "); try await i.see("Not that day")
        // They stay in Home, on the line over the question, like any other walk that's planned.
        try await i.tap("Home"); try await i.see("walks planned")
    }
    /// The board says what it costs, until when it's free and how to end it, and a no leads right back. Nobody who has had their free days is promised any.
    @MainActor func whatItCosts(_ i: some Hands) async throws {
        try await i.open("start", "-shop", "new", "-page", "settings"); try await i.show("My plan"); try await i.tap(beginning: "My plan"); try await i.see("Free until"); try await i.see("Restore purchases"); try await i.see("Terms"); try await i.tap("Not now"); try await i.show("Walks planned for you")
        try await i.open("start", "-shop", "used", "-page", "plus"); try await i.see("$4.99 a month from today, until you cancel."); try await i.see("Start for $4.99 a month"); try await i.never("Free until"); try await i.miss(Self.button); try await i.picture("354-no-free-days")
        try await i.open("start", "-shop", "play", "-page", "plus"); try await i.see("Apple plays the purchase through and charges nothing."); try await i.picture("355-in-testflight")
        try await i.open("start", "-shop", "silent", "-page", "plus"); try await i.see("Apple hasn't answered with the price yet."); try await i.see("Try again"); try await i.miss("Start"); try await i.see("Not now")
        // Before the first suggestion there's nothing about any of it.
        try await begin(i); try await i.tap("Settings"); try await i.see("What we suggest"); try await i.never("Walks planned for you")
    }
    /// A copy that sells nothing, as every one is now. Walks are planned for whoever has signed in and said yes to better picks, a guest and somebody who hasn't said yes hear nothing of it, and none of them meets a word about money.
    @MainActor func whoHasThemPlanned(_ i: some Hands) async throws {
        func nothingToPay() async throws { for word in ["My plan", "$4.99", "Free until", "Restore purchases"] { try await i.never(word) } }
        try await i.open("start", "-account", "out", "-page", "settings"); try await i.see("What we suggest"); try await i.never("Walks planned for you"); try await nothingToPay(); try await i.tap("Profile"); try await i.never("planned for you"); try await nothingToPay()
        try await i.open("start", "-account", "in", "-unasked", "-page", "settings"); try await i.see("What we suggest"); try await i.never("Walks planned for you"); try await nothingToPay()
        try await i.tap(beginning: "Better picks"); try await i.tap("Yes, help me choose"); try await i.show("Walks planned for you"); try await nothingToPay(); try await i.picture("358-nothing-to-pay")
        try await i.tap(beginning: Self.door); try await i.see("On these days"); try await i.tap("Plan my walks"); try await i.see("Planned"); try await nothingToPay()
        // The yes is taken back, and nobody offers it any more.
        try await i.tap("Settings"); try await i.tap(beginning: "My data"); try await i.show("Let DeepSeek pick"); try await i.flip("Let DeepSeek pick"); try await i.tap("Back"); try await i.see("What we suggest"); try await i.never("Walks planned for you")
    }
    /// It has ended, and nothing they have is locked: a walk that has begun, one they've planned, their month, their settings and asking for another one.
    @MainActor func whenItsOver(_ i: some Hands) async throws {
        try await i.open("walking", "-shop", "over", "-rhythm", "3"); try await i.tap("I'm there"); try await i.see("How was it?"); try await i.never("$4.99")
        try await i.open("going", "-shop", "refunded", "-rhythm", "3"); try await i.see("See you out there"); try await i.tap("Profile"); try await i.see("Goals"); try await i.tap("Settings"); try await i.show("My plan"); try await i.see("Asking for one is free."); try await i.picture("356-its-over")
        try await i.open("start", "-shop", "over", "-rhythm", "3"); try await i.see("Get me moving"); try await i.never("$4.99"); try await i.open("offer", "-shop", "over"); try await i.never("$4.99")
        // An order that's paid is still theirs, and so is erasing everything.
        try await i.open("allpaid", "-shop", "over", "-rhythm", "3"); try await i.see("Say 4207 at the counter."); try await i.never("$4.99"); try await i.open("start", "-shop", "over", "-rhythm", "3", "-page", "privacy"); try await i.tap("Erase everything it learned"); try await i.tap("Erase it all"); try await i.see("Erase everything it learned"); try await i.never("$4.99")
        try await i.open("start", "-shop", "paid", "-rhythm", "3", "-page", "plus"); try await i.see("The next charge is on"); try await i.see("Change or cancel"); try await i.see("Restore purchases")
    }
    /// What there is to order or to hold for the walks that are planned stands on one board, with the time and the price. Switched off it isn't in the yes, and the yes is for what's left.
    @MainActor func oneYesForAll(_ i: some Hands) async throws {
        func board() async throws { try await i.open("going", "-want", "dumplings", "-runner", "plain", "-rhythm", "3", "-page", "yestoall") }
        try await board(); try await i.see("Lucky Fold"); try await i.see("ready when you get there"); try await i.see("This is a yes to what's on this board"); try await i.picture("357-one-yes")
        try await i.flip("Lucky Fold"); try await i.miss("Order it"); try await i.see("Back to my walks"); try await i.flip("Lucky Fold"); try await i.tap("Order it, $9.50"); try await i.see("Your helper places the order when you set off")
        // Nothing is ordered by leaving it alone.
        try await board(); try await i.tap("Not now"); try await i.see("See the order")
    }
}
