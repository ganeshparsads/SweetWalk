import Foundation

/// Friends, and an account that nobody needs.
extension Journey {
    // MARK: Friends

    /// The newest from each of them. Saying sweet stays, wherever they go in between, and nothing says where a friend was, at what time or for how long.
    @MainActor func whatFriendsDid(_ i: some Hands) async throws {
        try await i.open("start"); try await i.tap("Friends"); try await i.see("Maya"); try await i.see("Out for good food"); try await i.see("Today"); try await i.miss("Get me moving")
        for word in ["minutes", " min ", "Lucky Fold", "Just now", "ago", "AM", "PM"] { try await i.never(word) }
        try await i.picture("14-friends"); try await i.tap("Say sweet!"); try await i.see("You said sweet"); try await i.picture("14b-said-sweet")
        try await i.see("Say sweet to Priya", filled: false); try await i.tap("Say sweet to Priya"); try await i.see("Say sweet to Priya", filled: true); try await i.tap("Say sweet to Priya"); try await i.see("Say sweet to Priya", filled: false)
        try await i.tap("Profile"); try await i.see("Goals"); try await i.tap("Friends"); try await i.see("You said sweet"); try await i.tap("You said sweet"); try await i.see("Say sweet!")
        // Days out, most first. Nobody's there with none, and whoever has been out least is who to find a walk with.
        try await i.tap("This week"); try await i.see("Days out, not distance"); try await i.see("Maya, out "); try await i.never("out 0 days"); try await i.picture("15-week")
        let find = try await i.tap(beginning: "Find a walk with "), who = String(find.dropFirst(17)); try await i.see("I'm in the mood for"); try await i.see(who); try await i.see("Someone", filled: true)
    }

    /// A link for one person. What friends will call them is asked once, on the way, and what those friends would see is there before the link goes anywhere.
    @MainActor func addingAFriend(_ i: some Hands) async throws {
        try await i.open("start", "-friends", "nobody"); try await i.tap("Friends"); try await i.see("Add a friend"); try await i.never("yet"); try await i.see("Just invite a friend"); try await atMost(2, i); try await i.picture("84-no-friends")
        try await i.tap("Share my friend link"); try await i.see("What do your friends call you?"); try await i.never("Share my friend link"); try await i.write("Jo"); try await i.see("Hi, I'm Jo"); try await i.see("A cup", filled: true); try await i.tap("A cat"); try await i.see("A cat", filled: true); try await i.see("A cup", filled: false); try await i.picture("85-what-friends-call-you")
        try await i.tap("That's me"); try await i.see("Share my friend link"); try await i.see("What they'd see of you"); try await i.see("Jo, Today. Out for good food."); try await i.see("nothing in it says who you are"); try await i.see("leads nowhere"); for word in ["sent", "invited"] { try await i.never(word) }; try await i.picture("86-add-a-friend")
        // Nobody's a friend for having been handed a link, and the name isn't asked again. It can be changed.
        try await i.tap("Back"); try await i.show("What they see of you"); try await i.see("Change my name or picture"); try await i.miss("My friends"); try await i.tap("Share my friend link"); try await i.see("Share my friend link")
        try await i.open("start", "-page", "people"); try await i.tap("Share my friend link"); try await i.write("Jo"); try await i.tap("That's me"); try await i.see("Share my friend link"); try await i.tap("Back"); try await i.show("What they see of you"); try await i.tap("Change my name or picture"); try await i.see("Hi, I'm Jo"); try await i.tap("A bird"); try await i.tap("That's me"); try await i.see("My friends")
    }

    /// They've opened somebody's link. It can wait, and a no is told to nobody.
    @MainActor func somebodyAsks(_ i: some Hands) async throws {
        try await i.open("start", "-friends", "invited"); try await i.tap("Friends"); try await i.see("Hello from Sam"); try await atMost(4, i); try await i.picture("87-somebody-asks")
        try await i.tap("Decide later"); try await i.see("Maya"); try await i.tap(beginning: "Sam would like to be friends"); try await i.see("Hello from Sam")
        try await i.tap("Yes, be friends"); try await i.write("Jo"); try await i.tap("That's me"); try await i.see("Maya"); try await i.miss("Yes, be friends"); try await i.miss("Sam would like"); try await i.tap(beginning: "My friends"); try await i.tap("Sam"); try await i.see("Find a walk with Sam")
        try await i.open("start", "-friends", "invited"); try await i.tap("Friends"); try await i.tap("No thanks"); try await i.see("Maya"); try await i.miss("No thanks"); try await i.never("Sam")
        // Somebody nobody wants to hear from can be blocked right here, and we can be told, without being friends first.
        try await i.open("start", "-friends", "invited"); try await i.tap("Friends"); try await i.tap("Block or report"); try await i.see("Block Sam?"); try await i.see("Write to us about Sam"); try await i.see("Sam isn't told."); try await atMost(3, i); try await i.picture("87-block-or-report"); try await i.tap("Not now"); try await i.see("Yes, be friends")
        try await i.tap("Block or report"); try await i.tap("Block"); try await i.see("Maya"); try await i.miss("Yes, be friends"); try await i.tap(beginning: "My friends"); try await i.see("Unblock Sam")
    }

