import Foundation

/// What a place or a rule says no to, and the pages behind You.
extension Journey {
    @MainActor func nastyWebsite(_ i: some Hands) async throws {
        try await i.open("waiting", "-want", "dumplings", "-runner", "hostile"); try await i.see("Your helper tried to order a candle for $18.00"); try await i.see("You didn't ask for that, so it was blocked. Your own order is still on."); try await i.picture("27-stopped")
        // One tap from there is everything it tried, and which rule stopped it.
        try await i.tap("See what it did"); try await i.see("What it did"); try await i.see("Stopped"); try await i.see("Only at the place on your sign"); try await i.see("Swytchcode checks every errand"); try await i.picture("28-errands")
        try await i.tap("Back"); try await i.see("Your helper tried to order a candle")
        // What it may never do is on its own page, on the way to the same list.
        try await i.tap("Settings"); try await i.tap(beginning: "My helper"); try await i.see("It never does this"); try await i.see("Order from any other place")
        try await i.tap("See what it did"); try await i.see("Stopped"); try await i.see("Only at the place on your sign")
    }

    /// Only this ends it, and nobody is asked why.
    @MainActor func notToday(_ i: some Hands) async throws {
        // Where there's a next walk, it takes the place of that sentence a second later. The journey for `next-walk` is about that.
        try await i.open("offer", "-nowhere"); try await notThese(i); try await i.tap("Not today"); try await i.see("See you tomorrow."); try await i.see("your streak is safe"); try await i.picture("42-not-today")
        try await i.tap("I'll go after all"); try await i.tap("I'll go at 12:30"); try await i.see("See you out there")
    }

    @MainActor func calledOff(_ i: some Hands) async throws {
        // Without an order there's nothing to ask about.
        try await i.open("walking"); try await i.see("Phone away"); try await i.tap("Change of plan"); try await i.see("Change of plan"); try await i.see("Plans change."); try await i.see("Find me something else"); try await i.picture("43-called-off"); try await i.tap("I'll go after all"); try await i.see("Phone away")
        // Or neither, and then they're back at the start.
        try await i.tap("Change of plan"); try await i.tap("Done"); try await i.see("Get me moving"); try await i.open("walking"); try await i.see("Phone away")
        // What else is the question every suggestion has, and one step back is this board, never the walk by the way.
        try await i.tap("Change of plan"); try await i.tap("Find me something else"); try await i.see("What would be better?"); try await i.see("Closer"); try await i.miss("Not today"); try await i.picture("306-better-than-that"); try await i.tap("Back"); try await i.see("Plans change.")
        try await i.tap("Find me something else"); try await i.tap("Something different"); try await i.see("I'll go"); try await i.tap("Back"); try await i.see("Plans change.")
        try await i.tap("Find me something else"); try await i.write("a park", in: "What you're in the mood for"); try await i.miss("Closer"); try await i.goLooking(); try await forTomorrow(i); try await i.see("A park, \(Self.fromEight)"); try await i.see("I'll go")
    }

    @MainActor func rain(_ i: some Hands) async throws {
        try await i.open("weather"); try await i.see("Rain"); try await i.see("made today free"); try await i.miss("I'll go"); try await i.picture("30-rain")
    }

    @MainActor func nothingNear(_ i: some Hands) async throws {
        try await i.open("nearby"); try await i.see("Nothing on your list"); try await i.picture("31-nearby")
        // Two ways on, and each says what it changes. The first goes past where it has looked already.
        try await i.see("Look up to 55 minutes away"); try await i.see("I'm in the mood for something else"); try await i.tap("Look up to 55 minutes away"); try await i.tap("Settings"); try await i.see("up to 55 minutes")
    }

    /// Nothing of that within reach, so something like it leads and says why. The real thing is one card further, farther than they said, and theirs to pick.
    @MainActor func closeBy(_ i: some Hands) async throws {
        try await i.open("close-by"); try await i.see("No dumplings within 25 minutes. This is close by."); try await i.see("Noodles, 14 minutes on foot"); try await i.picture("50-close-by")
        // In front it's a few words, and the other side has the whole sentence.
        try await i.tap("What's there?"); try await atAGlance(i); try await i.see("No dumplings within 25 minutes. This is close by."); try await i.tap("Back")
        try await i.tap(beginning: "Dumplings"); try await i.see("Dumplings, 38 minutes on foot"); try await i.see("Farther than your 25 minutes."); try await i.never("This is close by"); try await i.tap(beginning: "I'll go"); try await i.see("See you out there")
        // Only a bit farther, and it's what they asked for that comes first.
        try await i.open("bit-farther"); try await i.see("Dumplings, 34 minutes on foot"); try await i.see("Farther than your 25 minutes."); try await i.never("This is close by"); try await i.picture("50b-a-bit-farther")
    }

    /// Nothing fits when they asked for it, so it's the next time that does. There's no leaving for tomorrow's walk today.
    @MainActor func nextTime(_ i: some Hands) async throws {
        try await i.open("next-time"); try await i.see("Nothing fits in the next two hours. This is the next one."); try await i.see("Stay 20 minutes, home by"); try await i.see("I'll go tomorrow"); try await i.picture("51-next-time")
        try await i.tap(beginning: "I'll go tomorrow"); try await i.see("Leave tomorrow"); try await i.miss("Leave now")
    }

    /// Only the dark is in the way, and that's a limit of their own. One tap lifts it, and then there's something for tonight.
    @MainActor func afterDark(_ i: some Hands) async throws {
        try await i.open("after-dark"); try await i.see("You'd be home after dark. This is the next one."); try await i.see("I'll go tomorrow"); try await i.picture("56-after-dark")
        try await i.tap("After dark is fine"); try await i.see("Live music, 12 minutes on foot"); try await i.see("after dark."); try await i.miss("After dark is fine"); try await i.picture("57-tonight")
        try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await i.tap("What's there?"); try await atAGlance(i); try await i.see("bring a light")
        // With a friend, asking somebody waits until the limit is out of the way. As a fifth button it was half off the smallest phone.
        try await i.open("after-dark", "-along"); try await i.see("You'd be home after dark. This is the next one."); try await i.see("After dark is fine"); try await i.miss("Invite a friend"); try await i.picture("56b-after-dark-with-a-friend")
        try await i.tap("After dark is fine"); try await i.miss("After dark is fine"); try await i.see("Invite a friend")
    }

