import Foundation

/// Several picks at once, a bike, a mood, a surprise, and what else gets them out.
extension Journey {
    /// As many as they like on every tile and on the screen after it, and their own words too. A second tap takes one off again, and closing the app or going back loses nothing. All of it is on their page.
    @MainActor func severalPicks(_ i: some Hands) async throws {
        let keep = UUID().uuidString, own = "Type your own", place = "Something else it could take the place of"
        // A chip takes the place of the whole tile, and the whole tile of its chips.
        try await i.open("first", "-keep", keep); try await i.tap("Get started"); try await i.tap("Skip intro"); try await i.tap("Good food"); for chip in ["Coffee", "Noodles"] { try await i.tap(chip) }; try await chips(i, filled: ["Coffee", "Noodles"], empty: ["Any of it", "Bakeries"])
        try await i.tap("Any of it"); try await chips(i, filled: ["Any of it"], empty: ["Coffee", "Noodles"]); for chip in ["Noodles", "Coffee", "Coffee"] { try await i.tap(chip) }; try await chips(i, filled: ["Noodles"], empty: ["Any of it", "Coffee"])
        // Going on to another tile keeps what they typed, and closes this one.
        try await i.write("dumplings", in: own); try await i.tap("Games & sport"); try await i.miss("Noodles"); try await i.see("Good food", filled: true); try await i.tap("Climbing"); try await i.tap("Books & art"); try await i.write("pottery", in: own); try await i.tap("See a friend"); try await i.see("A friend", filled: true)
        for chip in ["A friend", "A dog"] { try await i.tap(chip) }; try await chips(i, filled: ["A dog"], empty: ["A friend"]); try await i.tap("See a friend"); try await i.miss("A dog"); try await i.picture("2-tiles")
        try await i.open("first", "-keep", keep); try await i.see("What gets you out?"); try await chips(i, filled: ["Good food", "Games & sport", "Books & art", "See a friend"], empty: ["Green places", "Live shows"])
        try await i.tap("Good food"); try await chips(i, filled: ["Noodles", "Dumplings"], empty: ["Coffee", "Any of it"]); try await i.tap("Back"); try await i.miss("Noodles")
        // Green places, looked at and left again.
        try await i.tap("Green places"); try await i.tap("Any of it"); try await i.tap("Green places"); try await i.see("Green places", filled: false)
        try await i.tap("Those get me out"); try await i.tap("No goals for me"); for habit in ["Ordering in", "TV", "Screen time", "TV", "Something else"] { try await i.tap(habit) }
        try await i.write("biting my nails", in: place); try await i.tap("Sounds good"); try await i.see("My kind of walk"); try await i.tap("Back"); try await i.see("instead of biting my nails"); try await chips(i, filled: ["Ordering in", "Screen time", "Biting my nails"], empty: ["TV", "Driving"])
        try await i.tap("Back"); try await i.see("Want a goal?"); try await i.tap("Back"); try await i.see("What gets you out?"); try await chips(i, filled: ["Good food", "Games & sport", "Books & art", "See a friend"], empty: ["Green places"]); try await i.tap("Those get me out"); try await i.tap("No goals for me"); try await chips(i, filled: ["Ordering in", "Screen time", "Biting my nails"], empty: ["TV"])
        for name in ["Sounds good", "Looks good", "Start my first walk", "Find a walk"] { try await i.tap(name) }; try await forTomorrow(i); try await i.tap("What's there?"); try await atAGlance(i); try await i.see("Instead of"); try await i.tap("Back"); try await i.tap("Back"); try await i.see("When?"); try await i.tap("Back"); try await i.see("Or tell me what you want"); try await i.tap("Settings"); try await i.tap(beginning: "What gets me out")
        try await chips(i, filled: ["Good food", "Games & sport", "Books & art", "See a friend"], empty: ["Green places", "Live shows"]); try await i.tap("Good food"); try await chips(i, filled: ["Dumplings", "Noodles"], empty: ["Coffee"]); try await i.tap("Back")
        try await i.tap("Back"); try await i.tap(beginning: "Instead of"); try await chips(i, filled: ["Ordering in", "Screen time", "Biting my nails"], empty: ["TV"])
        // The last tile opens below all the others, and comes into sight by itself.
        try await i.open("out"); try await i.tap("Games & sport"); try await i.see("Any of it", filled: true); try await i.picture("2-last-tile")
    }

