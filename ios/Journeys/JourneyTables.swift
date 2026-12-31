import Foundation

/// What somebody does on a place's own page, the table a helper holds, and going right now.
extension Journey {
    /// They order on the shop's own page, and come back. Nobody could see what they did there, so that's asked, and from then on the plan goes by what they said.
    @MainActor func onTheirSite(_ i: some Hands) async throws {
        try await i.open("going", "-want", "dumplings", "-runner", "site"); try await i.see("Order ahead?"); try await i.see("You order and pay on their site, then come back here."); try await i.see("Leave now"); try await i.picture("67-on-their-site")
        try await i.tap("Order on their site"); try await i.see("https://luckyfold.example/order"); try await i.tap("Done")
        try await i.see("Did you order?"); try await i.see("We can't see what you do on Lucky Fold's site, so tell us."); try await i.never("All ordered"); try await atMost(4, i); try await i.picture("68-did-you-order"); try await i.tap("Yes, it's ordered")
        try await i.see("All ordered"); try await i.see("Ordered from Lucky Fold. They have your receipt and pickup time."); try await i.miss("Order on their site"); try await i.picture("69-all-ordered"); try await i.tap("Leave now")
        try await i.see("Pick up your order"); try await i.see("Dumplings, ordered on their site."); try await i.picture("70-pick-up"); try await i.tap("I'm there"); try await i.see("How was it?"); try await i.see("Pick up your order")
        // With a helper that can have it ready, their own page is the second choice.
        try await i.open("going", "-want", "dumplings", "-runner", "plain"); try await i.see("See the order"); try await i.tap("Order on their site"); try await i.see("https://luckyfold.example/order"); try await i.tap("Done"); try await i.tap("No, I'll buy it there"); try await i.see("See you out there")
    }
    /// The app was closed while they were on that page. It asks when it's opened again, as often as that takes, and having had a page open never counts as an answer.
    @MainActor func stillAsked(_ i: some Hands) async throws {
        let keep = UUID().uuidString
        try await i.open("going", "-want", "dumplings", "-runner", "site", "-keep", keep); try await i.tap("Order on their site"); try await i.see("https://luckyfold.example/order")
        try await i.open("first", "-runner", "site", "-keep", keep); try await i.see("Did you order?"); try await i.never("All ordered"); try await i.tap("Open it again"); try await i.see("https://luckyfold.example/order"); try await i.tap("Done"); try await i.see("Did you order?"); try await i.tap("No, I'll buy it there"); try await i.see("See you out there"); try await i.never("All ordered"); try await i.never("Ordered from")
        try await i.open("first", "-runner", "site", "-keep", keep); try await i.see("See you out there"); try await i.never("Did you order?"); try await i.miss("Order on their site")
        // They'd rather not say, so it's as it was before.
        try await i.open("didyou"); try await i.tap("Back"); try await i.see("See you out there"); try await i.see("Order on their site")
        try await i.open("didyou"); try await i.tap("Other plans"); try await i.see("I'll go"); try await i.miss("Other plans")
    }
    /// Two people sit down. It's booked on a service that nearly every place uses, and the button says its name.
    @MainActor func theirTable(_ i: some Hands) async throws {
        try await i.open("going", "-want", "dumplings", "-with", "Maya", "-runner", "resy"); try await i.see("You book it on Resy, then come back here."); try await i.tap("Book a table on Resy"); try await i.see("https://resy.com/"); try await i.tap("Done")
        try await i.see("Got a table?"); try await i.see("We can't see your booking"); try await i.picture("71-got-a-table"); try await i.tap("Yes, it's booked")
        // Only they know for when, too. One tap, and the plan goes by it.
        try await i.see("What time?"); try await i.picture("330-for-when"); try await i.tap("12:45"); try await i.see("See you at 12:45"); try await i.see("For 2 at 12:45. Booked on Resy."); try await i.see("Leave at 12:31."); try await i.tap("Leave now"); try await i.see("They have your table")
        try await i.open("gotatable"); try await i.tap("Yes, it's booked"); try await i.tap("I don't know yet"); try await i.see("All booked"); try await i.see("Booked on Resy.")
        try await i.open("gotatable"); try await i.tap("No, I'll just go"); try await i.see("See you out there"); try await i.never("Booked")
        try await i.open("gotatable"); try await i.tap("Show me other plans"); try await i.see("I'll go"); try await i.never("Got a table?")
    }
    @MainActor func gotASpot(_ i: some Hands) async throws {
        try await i.open("going", "-want", "music", "-runner", "luma"); try await i.see("that page has the price"); try await i.picture("72-an-event"); try await i.tap("Sign up on Luma"); try await i.see("https://luma.com/open-mic"); try await i.tap("Done")
        try await i.see("Got a spot?"); try await atMost(3, i); try await i.picture("73-got-a-spot"); try await i.tap("Yes, I'm in"); try await i.tap("I don't know yet"); try await i.see("You're in"); try await i.see("You signed up on Luma.")
        // There's no point in going without one, so the no looks for something else right away.
        try await i.open("gotaspot"); try await i.tap("No, show me other plans"); try await i.see("I'll go"); try await i.never("Got a spot?")
    }
    /// There's nothing to book on there, and somebody to call. What to ask is up before the call and while it lasts, and nothing's booked until they say so.
    @MainActor func askThem(_ i: some Hands) async throws {
        let question = "Do you have a table for 2 today at 12:45?", call = "Call (503) 555-0142"
        try await i.open("going", "-want", "dumplings", "-with", "Maya", "-runner", "call"); try await i.see("Want a table?"); try await i.see("Call and ask them: \(question)"); try await i.see("Leave now"); try await i.picture("331-ask-them-by-phone")
        try await i.tap(call); try await i.see("tel:+15035550142"); try await i.tap("Hang up"); try await i.see("Got a table?"); try await i.see("\(question) Tell us what they said."); try await i.see("Lucky Fold, (503) 555-0142"); try await i.never("booked on"); try await atMost(4, i); try await i.picture("332-what-they-said")
        // Nobody could say yet. The plan goes on, and so does the asking.
        try await i.tap("No answer yet"); try await i.see("You asked them"); try await i.see("No answer yet."); try await i.see(call); try await i.see("Leave now"); try await i.never("They have your table"); try await i.picture("333-no-answer-yet"); try await i.tap("They answered"); try await i.see("Got a table?")
        try await i.tap("Yes, it's booked"); try await i.see("What time?"); try await i.tap("12:30"); try await i.see("See you at 12:30"); try await i.see("They have your table"); try await i.see("For 2 at 12:30. You asked them by phone."); try await i.see("Leave at 12:16."); try await i.miss(call); try await i.picture("334-they-have-it")
        // It's theirs to call off, at the same number.
        try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.see("Cancel the table?"); try await i.see("Tell them at (503) 555-0142 before you drop the plan."); try await atMost(3, i); try await i.tap(call); try await i.see("tel:+15035550142"); try await i.tap("Hang up"); try await i.see("Cancel the table?"); try await i.tap("Cancel walk anyway"); try await i.see("What you arranged by phone stays on until you tell them.")
        // A no is on to something else.
        try await i.open("going", "-want", "dumplings", "-with", "Maya", "-runner", "call"); try await i.tap(call); try await i.tap("Hang up"); try await i.tap("Show me other plans"); try await i.see("I'll go"); try await i.never("Got a table?")
    }
    /// They take texts there. The words are ready, and only the person's own tap sends them.
    @MainActor func textThem(_ i: some Hands) async throws {
        let text = "Text (503) 555-0142", words = "Hi! Do you have a table for 2 today at 12:45?"
        try await i.open("going", "-want", "dumplings", "-with", "Maya", "-runner", "text"); try await i.see("Your message says this, and you send it: Do you have a table for 2 today at 12:45?"); try await i.picture("335-ask-them-by-text")
        try await i.tap(text); try await i.see("sms:+15035550142"); try await i.see(words); try await i.tap("Cancel"); try await i.see("Want a table?"); try await i.never("You asked them")
        try await i.tap(text); try await i.tap("Send"); try await i.see("You asked them"); try await i.never("Got a table?"); try await i.never("They have your table"); try await i.tap("They answered"); try await i.tap("Yes, it's booked"); try await i.tap("12:45"); try await i.see("See you at 12:45")
        try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.tap(text); try await i.see("Hi! We can't come, so please cancel the table for 2 today at 12:45. Thank you!"); try await i.tap("Cancel"); try await i.tap("Keep it"); try await i.see("See you at 12:45")
        // Nothing to call with. The number is there to read, and no button leads nowhere.
        try await i.open("going", "-want", "dumplings", "-with", "Maya", "-runner", "text", "-nocalls"); try await i.see("can't call, so ask at (503) 555-0142: Do you have a table for 2 today at 12:45?"); try await i.miss("Call (503) 555-0142"); try await i.miss(text); try await i.picture("336-nothing-to-call-with"); try await i.tap("I asked them"); try await i.see("Got a table?"); try await i.tap("Yes, it's booked"); try await i.tap("12:45")
        try await i.see("See you at 12:45"); try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.see("Cancel the table?"); try await i.miss(text); try await i.see("Cancel walk anyway")
        // And where nobody has found any way there's nothing to tap.
        try await i.open("going", "-want", "dumplings", "-with", "Maya", "-runner", "reads"); try await i.see("Just walk in"); try await i.see("We found no way to book a table at Lucky Fold."); try await i.see("Leave now"); try await i.picture("337-just-walk-in")
    }
    /// All anybody knows is their website, so nobody says they take orders. And without one there's nothing to press.
    @MainActor func anySite(_ i: some Hands) async throws {
        try await i.open("going"); try await i.see("If Corner Market takes orders online, you order and pay on their site, then come back here."); try await i.picture("74-if-they-do"); try await i.tap("Order on their site"); try await i.see("https://cornermarket.example"); try await i.tap("Done"); try await i.see("Did you order?")
        try await i.open("going", "-want", "dumplings", "-nosite"); try await i.see("Buy it there"); try await i.see("We couldn't find a website for Lucky Fold"); try await i.miss("Order on"); try await i.see("Leave now"); try await i.picture("75-buy-it-there")
        try await i.open("going", "-want", "pond"); try await i.see("See you out there"); try await i.never("Order ahead?"); try await i.never("Buy it there")
    }
    /// Dropping the plan doesn't cancel what they did over there, and it doesn't pretend to.
    @MainActor func onlyTheyCan(_ i: some Hands) async throws {
        try await i.open("ordered"); try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.see("Cancel the order?"); try await i.see("You ordered from Lucky Fold, so only they can cancel it."); try await atMost(3, i); try await i.picture("76-only-they-can"); try await i.tap("Keep it"); try await i.see("All ordered")
        // With another walk in its place nothing is off yet, and Back is the way to the plan.
        try await i.tap("Change of plan"); try await i.tap("Replace it"); try await i.see("Nothing changes until you pick another walk."); try await i.tap("Replace it anyway"); try await i.see("Pick a new walk"); try await i.picture("24e-pick-a-new-walk"); try await i.tap("Back"); try await i.see("All ordered")
        try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.tap("Open their site"); try await i.see("https://luckyfold.example/order"); try await i.tap("Done"); try await i.see("Cancel the order?"); try await i.never("Did you order?"); try await i.tap("Cancel walk anyway")
        try await i.see("What you arranged on their site stays on until you cancel it there."); try await i.never("cancelled"); try await i.tap("I'll go after all"); try await i.see("All ordered")
    }
    /// They pick when and how many, and the button says both. The helper has it a moment later.
    @MainActor func aTable(_ i: some Hands) async throws {
        try await i.open("going", "-want", "dumplings", "-with", "Maya", "-runner", "plain"); try await i.see("Your helper can hold one for you. It costs nothing."); try await i.picture("77-want-a-table"); try await i.tap("Hold a table")
        try await i.see("A table at 12:45"); try await chips(i, filled: ["12:45", "2 people"], empty: ["Just me"]); try await i.see("Dropping the plan gives it back"); try await i.picture("78-which-table")
        // The Mac may write it 13:15 where a phone writes 1:15.
        guard let late = try await i.buttons().first(where: { $0.hasSuffix(":15") }) else { throw Missed("Only one time to choose") }
        let leave = late.replacing(":15", with: ":01"), home = late.replacing(":15", with: ":49")
        try await i.see("Leave at 12:31. Home by \(home.hasPrefix("13") ? "13" : "1"):19."); try await i.tap(late); try await i.see("A table at \(late)"); try await i.see("Leave at \(leave). Home by \(home)."); try await i.tap("4 people"); try await i.tap("Hold it for 4 at \(late)")
        try await i.see("See you at \(late)"); try await i.see("For 4 at \(late). Your number is T7."); try await i.miss("Hold a table"); try await i.see("See the order")
        // The plan goes by the table: it's fourteen minutes away, so they leave a minute past.
        try await i.see("Leave at \(leave)."); try await i.see("home by \(home)."); try await i.never("12:30"); try await i.picture("79-they-have-it")
        try await sayYes(i, "$9.50"); try await i.see("It'll be ready"); try await i.see("They have your table"); try await i.tap("Leave now"); try await i.see("Ready at"); try await i.see("They have your table"); try await i.tap("I'm there"); try await i.see("Say D42 at the counter."); try await i.tap("I have it"); try await i.see("Your number is T7")
        // Back is only that.
        try await i.open("going", "-page", "hold", "-want", "dumplings", "-with", "Maya", "-runner", "plain"); try await i.tap("Back"); try await i.see("Want a table?"); try await i.never("They have your table")
    }
    /// Which time suits them is theirs to say, once they know what it makes of the walk. Only an extreme warning isn't.
    @MainActor func whenTheyGo(_ i: some Hands) async throws {
        func chips() async throws -> [CGRect] { try await i.places().filter { $0.isButton && ($0.name.hasSuffix("5") && $0.name.count < 6 || $0.name.hasSuffix("people") || $0.name == "Just me") }.map(\.at) }
        func picks(_ end: String) async throws { guard let time = try await i.buttons().last(where: { $0.hasSuffix(end) && $0.count < 6 }) else { throw Missed("No time to choose at \(end)") }; try await i.tap(time) }
        try await i.open("going", "-page", "hold", "-want", "dumplings", "-with", "Maya", "-runner", "plain", "-sky", "showers"); try await i.see("Leave at 12:31."); try await i.never("Rain is likely."); try await picks(":15"); try await i.see("Rain is likely."); try await i.picture("144-rain-by-then")
        // They've read it, so nobody tells them to stay in.
        try await i.tap(beginning: "Hold it for 2 at"); try await i.see("They have your table"); try await i.see("Leave at"); try await i.never("Rain's coming"); try await i.never("Stay in"); try await i.picture("145-going-anyway")
        try await i.open("going", "-want", "dumplings", "-with", "Maya", "-runner", "plain", "-sky", "storm"); try await i.tap("Hold a table"); try await i.see("Leave at 12:31."); let before = try await chips(); try await picks(":15"); try await i.see("Nobody should be out in that."); try await i.miss("Hold it for 2")
        // What there is to choose stays where it is while they try one after the other.
        let after = try await chips(); guard before == after, before.count > 8 else { throw Missed("The choices moved: \(before) and then \(after)") }
         try await i.picture("146-nobody-goes-out"); try await i.tap("12:45"); try await i.see("Hold it for 2 at 12:45")
        try await i.open("going", "-page", "hold", "-want", "dumplings", "-with", "Maya", "-runner", "plain", "-busy", "13"); try await i.see("You have something else at"); try await i.picture("147-something-else-on")
        try await i.open("going", "-page", "hold", "-want", "dumplings", "-with", "Maya", "-runner", "late"); try await picks(":00"); try await i.see("after dark"); try await i.see("That's later than you like to be home."); try await i.picture("148-after-dark")
        // The order was first, and their yes to it doesn't last until eleven at night.
        try await i.open("lapsed"); try await i.see("They have your table"); try await i.see("Your yes to the order would run out before you leave, so nothing's ordered yet."); try await i.miss("See the order"); try await i.never("It'll be ready"); try await i.picture("149-asked-again")
    }
    /// Somebody was quicker. What's left is one tap away, and so is going without.
    @MainActor func theTimeIsGone(_ i: some Hands) async throws {
        try await i.open("going", "-want", "dumplings", "-with", "Maya", "-runner", "taken"); try await i.tap("Hold a table"); try await i.tap("Hold it for 2 at 12:45"); try await i.see("That time's gone"); try await i.see("Somebody else has 12:45 now, so nothing is held for you."); try await atMost(3, i); try await i.picture("80-that-times-gone")
        // Behind it the plan has a "Leave at" too, so only what's in front counts.
        if try await !i.places().contains(where: { $0.name.hasPrefix("Leave at") }) { throw Missed("The board doesn't say when they'd leave for what's left") }
        let left = try await i.tap(beginning: "Hold it for 2 at"); try await i.see("See you \(left.replacing("Hold it for 2 ", with: ""))"); try await i.see("They have your table")
        try await i.open("taken"); try await i.tap("Other times"); try await i.see("How many of you"); try await i.miss("12:45"); try await i.tap("Back"); try await i.see("That time's gone"); try await i.tap("Go without a table"); try await i.see("See you out there"); try await i.miss("Other times")
    }
    /// Nobody can say whether it's held, so nobody should count on it.
    @MainActor func askAboutIt(_ i: some Hands) async throws {
        try await i.open("askthem"); try await i.see("Ask them first"); try await i.see("We don't know if they have your table."); try await i.never("They have your table"); try await i.picture("81-ask-them"); try await i.tap("Keep going"); try await i.see("Ask Lucky Fold if they have a table for you."); try await i.miss("Hold a table")
        try await i.open("going", "-want", "dumplings", "-with", "Maya", "-runner", "gone"); try await i.tap("Hold a table"); try await i.tap("Hold it for 2 at 12:45"); try await i.see("No word yet"); try await i.see("don't count on it being held"); try await i.tap("Keep going"); try await i.see("No word from your helper"); try await i.never("They have your table")
    }
    /// A table costs nobody anything until they don't come. So it goes back with the plan, and if that didn't work they hear it.
    @MainActor func giveItBack(_ i: some Hands) async throws {
        try await i.open("going", "-want", "dumplings", "-with", "Maya", "-runner", "plain"); try await i.tap("Hold a table"); try await i.tap("Hold it for 2 at 12:45"); try await i.see("They have your table"); try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.see("Give up the table?"); try await i.see("you might not get it again"); try await atMost(2, i); try await i.picture("82a-give-up-the-table"); try await i.tap("Cancel walk anyway")
        try await i.see("Table given back"); try await i.see("Lucky Fold knows you're not coming."); try await i.picture("82-given-back"); try await i.tap("I'll go after all"); try await i.see("They don't hold it for you any more."); try await i.see("Hold a table")
        try await i.open("stillheld"); try await i.see("Couldn't give it back"); try await i.see("Tell Lucky Fold if you're not coming."); try await i.never("knows you're not coming"); try await i.picture("83-still-held")
    }
    /// One evening, so the only thing to pick is how many.
    @MainActor func anEvening(_ i: some Hands) async throws {
        try await i.open("going", "-want", "music", "-runner", "night"); try await i.see("Open mic at"); try await i.see("Your helper can hold your spot."); try await i.tap("Hold my spot"); try await i.see("A spot at"); try await i.never("What time"); try await chips(i, filled: ["Just me"])
        try await i.tap("3 people"); try await i.see("Hold 3 spots at"); try await i.tap("Just me"); try await i.tap(beginning: "Hold my spot at"); try await i.see("They have your spot"); try await i.tap("Leave now"); try await i.see("They have your spot")
    }