    /// Something to know about, and nothing to stay in for. It's a small sign, on the plan too, and one tap shows what the service says, in normal letters.
    @MainActor func headsUp(_ i: some Hands) async throws {
        let sign = "Weather news"; try await i.open("heads-up"); try await i.see(sign); try await i.never("lick spots"); try await i.picture("52-heads-up"); try await i.tap(sign); try await i.see("Slick spots developing late tonight"); try await i.see("US weather service"); try await i.picture("252-all-of-it")
        try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await i.tap(sign); try await i.see("Slick spots developing late tonight")
    }

    /// The reason in the service's own words, and what's good after that. One of those is a suggestion like any other.
    @MainActor func stayIn(_ i: some Hands) async throws {
        // It's bad tomorrow, and the day after has room for a walk. Where most doors are shut on that one, it isn't the weather that keeps them in until the next.
        try await i.open("stay-in"); try await i.see(Self.isHolidayInTwoDays ? "it's bad weather or bad timing" : "The bad weather stays until"); try await i.see("made today free"); try await i.never("WIND"); try await i.picture("53-stay-in"); try await i.tap("Weather warning"); try await i.see("Wind advisory remains in effect"); try await i.see("US weather service"); try await i.miss("I'll go"); try await i.miss("Look again"); try await i.picture("256-in-their-words")
        try await i.see("Better times to go:"); try await i.tap(beginning: "Dumplings"); try await i.see("Dumplings, 18 minutes on foot"); try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await i.miss("Leave now")
    }

    /// New Year's Day, Thanksgiving and Christmas, the way `Holiday` has them.
    static var isHolidayInTwoDays: Bool {
        let calendar = Calendar(identifier: .gregorian), day = calendar.dateComponents([.month, .day, .weekday], from: calendar.date(byAdding: .day, value: 2, to: .now)!)
        return switch (day.month!, day.day!, day.weekday!) { case (1, 1, _), (12, 25, _), (11, 22...28, 5): true; default: false }
    }

    /// Whoever hasn't let the app into their calendar puts the plan in themselves, on Apple's own sheet. Nothing asks for permission, and what they've put in stays theirs.
    @MainActor func inTheirCalendar(_ i: some Hands) async throws {
        try await i.open("going", "-calendar", "closed"); try await i.see("See you out there"); try await i.miss("Put it in my calendar"); try await i.tap("What's there?"); try await i.see("Back to the plan"); try await i.see("Put it in my calendar"); try await i.picture("97-put-it-in")
        try await i.tap("Put it in my calendar"); try await i.see("Corner Market"); try await i.see("18 minutes on foot, and the same back."); try await i.see("From Sweet Walk."); try await i.tap("Cancel"); try await i.see("Put it in my calendar")
        try await i.tap("Put it in my calendar"); try await i.tap("Add"); try await i.miss("Put it in my calendar"); try await atAGlance(i); try await i.see("It's in your calendar."); try await i.picture("97-its-in"); try await i.tap("Back to the plan")
        try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.see("What's in your calendar stays there until you take it out."); try await i.picture("98-still-in")
        // A plan for another day has it on the front, where leaving would be.
        try await i.open("next-time", "-calendar", "closed"); try await i.tap(beginning: "I'll go tomorrow"); try await i.see("Leave tomorrow"); try await i.see("Put it in my calendar"); try await i.picture("98-tomorrows-plan")
        // So does one with nothing to do ahead.
        try await i.open("stay-in", "-calendar", "closed"); try await i.tap(beginning: "The view"); try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await i.miss("Leave now"); try await i.see("Put it in my calendar")
        // There's something to tell about the place, and that's on the other side, as the way is. The plan keeps its four things to tap.
        let there = "There's a lookout at the top."; try await i.see("What's there?"); for quiet in [there, "OpenFreeMap", "Show the way"] { try await i.never(quiet) }; try await i.picture("98-four-to-tap")
        try await i.tap("What's there?"); try await i.see("Show the way"); try await atAGlance(i); try await i.see(there); try await i.see("\u{00A9} OpenMapTiles"); try await once("OpenFreeMap", i)
        // With access it's in there by itself, and comes out by itself.
        try await i.open("offer", "-calendar", "open"); try await i.tap("I'll go at 12:30"); try await i.tap("What's there?"); try await atAGlance(i); try await i.see("It's in your calendar."); try await i.miss("Put it in my calendar"); try await i.tap("Back to the plan")
        try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.see("Plans change."); try await i.never("What's in your calendar")
    }

    /// The plan was fine two hours ago. Then there's another time for it, what else was up, and going anyway.
    @MainActor func turned(_ i: some Hands) async throws {
        try await i.open("going", "-want", "dumplings", "-sky", "rain"); try await i.see("Rain's coming"); try await i.see("Rain is likely when you'd leave. It's dry again at \(Self.clock(15))."); try await i.miss("Better times to go:"); try await i.picture("99-rains-coming")
        try await i.tap(beginning: "I'll go at"); try await i.see("See you out there"); try await i.see("Leave at"); try await i.miss("Go anyway")
        // Every other dry time that day is one tap further.
        try await i.open("going", "-want", "dumplings", "-sky", "rain"); try await i.tap("Choose another time"); try await i.see("Pick a time"); try await i.see("Leave at"); try await i.picture("99b-pick-a-time"); try await i.tap(beginning: "I'll go at"); try await i.see("See you out there")
        try await i.open("going", "-want", "dumplings", "-sky", "rain"); try await i.tap("See other plans"); try await i.see("The pond, 24 minutes on foot"); try await i.never("Good bread")
        try await i.open("going", "-want", "dumplings", "-sky", "rain"); try await i.tap(beginning: "Go at"); try await i.see("See you out there"); try await i.see("You said go anyway"); try await i.see("Rain is likely")
        try await i.open("going", "-want", "dumplings", "-sky", "wind"); try await i.see("Windy out"); try await i.see("Strong wind is likely until \(Self.clock(15))."); try await i.see("US weather service"); try await i.see("Wind advisory remains in effect"); try await i.picture("100-weather-turned")
        // Nobody's sent out into that one, and nobody has to tap anything to read it.
        try await i.open("going", "-want", "dumplings", "-sky", "extreme"); try await i.see("Tornado Warning"); try await i.see("I'll go"); try await i.miss("Go now anyway"); try await i.miss("Go at 12:30 anyway"); try await i.picture("101-nobody-goes")
        // Off early into a shower: the later time is the one they had.
        try await i.open("going", "-want", "dumplings", "-sky", "early"); try await i.see("See you out there"); try await i.tap("Leave now"); try await i.see("Rain's coming"); try await i.tap("I'll go at 12:30"); try await i.see("See you out there")
    }