    /// A friend's link has opened the app. It says who that is before anything is sent. When it can't, it says why, and none of those is an invitation.
    @MainActor func aFriendsLink(_ i: some Hands) async throws {
        try await i.open("start", "-friends", "nobody", "-link", "sams"); try await i.see("Hello from Sam"); try await i.see("You'd see what each other's walks were for"); try await i.see("Block or report"); try await i.miss("Get me moving"); try await atMost(4, i)
        try await i.tap("Yes, be friends"); try await i.write("Jo"); try await i.tap("That's me"); try await i.see("Nothing yet"); try await i.miss("Yes, be friends"); try await i.tap(beginning: "My friends"); try await i.see("Sam")
        // For somebody who has never opened the app before, the first screens come after that, and nothing here goes around them.
        try await i.open("first", "-friends", "nobody", "-link", "sams"); try await i.tap("Yes, be friends"); try await i.write("Jo"); try await i.tap("That's me"); try await i.tap("On to my first walk"); try await i.see("Get started")
        try await i.open("first", "-friends", "nobody", "-link", "sams"); try await i.tap("No thanks"); try await i.see("Add a friend"); try await i.miss("Just invite a friend"); try await i.tap("On to my first walk"); try await i.see("Get started"); try await i.miss("Friends")
        try await i.open("start", "-friends", "nobody", "-page", "friends"); try await i.see("Just invite a friend"); try await i.miss("On to my first walk")
        try await i.open("start", "-friends", "used", "-link", "sams"); try await i.see("Used up"); try await i.see("Ask for a new one"); try await i.never("Hello from"); try await i.picture("87b-used-up"); try await i.tap("My friends"); try await i.see("Add a friend")
        try await i.open("start", "-friends", "away", "-link", "sams"); try await i.see("No signal"); try await i.see("It works for a week"); try await i.picture("87c-no-telling"); try await i.tap("Try again"); try await i.see("It works for a week"); try await i.tap("Sweet Walk"); try await i.see("Get me moving")
        try await i.open("start", "-link", "own"); try await i.see("Your own link"); try await i.never("Hello from"); try await i.picture("87d-your-own"); try await i.tap("My friends"); try await i.see("Say sweet!")
    }

    /// Somebody has said yes to their link, and has said sweet to a walk of theirs. Whoever had that link could do it, so it says who did, and it can be undone right there, after a question.
    @MainActor func theySaidYes(_ i: some Hands) async throws {
        try await i.open("start", "-friends", "joined"); try await i.tap("Friends"); try await i.see("Maya said yes to your link"); try await i.miss("Say sweet!"); try await i.see("They said sweet to yours"); try await i.picture("87e-said-yes")
        try await i.open("start", "-friends", "joined", "-page", "receipt"); try await i.see("Nobody but your friends was told who you are")
        try await i.open("start", "-friends", "joined", "-page", "friends"); try await i.tap("Remove Maya"); try await i.see("Remove Maya?"); try await i.see("Maya isn't told"); try await i.picture("87f-remove-maya"); try await i.tap("Stay friends"); try await i.see("Maya said yes to your link")
        try await i.tap("Remove Maya"); try await i.tap("Remove"); try await i.miss("Remove"); try await i.see("Say sweet!"); try await i.never("They said sweet to yours"); try await i.never("Maya")
    }

    /// Removing and blocking, each behind a question that says what it does. Unblocking makes nobody a friend again.
    @MainActor func lettingGo(_ i: some Hands) async throws {
        try await i.open("start"); try await i.tap("Settings"); try await i.see("What we suggest"); try await i.show("My data"); try await i.miss("My friends"); try await i.miss("Back"); try await i.tap("Profile"); try await i.see("Goals"); try await i.miss("My friends")
        // What they see of you is under their names, once you've said what they call you. Until then there's nothing to see.
        try await i.open("start", "-friends", "joined"); try await i.tap("Friends"); try await i.tap(beginning: "My friends"); try await i.see("Priya"); try await i.show("What they see of you"); try await i.see("Change my name or picture")
        try await i.open("start"); try await i.tap("Friends"); try await i.tap(beginning: "My friends"); try await i.see("Priya"); try await i.show("Share my friend link"); try await i.never("What they see of you"); try await i.picture("88-my-friends")
        try await i.tap(beginning: "Maya, "); try await i.see("Find a walk with Maya"); try await i.picture("89-a-friend"); try await i.tap("Remove Maya"); try await i.see("Maya isn't told"); try await i.picture("90-sure"); try await i.tap("Stay friends"); try await i.see("Remove Maya")
        try await i.tap("Block Maya"); try await i.see("can't add you again"); try await i.tap("Block"); try await i.see("Unblock Maya"); try await i.see("Priya"); try await i.miss("Maya"); try await i.picture("91-blocked")
        try await i.tap("Unblock Maya"); try await i.miss("Unblock"); try await i.never("Maya")
        try await i.tap(beginning: "Priya, "); try await i.tap("Remove Priya"); try await i.see("Remove Priya?"); try await i.tap("Remove Priya"); try await i.see("Jo"); try await i.miss("Priya"); try await i.never("Unblock")
        try await i.tap("Back"); try await i.see("Say sweet!"); try await i.never("Maya"); try await i.never("Priya")
    }