    /// Somebody who rides says so once, on the start board. Every board from there to the word for it is about riding, and after that the minutes are one tap again.
    @MainActor func byBike(_ i: some Hands) async throws {
        try await begin(i); try await i.tap("Bike"); try await i.see("Bike", filled: true); try await i.goLooking(); try await i.see("When?"); try await atMost(3, i); try await rides(i); try await forNow(i); try await i.see("Dumplings, 14 minutes by bike"); try within(12, i); try await rides(i); try await i.picture("44-by-bike")
        try await i.tap("What's there?"); try await i.see("Save it to Want to go"); try await rides(i); try await i.tap("Back")
        try await i.tap("Let's go"); try await i.see("Riding to dumplings"); try await i.see("Phone away while you ride"); try await rides(i)
        try await i.tap("I'm there"); try await i.see("You rode 14 minutes for dumplings."); try await rides(i); try await i.tap("Share it"); try await i.see("On the poster"); try await rides(i); try await i.tap("Back")
        try await i.tap("Done"); try await i.tap("Later"); try await i.see("You rode to Lucky Fold."); try await i.tap("Nice"); try await i.see("minutes by bike"); try await i.tap("Not now"); try await i.tap("Sweet Walk"); try await i.see("Bike", filled: true); try await i.goLooking(); try await forTomorrow(i); try await i.see("Up to 25 minutes by bike, \(Self.fromEight)")
        // And the plan is about riding too.
        try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await rides(i)
    }

    /// Somebody who goes either way sees one of each, when the map has both. It can be changed on the start screen, and a plan that's already made stays as it is.
    @MainActor func eitherWay(_ i: some Hands) async throws {
        try await i.open("first"); for name in ["Get started", "Skip intro", "Games & sport", "Climbing", "That gets me out", "No goals for me", "Screen time", "Sounds good", "Looks good", "Start my first walk", "Any", "Find a walk"] { try await i.tap(name) }; try await forTomorrow(i)
        try await i.see("The Wall"); try await i.see("by bike"); try await i.see("Heron Pond"); try await i.picture("45-either")
        try await i.open("going"); try await i.tap("Sweet Walk"); try await i.see("Get me moving"); try await i.miss("Show the way"); try await i.see("Any", filled: true); try await i.tap("Bike"); try await i.see("Bike", filled: true)
        try await i.tap(beginning: "Corner Market"); try await i.see("Leave at 12:30"); try await i.see("18 minutes on foot")
    }

    /// The button on the start screen always has an answer to go on, and something from their list is two taps more: the field, and what's under it. The next board says when, and that's all there is to it.
    @MainActor func oneTap(_ i: some Hands) async throws {
        try await i.open("start"); try await i.see("Or tell me what you want"); try await i.see("Go for up to"); try await i.see("25 minutes each way"); try await i.never("Go now"); try await i.picture("5-start")
        try await i.goLooking(); try await forTomorrow(i); try await i.see("Up to 25 minutes, \(Self.fromEight)"); try await i.see("I'll go"); try within(3, i); try await i.picture("7-results")
        // Some days it puts Maya beside it, because that's a goal of theirs.
        try await i.open("start"); try await i.pick("Dumplings"); try await i.see("Find dumplings"); try await i.goLooking(); try await forTomorrow(i); try await i.see("I'll go"); try await i.see("14 minutes on foot"); try within(5, i)
    }

    /// What they type is in the field and on the button, which leads on. The words are still there on the way back, until there's a plan.
    @MainActor func inTheMood(_ i: some Hands) async throws {
        let field = "What you're in the mood for"
        try await i.open("start"); try await i.write("a park", in: field); try await i.see("Look for \u{201C}a park\u{201D}"); try await i.picture("9-mood"); try await i.never("Something to do")
        try await i.tap("Close"); try await i.see("Find a park"); try await i.see("A park, up to 25 minutes"); try await i.tap(field); try await i.see("Look for \u{201C}a park\u{201D}")
        // Their own words go looking right from there.
        try await i.open("start"); try await i.write("a park", in: field); try await i.goLooking(); try await forTomorrow(i); try await i.see("Heron Park"); try await i.see("Kite Hill"); try within(3, i); try await i.picture("10-ways")
        // Which one leads is up to chance. Whichever it is, it's in the words they used, and so is what its dot says.
        for place in ["Heron Park", "Kite Hill"] { guard let dot = try await i.buttons().first(where: { $0.hasPrefix("A park") && $0.hasSuffix(" minutes on foot, \(place)") }) else { throw Missed("No dot for \(place)") }; try await i.tap(dot); try await i.see(dot, filled: true) }
        try await i.tap("Something else"); try await i.see("What would be better?"); try await i.see("A park"); try await i.tap("Back"); try await i.miss("Keep these")
        try await i.tap("Back"); try await i.miss("I'll go"); try await i.see("A park"); try await i.see("When?"); try await i.tap("Back"); try await i.see("What you want"); try await i.see("A park"); try await i.goLooking(); try await forTomorrow(i); try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await i.tap("Sweet Walk"); try await i.see("Get me moving"); try await i.miss("Leave now")
        // The field is empty. Their yes put it on their list, so it's there once, and not on the button as well.
        try await i.see("Find a walk"); try await i.tap(field); try await i.miss("Look for "); try await i.see("A park, From your list")
        // Nobody can tell what this is, so they're asked. It goes on the map as they typed it.
        try await i.open("start"); try await i.write("A hammock", in: field); try await i.see("Somewhere", filled: true); try await i.tap("Something to do"); try await i.see("Something to do", filled: true)
        // Whoever has no list yet has three things to start from.
        for chip in ["Good coffee", "Live music", "Somewhere new"] { try await i.open("bare"); try await i.pick(chip); try await i.goLooking(); try await forTomorrow(i); try await i.see("minutes"); try await i.see("I'll go"); try within(5, i) }
        // After a suggestion that wasn't it there's a board for this, with their whole list on it.
        try await i.open("nearby"); try await i.tap("I'm in the mood for something else"); try await i.see("From your list"); try await i.write("A park", in: field); try await i.goLooking(); try await forTomorrow(i); try await i.see("Nothing like that")
    }

