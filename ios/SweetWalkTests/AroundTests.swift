import SweetWalkCore
import SwiftUI
import Testing
import UIKit
@testable import SweetWalk

/// Getting around: the bar at the foot, the way back, and what lies behind them. The journeys go all of these ways on every size of device. What's here can be asked in a minute.
@Suite(.serialized) @MainActor struct AroundTests {
    /// Where there's least room, and where the text is largest. `measure` looks at the bar on every board, and here at boards that go on for longer than the screen.
    @Test(arguments: ["small", "large"]) func theBarAtTheFootCoversNothing(_ name: String) async throws {
        let hands = MacHands(try #require([Device.small, .large].first { $0.name == name })); defer { hands.close() }
        for (scene, page) in [("start", nil), ("offer", nil), ("going", nil), ("start", "you"), ("start", "calendar"), ("start", "limits"), ("start", "privacy"), ("start", "joys"), ("start", "when")] as [(String, String?)] {
            try await hands.open(scene, with: page.map { ["-page", $0] } ?? []); try await hands.see("Profile"); try await hands.picture("foot-\(page ?? scene)")
            // The last thing on it can be brought above the bar, however long it is.
            let last = try #require(hands.things.filter { !$0.isGroup && !["Home", "Friends", "Profile", "Settings"].contains($0.name) }.max { $0.frame.maxY < $1.frame.maxY }); try await hands.show(last.name)
            let bar = try #require(hands.things.first { $0.name == "Profile" }), at = try #require(hands.things.filter { $0.name == last.name }.max { $0.frame.maxY < $1.frame.maxY }); #expect(at.frame.maxY <= bar.frame.minY + 1 || at.frame.height > 400, "\(page ?? scene): \(last.name) ends at \(at.frame.maxY), and the bar begins at \(bar.frame.minY)")
        }
        #expect(hands.faults.isEmpty, "\(hands.faults.joined(separator: "\n"))")
    }
    /// Every page there is, and how somebody gets to it from today's board. Nothing here is a page that a new one could be left out of: without a line it doesn't compile.
    private enum Way { case taps([String], String), guest([String], String), comes(String) }
    private func way(to page: RootView.Page, _ device: String) -> Way {
        switch page {
        case .start: .comes("it's where they are"); case .startIn: .comes("a tap on a gap in their day"); case .when, .mood: .comes("a step on the way to a suggestion"); case .gets: .taps(["Settings", "My data", "What it gets"], "This is all it would get:")
        case .planned: .comes("the line about what's planned"); case .lastLook: .comes("on a plan that something can be ordered for"); case .call: .comes("the row on a plan, where the place can be phoned"); case .pickATime: .comes("when the weather is in the way of a plan"); case .hold, .bring, .along: .comes("on a plan, or when a friend asks"); case .newLabels, .share, .toHealth: .comes("after a walk")
        case .calendar: .taps(["Profile", "See "], "See them as a list"); case .walks: .taps(["Profile", "My walks"], "Where you've been"); case .friends: .taps(["Friends"], "Say sweet!"); case .you: .taps(["Profile"], "Goals"); case .editMe: .taps(["Profile", "Edit name and picture"], "Name and picture"); case .settings: .taps(["Settings"], "What we suggest")
        case .goals: .taps(["Profile", "Change goals"], "Pick a goal"); case .places: .taps(["Profile", "My places"], "times so far"); case .wishes: .taps(["Profile", "Want to go"], "Close enough today"); case .wish: .comes("one of the places on that list"); case .place: .taps(["Profile", "My places", "Heron Pond"], "What you went for"); case .labels: .taps(["Profile", "My labels"], "My labels"); case .label: .comes("one of those on My labels")
        case .account: .taps(["Profile", "My account"], "Signed in with Apple since"); case .deleteAccount: .taps(["Profile", "My account", "Delete my account"], "Gone for good")
        case .signIn(.you): .guest(["Profile", "Sign in"], "Sign in for walks picked for you"); case .signIn(.helper): .guest(["Settings", "My helper", "Sign in"], "Sign in, and your helper can order ahead"); case .signIn(.friends): .guest(["Friends"], "Sign in so a friend can find you"); case .signIn(.plans): .comes("one tap below three plans"); case .signIn(.first): .comes("the first screens"); case .stored: .guest(["Profile", "Sign in", "What we store"], "Orders: 8 days.")
        case .picks: .taps(["Settings", "Better picks"], "Yes, help me choose"); case .coach: .taps(["Settings", "Coach"], "Turn on coach"); case .coachKeeps: .comes("the line about the coach on My data, while it's on"); case .remindMe: .comes("after a yes to a walk"); case .walked: .taps(["Settings", "Apple Health"], "Turn on one, both or neither."); case .healthHelp: .comes("from the page with the switches, once one of them is on")
        case .rhythm: .taps(["Settings", "How often"], "On these days"); case .yesToAll: .comes("on the walks that are planned, when there's something to get ready"); case .plus: .comes("only in a copy that sells the plan")
        case .joys: .taps(["Settings", "What gets me out"], "Books & art"); case .insteadOf: .taps(["Settings", "Instead of"], "Pick as many as you like"); case .never: .taps(["Settings", "Never recommend me"], "We learn from what you skip"); case .limits: .taps(["Settings", "My kind of walk"], "What weather");
        case .helper: .taps(["Settings", "My helper"], "It never does this"); case .errands: .taps(["Settings", "My helper", "See what it did"], "Swytchcode checks every errand"); case .advance: .comes("the switch for ordering without asking each time, under the budget"); case .budget: .taps(["Settings", "Weekly budget"], "The most your helper may spend"); case .practice: .taps(["Settings", "Try your helper"], "The shop is made up.")
        case .privacy: .taps(["Settings", "My data"], "Rub out anything"); case .receipt: .taps(["Settings", "My data", "See what went out"], "was told who you are")
        case .people: .taps(["Friends", "My friends"], "Share my friend link"); case .friend: .taps(["Friends", "My friends", "Maya"], "Find a walk with Maya"); case .me: .taps(["Friends", "My friends", "Share my friend link"], "That's me"); case .addFriend: .comes("once they've said what to call them"); case .letGo: .comes("on a friend's page, before they're removed")
        }
    }
    /// On Profile is what's theirs, in Settings is what can be set, and nothing that was a tap away once is gone.
    @Test func everyPageIsAtMostThreeTapsAway() async throws {
        let hands = MacHands(.phone); defer { hands.close() }
        let all = Array(Staged.pages.values.reduce(into: Set<RootView.Page>()) { $0.insert($1) }) + [.start, .place(""), .newLabels, .share(UUID()), .settings]; #expect(all.count > 28, "only \(all.count)")
        for page in all {
            let (names, words, account): ([String], String, String) = switch way(to: page, hands.device) { case .taps(let names, let words): (names, words, "in"); case .guest(let names, let words): (names, words, "out"); case .comes: ([], "", "") }; if names.isEmpty { continue }
            // With two places on Want to go: a list with nothing on it has no heading to tell the page by.
            // Each says for itself that it's lost, so one of them doesn't hide the next.
            do { try await hands.open("start", "-runner", "plain", "-account", account, "-wishes", "-health", "unasked"); for name in names { _ = try await hands.tap(beginning: name) }; try await hands.see(words) } catch { Issue.record("\(page): \(error)") }
            #expect(hands.taps <= 3, "\(page) takes \(hands.taps)")
        }
        #expect(hands.unreachable.isEmpty, "\(hands.unreachable)")
    }
    /// A finger that goes down the page, one that turns round, and one that lets go near the edge all stay where they are.
    @Test func onlyAFingerThatComesAcrossGoesBack() {
        let rules = EdgeDrag.Rules(); var went = 0; rules.go = { went += 1 }
        for (x, y, speed) in [(60, 90, 0), (120, 160, 900), (20, 2, 2000), (60, 4, 100), (200, 10, -300), (-90, 0, -500)] as [(CGFloat, CGFloat, CGFloat)] { rules.pulled(CGPoint(x: x, y: y), speed: CGPoint(x: speed, y: 0)) }; #expect(went == 0)
        rules.pulled(CGPoint(x: 160, y: 20), speed: .zero); #expect(went == 1, "a long pull"); rules.pulled(CGPoint(x: 40, y: 8), speed: CGPoint(x: 700, y: 0)); #expect(went == 2, "a short quick one")
    }
}