    /// Every board with a button that takes something away for good. The first tap only asks, a no leaves all of it as it was, and the button is there again.
    @MainActor func nothingAtOnce(_ i: some Hands) async throws {
        for (page, button, asks, no, stays) in [("friends", "Remove Maya", "Remove Maya?", "Stay friends", "Maya said yes to your link"), ("friend", "Remove Maya", "Remove Maya?", "Stay friends", "Find a walk with Maya"), ("friend", "Block Maya", "Block Maya?", "Stay friends", "Find a walk with Maya"),
                                                  ("place", "Forget this place", "This takes it off your map", "Keep it", "Forget this place"), ("privacy", "Erase everything it learned", "Erase it all", "Keep it", "Erase everything it learned")] {
            try await i.open("start", "-friends", page == "friends" ? "joined" : "all", "-page", page); try await i.tap(button); try await i.see(asks); try await i.tap(no); try await i.see(stays); try await i.tap(button); try await i.see(asks)
        }
        try await i.open("start", "-account", "in", "-page", "account"); try await i.tap("Delete my account"); try await i.see("Gone for good"); try await i.tap("Keep it"); try await i.see("Signed in with Apple since")
        // Somebody who only wants to be friends with nobody new is asked as well before a name is blocked.
        try await i.open("start", "-friends", "invited", "-page", "friends"); try await i.tap("Block or report"); try await i.see("Block Sam?"); try await i.tap("Not now"); try await i.see("Yes, be friends")
        // What a plan had for company or on the counter is asked about too. One with neither can be had back on the board that says it's off.
        try await i.open("going"); try await i.tap("Change of plan"); try await i.see("Change of plan?"); try await atMost(3, i); try await i.picture("24d-change-of-plan"); try await i.tap("Keep it"); try await i.see("See you out there"); try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.tap("I'll go after all"); try await i.see("See you out there")
    }

    /// A friend would like to go with them. That comes before anything else, and leads to a walk with that friend.
    @MainActor func askedAlong(_ i: some Hands) async throws {
        try await i.open("start", "-friends", "asked"); try await i.tap("Decide later"); try await i.tap("Friends"); try await i.see("Priya asked you along"); try await i.see("With friends"); try await i.miss("Say sweet!"); try await i.see("Say sweet to Maya", filled: false); try await i.picture("92-asked-along")
        try await i.tap("Find a walk with Priya"); try await i.see("I'm in the mood for"); try await i.see("Priya"); try await i.see("Someone", filled: true)
        // Until it's settled whether their phone may say so, that's the first thing here, and one tap has iOS ask. After a no it says where the question will be.
        try await i.open("start", "-friends", "all", "-calendar", "unasked"); try await i.tap("Friends"); try await i.see("When a friend asks you along, your "); try await i.picture("242-may-it-say-so"); try await i.tap("Tell me"); try await i.miss("Tell me"); try await i.never("When a friend asks you along")
        try await i.open("start", "-friends", "all", "-calendar", "refuses"); try await i.tap("Friends"); try await i.tap("Tell me"); try await i.show("You'll see what a friend asks when you open the app"); try await i.see("Open Settings")
    }

    /// A plan with a friend. The yes says that it asks her, and the one that doesn't says that too. After that the plan says how far it has got, and whatever changes about it is only told by a button with her name on it.
    @MainActor func withAFriend(_ i: some Hands) async throws {
        func offer(_ more: String...) async throws { if more.isEmpty { try await i.open("offer", "-want", "dumplings", "-with", "Maya", "-friends", "eager") } else { try await i.open("offer", "-want", "dumplings", "-along", "-friends", more[0]) } }
        try await offer(); try await i.see("I'm in, Maya knows"); try await atMost(4, i); try await i.picture("230-ask-maya")
        try await i.tap("I'm in, ask Maya"); try await i.see("See you out there"); try await i.see("Maya's in."); try await i.miss("Ask Maya along"); try await atMost(4, i); try await i.picture("231-mayas-in")
        // She counts on it by now, so dropping it is asked about first, and the button says that she hears.
        try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.see("Maya is coming"); try await i.see("We'll let Maya know it's off."); try await atMost(2, i); try await i.picture("232-she-counts-on-it"); try await i.tap("Back"); try await i.see("Change of plan?"); try await i.tap("Keep it"); try await i.see("Maya's in.")
        try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.tap("Cancel and tell Maya"); try await i.see("Plans change."); try await i.see("Maya knows it's off."); try await i.picture("233-she-knows")
        // Without asking her nobody is told, and she can still be asked. Ordering ahead has the front, so that's on the other side.
        try await offer(); try await i.tap("I'm in, Maya knows"); try await i.see("See you out there"); try await i.never("Maya's in"); try await i.tap("What's there?"); try await i.tap("Ask Maya along"); try await i.tap("Back to the plan"); try await i.see("Maya's in.")
        // With nobody in it there's one way to bring somebody. Picking her tells her nothing yet.
        try await offer("eager"); try await atMost(4, i); try await i.tap("Invite a friend"); try await i.see("Who's coming?"); try await i.see("Nobody hears anything until you say you're in."); try await i.see("They don't need the app."); try await i.picture("234-whos-coming"); try await i.tap("Maya"); try await i.see("I'm in, ask Maya")
        // She can't, and somebody else can still be asked. There the tap is what asks, and the plan comes back with its front up, where the answer is.
        try await i.open("together", "-friends", "busy"); try await i.see("Maya can't."); try await atMost(4, i); try await i.tap("What's there?"); try await i.tap("Invite a friend"); try await i.see("They hear what for, where and when to meet."); try await once("Ask Priya", i); try await i.tap("Ask Priya"); try await i.see("Priya can't.")
        // The plan moves, and she'd be there at the old time.
        try await i.open("together", "-want", "dumplings", "-calendar", "yes", "-busy", "12.5"); try await i.see("Something came up"); try await i.tap(beginning: "Another time, "); try await i.see("Tell Maya?"); try await i.see("Maya still thinks it's at 12:44."); try await atMost(2, i); try await i.picture("235-tell-maya")
        try await i.tap("I'll do it myself"); try await i.see("See you out there"); try await i.tap(beginning: "Tell Maya it's"); try await i.see("Asked Maya."); try await i.miss("Tell Maya")
    }

