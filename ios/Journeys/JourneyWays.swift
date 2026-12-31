import Foundation

/// The ways to sign in besides Apple's, and that only the ones that work are there.
extension Journey {
    /// What stands on the board is what our server has, on whichever board that asks. An older one and one that doesn't answer have Apple alone, as it was before there was anything else.
    @MainActor func onlyWhatWorks(_ i: some Hands) async throws {
        let all = ["Apple", "Google", "Facebook", "email"]
        for page in [["start", "-page", "signin"], ["start", "-page", "betterplans"], ["start", "-page", "signinhelper"], ["start", "-page", "signinfriends"], ["first"]] {
            func board(_ how: String, _ ways: String..., shows: [String]) async throws {
                guard page[0] == "first" || how == "out" else { return }
                switch (page.count, ways.count) { case (1, 0): try await i.open("first", "-account", how); case (1, _): try await i.open("first", "-account", how, "-ways", ways[0]); case (_, 0): try await i.open("start", "-page", page[2], "-account", how); default: try await i.open("start", "-page", page[2], "-account", how, "-ways", ways[0]) }
                for name in shows { try await i.see("Continue with \(name)") }; let there = try await i.buttons().filter { $0.hasPrefix("Continue with ") }; guard there == shows.map({ "Continue with \($0)" }) else { throw Missed("On \(page) with \(how) \(ways) there's \(there)") }
            }
            try await board("out", shows: all); try await board("out", "apple,email", shows: ["Apple", "email"]); try await board("out", "apple", shows: ["Apple"]); for how in ["old", "nohelper", "offline"] { try await board(how, shows: ["Apple"]) }
        }
        try await i.picture("341-an-older-server"); try await i.open("first", "-account", "out", "-ways", "nobody"); try await i.see("Your helper can't do this yet."); try await i.never("Continue with"); try await i.tap("Use as a guest"); try await i.see("What you'd miss")
        // Without a way by email nobody hears about addresses.
        try await i.open("first", "-account", "out", "-ways", "apple"); try await i.tap("What we store"); try await i.see("Orders: 8 days."); try await i.never("An email address you sign in with"); try await i.open("first", "-account", "out"); try await i.see("Continue with email"); try await i.tap("What we store"); try await i.see("An email address you sign in with: not stored on our server.")
    }
    /// Google's page and Facebook's, in the sheet iOS has for that. Whoever closes it has changed their mind.
    @MainActor func theirPage(_ i: some Hands) async throws {
        for name in ["Google", "Facebook"] {
            try await i.open("start", "-account", "out", "-page", "signin"); try await i.tap("Continue with \(name)"); try await i.see("A number, and nothing else"); try await i.tap("Cancel"); try await i.see("You closed the page, so nothing has changed."); try await i.never("not signed in")
            try await i.tap("Continue with \(name)"); try await i.see("A number, and nothing else"); try await i.tap("Continue"); try await i.see("Get me moving"); try await i.tap("Profile"); try await i.tap(beginning: "My account"); try await i.see("Signed in with \(name) since"); if name == "Google" { try await i.picture("342-signed-in-with-google") }
            // The receipt has all of it: their page, the code, and who hears what comes of that.
            try await i.tap("Settings"); try await i.tap(beginning: "My data"); try await i.tap("See what went out"); try await i.show("It's asked for a number and nothing else."); try await i.show("Handed back the code from its page, for the number it has for you"); try await i.show("Asked it to sign you in, with the number \(name) has for you"); try await i.show("You're signed in, so our server knows this \(i.device) by a number made from the one \(name) has for you.")
            // Ending it there is up to them, and the last word says where that is. Apple's sheet has nothing to do with it.
            try await i.open("start", "-account", "out", "-page", "signin"); try await i.tap("Continue with \(name)"); try await i.tap("Continue"); try await i.see("Get me moving"); try await i.tap("Profile"); try await i.tap(beginning: "My account"); try await i.tap("Delete my account"); try await i.never("Apple asks first"); try await i.tap("Delete my account"); try await i.see("Account deleted"); try await i.see("One thing is left, and only you can do it: in \(name == "Google" ? "your Google Account" : "Facebook's settings")")
        }
        // Signed out, and then another way by mistake. The one they have is offered first.
        try await i.open("start", "-account", "out", "-page", "signin"); try await i.tap("Continue with Facebook"); try await i.tap("Continue"); try await i.see("Get me moving"); try await i.tap("Profile"); try await i.tap(beginning: "My account"); try await i.tap("Sign out"); try await i.tap("Sign in"); try await i.tap("Continue with Apple"); try await i.see("Are you sure?"); try await i.see("An account for you exists through Facebook."); try await i.tap("Continue with Facebook"); try await i.tap("Continue"); try await i.see("My account")
    }
    /// An address, a code, and in. Back is one step, and the address is still there then.
    @MainActor func byEmail(_ i: some Hands) async throws {
        let field = "Your email address", to = "sam@mail.example"
        try await i.open("first", "-account", "out", "-friends", "nobody"); try await i.tap("Continue with email"); try await i.see("By email"); try await i.see("A code of six digits comes to it."); try await i.see("We don't keep the address."); try await i.picture("343-your-address")
        try await i.write(to, in: field, above: "Send the code"); try await i.tap("Send the code"); try await i.see("Check your email"); try await i.see("A code is on its way to \(to). It's good for ten minutes, on this \(i.device)."); try await i.picture("344-the-code")
        try await i.tap("Back"); try await i.see("By email"); try await i.tap("Send the code"); try await i.see("Check your email"); try await i.tap("Use another address"); try await i.see("By email"); try await i.tap("Back"); try await i.see("Sign in or make an account"); try await i.tap("Continue with email"); try await i.tap("Send the code"); try await i.see("Check your email")
        try await i.write("135790", in: "The code", above: "Sign in"); try await i.picture("345-the-code-is-in"); try await i.tap("Sign in"); try await i.see("Get started"); try await i.never("Continue with")
        // From their page, and what it says about them after that. The address isn't on any of it.
        try await i.open("start", "-account", "out", "-page", "you"); try await i.tap("Sign in"); try await i.tap("Continue with email"); try await i.write(to, in: field); try await i.tap("Send the code"); try await i.see("Check your email"); try await i.write("135790", in: "The code"); try await i.tap("Sign in"); try await i.show("My account"); try await i.tap(beginning: "My account"); try await i.see("Signed in with email since"); try await i.never("mail.example"); try await i.show("An email address you sign in with: not stored on our server.")
        try await i.tap("Settings"); try await i.tap(beginning: "My data"); try await i.tap("See what went out"); try await i.show("Asked it to send a code to your email address"); try await i.show("Asked it to sign you in, with your email address and the code from there"); try await i.show("by a number made from your email address. The address itself isn't there."); try await i.show("Our server and Cloudflare got your email address, for the code."); try await i.never("mail.example"); try await i.picture("346-what-went-out-for-a-code")
    }
    /// Everything that can be wrong with an address or a code. It says so on the board where they typed it, and nothing they typed right is lost.
    @MainActor func emailTrouble(_ i: some Hands) async throws {
        let field = "Your email address"
        try await i.open("first", "-account", "out", "-friends", "nobody"); try await i.tap("Continue with email"); try await i.write("sam", in: field); try await i.tap("Send the code"); try await i.see("That isn't an email address."); try await i.picture("347-no-address"); try await i.write("@mail.example", in: field); try await i.never("That isn't an email address."); try await i.tap("Send the code"); try await i.see("A code is on its way to sam@mail.example.")
        for n in 1...5 { try await i.write("000000", in: "The code"); try await i.tap("Sign in"); try await i.see(n < 5 ? "That isn't the code. The newest email has it." : "No code is good any more. Send another one."); if n == 1 { try await i.picture("348-not-the-code") } }
        try await i.write("135790", in: "The code"); try await i.tap("Sign in"); try await i.see("Get started")
        for (how, said) in [("nomail", "The email couldn't go out."), ("often", "Enough codes have gone out for now. Try again later.")] { try await i.open("first", "-account", how, "-friends", "nobody"); try await i.tap("Continue with email"); try await i.write("sam@mail.example", in: field); try await i.tap("Send the code"); try await i.see(said); if how == "often" { try await i.picture("349-often-enough") }; try await i.see("By email"); try await i.tap("Back"); try await i.see("Sign in or make an account"); try await i.never(said) }
    }
}