    /// What the weather means for something that's been arranged. The helper's own rule doesn't bend, and a table has a time of its own.
    @MainActor func turnedAhead(_ i: some Hands) async throws {
        try await i.open("waiting", "-want", "dumplings", "-runner", "plain", "-sky", "rain"); try await i.see("Nothing is ordered yet. The shop won't make it ready in this weather, so you'd get it there."); try await i.picture("102-not-ordered")
        try await i.tap(beginning: "Go at"); try await i.see("The shop won't make it ready in this weather. Get it there.")
        try await i.open("ordered", "-sky", "rain"); try await i.see("You've already ordered, so ask Lucky Fold if they can hold it."); try await i.see("I'll go"); try await i.picture("103-already-ordered")
        try await i.open("held", "-sky", "rain"); try await i.see("Your table at Lucky Fold is still held."); try await i.miss("Choose another time"); try await i.picture("104-still-held"); try await i.tap("See other plans"); try await i.see("The pond, 24 minutes on foot")
    }

    /// At the end of a day the next walk is worked out already. One tap keeps it, another shows what else there is, and without one nothing's kept.
    @MainActor func nextWalk(_ i: some Hands) async throws {
        // After a no.
        try await i.open("next-walk"); try await i.see("I'll go"); try await notThese(i); try await i.tap("Not today"); try await i.see("before ordering in:"); try await i.see("minutes on foot"); try await i.picture("105-not-today-but-tomorrow")
        try await i.tap("Show me others"); try await i.see("Up to 25 minutes"); try await i.see("Something else"); try await i.see("I'll go tomorrow")
        try await i.open("next-walk"); try await i.see("I'll go"); try await notThese(i); try await i.tap("Not today"); try await i.see("before ordering in:"); try await i.tap(beginning: "I'll go tomorrow"); try await i.see("See you out there"); try await i.see("Leave tomorrow"); try await i.miss("Leave now")
        // After a walk. "Not now" goes where Done always went, and nothing's been kept.
        try await i.open("soon"); try await i.see("See you soon"); try await i.see("Tomorrow at"); try await i.picture("106-see-you-soon"); try await i.tap("Not now"); try await i.see("Goals"); try await i.tap("Sweet Walk"); try await i.see("Get me moving"); _ = try await i.buttons(); try await i.never("See you soon")
    }

    /// What their calendar knows is in words on the answers, and "When?" says nothing else of it: no day, no question, and after a no not a word. iOS asks once: on the way on from the board that says why, or the first time somebody who was set up before opens the calendar.
    @MainActor func theirGaps(_ i: some Hands) async throws {
        let why = "It finds the gap for a walk in your calendar, and only sees when you're busy, never what with.", tap = "Tap your day to let it see when you're busy", only = "It only sees when you're busy.", off = "In Settings that's Calendars, with Full Access.", late = "You're busy until 1"
        func when(_ said: String, _ busy: String = "11-13,15-16.5") async throws { try await i.open("start", "-calendar", said, "-busy", busy); try await i.goLooking(); try await i.see("When?"); try await opens("Tomorrow", i); try await nothingElse() }
        /// Three answers and one slider, whatever they've let it see.
        func nothingElse() async throws { try await i.never("Check my calendar"); for words in [tap, only, off, "Room for a walk", "Busy from", "When there's a gap"] { try await i.never(words) }; for name in ["Today", "Tell me", "Not now"] { try await i.miss(name) }; try await atMost(4, i) }
        // Setup says why, right above the way on, and iOS asks there. After a yes the first question about when knows their day already.
        for (said, knows) in [("unasked", true), ("refuses", false)] {
            try await i.open("kind", "-calendar", said, "-busy", "11-13,15-16.5"); try await i.show(why); try await i.never("Check my calendar"); if knows { try await i.picture("216-why-your-calendar") }
            try await i.tap("Looks good"); try await i.see("You're ready"); try await i.tap("Start my first walk"); try await i.goLooking(); try await i.see("When?")
            if knows { try await i.see(late) } else { try await i.never("You're busy") }; try await nothingElse()
        }
        // Whoever skips that board hasn't been asked, and isn't on the way to a walk either.
        for said in ["unasked", "refuses"] { try await when(said); try await i.see("Right now. Leave in a minute."); try await i.never("You're busy"); if said == "refuses" { try await i.picture("217-without-a-calendar") } }
        // With a yes both say what there's room for. The gaps are in words, one after the other.
        try await when("yes", "11-13,36-38"); try await i.see("Right now. You're busy until 1"); try await i.see(", or between "); try await i.picture("218-their-times")
        // A day without a gap says so, and it's still theirs to pick.
        try await when("yes", "11-48"); try await i.see("No gap in your calendar"); try await i.picture("219-no-gap"); try await forTomorrow(i); try await i.see("I'll go at")
        try await theirDayForGood(i, tap, off)
        // The calendar has the whole day, from the start. Whoever was set up before is asked there, once.
        try await i.open("start", "-page", "calendar", "-calendar", "unasked", "-busy", "11-13,15-16.5"); try await i.see("Busy from \(Self.clock(15))"); try await i.show(only); try await i.never(tap); try await i.never("Check my calendar"); try await i.picture("217b-the-whole-day")
        for said in ["refuses", "refused"] { try await i.open("start", "-page", "calendar", "-calendar", said, "-busy", "11-13,15-16.5"); try await i.show(off); try await i.never("Busy from"); try await i.see("Room for a walk") }
    }