    /// Two at once: off, on, both ticked, one yes that asks them, and called off for both.
    @MainActor func withTwoFriends(_ i: some Hands) async throws {
        // They're ticked before there's anything to go to. Off there's no list, and on it's closed. The list stays under the switch, and a pick asks nobody.
        try await i.open("start", "-friends", "eager"); try await i.miss("Which friends"); try await i.flip("With a friend"); try await i.see("Anyone"); try await i.miss("Priya")
        func top() async throws -> CGFloat { guard let it = try await i.places().first(where: { $0.name == "With a friend" }) else { throw Missed("There's no switch") }; return it.at.minY }
        let closed = try await top(); try await i.tap("Which friends"); try await i.see("Priya", filled: false); let open = try await top(); if abs(open - closed) > 1 { throw Missed("The switch moved by \(open - closed) when the list opened") }
        try await i.tap("Priya"); try await i.tap("Sam"); try await i.see("Priya", filled: true); try await i.see("Sam", filled: true); try await i.see("Priya and Sam"); try await i.tap("Jo"); try await i.see("Priya and 2 more"); try await i.tap("Jo"); try await i.see("Jo", filled: false); try await i.picture("309-which-friends")
        try await i.tap("Which friends"); try await i.miss("Sam"); try await i.see("Priya and Sam"); try await i.picture("310-two-friends"); try await i.goLooking(); try await forTomorrow(i)
        try await i.see("I'm in, they know"); try await i.picture("311-ask-both"); try await i.tap("I'm in, ask Priya and Sam"); try await i.see("See you out there"); try await i.see("Priya and Sam are in."); try await atMost(4, i); try await i.picture("312-both-are-in")
        try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.see("Priya and Sam are coming"); try await atMost(2, i); try await i.picture("313-both-count-on-it"); try await i.tap("Cancel and tell Priya and Sam"); try await i.see("Priya and Sam know it's off.")
    }

    /// A friend has asked, and that takes the board by itself. It says what, where and when, and what it takes to be there, before anybody says anything.
    @MainActor func theyAskYou(_ i: some Hands) async throws {
        try await i.open("start", "-friends", "asked"); try await i.see("Maya asks you along: Dumplings at Lucky Fold, tomorrow"); try await i.see("It's 14 minutes on foot for you."); try await atMost(3, i); try await i.picture("236-come-along")
        // It can wait, and then it's a line on the start.
        try await i.tap("Decide later"); try await i.see("Get me moving"); try await i.picture("237-it-can-wait"); try await i.tap(beginning: "Maya asks you along"); try await i.see("It's 14 minutes on foot for you."); try await i.tap("Can't"); try await i.see("Get me moving"); try await i.miss("Maya asks you along")
        // A yes makes it a plan of their own, with their own time to leave.
        try await i.open("start", "-friends", "asked"); try await i.tap("I'm in"); try await i.see("Leave tomorrow"); try await i.see("Maya knows you're in."); try await atMost(4, i); try await i.picture("238-youre-in")
        try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.see("Maya hears that you can't."); try await i.tap("Drop it, tell Maya"); try await i.see("Maya knows you can't.")
        // Too far to walk is said with how far, and they can be in all the same.
        try await i.open("start", "-friends", "asked", "-far"); try await i.see("too far to walk"); try await i.picture("240-too-far"); try await i.tap("I'm in"); try await i.tap(beginning: "You're in with Maya"); try await i.see("See you there"); try await i.see("Maya knows you're in."); try await atMost(2, i); try await i.picture("241-see-you-there"); try await i.tap("I can't after all"); try await i.see("Get me moving"); try await i.miss("You're in with Maya")
    }

    /// Nobody answers, and then the connection goes halfway. Nothing says it's done that isn't, and walks go on without any of it.
    @MainActor func friendsAway(_ i: some Hands) async throws {
        try await i.open("start", "-friends", "away"); try await i.tap("Friends"); try await i.see("No signal"); try await i.see("Walks work without them"); try await i.picture("93-no-signal"); try await i.tap("Try again"); try await i.see("No signal"); try await i.tap("Sweet Walk"); try await i.see("Get me moving")
        try await i.open("start", "-friends", "drops"); try await i.tap("Friends"); try await i.tap("Say sweet!"); try await i.see("That didn't get through"); try await i.never("You said sweet"); try await i.picture("94-didnt-get-through")
        // What went wrong there isn't told again on a friend's own page. What goes wrong here is.
        try await i.tap(beginning: "My friends"); try await i.miss("This week"); try await i.tap(beginning: "Maya"); try await i.see("Remove Maya"); try await i.see("Find a walk with Maya"); try await i.never("That didn't get through"); try await i.tap("Remove Maya"); try await i.see("Remove Maya?"); try await i.tap("Remove Maya"); try await i.see("That didn't get through"); try await i.tap("Stay friends"); try await i.see("Find a walk with Maya")
        try await i.tap("Back"); try await i.tap("Share my friend link"); try await i.write("Jo"); try await i.tap("That's me"); try await i.see("That didn't get through"); try await i.never("Share my friend link")
    }