    /// "Something else" asks what would be better, on a card that comes up over them, and each of the first three answers puts up new ones at once. One step back are the ones from before.
    @MainActor func somethingBetter(_ i: some Hands) async throws {
        let lemons = "Lemons, basil, pasta, 18 minutes on foot"
        try await i.open("offer"); try await i.see(lemons); try await notThese(i); try await i.miss("What's there?"); try await i.picture("41-better"); try await i.tap("Back"); try await i.miss("Keep these"); try await notThese(i); try await i.see("Not today"); try await i.tap("Keep these"); try await i.miss("Keep these"); try await i.see(lemons)
        for (answer, gone) in [("Closer", "18 minutes"), ("Another time", "at 12:30"), ("Something different", "Lemons")] {
            try await notThese(i); try await i.tap(answer); try await i.miss("Keep these"); try await i.see(answer); try await i.see("I'll go"); try await i.never(gone); if answer == "Another time" { try await i.see(lemons) }
            try await i.tap("Back"); try await i.see(lemons); try await i.see("I'll go at 12:30")
        }
    }

    /// What they've typed stays part of every look after it, whatever they say about what came up. It's still in the field there, and they can go on from it.
    @MainActor func theirWordsStay(_ i: some Hands) async throws {
        let field = "What you're in the mood for"
        try await i.open("start"); try await i.write("a park", in: field); try await i.goLooking(); try await forTomorrow(i); try await i.see("A park, \(Self.fromEight)"); try await i.see("I'll go")
        for answer in ["Something different", "Closer"] { try await notThese(i); try await i.see("A park"); try await i.tap(answer); try await i.miss("Keep these"); try await i.see("I'll go"); try await i.see("A park") }
        // With other words in the field there's one way on, and it's for the time they've said already.
        try await notThese(i); try await i.write(" with a pond", in: field); try await i.miss("Closer"); try await i.miss("Something different"); try await i.see("Not today"); try await i.picture("255-other-words"); try await i.goLooking(); try await i.see("A park with a pond, \(Self.fromEight)"); try await i.see("I'll go")
    }

    @MainActor func wholeLoop(_ i: some Hands) async throws {
        try await i.open("offer"); try await i.tap("I'll go at 12:30"); try await i.see("See you out there"); try await i.see("Leave at 12:30"); try await i.see("Corner Market"); try await i.see("Stay 20 minutes, home by"); try await i.never("\u{00B0}"); try await i.picture("11-going"); try await atMost(4, i)
        // Nothing to browse during a walk.
        try await i.tap("Leave now"); try await i.see("Phone away, eyes up"); try await i.miss("Friends"); try await i.picture("12-walking"); try await atMost(4, i)
        // How it was, what was there and what it was instead of, one at a time. The answer to the first brings the second.
        try await i.tap("I'm there"); try await i.see("How was it?"); try await i.miss("Mural"); try await i.picture("13-sweet"); try await i.tap("Needed that"); try await i.see("What did you find?"); try await i.tap("Mural"); try await i.see("Mural", filled: true); try await i.picture("13-found"); try await i.goOn(); try await i.see("Did this replace ordering in?"); try await i.picture("13-instead"); try await i.tap("Yes, instead of ordering in"); try await i.see("Yes, instead of ordering in", filled: true)
        try await i.tap("Share it"); try await i.see("On the poster"); try await i.see("at Corner Market"); try await i.picture("14-share")
        // Another shape is a tap or a swipe away. The list says what's on it: one tap takes the place off, and another puts it back.
        try await i.tap("Square"); try await i.see("Square", filled: true); try await i.see("at Corner Market"); try await i.tap("Dark"); try await i.see("Dark", filled: true); try await i.picture("14-dark"); try await i.tap("Light"); try await i.tap("On the poster"); try await i.see("Pick as many as you want."); try await i.picture("14-on-the-poster")
        try await i.flip("Place"); try await i.tap("Done"); try await i.never("Corner Market"); try await i.tap("On the poster"); try await i.flip("Place"); try await i.tap("Worth it!"); try await i.flip("My own words"); try await i.tap("Done"); try await i.see("at Corner Market"); try await i.see("Worth it!")
        // The field is only there once they want words of their own, and what they found stands under those.
        try await i.write("Pasta tonight, come over!", in: "My own words"); try await i.see("Pasta tonight, come over! Found: "); try await i.picture("14-own-words"); try await i.tap("Back"); try await chips(i, filled: ["Worth it!"]); try await i.goOn(); try await i.goOn(); try await chips(i, filled: ["Yes, instead of ordering in"]); try await i.tap("Done")
        // The mural is worth a label. What the walk added to comes up after that by itself, and the start is behind it.
        try await i.see(Self.aSeasonStarts ? "New labels" : "A new label"); try await i.tap("Nice"); try await i.see("See you soon"); try await i.tap("Not now"); try await i.see("Goals"); try await i.picture("16-you"); try await i.tap("Sweet Walk"); try await i.see("Get me moving")
    }