    /// Where their day is for good, and where to go after a no.
    @MainActor private func theirDayForGood(_ i: some Hands, _ tap: String, _ off: String) async throws {
        try await i.open("start", "-page", "limits", "-calendar", "unasked", "-busy", "11-13,15-16.5"); try await i.show("When you're free"); try await i.show(tap); try await i.never("never what"); try await i.never("Check my calendar"); try await i.tap(beginning: "Today. Leave between"); try await i.see("When there's a gap that fits, it can tell you."); try await i.see("Busy from"); try await i.show("Tell me"); try await i.picture("220-when-youre-free"); try await i.tap("Tell me"); try await i.see("Once a day at most, and never while you're busy.")
        // All three are on one card in the settings, and what somebody has said on the other page is on there.
        let tells = "When there's time for a walk, once a day at most"; try await i.tap("Settings"); try await i.tap(beginning: "Reminders"); if try await !i.isOn(tells) { throw Missed("They asked for it, and it's off") }; try await i.picture("221-reminders"); try await i.flip(tells); try await i.tap("Done"); try await i.miss("Done")
        try await i.tap(beginning: "My kind of walk"); try await i.show("says nothing by itself."); try await i.picture("221b-says-nothing")
        try await i.open("start", "-page", "limits", "-calendar", "refused"); try await i.show(off); try await i.see("Room for a walk"); try await i.picture("222-in-settings")
    }

    /// A tap on a gap says when. It goes on from wherever their day is, for that gap, and nothing's planned without the usual yes.
    @MainActor func aGapInTheirDay(_ i: some Hands) async throws {
        let one = Self.clock(13), from = "Leave between \(one.hasPrefix("13") ? one : "1") and ", gap = "Room for a walk. " + from, day = ["-calendar", "yes", "-busy", "11-13,15-16.5"], isThen = #/I'll go at (1|2|13|14)\b/#
        /// Whatever is up now leaves in that gap: after one and before three.
        func isInIt() async throws { try await i.see("I'll go at"); guard try await i.buttons().contains(where: { $0.contains(isThen) }) else { throw Missed("Not in the gap they tapped: \(try await i.buttons())") } }
        // Another time is the one they tap.
        try await i.open("results", day[0], day[1], day[2], day[3]); try await notThese(i); try await i.tap("Another time"); try await i.see("Room for a walk"); try await i.never("Check my calendar"); try await i.picture("226-another-time"); try await i.tap(beginning: gap); try await isInIt(); try await i.see("Room for a walk"); try await i.picture("227-that-time")
        // In the calendar it opens the two ways in, for that gap, and Back leads to the day it's on.
        try await i.open("start", "-page", "calendar", day[0], day[1], day[2], day[3]); try await i.tap(beginning: gap); try await i.see("Later today"); try await i.see(from); try await i.picture("228-for-that-gap"); try await i.tap("Back"); try await i.see("Busy from \(Self.clock(15))")
        try await i.tap(beginning: gap); try await i.goLooking(); try await isInIt(); try await i.never("When?"); try await i.tap("Back"); try await i.see("Later today"); try await i.see(from); try await i.tap("Back"); try await i.see("Busy from \(Self.clock(15))"); try await i.tap(beginning: gap); try await i.goLooking(); try await isInIt(); try await i.tap(beginning: "I'll go at"); try await i.see("See you out there")
        try await i.open("start", "-page", "limits", day[0], day[1], day[2], day[3]); try await i.show("When you're free"); try await i.tap(beginning: gap); try await i.see("Get me moving"); try await i.see("Later today")
    }

    /// Something of theirs is on when the plan is by now. The board says what and when else it works, and each of the three answers does what it says.
    @MainActor func cameUp(_ i: some Hands) async throws {
        func open() async throws { try await i.open("going", "-want", "dumplings", "-calendar", "yes", "-busy", "12.5"); try await i.see("Something came up") }
        // Which time that is depends on how the phone counts the hours after noon, so only that there's another one.
        try await open(); try await i.see("Something's at 12:30 now."); try await i.see("works too."); try await i.see("Your calendar"); try await i.miss("I'll go"); try await i.picture("223-came-up")
        try await i.tap(beginning: "Another time, "); try await i.see("See you out there"); try await i.never("12:30")
        try await open(); try await i.tap("Keep 12:30"); try await i.see("See you out there"); try await i.miss("Drop it")
        try await open(); try await i.tap("Drop it"); try await i.see("Plans change."); try await i.tap("I'll go after all"); try await i.see("See you out there")
        // Only they can take back what they've booked themselves, so that comes first.
        try await i.open("booked", "-calendar", "yes", "-busy", "12.5"); try await i.see("Something came up"); try await i.picture("224-came-up-over-a-table"); try await i.tap("Drop it"); try await i.see("Keep the plan"); try await i.tap("Keep the plan"); try await i.see("Something came up"); try await i.tap("Drop it"); try await i.tap("Drop the plan"); try await i.miss("Keep the plan")
    }

    /// They've read it and go anyway. The board says so, and so does the plan.
    @MainActor func wentAnyway(_ i: some Hands) async throws {
        try await i.open("stay-in"); try await i.tap("Go anyway"); try await i.miss("Go anyway"); try await i.tap("Weather warning"); try await i.see("Wind advisory remains in effect"); try await i.see("You said go anyway")
        try await i.open("went-anyway"); try await i.see("Weather warning"); try await i.picture("54-went-anyway"); try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await i.tap("Weather warning"); try await i.see("You said go anyway")
    }

    /// Nobody knows what it's like out but them. Then nothing says anything about the weather.
    @MainActor func lookOutside(_ i: some Hands) async throws {
        try await i.open("look-outside"); try await i.see("How is it out there?"); try await i.picture("55-look-outside")
        try await i.tap("It looks fine"); try await i.see("minutes on foot"); try await i.see("Stay 20 minutes, home by"); try await i.never("Dry"); try await i.never("US weather service"); try await i.tap(beginning: "I'll go"); try await i.see("See you out there")
    }

    /// Somebody who'd rather not let the phone say where they are types it, and gets a walk all the same. It's only kept when they ask for that, and then it's one tap to forget it.
    @MainActor func typedWhere(_ i: some Hands) async throws {
        let field = "Where you are"
        try await i.open("location", "-way", "foot"); try await i.see("so it needs to know where you are"); try await i.see("Open Settings"); try await i.miss("Look around there"); try await i.picture("56-where-are-you")
        try await i.write("nowhere ", in: field, above: "Look around there"); try await i.tap("Look around there"); try await i.see("The map doesn't know that place."); try await i.write(" Elm", in: field); try await i.tap("Look around there")
        try await i.see("minutes on foot"); try await i.tap(beginning: "I'll go"); try await i.see("See you out there")
        let keep = UUID().uuidString
        try await i.open("location", "-way", "foot", "-keep", keep); try await i.write("Elm Street", in: field); try await i.flip("Remember it for the next time"); try await i.tap("Look around there"); try await i.see("minutes on foot")
        try await i.open("location", "-keep", keep, "-page", "privacy"); try await i.see("Elm Street, Riverside. It only goes by that when"); try await i.picture("56b-kept"); try await i.tap("Forget it"); try await i.miss("Forget it")
    }