    /// Whoever wonders who's ordering is one tap from the answer, and whoever has run into their own limit is one tap from that. The plan is still there behind it.
    @MainActor func rightNow(_ i: some Hands) async throws { try await i.goLooking(); try await forNow(i) }
    /// Three taps and they're walking: how far, right now, and off, with no plan in between. The others under it leave right away too.
    @MainActor func goNow(_ i: some Hands) async throws {
        try await i.open("start"); try await i.see("Or tell me what you want"); try await i.see("Get me moving"); try await i.picture("120-two-ways-in")
        try await rightNow(i); try await i.see("Up to 25 minutes, right now"); try await i.see("Let's go"); try await i.see("minutes"); try await i.see("Stay 20 minutes, home by"); try await i.miss("I'll go"); try within(2, i); try await i.picture("121-now")
        try await i.tap("Let's go"); try await i.see("Phone away"); try within(3, i); try await i.never("See you out there"); try await i.never("Order ahead?"); try await i.never("Leave now"); try await i.picture("122-out")
        // Something else is something else they can leave for now.
        try await i.open("now"); try await notThese(i); try await i.tap("Something different"); try await i.miss("Keep these"); try await i.see("Something different"); try await i.see("minutes on"); try await i.see("Let's go"); try await i.miss("I'll go"); try await i.tap("Let's go"); try await i.see("Phone away")
    }
    /// One sentence says why, and the next good one has its time on the button.
    @MainActor func notNow(_ i: some Hands) async throws {
        try await i.open("not-now"); try await i.see("You're busy at"); try await i.see("so nothing fits right now."); try await i.miss("Let's go"); try await i.picture("123-not-now")
        try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await i.never("Phone away")
    }
    /// In the dark it's their own limit, and one tap lifts it. Then it's something for this minute, not for tomorrow.
    @MainActor func tonightNow(_ i: some Hands) async throws {
        try await i.open("after-dark"); try await i.see("After dark is fine"); try await i.tap("Back"); try await i.see("When?"); try await i.tap(beginning: "Right now"); try await i.see("so nothing fits right now."); try await i.see("I'll go tomorrow"); try await i.miss("Let's go"); try await i.picture("124-dark-now")
        try await i.tap("After dark is fine"); try await i.see("after dark."); try await i.tap("Let's go"); try await i.see("Phone away")
    }
    /// The reason first, and then it's up to them. It's still for now.
    @MainActor func nowAnyway(_ i: some Hands) async throws {
        try await i.open("stay-in"); try await i.see("Go anyway"); try await i.tap("Sweet Walk"); try await rightNow(i); try await i.see("Weather warning"); try await i.miss("Let's go")
        try await i.tap("Go anyway"); try await i.see("Let's go"); try await i.see("Weather warning"); try await i.picture("125-now-anyway"); try await i.tap("Let's go"); try await i.see("Phone away")
    }
    /// A plan for later stays what it is, order and all. Out on a walk for now, it waits, and nobody's asked anything about it.
    @MainActor func nowInstead(_ i: some Hands) async throws {
        for scene in ["going", "ordered"] {
            try await i.open(scene, "-page", "start"); try await i.see(scene == "ordered" ? "Lucky Fold" : "Corner Market"); try await i.see("Get me moving"); try await i.miss("Show the way"); try await i.never("takes the place of"); if scene == "going" { try await i.picture("126-over-a-plan") }
            try await rightNow(i); try await i.see("Let's go"); try await i.never("Cancel the order?"); try await i.tap("Let's go"); try await i.see("Phone away")
            try await i.tap("Change of plan"); try await i.see("Plans change."); try await i.tap("Sweet Walk"); try await i.see(scene == "ordered" ? "All ordered" : "See you out there")
        }
    }
}