    /// A walk on the first day of a season earns a label for that, so there's one more board then.
    static var aSeasonStarts: Bool { let today = Calendar.current.dateComponents([.month, .day], from: .now); return today.day == 1 && today.month! % 3 == 0 }
    /// A label for something that really happened. Nobody hears about one beforehand, it comes up once, and from then on it's with the others.
    @MainActor func aSurprise(_ i: some Hands) async throws {
        try await i.open("first"); try await i.tap("Get started"); try await i.tap("Skip intro"); try await i.tap("Good food"); try await i.write("dumplings", in: "Type your own"); for name in ["That gets me out", "No goals for me", "Nothing, just get me out", "Looks good", "Start my first walk", "Find a walk"] { try await i.tap(name) }; try await forNow(i); try await i.see("Dumplings, 14 minutes on foot"); try await i.never("label")
        try await i.tap("Let's go"); try await i.tap("I'm there"); try await i.goOn(); try await i.tap("Chess tables"); try await i.never("label"); try await i.tap("Done"); try await i.tap("Later")
        try await i.see("New labels"); try await i.see("The first thing you went out for: dumplings."); try await i.see("You found it at Lucky Fold."); try await i.picture("60-new-labels")
        try await i.tap("See all my labels"); try await i.see("Bike ride, not yet"); try await i.tap("Bike ride, not yet"); try await i.see("Go by bike."); try await i.tap("Back"); try await i.tap("Back"); try await i.see("See you soon"); try await i.tap("Not now"); try await i.show("My labels"); _ = try await i.buttons(); try await i.never("New labels")
        // Whoever has been out for weeks still gets one now and then. The buttons at the top work here too.
        try await i.open("paid", "-page", "newlabels"); try await i.see("A new label"); try await i.see("You found it at Corner Market."); try await i.picture("61-new-label"); try await i.tap("Nice"); try await i.see("Goals"); try await i.tap(beginning: "My labels"); try await i.see("Imported, not yet"); try await i.picture("62-labels")
        for place in ["Profile", "Sweet Walk"] { try await i.open("paid", "-page", "newlabels"); try await i.see("A new label"); try await i.tap(place); try await i.see(place == "Profile" ? "Goals" : "Get me moving"); _ = try await i.buttons(); try await i.never("A new label") }
    }

    /// Asked once, right after the first outing that was worth it, on the tiles from the first screens.
    @MainActor func whatGetsYouOut(_ i: some Hands) async throws {
        // What was on their list before isn't an answer, so there's nothing to go on with but later.
        try await i.open("asking"); try await i.see("What else gets you out?"); try await i.see("That one worked"); try await i.see("Later"); try await i.never("get me out"); try await i.see("Good food", filled: true); try await i.picture("17-what-else")
        try await i.tap("Games & sport"); try await i.see("That gets me out"); try await i.tap("Skating"); try await i.tap("Climbing"); try await i.see("Those get me out"); try await i.tap("Back"); try await i.miss("Skating")
        try await i.tap("Books & art"); try await i.write("pottery", in: "Type your own"); try await i.picture("18-what-else-typed"); try await i.tap("Those get me out"); try await i.tap("Nice"); try await i.see("Get me moving")
        // From then on it's on their page.
        try await i.tap("Settings"); try await i.tap(beginning: "What gets me out"); try await chips(i, filled: ["Good food", "Games & sport", "Books & art"], empty: ["Live shows"]); try await i.tap("Games & sport"); try await chips(i, filled: ["Skating", "Climbing"]); try await i.see("Tap a kind to leave it out"); try await i.see("An ice rink", filled: true); try await i.picture("19-kinds")
        // Nobody who'd rather not is asked twice.
        try await i.open("asking"); try await i.tap("Later"); try await i.tap("Nice"); try await i.see("Get me moving")
    }