    /// The phone may say where it is and doesn't know yet. Settings would be of no use then, so nothing sends them there.
    @MainActor func noFixYet(_ i: some Hands) async throws {
        try await i.open("lost", "-way", "foot"); try await i.see("hasn't worked out where it is yet"); try await i.miss("Open Settings"); try await i.picture("57-no-fix"); try await i.tap("Look again"); try await i.see("minutes on foot"); try await i.see("I'll go")
    }

    /// Without a signal it says so, and once there is one it goes on by itself, for what they had asked for. Nobody has to tap anything for that.
    @MainActor func signalBack(_ i: some Hands) async throws {
        try await i.open("start", "-way", "foot", "-signal", "4"); try await i.goLooking(); try await forTomorrow(i); try await i.see("The map isn't answering."); try await i.see("Look again"); let taps = i.taps; try await i.picture("58-no-signal")
        try await i.see("minutes on foot"); if i.taps != taps { throw Missed("It took a tap to go on") }; try await i.never("The map isn't answering."); try await i.tap(beginning: "I'll go at"); try await i.see("See you out there")
    }

    /// The line about it leads to Settings, and the plan has nothing more to press than it had without.
    @MainActor private func onlyThat(_ off: String, _ i: some Hands) async throws { let all = try await i.buttons().filter { !Self.places.contains($0) }; if !all.contains(off) || all.count > 5 { throw Missed("The line, and four at most: \(all.joined(separator: ", "))") } }
    /// iOS asks by itself, right after the board that says what for, one thing at a time: the calendar on the way on from My kind of walk, and notifications on the way on from the last one. All yes, all no, and one of each. A no costs nothing: setup goes on, there's a walk, and one line stands where the thing would have helped. iOS doesn't ask again.
    @MainActor func iOSAsks(_ i: some Hands) async throws {
        let why = "It finds the gap for a walk in your calendar", what = "Two reminders for each plan: ten minutes before you leave, and when you should be there. More only if something gets in the way.", off = "Notifications are off, so there's no reminder."
        for (said, sees, tells) in [("unasked", true, true), ("refuses", false, false), ("only-calendar", true, false), ("only-notices", false, true)] {
            try await i.open("kind", "-calendar", said, "-busy", "11-13,15-16.5", "-nofriends"); try await i.show(why); try await i.never(what); for ask in ["Allow", "Tell me"] { try await i.miss(ask) }; try await i.never("Check my calendar")
            try await i.tap("Looks good"); try await i.see("You're ready"); try await i.see(what); try await i.never("a friend asks you along"); try await atMost(1, i); if said == "unasked" { try await i.picture("365-what-there-would-be") }
            try await i.tap("Start my first walk"); try await i.see("Get me moving"); try await i.goLooking(); try await i.see("When?")
            if sees { try await i.see("You're busy until 1") } else { try await i.never("You're busy") }
            try await forTomorrow(i); try await i.tap(beginning: "I'll go at"); try await i.see("See you out there")
            // A yes says that something may ring, and the plan asks once which of the two. After a no there's nothing to pick.
            if tells { try await i.see("Want a reminder?"); try await i.tap("Remind me twice"); try await i.miss("Want a reminder?"); try await i.see("See you out there"); try await i.never(off) } else { try await i.see(off); try await once(off, i); if said == "refuses" { try await i.picture("366-after-two-nos") } }
            try await i.never("Want a reminder?")
        }
        // Whoever has answered already reads nothing about it, and nothing is asked.
        try await i.open("ready", "-calendar", "yes", "-nofriends"); try await i.see("Your first walk is waiting."); try await i.never(what); try await i.tap("Start my first walk"); try await i.see("Get me moving")
        // Where there are friends, that's what it's for as well.
        try await i.open("ready", "-calendar", "unasked", "-friends", "all"); try await i.see("or a friend asks you along.")
    }

    /// A weekly budget, walks in Apple Health and the coach come last in setup. Going on is an answer too, and turns none of it on. A guest has nothing there to turn on, so they never see that board.
    @MainActor func wantExtras(_ i: some Hands) async throws {
        let title = "Want extras?", health = "Put my walks in Apple Health", budget = "Weekly budget", none = "It still looks places up, and orders nothing."
        func allOff() async throws { try await i.see(title); try await i.see("All of it is off until you turn it on, here or in Settings."); try await i.see("$0"); try await i.see(none); guard try await !i.isOn(health) else { throw Missed("Nobody has said that walks go into Apple Health") } }
        try await i.open("ready", "-runner", "plain", "-health", "unasked"); try await i.see("Better picks?"); try await i.tap("Yes, help me choose"); try await allOff(); try await i.see("Coach"); try await i.picture("377-want-extras")
        // The coach goes by what the app gets to know, so it's only there after a yes to that.
        try await i.tap("Back"); try await i.see("Better picks?"); try await i.tap("No, my \(i.device) can choose"); try await allOff(); try await i.never("Coach")
        try await i.tap("Looks good"); try await i.see("You're ready"); try await i.miss("Looks good"); try await i.tap("Start my first walk"); try await i.see("Get me moving"); try await i.tap("Settings"); try await i.see("$0, so nothing gets ordered")
        // What they do turn on there is what Settings has.
        try await i.open("extras", "-health", "unasked"); try await allOff(); try await i.set(budget, to: "15"); try await i.never(none); try await i.tap("Looks good"); try await i.see("You're ready"); try await i.tap("Start my first walk"); try await i.see("Get me moving"); try await i.tap("Settings"); try await i.see("Up to $15 in seven days. It asks you before every order.")
        try await i.open("kind", "-account", "out", "-runner", "plain", "-health", "unasked"); try await i.see("My kind of walk"); try await i.tap("Looks good"); try await i.see("You're ready"); try await i.never(title)
        try await i.open("extras", "-account", "out", "-health", "unasked"); try await i.see("You're ready"); try await i.never(title)
    }

