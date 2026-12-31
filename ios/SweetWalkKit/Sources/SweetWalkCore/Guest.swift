import Foundation

// Whoever hasn't signed in is a guest, and nobody asks a guest about the large model.
// The other rules are behind one switch, `guestRules`, and it's on in the app that people get. With it off a guest can do everything they could before there were guests.
// A guest's walks are found from what they say, and nothing is made of what they do. Signing in adds the picks made for somebody, the helper that orders, and friends in the app. What was there before stays (docs/accounts.md).

extension Stall {
    /// Nobody has signed in here, and in this copy they could. A copy that can't sign anybody in has no guests, and neither has a day of practice.
    public var isGuest: Bool { canSignIn == true && signedIn == nil }
    /// A guest who goes without what takes an account. Every rule for guests asks this, but for the one that they aren't asked about the large model.
    public var isHeldBack: Bool { isGuest && guestRules == true }
    /// Whether this copy may get to know somebody: learn from their walks, pick by that, and let the large model pick. Whatever depends on it asks here, and nothing else looks at who is signed in for that.
    public var mayGetToKnow: Bool { !isHeldBack }

    /// What walks are picked by. What was learned before somebody was a guest stays where it is, and nothing goes by it.
    var goesBy: Taste {
        guard isHeldBack else { return taste }
        var said = taste; said.forgetEverything(); return said
    }
    /// The one way to choose between walks. Which places they know is learned too, so with a guest that counts for nothing.
    func choose(from some: [Outing], habits: [Swap] = [], _ calendar: Calendar, using random: inout some RandomNumberGenerator) -> Outing? {
        Planner.choose(from: some, taste: goesBy, been: mayGetToKnow ? been : [], last: nil, habits: habits, calendar: calendar, using: &random)
    }

    /// The large model picks. It takes a yes of its own: signing in turns nothing on. A yes from before is kept while somebody is a guest, and counts again once they've signed in.
    public var letsItPick: Bool { mayGetToKnow && getsHelp == true }
    /// Walks may be planned for them without being asked for. That goes by what they like, so it's for whoever has signed in and said yes to better picks. Everybody else isn't offered it, and nothing says so.
    /// What's paid for can't hang on that yes, because Apple doesn't allow it (5.1.1(ii)). So where the plan is sold it's offered with an account alone, the phone picks by itself without the yes, and whoever has paid keeps it.
    public var mayHavePlanned: Bool { letsItPick || sells == true && (mayGetToKnow || plus != nil) }

    /// Whether the helper may take on an order or a table for the walk that's up. For a guest it only finishes what was under way already.
    var mayOrderAhead: Bool { !isHeldBack || run?.isWanted == true || run?.isLapsed == true }
    var mayHoldATable: Bool { !isHeldBack || run?.seat != nil }

    /// Somebody goes by what a tap has told them, or still has to hear that it's off. That goes on to its end, also when whoever told them is a guest by now.
    public func isCountedOn(_ now: Date) -> Bool {
        together.contains { one in
            switch one.word {
            case .asks(let along)?: along.meet > now && one.state != .cant
            case .off(let along)?: along.meet > now && one.state == .waiting
            case .says(let said)?: said.meet > now && (said.isIn ? one.state != .off : one.state == .waiting)
            case nil: false
            }
        }
    }
}

extension Stall {
    /// A word about signing in comes up once by itself: on the start board after the first finished walk. Whoever was past all that before there were guests reads it there the next time.
    public var mentionsSigningIn: Bool { isHeldBack && !isNew && passedSignIn != true && (!crate.isEmpty || getsHelp == true) }
    public mutating func passSignIn() { passedSignIn = true }
}

extension Words {
    /// What signing in adds, in one sentence. It's the same one wherever it comes up.
    public func signingInAdds(friends: Bool) -> String { friends ? say("Sign in for walks picked for you, a helper that orders, and friends in the app.") : say("Sign in for walks picked for you and a helper that orders.") }
    /// What somebody has without that.
    public var asGuest: String { say("As a guest you choose from walks that fit what you say you like.") }
    /// What's stored about whoever signs in, one line for each place it's in. `test/guest.test.mjs` holds these to what the privacy policy says.
    /// The one about the coach is only there while it's on.
    /// The one about the email address is only there where somebody can sign in with one. The last one is about the large model. Signing in doesn't turn that on, so it's only there for whoever has said yes to it.
    public func stored(friends: Bool, picks: Bool, mails: Bool = false, coach: Bool = false, wakes: Bool = false, permit: Bool = false) -> [String] {
        // Everywhere else it's called a phone. This is about one thing that has a name, so it has it.
        let device = isPad ? "iPad" : "iPhone"
        return [say("On your \(device): your walks, places, photo and what the app learns about you."),
         say("On our server: which devices are yours, as a scrambled number. No name, no email address. Deleted when you sign out, or after 180 days without use."),
         say("Orders: 8 days.")]
        + (permit ? [say("That your helper may order by itself, up to how much and until when: 30 days, or until you turn it off.")] : [])
        + (mails ? [say("An email address you sign in with: not stored on our server. Cloudflare delivers the email with the code, and its record of that goes after 31 days.")] : [])
        + (coach ? [say("Your coach: what kind of place, which day and how many minutes your walks were, on our server until you turn it off.")] : [])
        + (wakes ? [say("To wake the app for your coach: what Apple calls this \(device) and a half hour of the day, on our server until you turn it off. Deleted after 14 days without use.")] : [])
        + (friends ? [say("Friends: your messages, sealed so we can't read them. 60 days.")] : [])
        + (picks ? [say("DeepSeek, an AI at Adaption, gets what you pick, type and like. Never who or where you are. Turn it off in Settings.")] : [])
    }
}