    /// Everything that gets them out, on its tile. A tap fills a chip and another one empties it, what they type becomes one too, and the places where it's done come up under it. All of it counts at once.
    @MainActor func theirList(_ i: some Hands) async throws {
        try await i.open("start"); try await i.tap("Settings"); try await i.tap(beginning: "What gets me out"); try await i.see("Books & art"); try await i.never("we suggest"); try await i.never("A comic shop"); try await i.never("get me out"); try await i.picture("35-their-list")
        try await chips(i, filled: ["Good food", "Green places", "See a friend", "Live shows", "Games & sport"], empty: ["Books & art"])
        try await i.tap("Books & art"); try await i.tap("Books"); try await i.see("A comic shop"); try await chips(i, filled: ["Books", "A comic shop"], empty: ["Any of it"]); try await i.tap("A comic shop"); try await i.see("A comic shop", filled: false); try await i.tap("Books"); try await i.miss("A comic shop"); try await i.see("Books", filled: false)
        try await i.write("pottery", in: "Type your own"); try await i.tap("Add it"); try await i.see("At a pottery studio"); try await i.miss("Add it")
        try await chips(i, filled: ["Pottery"]); try await i.tap("Pottery"); try await i.miss("At a pottery studio")
        // Somebody on it is taken off the same way, and the tile is as empty as the rest.
        try await i.tap("See a friend"); try await i.see("Maya", filled: true); try await i.tap("Maya"); try await i.tap("Back"); try await i.miss("Maya"); try await chips(i, filled: ["Good food"], empty: ["See a friend", "Books & art"]); try await i.tap("Back"); try await i.see("What we suggest")
    }

    /// Whatever they change behind their own page is there the moment they're back at the start (S18). What they added last comes first, before what's been on their list for weeks.
    @MainActor func thereAtOnce(_ i: some Hands) async throws {
        /// Off a tile that's open and off the page, and then home. Settings is a part of the app, so there Back ends.
        func home(after times: Int) async throws { for _ in 0..<times { try await i.tap("Back") }; try await i.see("What we suggest"); try await i.miss("Back"); try await i.tap("Home"); try await i.see("Get me moving") }
        try await i.open("start"); try await i.never("Pottery")
        try await i.tap("Settings"); try await i.tap(beginning: "What gets me out"); try await i.tap("Books & art"); try await i.write("pottery", in: "Type your own"); try await i.tap("Add it"); try await i.see("At a pottery studio"); try await home(after: 2); try await i.miss("Not today")
        try await i.tap("What you're in the mood for"); let all = try await i.places().map(\.name), list = all.drop { $0 != "Or tell me what you want" }.filter { it in ["Pottery", "Climbing", "Dumplings", "The pond"].contains { it.hasPrefix($0) } }; if list.first?.hasPrefix("Pottery") != true { throw Missed("What they added last isn't first: \(all.joined(separator: ", "))") }
        try await i.picture("5b-just-added"); try await i.tap("Close")
        try await i.tap("Settings"); try await i.tap(beginning: "My kind of walk"); try await i.tap("Bike"); try await i.see("Bike", filled: true); try await i.set("Most minutes to get there", to: "55"); try await home(after: 1); try await i.see("Bike", filled: true); try await i.see("55 minutes each way"); try await i.see("Find a walk")
    }

    /// Just them until they say otherwise, and then nobody else is on any board. With a friend each of them is for two, and asking is offered. Nobody needs a friend in the app for that, or a copy that has friends at all (S20, S21, S54).
    @MainActor func whosGoing(_ i: some Hands) async throws {
        // Chance picks what comes up first here, and that can be a ride as well. Every suggestion has this button.
        func looked() async throws { try await i.see("Get me moving"); try await i.goLooking(); try await forTomorrow(i); try await i.see("What's there?") }
        func isWith() async throws -> Bool { try await i.see("With a friend"); return try await i.isOn("With a friend") }
        try await i.open("start"); guard try await !isWith() else { throw Missed("It's just them until they say so") }; try await i.miss("Maya"); try await i.miss("Add a friend"); try await i.miss("Which friends"); try await looked()
        try await i.never("with Maya"); try await i.miss("With Maya"); try await i.tap("What's there?"); try await i.see("Show the way"); try await i.miss("Invite a friend"); try await i.tap("Back"); try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await i.miss("Invite a friend")
        // One tap, and it holds for every board after it.
        try await i.open("start"); try await i.flip("With a friend"); guard try await isWith() else { throw Missed("The switch is still off") }; try await i.see("Which friends"); try await i.see("Anyone"); try await i.miss("Priya"); try await i.miss("Add a friend"); try await i.picture("5c-with-a-friend")
        // Somebody they've said they'd like to see comes first under the field then.
        try await i.tap("What you're in the mood for"); try await i.see("Maya, From your list"); try await i.tap("Close"); try await looked(); try await i.see("with Maya"); try await i.see("ask Maya"); try await i.picture("10b-with-a-friend")
        // Nobody's a friend in the app yet. The board says how to add one, and goes on without.
        try await i.open("start", "-friends", "nobody"); try await i.miss("Add a friend"); try await i.flip("With a friend"); try await i.see("Add a friend"); try await i.miss("Which friends"); try await i.picture("5d-no-friend-yet"); try await i.tap(beginning: "Add a friend"); try await i.see("Who's coming along?")
        // Friends is a part of the app, so there's no way back from it and one to the start.
        try await i.tap("Home"); guard try await isWith() else { throw Missed("The switch is off again") }
        // The walk is with whoever they've typed the name of already. The sign can go to them once there's a plan, and where that has a page to order on as well it's on the other side.
        try await looked(); try await i.see("with Maya"); try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await i.tap("What's there?"); try await i.see("Ask Maya along")
        // With a walk planned as well. That has a line of its own above it, and the way on is still in sight.
        try await i.open("going", "-friends", "nobody"); try await i.tap("Sweet Walk"); try await i.flip("With a friend"); try await i.see("Add a friend"); try await i.never("Until then you ask with the sign"); try await i.picture("308-no-friend-yet-with-a-plan"); try await i.goLooking(); try await i.see("When?")
        // While there's no telling whether they have any, nothing says that they don't.
        try await i.open("start", "-friends", "away"); try await i.flip("With a friend"); guard try await isWith() else { throw Missed("The switch is still off") }; try await i.miss("Add a friend"); try await i.miss("Which friends")
        try await i.open("bare", "-nofriends"); try await i.flip("With a friend"); try await i.miss("Add a friend"); try await i.miss("Which friends"); try await looked(); try await i.see("with a friend"); try await i.see("Invite a friend")
        // It's still so the next time, until they say something else.
        let keep = UUID().uuidString; try await i.open("start", "-keep", keep); try await i.flip("With a friend"); try await i.open("start", "-keep", keep); guard try await isWith() else { throw Missed("It didn't stay on") }; try await i.flip("With a friend"); try await i.miss("Maya"); guard try await !isWith() else { throw Missed("It can't be turned off") }
    }