    /// A finished walk, the way friends would have it. It goes with a tap once their name is on it, and only then does it say they can see it.
    @MainActor func tellingFriends(_ i: some Hands) async throws {
        try await i.open("paid", "-page", "share"); try await i.see("On the poster"); try await i.tap("My friends"); try await i.see("This is all they see"); try await i.see("Out for good food"); for word in ["18", "lemons", "Corner Market"] { try await i.never(word) }
        try await i.tap("Show my friends"); try await i.see("What do your friends call you?"); try await i.write("Jo"); try await i.tap("That's me"); try await i.see("Jo"); try await i.see("This is all they see"); try await i.never("can see it now"); try await i.picture("95-what-friends-see")
        try await i.tap("Show my friends"); try await i.see("Your friends can see it now"); try await i.miss("Show my friends"); try await i.picture("96-friends-can-see-it"); try await i.tap("Back"); try await i.see("On the poster"); try await i.tap("My friends"); try await i.see("Your friends can see it now")
        // Without a friend there's nobody to show it to. When nobody answers, it isn't shown.
        try await i.open("paid", "-page", "share", "-friends", "nobody"); try await i.see("On the poster"); try await Task.sleep(for: .seconds(0.6)); try await i.miss("My friends")
    }

    /// Apple's sheet, from whichever board. "Continue" is the yes on it.
    @MainActor private func signIn(_ i: some Hands) async throws { try await i.tap("Continue with Apple"); try await i.see("A number for this app"); try await i.tap("Continue") }