    /// Once there's a plan, it says what there would be to hear, and iOS asks after a yes to that. After a no to iOS the plan is still there, with everything on it, and says that nobody will remind them.
    @MainActor func noReminder(_ i: some Hands) async throws {
        let off = "Notifications are off, so there's no reminder.", keep = UUID().uuidString
        try await i.open("start", "-calendar", "refuses", "-keep", keep); try await i.goLooking(); try await forTomorrow(i); try await i.tap(beginning: "I'll go at"); try await i.see("Want a reminder?"); try await i.see("Pick one, both or neither."); try await i.picture("251-want-a-reminder"); try await i.tap("Remind me twice"); try await i.see("See you out there"); try await i.see(off); try await once(off, i); try await onlyThat(off, i); try await i.picture("59-no-reminder")
        try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.never(off)
        // Whoever picks neither isn't asked again, and iOS never hears of it.
        try await i.open("start", "-calendar", "refuses"); try await i.goLooking(); try await forTomorrow(i); try await i.tap(beginning: "I'll go at"); try await i.see("Want a reminder?"); try await i.flip("Ten minutes before you leave"); try await i.see("Remind me once"); try await i.flip("When you should be there"); try await i.tap("No reminders"); try await i.miss("Want a reminder?"); try await i.never(off)
        // With a yes there's nothing to say.
        try await i.open("start", "-calendar", "yes"); try await i.goLooking(); try await forTomorrow(i); try await i.tap(beginning: "I'll go at"); try await i.see("See you out there"); _ = try await i.places(); try await i.never("Notifications are off")
    }

