import Foundation

/// More than one walk that's planned: each has a place of its own, and only two at the same time are asked about.
extension Journey {
    /// The start has one line, which says how many there are and which is next. The list of them is one tap away, and everything there has been is in the calendar.
    @MainActor func severalPlans(_ i: some Hands) async throws {
        let month = Date.FormatStyle(locale: Locale(identifier: "en_US")).month(.wide)
        try await i.open("two", "-page", "start", "-calendar", "yes", "-busy", "15-16.5"); try await i.see("2 walks planned"); try await i.see("Next: Corner Market"); try await i.see("Get me moving"); try await i.never("takes the place of"); try await i.picture("300-the-next-walk")
        try await i.tap(beginning: "2 walks planned"); try await i.see("Corner Market"); try await i.see("Crumb & Sons"); try await i.see("Plan another walk"); try await isIn("Home", i); try await i.picture("300b-planned")
        try await i.tap("Profile"); try await i.tap(beginning: "See "); try await i.see("See them as a list"); try await i.picture("301-calendar")
        // Today is open from the start. It has ours, with their names, and theirs only with a time. The square shows the first of ours and says that there are two.
        try await i.see("2 planned, ")
        try await i.see("Busy from \(Self.clock(15))"); try await i.see("Corner Market"); try await i.see("Good bread"); try await i.picture("302-one-day"); try await isIn("Profile", i)
        // One that's opened there is still in the calendar, and Back leads to the day it was opened on. "Home" leads home, and what's opened there is a part of that.
        try await i.tap(beginning: "Lemons, "); try await i.see("See you out there"); try await isIn("Profile", i); try await i.tap("Back"); try await i.see("Busy from \(Self.clock(15))"); try await i.see("Corner Market"); try await isIn("Profile", i)
        try await i.tap(beginning: "Lemons, "); try await i.see("See you out there"); try await i.tap("Home"); try await i.see("Get me moving"); try await isIn("Home", i); try await i.tap(beginning: "2 walks planned"); try await i.tap(beginning: "Corner Market"); try await i.see("See you out there"); try await isIn("Home", i); try await i.tap("Back"); try await i.see("Plan another walk"); try await i.tap("Profile"); try await i.tap(beginning: "See "); try await i.see("Busy from \(Self.clock(15))")
        // Another day is a tap or a swipe away, and tomorrow has nothing of today's. Once the calendar has gone, it comes up with today again.
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now; if Calendar.current.isDate(tomorrow, equalTo: .now, toGranularity: .month) { try await i.tap(beginning: tomorrow.formatted(month.day())); try await i.never("Busy from"); try await i.see("Room for a walk") }
        try await i.tap("Back"); _ = try await i.buttons(); try await i.tap("Profile"); try await i.tap(beginning: "See "); try await i.see("Busy from"); try await i.tap("See them as a list"); try await i.see("Coming up"); try await i.see("Where you've been"); try await i.picture("303-your-walks")
        try await i.show("Didn't happen"); try await i.picture("304-didnt-happen"); try await i.tap(beginning: "Take out"); try await i.never("Didn't happen")
        // A tap on one of them opens it, with everything there is to do about it, and the other is still there.
        try await i.tap(beginning: "Good bread"); try await i.see("See you out there"); try await i.see("Leave at"); try await isIn("Profile", i); try await i.tap("Back"); try await i.see("Coming up"); try await i.tap(beginning: "Good bread"); try await i.see("See you out there"); try await i.tap("Sweet Walk"); try await i.see("2 walks planned")
        // Calling one off says nothing about the other, and that one comes up by itself.
        try await i.open("two"); try await i.tap("Change of plan"); try await i.see("Your other walks stay as they are."); try await i.tap("Cancel walk"); try await i.see("Plans change."); try await i.tap("Sweet Walk"); try await i.see("See you out there")
        // Without a yes to the calendar there's nothing about it.
        try await i.open("two", "-page", "calendar", "-calendar", "refused", "-busy", "15-16.5"); try await i.see("Corner Market"); try await i.never("Busy from")
    }
    /// Maya asks them along for when they'd be out already. Both are named with their times, and the one they tap is the one they keep.
    @MainActor func whichOne(_ i: some Hands) async throws {
        func open() async throws { try await i.open("going", "-want", "dumplings", "-friends", "today"); try await i.see("Maya asks you along"); try await i.tap("I'm in"); try await i.see("Pick one"); try await i.see("These two are at the same time.") }
        try await open(); try await i.see("Dumplings with Maya"); try await i.picture("305-pick-one")
        // Theirs stays, nothing is said to Maya, and her question can still be answered.
        try await i.tap(beginning: "Dumplings, "); try await i.see("See you out there"); try await i.miss("Maya knows"); try await i.tap("Sweet Walk"); try await i.see("Maya asks you along")
        try await open(); try await i.tap(beginning: "Dumplings with Maya"); try await i.see("Maya knows you're in."); try await i.see("See you out there")
        // Back is neither, and nothing has changed.
        try await open(); try await i.tap("Back"); try await i.see("Maya asks you along")
        // At another time there's nothing to ask.
        try await i.open("going", "-friends", "asked"); try await i.see("Maya asks you along"); try await i.never("takes the place of"); try await i.tap("I'm in"); try await i.see("Leave tomorrow"); try await i.never("Pick one"); try await i.tap("Sweet Walk"); try await i.see("2 walks planned")
    }
}