    /// With Apple, from the very first board. After that the large name comes up, and nobody is asked again. What goes wrong is said there, and a copy that can't sign anybody in doesn't bring it up.
    @MainActor func signInFirst(_ i: some Hands) async throws {
        try await i.open("first", "-account", "out", "-friends", "nobody"); try await i.see("Sweet Walk"); try await i.see("Sign in or make an account"); try await i.tap("Continue with Apple"); try await i.see("A number for this app, and your name"); try await i.tap("Cancel"); try await i.see("You closed the page, so nothing has changed."); try await i.picture("265-closed-it")
        try await signIn(i); try await i.see("Get started"); try await i.never("Continue with Apple"); try await i.miss("Back"); try await atMost(1, i); try await i.tap("Get started"); try await i.see("Say what you'd like"); try await i.tap("Back"); try await i.see("Get started")
        try await i.open("first", "-account", "nohelper"); try await i.tap("Continue with Apple"); try await i.see("Sign-in not successful"); try await i.see("Your helper didn't answer, so you're not signed in yet."); try await i.see("Try again"); try await i.picture("266-no-helper"); try await i.tap("Use as a guest"); try await i.see("What you'd miss")
        try await i.open("first", "-account", "old"); try await i.tap("Continue with Apple"); try await i.see("Your helper can't do this yet."); try await i.miss("Try again"); try await i.tap("Use as a guest"); try await i.see("What you'd miss")
        try await i.open("first"); try await i.see("Get started"); try await i.never("Continue with"); try await i.never("account"); try await atMost(1, i)
    }
    /// The first screens as a guest, from beginning to end. Closing the app in the middle comes back to the same board, Back leads all the way to the first, and nobody asks them about the large model.
    @MainActor func setupAsAGuest(_ i: some Hands) async throws {
        let keep = UUID().uuidString
        func close() async throws { try await i.open("first", "-account", "out", "-friends", "nobody", "-keep", keep) }
        try await close(); try await i.see("Sign in or make an account"); try await i.tap("Use as a guest"); try await i.see("What you'd miss"); try await close(); try await i.see("What you'd miss"); try await i.tap("Continue as a guest"); try await i.see("Say what you'd like"); try await close(); try await i.see("Say what you'd like")
        try await i.tap("Back"); try await i.see("What you'd miss"); try await i.tap("Back"); try await i.see("Sign in or make an account"); for name in ["Use as a guest", "Continue as a guest", "Skip intro", "Good food", "That gets me out", "No goals for me", "Ordering in"] { try await i.tap(name) }
        try await i.see("Good food instead of ordering in"); try await close(); try await i.see("Good food instead of ordering in"); try await i.tap("Sounds good"); try await i.see("My kind of walk"); try await close(); try await i.see("My kind of walk"); try await i.tap("Looks good")
        try await i.see("You're ready"); try await i.never("DeepSeek"); try await i.picture("267-ready-as-a-guest"); try await close(); try await i.see("You're ready"); try await i.tap("Back"); try await i.see("My kind of walk"); try await i.tap("Looks good"); try await i.tap("Start my first walk")
        try await i.see("Get me moving"); try await i.never("DeepSeek"); try await i.never("Sign in for walks"); try await i.goLooking(); try await forTomorrow(i); try await i.see("minutes on foot")
    }
    /// The same for whoever signs in on the first board. The question about the large model comes near the end, and both answers lead on.
    @MainActor func setupSignedIn(_ i: some Hands) async throws {
        try await i.open("first", "-account", "out", "-friends", "nobody"); try await signIn(i); for name in ["Get started", "Skip intro", "Good food", "That gets me out", "No goals for me", "Ordering in", "Sounds good", "Looks good"] { try await i.tap(name) }
        try await i.see("Better picks?"); try await i.see("Part 4 of 4"); try await i.see("We never add your name, address or location."); try await i.picture("268-better-picks"); try await i.tap("Back"); try await i.see("My kind of walk"); try await i.tap("Looks good"); try await i.tap("No, my \(i.device) can choose"); try await i.see("Want extras?"); try await i.tap("Looks good"); try await i.see("This \(i.device) picks your walks by itself.")
        try await i.tap("Back"); try await i.see("Want extras?"); try await i.tap("Back"); try await i.see("Better picks?"); try await i.tap("Yes, help me choose"); try await i.see("Want extras?"); try await i.tap("Looks good"); try await i.see("Your first walk is waiting."); try await i.tap("Start my first walk"); try await i.see("Get me moving"); try await i.never("DeepSeek"); try await i.goLooking(); try await forTomorrow(i); try await i.see("minutes on foot")
    }
    /// What the app is for somebody who hasn't signed in. The word about it comes up once by itself, and everything that takes an account says so where it would be.
    @MainActor func asAGuest(_ i: some Hands) async throws {
        let keep = UUID().uuidString
        try await i.open("start", "-account", "out", "-unasked", "-keep", keep); try await i.see("Sign in for walks picked for you, a helper that orders, and friends in the app."); try await i.never("As a guest"); try await i.never("DeepSeek"); try await i.picture("269-once-by-itself"); try await i.tap("Stay a guest"); try await i.never("Sign in for walks"); try await i.open("start", "-account", "out", "-keep", keep); try await i.see("Get me moving"); try await i.never("Sign in for walks")
        try await i.tap("Profile"); try await i.see("Guest"); try await i.miss("Edit name and picture"); try await i.miss("My account"); try await i.see("Goals"); try await i.picture("270-a-guests-profile")
        try await i.tap("Settings"); try await i.show("You're using this as a guest"); try await i.picture("271-a-guests-settings"); try await i.tap(beginning: "My data"); try await i.show("As a guest you choose from walks that fit what you say you like."); try await i.miss("Let DeepSeek pick"); try await i.show("As a guest, nothing goes by them."); try await i.picture("272-what-it-knows-of-a-guest")
        try await i.tap("Settings"); try await i.see("Sign in to set one"); try await i.tap(beginning: "Weekly budget"); try await i.show("Your helper can order ahead for you once you've signed in."); try await i.never("The most your helper may spend"); try await i.picture("273-the-helper-of-a-guest"); try await i.tap("Friends"); try await i.see("Find each other"); try await i.see("Sign in so a friend can find you"); try await i.see("Home"); try await i.miss("Back"); try await i.picture("274-friends-of-a-guest")
        // A shop's own site is there for everybody.
        try await i.open("going", "-want", "dumplings", "-account", "out", "-runner", "toast"); try await i.see("Order on Toast"); try await i.miss("Sign in")
    }
    /// Wherever it says that signing in would help, that's one tap, and whoever has done it is back where they were with everything still there.
    @MainActor func signsInRightThere(_ i: some Hands) async throws {
        // An order and a table: the walk is the same one, and now the helper can.
        try await i.open("going", "-want", "dumplings", "-account", "out"); try await i.see("Your helper can order ahead for you once you've signed in."); try await i.see("Leave at 12:30"); try await i.picture("275-an-order-takes-an-account"); try await i.tap("Sign in"); try await i.see("Sign in, and your helper can order ahead and hold a table for you."); try await i.picture("276-sign-in-for-the-helper")
        try await i.tap("Stay a guest"); try await i.see("Your helper can order ahead for you once you've signed in."); try await i.tap("Sign in"); try await signIn(i); try await i.see("See the order"); try await i.see("Leave at 12:30"); try await i.see("Lucky Fold")
        // Where a place has a page for it they can book there as a guest, and signing in only comes up where it hasn't.
        try await i.open("going", "-want", "dumplings", "-with", "Maya", "-account", "out"); try await i.see("You book it on their site"); try await i.see("Book a table on their site"); try await i.miss("Sign in")
        try await i.open("going", "-want", "dumplings", "-with", "Maya", "-account", "out", "-runner", "square-theirs"); try await i.see("Your helper can hold one once you've signed in."); try await i.tap("Sign in"); try await signIn(i); try await i.see("Hold a table")
        try await forBetterPlans(i)
        // The word on the start board, their profile, what it knows, the weekly budget, and their friends.
        try await i.open("start", "-account", "out", "-unasked"); try await i.write("A park"); try await i.tap("Close"); try await i.tap("Sign in"); try await signIn(i); try await i.see("A park"); try await i.see("Let DeepSeek pick"); try await i.never("Sign in for walks")
        try await i.open("start", "-account", "out", "-page", "you"); try await i.tap("Sign in"); try await i.see("Sign in for walks picked for you, a helper that orders, and friends in the app."); try await i.picture("279-sign-in-from-their-page"); try await signIn(i); try await i.see("Edit name and picture"); try await i.show("My account")
        try await i.open("start", "-account", "out", "-unasked", "-page", "privacy"); try await i.tap("Sign in"); try await signIn(i); try await i.show("Let DeepSeek pick"); guard try await !i.isOn("Let DeepSeek pick") else { throw Missed("Signing in is no yes to that") }
        try await i.open("start", "-account", "out", "-page", "budget"); try await i.tap("Sign in"); try await signIn(i); try await i.show("The most your helper may spend")
        try await i.open("start", "-account", "out"); try await i.tap("Friends"); try await signIn(i); try await i.see("Say sweet!")
    }
    /// A few plans, and the same ones are up again, with the question they'd opened. It's there for whoever stays a guest, too.
    @MainActor private func forBetterPlans(_ i: some Hands) async throws {
        try await aFew(i, "-account", "out"); let up = try await i.buttons().filter(Self.isDot); try await notThese(i); try await i.picture("277-want-better-plans"); try await i.tap("Want better plans?"); try await i.see("These are good walks close to you."); try await i.picture("278-better-plans"); try await i.tap("Stay a guest"); try await i.see("What would be better?"); try await i.tap("Want better plans?"); try await signIn(i)
        try await i.see("What would be better?"); try await i.miss("Want better plans?"); try await i.tap("Back"); try await i.see("What's there?"); guard try await i.buttons().filter(Self.isDot) == up else { throw Missed("Others are up than before") }
    }
    /// Whoever comes with a friend's link signs in first, and lands on that invitation. Somebody new has the first screens after it, and isn't asked to sign in there again.
    @MainActor func invitedAsAGuest(_ i: some Hands) async throws {
        try await i.open("start", "-account", "out", "-friends", "nobody", "-link", "sams"); try await i.see("Somebody has sent you an invitation. Sign in, and you'll see who."); try await i.never("Hello from"); try await i.picture("280-invited"); try await signIn(i); try await i.see("Hello from Sam"); try await i.picture("281-and-who-it-was")
        try await i.open("first", "-account", "out", "-friends", "nobody", "-link", "sams"); try await i.see("Somebody has sent you an invitation."); try await i.tap("Stay a guest"); try await i.see("Sign in or make an account")
        try await i.open("first", "-account", "out", "-friends", "nobody", "-link", "sams"); try await signIn(i); try await i.tap("Yes, be friends"); try await i.tap("That's me"); try await i.tap("On to my first walk"); try await i.see("Get started"); try await i.never("Continue with Apple")
    }
    /// Signing in, from the page about yourself. What we store is one tap away before anybody presses anything, and on the page about their account after that. The name Apple hands over is for friends, so that's where it turns up.
    @MainActor func signingIn(_ i: some Hands) async throws {
        try await i.open("start", "-account", "out", "-friends", "nobody"); try await i.never("My account"); try await i.tap("Profile"); try await i.tap("Sign in"); try await i.tap("What we store")
        let stored = ["On your \(i.device == "iPad" ? "iPad" : "iPhone"): your walks, places, photo and what the app learns about you.", "No name, no email address. Deleted when you sign out, or after 180 days without use.", "Orders: 8 days.", "Friends: your messages, sealed so we can't read them. 60 days."]
        for line in stored { try await i.see(line) }; try await i.see("Delete your account: Profile, My account."); try await i.tap("Back"); try await i.tap("Continue with Apple"); try await i.see("A number for this app, and your name"); try await i.tap("Continue")
        try await i.show("My account"); try await i.see("Signed in since"); try await i.tap(beginning: "My account"); try await i.see("Signed in with Apple since"); try await i.see("$9.50 of $15"); try await i.see("You're signed in on one device, this one."); try await i.never("Continue with Apple"); try await i.picture("231-signed-in"); for line in stored { try await i.show(line) }; try await i.never("Delete your account: Profile")
        // All of that is on the receipt, and so is what our server knows this device by now.
        try await i.tap("Settings"); try await i.show("Signed in since"); try await i.never("You're using this as a guest"); try await i.tap(beginning: "My data"); try await i.see("You stay signed in, and what your helper has spent this week still counts."); try await i.tap("See what went out"); try await i.see("Asked for a sign-in and your name, with a print of the key that signs your yeses"); try await i.see("Asked it to sign you in, with the number Apple has for you in this app"); try await i.see("You're signed in, so our server knows this \(i.device) by a number")
        // Nobody types what Apple has said already, and it can be changed all the same.
        try await i.tap("Back"); try await i.tap("Back"); try await i.tap("Friends"); try await i.tap("Share my friend link"); try await i.see("Hi, I'm Sam"); try await i.tap("That's me"); try await i.see("Share my friend link")
        try await i.open("start", "-account", "in"); try await i.tap("Profile"); try await i.tap(beginning: "My account"); try await i.show("Signing out is for this \(i.device) alone. Your streak, places and walks stay on it, and what it has spent this week still counts for it."); try await i.tap("Sign out"); try await i.see("Guest"); try await i.see("Goals"); try await i.miss("My account"); try await i.never("not signed in")
    }