    /// Wherever they can type, they see what they're typing, and the button for it, all the while.
    @MainActor func aboveTheKeyboard(_ i: some Hands) async throws {
        let mood = "What you're in the mood for", own = "Type your own", place = "Something else it could take the place of"
        try await i.open("start"); try await i.write("a quiet place to read", in: mood, above: "What you're in the mood for")
        try await i.open("nearby"); try await i.tap("I'm in the mood for something else"); try await i.write("soup", in: mood, above: "Food")
        try await i.open("start", "-page", "people"); try await i.tap("Share my friend link"); try await i.write("Jo", in: "What your friends call you", above: "What your friends call you")
        try await i.open("asking"); try await i.tap("Games & sport"); try await i.write("Sailing", in: own, above: "That gets me out")
        try await i.open("out", "-tile", "games"); try await i.write("Sailing", in: own, above: "Those get me out")
        try await i.open("instead"); try await i.tap("Something else"); try await i.write("biting my nails", in: place, above: "Sounds good")
        try await i.open("start", "-page", "joys"); try await i.tap("Books & art"); try await i.write("Sailing round the bay", in: own, above: "Add it")
        try await i.open("start", "-page", "insteadof"); try await i.tap("Something else"); try await i.write("biting my nails", in: place, above: "Add it")
        try await i.open("start", "-page", "insteadof"); for name in ["Driving", "Ordering in", "Something else"] { try await i.tap(name) }; try await i.write("biting my nails", in: place, above: "Add it")
    }

    /// As many as they like, their own words too, and when each of them starts, which can be several times a day. It all counts at once, so Back loses nothing. The goal that goes with one goes when it goes.
    @MainActor func insteadOfWhat(_ i: some Hands) async throws {
        try await i.open("start"); try await i.tap("Profile"); try await i.see("Order in less"); try await i.tap("Settings"); try await i.see("Ordering in, screen time, TV"); try await i.tap(beginning: "Instead of"); try await i.see("Instead of ordering in"); try await i.picture("36-instead-of")
        try await chips(i, filled: ["Ordering in", "Screen time", "TV", "Ordering in, Lunchtime", "TV, Evening"], empty: ["Driving", "Ordering in, Dinner time"])
        // An hour they've set stays set, whatever else they pick, and even if a finger slips.
        try await i.tap("Screen time, Afternoon"); try await i.tap("Driving"); try await i.see("Instead of driving"); try await i.tap("Screen time"); try await i.miss("Screen time, "); try await i.tap("Screen time"); try await chips(i, filled: ["Screen time, Afternoon", "Screen time, Evening", "Ordering in, Lunchtime", "Driving, Morning"])
        try await i.tap("Ordering in"); try await i.tap("Something else"); try await i.write("biting my nails", in: "Something else it could take the place of"); try await i.tap("Add it"); try await i.see("Instead of biting my nails")
        try await chips(i, filled: ["Biting my nails", "Screen time", "TV", "Driving"], empty: ["Ordering in"])
        try await i.tap("Back"); try await i.see("TV, driving, screen time, biting my nails"); try await i.tap("Profile"); try await i.see("More friend time"); try await i.never("Order in less"); try await i.tap("Settings")
        // With only one, its row says when. One that starts late asks about the dark, unless they've said so already, and then that's where it's kept.
        try await i.tap(beginning: "Instead of"); for habit in ["Driving", "Screen time", "Biting my nails"] { try await i.tap(habit) }
        try await i.tap("TV, Dinner time"); try await chips(i, filled: ["TV, Dinner time", "TV, Evening"]); try await i.flip("After dark is fine"); try await i.tap("Swap it"); try await i.see("TV, around dinner time and in the evening"); try await i.tap(beginning: "My kind of walk"); try await i.see("After dark, Fine", filled: true); try await i.tap("Back")
        try await i.tap(beginning: "Instead of"); try await i.never("After dark is fine"); try await i.tap("Nothing, just get me out"); try await i.see("Let a walk take the place of a habit")
    }