    /// What a place says about itself is on the other side, with who says so. In front there's only until when they're open, and the way to their own page. On the plan there's nothing as long as it changes nothing.
    @MainActor func theySaySo(_ i: some Hands) async throws {
        try await i.open("all-known"); try await i.see("Dumplings, 18 minutes on foot"); try await i.see("Open until \(Self.clock(21, 30, saysHalf: true))"); for quiet in ["Pork dumplings", "Their website, today", "\u{00B0}"] { try await i.never(quiet) }; try await i.miss("Look on Apple Maps"); try await i.picture("190-they-say-so")
        try await i.tap("What's there?"); try await i.see("18 minutes on foot."); try await i.see("Open until \(Self.clock(21, 30, saysHalf: true))"); try await i.never("Open when you get there"); try await atAGlance(i); try await i.see("Pork dumplings, $9.50, from their menu."); try await i.see("Their website, today"); try await i.never("\u{00B0}"); try await i.see("Show the way"); try await i.miss("Look on Apple Maps"); try await i.picture("191-who-says-so"); try await i.tap("Back")
        try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); for quiet in ["Pork dumplings", "Open", "\u{00B0}"] { try await i.never(quiet) }; try await atMost(4, i)
    }

    /// They asked for this place by its name, and nobody says when it's open. Then that's what stands there, nothing says that it's a good time for it, and one tap on either side shows the place on Apple Maps, where people can see its hours. A plan keeps its four things to tap.
    @MainActor func nobodySays(_ i: some Hands) async throws {
        try await i.open("nobody-knows"); try await i.see("We couldn't find their hours."); for claim in ["Open ", "good time"] { try await i.never(claim) }; try await i.tap("Look on Apple Maps"); try await i.picture("192-nobody-says")
        try await i.tap("What's there?"); try await i.see("We couldn't find their hours."); for claim in ["Open ", "good time"] { try await i.never(claim) }; try await i.tap("Look on Apple Maps"); try await i.picture("193-nobody-says-here-either")
        // There's nothing to tell about it either, and the banner says so. Then all of this side is on one screen of a phone, down to its last button.
        try await i.see("Nothing known yet"); for empty in ["Nobody's said", "Finding out"] { try await i.never(empty) }; let all = try await i.places(), foot = all.first { $0.name == "Home" }?.at.minY ?? 0
        for it in all where foot > 740 && it.isButton && ["Save it to Want to go", "Look on Apple Maps"].contains(it.name) && it.at.maxY > foot { throw Missed("\(it.name) is under the bar, at \(it.at), and the bar begins at \(foot)") }
        try await i.tap("Back")
        try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await i.see("We couldn't find their hours."); try await i.never("Open "); try await i.tap("Look on Apple Maps"); try await atMost(4, i); try await i.picture("194-nobody-says-on-the-plan")
    }

    /// Their whole menu was read, and it isn't on there. Nothing else sells it either, so that's said and it's up to them.
    @MainActor func notOnTheirMenu(_ i: some Hands) async throws {
        try await i.open("without-it"); try await i.see("Their menu doesn't have dumplings."); try await i.picture("195-not-on-their-menu"); try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await i.see("Their menu doesn't have dumplings.")
    }

    /// Everything that was found is shut. That's a reason of its own, with the time when the first of them is open, or with something else that's open now.
    @MainActor func allShut(_ i: some Hands) async throws {
        try await i.open("all-shut"); try await i.see("For dumplings, everything near you is shut right now. This is the next good time."); try await i.see("Dumplings, 18 minutes on foot"); try await i.see("Open until \(Self.clock(22, saysHalf: true))"); try await i.picture("196-all-shut")
        try await i.tap(beginning: "I'll go at"); try await i.see("See you out there")
        try await i.open("open-instead"); try await i.see("For dumplings, everything near you is shut right now. This is close by."); try await i.see("Good coffee, 9 minutes on foot"); try await i.see("Open until \(Self.clock(18, saysHalf: true))"); try await i.picture("197-open-instead")
        // The other side says until when, and that it's OpenStreetMap that says so.
        try await i.tap("What's there?"); try await i.see("Show the way"); try await i.see("Open until \(Self.clock(18, saysHalf: true))"); try await atAGlance(i); try await i.see("\u{00A9} OpenStreetMap contributors"); try await i.never("\u{00B0}")
    }

    /// A show by its name, with the time to leave worked out backwards from when it starts.
    @MainActor func tonightsShow(_ i: some Hands) async throws {
        try await i.open("show-tonight"); try await i.see("Live music, 12 minutes on foot"); try await i.see("Jo & the Slow Dogs, "); try await i.see("$15."); try await i.picture("198-tonights-show")
        try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await i.see("Jo & the Slow Dogs, "); try await i.tap("What's there?"); try await i.see("Something's on!"); try await atAGlance(i); try await i.see("Jo & the Slow Dogs, "); try await i.see("Their website, today")
    }

    /// Somebody types "live music" in the afternoon and wants to go right now. Nobody plays then, so up comes who plays tomorrow evening, with all there is to know about it, and the park is beside it. A yes is for that one evening.
    @MainActor func theNextShow(_ i: some Hands) async throws {
        try await i.open("show-next"); try await i.see("Live music, 12 minutes on foot"); try await i.see("The Cellar"); try await i.see("Jo & the Slow Dogs, tomorrow, "); try await i.see("$15."); try await i.see("You'd be home after dark and after \(Self.homeBy)."); try await i.see("Home by "); try await i.never("A small stage"); try await i.never("After dark is fine"); try await i.never("that's open"); try await i.picture("341-the-next-show")
        try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await i.see("Live music"); try await i.see("Jo & the Slow Dogs, "); try await i.picture("342-the-next-show-is-a-plan")
        // Only the day is known, so there's no time to leave and nothing to say yes to. The page that has the time is one tap away.
        try await i.open("show-day"); try await i.see("Live music, 12 minutes on foot"); try await i.see("Jo & the Slow Dogs, tomorrow, $15. The time is on their page."); try await i.miss("I'll go"); try await i.never("Home by "); try await i.never("You'd be home"); try await i.picture("343-only-the-day-is-known")
    }

    /// The plan was fine this morning, and now the place turns out to be shut. They hear it before they go, with who says so and something else to do.
    @MainActor func shutAfterAll(_ i: some Hands) async throws {
        try await i.open("shut-after-all"); try await i.see("They're shut"); try await i.see("Lucky Fold is shut today."); try await i.see("Their website, today"); try await i.miss("Go anyway"); try await i.picture("199-shut-after-all")
        // They're open tomorrow. One tap moves the plan there, and the other times are one further.
        try await i.see("Choose another time"); try await i.tap(beginning: "I'll go tomorrow at"); try await i.see("Change of plan"); try await i.see("Lucky Fold"); try await i.never("They're shut"); try await i.never("is shut today")
        try await i.open("shut-after-all"); try await i.tap("See other plans"); try await i.see("Good coffee, "); try await i.never("Dumplings, 1")
    }

    /// A place that isn't there any more. On a plan the board says so, and who from. On a suggestion it's one tap, and the next one is up. From then on it's on a list, and one tap there puts it back.
    @MainActor func goneForGood(_ i: some Hands) async throws {
        try await i.open("gone-after-all"); try await i.see("Closed for good"); try await i.see("Lucky Fold has closed for good."); try await i.see("Their website, today"); try await i.miss("Go anyway"); try await i.miss("Another time"); try await i.picture("243-closed-for-good")
        try await i.tap("See other plans"); try await i.see("Good coffee, "); try await i.never("Dumplings, 1")
        try await i.open("offer"); try await i.see("Corner Market"); try await notThese(i); try await i.tap("Corner Market closed for good"); try await i.miss("Keep these"); try await i.see("I'll go"); try await i.see("Corner Market won't come up again."); try await i.tap("Undo"); try await i.see("What's there?"); try await i.see("Corner Market")
        try await notThese(i); try await i.tap("Corner Market closed for good"); try await i.see("I'll go"); try await i.tap("Sweet Walk"); try await i.tap("Profile"); try await i.tap(beginning: "My places"); try await i.see("Closed for good"); try await i.see("You said so"); try await i.see("Overture Maps Foundation"); try await i.picture("244-what-has-closed")
        try await i.tap("Corner Market is open after all"); try await i.never("You said so")
    }

    /// Whatever phase it was in, it still is.
    @MainActor func quitting(_ i: some Hands) async throws {
        let keep = UUID().uuidString
        try await i.open("offer", "-keep", keep); try await i.tap("I'll go at 12:30"); try await i.see("See you out there")
        try await i.open("first", "-keep", keep); try await i.see("See you out there"); try await i.tap("Leave now"); try await i.see("Phone away")
        try await i.open("first", "-keep", keep); try await i.see("Phone away")
    }

    @MainActor func erasing(_ i: some Hands) async throws {
        try await i.open("start"); try await i.tap("Settings"); try await i.tap(beginning: "My data"); try await i.see("Your list, Lemons, basil, pasta, Maya, the pond and more"); try await i.show("Rub out anything"); try await i.picture("32-hunches")
        let gone = try await i.tap(beginning: "Rub out"); try await i.miss(gone)
        try await i.tap("Erase everything it learned"); try await i.see("It also lets go of your friends"); try await i.tap("Erase it all"); try await i.see("Erase everything it learned"); try await i.see("Your yes and no fill these in.")
        try await i.tap("Back"); try await i.see("Ordering in, screen time, TV"); try await i.tap("Profile"); try await i.see("Goals"); try await i.miss("Day one"); try await i.never("in a row"); try await i.never("instead of ordering in"); try await i.see("My places, Nowhere yet")
        // Friends went with it. Where nobody keeps any, nothing says so.
        try await i.tap("Friends"); try await i.see("Add a friend"); try await i.never("Maya")
        try await i.open("start", "-nofriends"); try await i.tap("Settings"); try await i.tap(beginning: "My data"); try await i.show("Erase everything it learned"); try await i.tap("Erase everything it learned"); try await i.see("Erase it all"); try await i.never("your friends")
    }

    @MainActor func answers(_ i: some Hands) async throws {
        try await i.open("start", "-answers", "-nofriends"); try await i.tap("Settings"); try await i.tap(beginning: "My data"); try await i.show("Answer them")
        guard try await !i.isOn("Answer them") else { throw Missed("It answers before anybody turned it on") }
        try await i.see("\"q\":")
        // The last line is one that's true for everybody, whoever's helper was asked. Whoever has friends was told by those, and `theySaidYes` reads that.
        try await i.tap("See what went out"); try await i.see("What went out"); try await i.see("Nobody was told who you are"); try await i.picture("33-went-out")
    }

    /// They can read the note before it goes, change their mind whenever they like, and off means nothing goes.
    @MainActor func whoHelps(_ i: some Hands) async throws {
        try await i.open("helped", "-runner", "plain"); try await i.tap("What's there?"); try await atAGlance(i); try await i.see("Picked because it's your kind of thing")
        let keep = UUID().uuidString
        try await i.open("start", "-runner", "plain", "-keep", keep); try await i.tap("Settings"); try await i.tap(beginning: "My data"); try await i.show("What it gets"); try await i.tap("What it gets"); try await i.show("The next message would be exactly this"); try await i.show("\"kind\":\"groceries\""); try await i.miss("No, plan on this \(i.device)"); try await i.picture("34-helps"); try await i.tap("Back"); try await i.show("Let DeepSeek pick")
        guard try await i.isOn("Let DeepSeek pick") else { throw Missed("They said yes") }
        try await i.flip("Let DeepSeek pick"); try await i.tap("What it gets"); try await i.show("Nothing is asked now")
        try await i.open("start", "-runner", "plain", "-keep", keep, "-page", "privacy"); try await i.show("Let DeepSeek pick")
        guard try await !i.isOn("Let DeepSeek pick") else { throw Missed("It's still on") }
        // And one that doesn't answer isn't given the credit.
        // Now and then the draw leaves only one, and then there's nothing to ask about.
        var other = "", hasSeveral = false
        for _ in 0..<5 where !hasSeveral { other = UUID().uuidString; try await i.open("results", "-runner", "silent", "-keep", other); try await i.see("I'll go"); try await i.never("Picked because"); hasSeveral = try await i.buttons().filter(Self.isDot).count > 1 }
        guard hasSeveral else { throw Missed("Five times there was only one") }
        try await i.open("results", "-runner", "silent", "-keep", other, "-page", "privacy"); try await i.show("No answer came today")
    }

    /// Somebody who had the app before there was anybody to ask finds the one sentence on the start board, and isn't stopped on the way to a walk. Whoever goes on without an answer isn't asked again and nothing goes to the large model for them. The switch is where it always is.
    @MainActor func askedOnce(_ i: some Hands) async throws {
        let keep = UUID().uuidString
        try await i.open("start", "-runner", "plain", "-unasked", "-keep", keep); try await i.see("DeepSeek, an AI that Adaption runs, can help choose your walks."); try await i.see("Let DeepSeek pick"); try await i.picture("309-asked-once"); try await i.write("A park"); try await i.goLooking(); try await forTomorrow(i); try await i.see("Heron Park"); try await i.never("DeepSeek")
        try await i.open("start", "-runner", "plain", "-keep", keep, "-page", "receipt"); try await i.see("US weather service"); try await i.never("Adaption, through your helper")
        // The suggestion is still up, and what it's about is where the gear is on other boards. So the way there leads past the start.
        try await i.open("start", "-runner", "plain", "-keep", keep); try await i.tap("Sweet Walk"); try await i.see("Get me moving"); try await i.never("can help choose your walks"); try await i.tap("Settings"); try await i.tap(beginning: "My data"); try await i.show("Let DeepSeek pick")
        guard try await !i.isOn("Let DeepSeek pick") else { throw Missed("Nobody has said yes") }
        // The yes is one tap, and the no is behind What it gets. Either is the end of it.
        try await i.open("start", "-runner", "plain", "-unasked"); try await i.tap("Let DeepSeek pick"); try await i.miss("Let DeepSeek pick"); try await i.never("can help choose your walks"); try await i.tap("Settings"); try await i.tap(beginning: "My data"); try await i.show("Let DeepSeek pick"); guard try await i.isOn("Let DeepSeek pick") else { throw Missed("They said yes") }
        try await i.open("start", "-runner", "plain", "-unasked"); try await i.tap("What it gets"); try await i.see("This is all it would get:"); try await i.miss("Home"); try await i.tap("No, plan on this \(i.device)"); try await i.see("Get me moving"); try await i.never("can help choose your walks")
        // Whoever stopped on the last board without an answer is asked before it.
        try await i.open("ready", "-runner", "plain"); try await i.see("Better picks?"); try await i.miss("Start my first walk"); try await i.tap("Yes, help me choose"); try await i.tap("Looks good"); try await i.see("You're ready"); try await i.see("Start my first walk")
    }

    /// They say yes, and take it back where the privacy policy says that's done. What they type after that goes to nobody, and nobody asks again.
    @MainActor func takingItBack(_ i: some Hands) async throws {
        let keep = UUID().uuidString, asked = "\u{201D} could mean. Those words are all it got."
        try await i.open("ready", "-runner", "plain", "-keep", keep); try await i.tap("Yes, help me choose"); try await i.tap("Looks good"); try await i.tap("Start my first walk"); try await i.write("something odd"); try await i.goLooking(); try await forTomorrow(i); try await i.see("I'll go")
        try await i.open("start", "-runner", "plain", "-keep", keep, "-page", "receipt"); try await i.see("\u{201C}something odd" + asked)
        try await i.open("start", "-runner", "plain", "-keep", keep); try await i.tap("Sweet Walk"); try await i.tap("Settings"); try await i.tap(beginning: "My data"); try await i.show("Let DeepSeek pick"); guard try await i.isOn("Let DeepSeek pick") else { throw Missed("They said yes") }; try await i.flip("Let DeepSeek pick"); guard try await !i.isOn("Let DeepSeek pick") else { throw Missed("It's still on") }
        // The mark leads to the start from every page. The suggestion that's still up is one step back from there.
        try await i.tap("Sweet Walk"); try await i.see("Get me moving"); try await i.tap("Back"); try await i.see("I'll go"); try await i.tap("Sweet Walk"); try await i.see("Get me moving"); try await i.write("something strange"); try await i.goLooking(); try await forTomorrow(i); try await i.see("I'll go")
        try await i.open("start", "-runner", "plain", "-keep", keep, "-page", "receipt"); try await i.see("\u{201C}something odd" + asked); try await i.never("\u{201C}something strange" + asked)
    }

    /// What people get: nobody keeps friends in it, so there's no button for them, no door on Profile, and nowhere to show a walk but the phone's own share sheet. "Profile" is where it always is.
    @MainActor func nobodyYet(_ i: some Hands) async throws {
        try await i.open("start", "-nofriends"); try await i.see("Get me moving"); try await i.miss("Friends"); try await i.tap("Profile"); try await i.see("Goals"); try await i.miss("Friends"); try await i.picture("37-you-alone")
        try await i.tap("Settings"); try await i.show("My data"); try await i.miss("My friends")
        try await i.open("paid", "-nofriends", "-page", "share"); try await i.see("On the poster"); try await i.miss("My friends")
    }
}