    /// Whoever closes Apple's sheet has changed their mind, and nothing is different. Whoever has a name for their friends isn't asked for another.
    @MainActor func changedTheirMind(_ i: some Hands) async throws {
        try await i.open("start", "-account", "out", "-friends", "joined", "-page", "signin"); try await i.tap("Continue with Apple"); try await i.see("A number for this app"); try await i.never("and your name"); try await i.tap("Cancel")
        try await i.see("You closed the page, so nothing has changed."); try await i.never("not signed in"); try await i.tap("Stay a guest"); try await i.see("Get me moving")
        // A copy that can't sign anybody in says nothing about any of this, and nobody is a guest there.
        try await i.open("start", "-runner", "plain", "-page", "you"); try await i.see("My places"); try await i.see("Edit name and picture"); try await i.miss("My account"); try await i.miss("Sign in"); try await i.tap("Settings"); try await i.see("My helper"); try await i.miss("My account"); try await i.miss("Sign in"); try await i.open("start", "-runner", "plain", "-page", "budget"); try await i.see("The most your helper may spend"); try await i.miss("My account"); try await i.never("all your devices")
    }

    /// Where the weekly budget is set it says whose week that is. All of their devices count together, and what's set on this one is still for this one.
    @MainActor func oneWeekForAll(_ i: some Hands) async throws {
        try await i.open("start", "-account", "in"); try await i.tap("Settings"); try await i.tap(beginning: "Weekly budget"); try await i.show("This is for all your devices together."); try await i.picture("232-whose-week"); try await i.tap("My account"); try await i.see("Signed in with Apple since")
        try await i.open("start", "-account", "two", "-page", "account"); try await i.see("$13.50 of $15"); try await i.see("in the last seven days, on your 2 devices together."); try await i.picture("233-two-devices")
        try await i.open("start", "-account", "much", "-page", "account"); try await i.see("$34"); try await i.see("Here you've set $15, so it won't order anything on this \(i.device) for now."); try await i.never("$34 of"); try await i.picture("234-more-than-that")
        // Nobody answers, so nobody makes anything up.
        try await i.open("start", "-account", "silent", "-page", "account"); try await i.see("nobody can say right now what it has spent, or on how many devices you're signed in"); try await i.never("$"); try await i.picture("235-nobody-can-say"); try await i.tap("Ask again"); try await i.see("nobody can say right now")
    }