    /// Every row says what's set, so nobody has to open it to know. What's changed behind one is what it says next.
    @MainActor func yourPage(_ i: some Hands) async throws {
        try await i.open("start", "-runner", "plain"); try await i.tap("Profile"); try await i.show("My places"); try await i.never("What we suggest"); try await i.never("My helper"); try await i.picture("16b-whats-yours")
        // What can be set is a part of its own, and nowhere among what's theirs.
        try await i.tap("Settings"); try await i.see("Ordering in, screen time, TV"); try await i.see("up to $15 a week"); try await i.show("See it or erase it"); try await i.show("Opens your own mail"); try await i.picture("253-settings")
        try await i.see("Any, up to 25 minutes"); try await i.tap(beginning: "My kind of walk"); try await i.tap("Bike"); try await i.set("Most minutes to get there", to: "40"); try await i.tap("Back"); try await i.see("Bike, up to 40 minutes"); try await i.show("What we suggest"); try await i.picture("58-what-we-suggest")
        try await i.tap(beginning: "Better picks"); try await i.see("DeepSeek, an AI that Adaption runs"); try await i.picture("311-better-picks"); try await i.tap("Yes, help me choose"); try await i.tap(beginning: "My data"); try await i.show("Let DeepSeek pick"); guard try await i.isOn("Let DeepSeek pick") else { throw Missed("They said yes") }; try await i.picture("310-who-picks-your-walks"); try await i.flip("Let DeepSeek pick"); guard try await !i.isOn("Let DeepSeek pick") else { throw Missed("It's still on") }
        // Without a helper there's nobody to ask and nothing to allow.
        try await i.open("start"); try await i.tap("Settings"); try await i.see("What we suggest"); for name in ["My helper", "Weekly budget", "Try your helper"] { try await i.never(name) }; try await i.never("Better picks"); try await i.never("DeepSeek"); try await i.tap(beginning: "My data"); try await i.show("What went out"); try await i.never("DeepSeek")
    }

    /// Who reads up and orders ahead: what it may do, what it may spend, and what it did.
    @MainActor func theirHelper(_ i: some Hands) async throws {
        try await i.open("start", "-runner", "plain"); try await i.tap("Settings"); try await i.tap(beginning: "My helper"); try await i.see("It never does this"); try await i.see("Order from any other place"); try await i.never("but never who you are"); try await i.tap("What it's told"); try await i.see("but never who you are"); try await i.see("Swytchcode checks everything against these rules"); try await i.see("When you pay at Square, it gets your order, when you'd be there, and a made-up name"); try await i.picture("59-helper")
        // What it may spend is a row there too, and the page behind it says how much one order can come to.
        try await i.never("Practice"); try await i.tap(beginning: "Weekly budget"); try await i.see("on one order"); try await i.see("$15"); try await i.never("Practice"); try await i.set("Weekly budget", to: "0"); try await i.see("It still looks places up, and orders nothing."); try await i.tap("Back"); try await i.see("$0, so nothing gets ordered"); try await i.tap("Back"); try await i.see("Looks places up. Ordering ahead is off.")
        try await i.tap(beginning: "My helper"); try await i.tap("See what it did"); try await i.see("Swytchcode checks every errand")
        // One that doesn't answer isn't left hanging.
        try await i.open("start", "-runner", "silent", "-page", "helper"); try await i.see("It isn't answering"); try await i.see("Everything else works without it"); try await i.tap("Ask again"); try await i.see("It isn't answering")
    }

    /// Their own words all the way: as a chip, on the board and on the sign. The places are ones a map knows.
    @MainActor func ownWords(_ i: some Hands) async throws {
        try await i.open("asking"); try await i.tap("Green places"); try await i.write("bird watching", in: "Type your own"); try await i.picture("41-typed"); try await i.tap("That gets me out"); try await i.tap("Nice")
        try await i.goLooking(); try await forTomorrow(i); try await i.see("Up to 25 minutes, \(Self.fromEight)"); try await i.see("Bird watching")
        try await i.open("typed"); try await i.see("Bird watching, 14 minutes on foot"); try await i.see("Heron Pond"); try await i.picture("41b-typed-sign"); try await i.tap("What's there?"); try await atAGlance(i); try await i.see("Instead of screen time")
        // A heron and a sunset are close by, and nothing of that is from the place itself. The banner has a word for each, and opens to their sentences.
        try await i.open("typed"); try await i.tap("What's there?"); try await i.see("14 minutes on foot."); try await i.see("Out in the open."); try await i.see("Local nature"); try await i.never("Nothing known yet"); try await atAGlance(i); try await i.see("heron"); try await i.picture("41c-around-there")
    }