    /// They aren't signed in here any more, and nobody pressed anything. The board to sign in says why until they've read it, and then they're a guest like any other. Signing in again is one tap.
    @MainActor func signedOutHere(_ i: some Hands) async throws {
        for (how, why) in [("key", "has a new key, so you're signed out here."), ("stopped", "You've stopped it at Apple"), ("elsewhere", "Maybe you deleted your account on another device")] {
            try await i.open("start", "-account", how); try await i.tap("Profile"); try await i.see("You're signed out here"); try await i.tap("Sign in"); try await i.see(why); try await i.picture("236-signed-out-\(how)")
            try await i.tap("Stay a guest"); try await i.see("Guest"); try await i.never("You're signed out here")
        }
        try await i.open("start", "-account", "key", "-page", "account"); try await i.see("has a new key"); try await signIn(i); try await i.see("Signed in with Apple since"); try await i.never("has a new key")
    }

    /// Deleting it takes one more question, on a board of its own. Afterwards there's one thing left that only they can do, and the board says where.
    @MainActor func lettingItGo(_ i: some Hands) async throws {
        try await i.open("start", "-account", "two"); try await i.tap("Profile"); try await i.tap(beginning: "My account"); try await i.tap("Delete my account"); try await i.see("Gone for good"); try await i.see("Your sign-in, on all your devices"); try await i.see("Your streak, places and labels"); try await i.see("Your friends"); try await atMost(2, i); try await i.picture("237-delete-my-account")
        try await i.tap("Keep it"); try await i.see("on your 2 devices together"); try await i.tap("Delete my account"); try await i.see("Gone for good"); try await i.tap("Delete my account"); try await i.seeNew("Done"); try await i.see("Account deleted"); try await i.see("in Settings, tap your name, then Sign in with Apple, then Sweet Walk"); try await atMost(1, i); try await i.picture("238-its-deleted")
        try await i.tap("Done"); try await i.see("Guest"); try await i.see("My places"); try await i.never("Signed in since")
        // Where our server can end it at Apple too, Apple asks first. Whoever closes that has deleted nothing yet, and nobody needs Apple to be rid of it here.
        try await i.open("start", "-account", "ends", "-page", "account"); try await i.see("$9.50"); try await i.tap("Delete my account"); try await i.see("Apple asks first if it's you. That way it ends there too."); try await i.tap("Delete my account"); try await i.tap("Cancel"); try await i.see("nothing is deleted yet and you're still signed in here"); try await i.picture("238-apple-has-not-heard")
        try await i.tap("Delete my account"); try await i.tap("Continue"); try await i.see("Account deleted"); try await i.see("It's over at Apple too, so nothing is left to do."); try await i.never("One thing is left"); try await i.picture("238-over-at-apple-too")
        try await i.open("start", "-account", "ends", "-page", "account"); try await i.see("$9.50"); try await i.tap("Delete my account"); try await i.see("Gone for good"); try await i.tap("Delete my account"); try await i.tap("Cancel"); try await i.tap("Delete it without Apple"); try await i.see("Account deleted"); try await i.see("One thing is left, and only you can do it")
        // It isn't gone until our server says so, and the same goes for signing out.
        try await i.open("start", "-account", "silent", "-page", "account"); try await i.tap("Delete my account"); try await i.see("Gone for good"); try await i.tap("Delete my account"); try await i.see("Your helper didn't answer, so you're still signed in here."); try await i.never("Account deleted"); try await i.picture("239-not-deleted"); try await i.tap("Keep it"); try await i.see("Signed in with Apple since"); try await i.never("didn't answer")
        try await i.open("start", "-account", "away", "-page", "account"); try await i.tap("Sign out"); try await i.see("There's no signal, so you're still signed in here."); try await i.picture("239-still-signed-in"); try await i.see("Signed in with Apple since")
    }

    /// Whatever keeps somebody from signing in has one sentence, and one way on: once more, or back where that's no use.
    @MainActor func whyNotNow(_ i: some Hands) async throws {
        for (how, why) in [("offline", "There's no signal, so you're not signed in yet."), ("noapple", "Nothing came back from Apple, so you're not signed in yet."), ("nohelper", "Your helper didn't answer, so you're not signed in yet."), ("refused", "What Apple said doesn't fit this \(i.device), so you're not signed in yet."),
                           ("device", "couldn't keep its key for it, so you're not signed in yet."), ("full", "So many people signed in today that there's no room for more. Try again tomorrow."), ("old", "Your helper can't do this yet. Everything else works as it did.")] {
            try await i.open("start", "-account", how, "-page", "signin"); try await i.tap("Continue with Apple"); if ["refused", "device", "full"].contains(how) { try await i.tap("Continue") }
            try await i.see("Sign-in not successful"); try await i.see(why); try await i.picture("240-\(how)"); if ["full", "old"].contains(how) { try await i.miss("Try again"); try await atMost(1, i) } else { try await i.see("Try again"); try await atMost(2, i) }
            try await i.tap("Stay a guest")
            try await i.see("Get me moving")
        }
    }
}