    @MainActor func otherSide(_ i: some Hands) async throws {
        try await i.open("offer"); try await i.see("What's there?"); let front = try await i.buttons(); try await i.tap("What's there?"); try await i.see("minutes on foot."); try await i.see("Meyer lemons"); try await i.never("The first Meyer lemons are in"); try await atAGlance(i); try await i.see("The first Meyer lemons are in"); try await i.see("There's a mural round the corner"); try await i.see("Show the way"); try await i.see("Save it to Want to go"); try await i.miss("Invite a friend"); try await i.picture("20-back")
        // Only the card has turned over. The front is behind it now, and mustn't be read out from there: whatever else there is to tap is there once, with the yes at its foot. What isn't about this place is only in front. The arrow turns it round.
        let back = try await i.buttons(); for name in ["Something else", "What's there?"] where back.contains(name) { throw Missed("\(name) is on the back too") }
        for name in front where !["What's there?", "Something else"].contains(name) { guard back.count(where: { $0 == name }) == 1 else { throw Missed("\(name) is there \(back.count { $0 == name }) times, among: \(back.joined(separator: ", "))") } }
        try await i.miss("What's there?"); try await i.tap("Back"); try await i.miss("Show the way"); try await i.tap("What's there?")
        // Nobody has to turn it back to say yes.
        try await i.tap("Back"); try await i.miss("Save it to Want to go"); try await i.tap("What's there?"); try await i.tap("I'll go at 12:30"); try await i.see("See you out there"); try await i.miss("Back to the plan")
        // It's one tap away during the walk too.
        try await i.tap("Leave now"); try await i.tap("What's there?"); try await atAGlance(i); try await i.see("There's a mural round the corner"); try await i.tap("Back to the plan"); try await i.miss("Back to the plan"); try await i.tap("What's there?"); try await i.see("Back to the plan"); try await i.tap("I'm there"); try await i.see("How was it?")
        // And while they're standing there, when nobody needs the way any more.
        try await i.tap("What's there?"); try await atAGlance(i); try await i.see("There's a mural round the corner"); try await i.never("Show the way"); try await i.see("Done"); try await i.tap("Got it"); try await i.miss("Got it"); try await i.see("How was it?")
    }

    /// Turned over it's still a card in a row. A swipe leads to the next one, and so does a dot, and the one they left lies face up again. The last but one is in front.
    @MainActor func turnedOver(_ i: some Hands, _ dots: [String], _ last: Int, _ inFront: (Int) async throws -> Void) async throws {
        let isUp = "Save it to Want to go"
        try await i.tap("What's there?"); try await i.see(isUp); try await i.swipe(on: true); try await inFront(last); try await i.miss(isUp); try await i.swipe(on: false); try await inFront(last - 1); try await i.miss(isUp)
        try await i.tap("What's there?"); try await i.tap(dots[last]); try await inFront(last); try await i.miss(isUp); try await i.tap("What's there?"); try await i.tap(dots[last - 1]); try await inFront(last - 1); try await i.miss(isUp)
        // The arrow turns it face up first, and the row is where it was. What stands under the row takes no part in any of it.
        try await i.tap("What's there?"); try await i.see(isUp); try await i.miss("What's there?"); try await i.see("Something else"); try await i.tap("Back"); try await i.miss(isUp); try await i.see("What's there?"); try await i.see("Something else"); try await inFront(last - 1)
    }

    /// Whoever said something is one tap away on the back of the card and on the page about a place. In front it's only words, so there's nothing more to press there than what decides.
    @MainActor func whoSaidIt(_ i: some Hands) async throws {
        func reads(_ who: String, _ page: String) async throws { try await i.tap(beginning: who); try await i.see(page); try await i.tap("Done") }
        try await i.open("offer", "-want", "climbing"); try await i.see("What's there?"); try await i.miss("Beginners' hour"); try await i.tap("What's there?"); try await atAGlance(i)
        try await i.see("Wikipedia, CC BY-SA 4.0, today"); try await i.picture("20b-who-said-it"); try await i.never("OpenFreeMap")
        try await reads("Wikipedia", "https://en.wikipedia.org/wiki/Fern_Fountain"); try await reads("Their website", "https://thewall.example"); try await i.see("Show the way")
        try await i.open("offer"); try await i.tap("What's there?"); try await atAGlance(i); try await i.see("OpenFreeMap"); try await reads("OpenStreetMap", "https://www.openstreetmap.org/copyright")
        try await i.open("start", "-page", "place", "-want", "pond"); try await i.see("What you found"); try await reads("Great blue heron", "https://www.inaturalist.org/observations/4711"); try await i.never("OpenFreeMap")
    }

    @MainActor func knownAndForgotten(_ i: some Hands) async throws {
        try await i.open("start"); try await i.tap("Profile"); try await i.tap(beginning: "My places"); try await i.see("A regular, "); try await i.see("times so far"); try await i.picture("21-places")
        try await i.tap(beginning: "Lucky Fold"); try await i.see("What you went for"); try await i.picture("22-place")
        try await i.tap("Forget this place"); try await i.tap("Forget it"); try await i.miss("Lucky Fold")
    }
}
