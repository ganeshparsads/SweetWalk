@testable import SweetWalkCore
import MapKit
import SwiftUI
import Testing
import UIKit
@testable import SweetWalk

/// What holds on every board there is, or on every board of one kind. They're all opened, one after the other: each scene in Staged.swift, the other side of each that has one, every page, and practice.
@Suite(.serialized) @MainActor struct BoardsTests {
    /// A map takes fifty megabytes. Somebody who looks at one card after another has the one map they're looking at, and a board that's put away takes its map and its day along. The tests put away hundreds.
    @Test func aMapIsLetGoWithItsBoard() async throws {
        final class Weak { weak var it: AnyObject?; init(_ it: AnyObject) { self.it = it } }
        let hands = MacHands(.phone); defer { hands.close() }; var maps: [Weak] = []
        /// The board makes one once it hangs still.
        func another() async throws { let until = ContinuousClock.now + .seconds(5); while !hands.allMaps.contains(where: { map in !maps.contains { $0.it === map } }), .now < until { try await Task.sleep(for: .milliseconds(20)) }; maps += hands.allMaps.filter { map in !maps.contains { $0.it === map } }.map(Weak.init) }
        /// What's left once only `most` should be. Letting go takes a moment.
        func left(of all: [Weak], but most: Int) async throws -> Int { let until = ContinuousClock.now + .seconds(5); while all.count(where: { $0.it != nil }) > most, .now < until { try await Task.sleep(for: .milliseconds(50)) }; return all.count { $0.it != nil } }
        try await Journey.cards.aFew(hands)
        for n in 0..<3 {
            try await hands.tap("What's there?"); try await hands.see("Show the way"); try await another()
            try await hands.tap("Back"); if n < 2 { try await hands.swipe(on: n == 0) }
        }
        #expect(maps.count > 2, "each time it was turned it had its own: \(maps.count)"); let now = try await left(of: maps, but: 1); #expect(now <= 1, "\(now) of \(maps.count) maps are still there")
        let days = [Weak(try #require(hands.model))]; try await hands.open("bare"); try await hands.rest()
        let old = try await left(of: maps, but: 0), day = try await left(of: days, but: 0); #expect(old == 0 && day == 0, "a board that was put away is still there: \(old) maps, \(day) days")
    }

    /// Three people who tried the app at night heard a map's inner data read out, and the buttons of a board that was turned away, the wrong way round.
    @Test func nothingUnderABoardCanBeReached() async throws {
        let hands = MacHands(.phone); defer { hands.close() }; var maps = 0
        #expect(LegibleTests.boards.count > 90, "the scan is looking in the right place")
        for board in LegibleTests.boards {
            try await hands.open(board[0], with: Array(board.dropFirst())); let name = board.joined(separator: " "); try await Task.sleep(for: .milliseconds(board.contains("-turned") || board.contains("-page") ? 1300 : 350))
            // For a moment a new map is up and iOS has no name for it yet.
            try await hands.rest()
            let window = try #require(hands.window), all = hands.reachable, front = hands.things
            func names(_ all: [MacHands.Thing]) -> [String] { all.map { "\($0.name) at \(Int($0.frame.midX)),\(Int($0.frame.midY))" }.sorted() }
            let under = names(all).filter { !names(front).contains($0) }; #expect(under.isEmpty, "\(name): still found under it are \(under.joined(separator: " | "))")
            for (part, isThere) in MacHands.top.map({ ($0, 0.0..<160) }) + MacHands.tabs.map({ ($0, window.bounds.height - 110..<window.bounds.height) }) { let n = all.count { $0.name == part && $0.traits.contains(.button) && isThere.contains($0.frame.midY) }; #expect(n < 2, "\(name): \u{201C}\(part)\u{201D} is there \(n) times") }
            // The same buttons as a touch test finds them. That list has what lies over a page that's covered, unless it's only a picture there.
            let offered = hands.offered; #expect(!offered.isEmpty, "\(name): a touch test finds nothing, and there's \(names(front).joined(separator: " | "))")
            for part in MacHands.top { let n = offered.count { $0.name == part && $0.traits.contains(.button) }; #expect(n < 2, "\(name): a touch test finds \(n) times \u{201C}\(part)\u{201D}") }
            #expect(offered.count { $0.traits.contains(.link) && $0.name == "Legal" } <= (front.contains { $0.name.hasPrefix("A map of") } ? 1 : 0), "\(name): Apple's link on a map that's covered, or twice on one that isn't")
            // A map hands out its pins, and what it knows about where it looks, from itself. So it's kept as a whole, or not at all.
            for map in hands.allMaps { maps += 1; #expect(map.accessibilityElementsHidden || sequence(first: map as UIView, next: \.superview).contains(where: \.accessibilityElementsHidden), "\(name): the map's own data can be read"); #expect(map.automationElements.map { !$0.isEmpty && $0.allSatisfy { ($0 as? NSObject)?.accessibilityLabel == nil } } == true, "\(name): the map offers what's on it to a touch test") }
            #expect(!all.contains { $0.name.contains("altitude") || $0.name.contains("Map pin") }, "\(name): \(names(all))")
            // And no finger gets through to what's covered. A map is hidden as well, and takes taps all the same.
            for map in hands.allMaps { #expect(map.isUserInteractionEnabled == front.contains { $0.name.hasPrefix("A map of") }, "\(name): a map takes taps where it's seen, and only there") }
            for y in stride(from: 10.0, to: window.bounds.height, by: 24) { for x in stride(from: 10.0, to: window.bounds.width, by: 38) {
                guard let hit = window.hitTest(CGPoint(x: x, y: y), with: nil) else { continue }; let chain = Array(sequence(first: hit, next: \.superview))
                if !chain.contains(where: { $0 is MKMapView }), chain.contains(where: \.accessibilityElementsHidden) { Issue.record("\(name): a finger at \(Int(x)),\(Int(y)) gets \(type(of: hit)), which is covered") }
            } }
        }
        #expect(maps > 8, "only \(maps) maps came up")
    }

    /// iOS asks about notifications once, ever, and right across the screen. So a board says first what there would be, and iOS hears only of a yes. It waits until the plan is still, and the plan is there again behind it.
    @Test(arguments: [Device.phone, .small], ["Remind me twice", "No reminders"]) func iOSIsAskedOnlyAfterAYesToWhatThereWouldBe(_ on: Device, _ answer: String) async throws {
        let hands = MacHands(on); defer { hands.close() }; try await hands.open("offer", "-calendar", "unasked")
        let phone = try #require(hands.model?.bell as? StandInPhone); func isUp() -> Bool { hands.things.contains { $0.name == "Want a reminder?" } }
        _ = try await hands.tap(beginning: "I'll go at"); try await hands.see("See you out there"); try await Task.sleep(for: .seconds(Moment.going.lasts + 0.6)); #expect(!isUp(), "the plan is still turning")
        try await hands.see("Want a reminder?"); try await hands.see("Pick one, both or neither."); #expect(phone.asked.isEmpty, "iOS has asked already")
        if answer == "No reminders" { for one in ["Ten minutes before you leave", "When you should be there"] { _ = try await hands.tap(beginning: hands.things.first { $0.name.hasSuffix(one) }?.name ?? one) } }
        try await hands.tap(answer); try await hands.see("See you out there"); try await Task.sleep(for: .seconds(1)); #expect(!isUp() && phone.asked == (answer == "No reminders" ? [] : ["notices"])); #expect((phone.rings[.nudge] != nil) == (answer != "No reminders"))
        // The other side and back doesn't bring it up again.
        try await hands.tap("What's there?"); try await hands.tap("Back to the plan"); try await Task.sleep(for: .seconds(Moment.still + 1)); #expect(!isUp() && phone.asked.count < 2)
    }

    /// Setup has iOS ask by itself: about the calendar on the way on from the board that says why, and about notifications on the way on from the one that says which there would be. The second one never comes before the first is answered, and nothing goes on underneath. Whatever they say, iOS doesn't ask again. Whoever passes the first board isn't asked there.
    @Test(arguments: ["unasked", "refuses", "only-calendar", "only-notices"]) func setupAsksOneThingAtATime(_ said: String) async throws {
        let hands = MacHands(.phone); defer { hands.close() }; try await hands.open("kind", "-calendar", said); let phone = try #require(hands.model?.bell as? StandInPhone)
        try await hands.see("My kind of walk"); try await Task.sleep(for: .milliseconds(500)); #expect(phone.asked.isEmpty)
        try await hands.tap("Looks good"); try await hands.see("You're ready"); try await Task.sleep(for: .milliseconds(500)); #expect(phone.asked == ["calendar"], "the board says it first")
        // As long as iOS waits for an answer, their first walk does too.
        phone.holdOne(); try await hands.tap("Start my first walk"); try await until { phone.isHolding }; try await Task.sleep(for: .milliseconds(400)); #expect(phone.asked == ["calendar", "notices"]); #expect(hands.model?.stall.phase != nil && !hands.things.contains { $0.name == "Get me moving" })
        phone.letGo(); try await hands.see("Get me moving"); try await hands.tap("Find a walk"); try await hands.see("When?"); try await hands.tap("Tomorrow"); try await hands.tap(beginning: Journey.tomorrow); try await hands.tap(beginning: "I'll go at"); try await hands.see("See you out there"); try await Task.sleep(for: .seconds(Moment.going.lasts + Moment.still + 1))
        // A yes says that something may ring. Which of the two is asked once, on a board of ours and with the plan behind it, and after a no there's nothing to pick.
        let may = ["unasked", "only-notices"].contains(said); if may { try await hands.see("Want a reminder?"); try await hands.tap("Remind me twice"); try await hands.see("See you out there"); try await Task.sleep(for: .seconds(1)) }   // the plan is there from the start, and the board over it takes a moment to go
        #expect(phone.asked == ["calendar", "notices"] && !hands.things.contains { $0.name == "Want a reminder?" }); #expect((phone.rings[.nudge] != nil) == may)
        try await hands.open("kind", "-calendar", said); let other = try #require(hands.model?.bell as? StandInPhone); try await hands.tap("Skip this"); try await hands.see("You're ready"); #expect(other.asked.isEmpty); try await hands.tap("Start my first walk"); try await hands.see("Get me moving"); #expect(other.asked == ["notices"])
    }
    private func until(_ isDone: () -> Bool) async throws { for _ in 0..<400 where !isDone() { try await Task.sleep(for: .milliseconds(10)) }; try #require(isDone()) }

    /// "When?" is one question with three answers, and nothing else is on it, whatever the app may see of their day (N1, N2). Right now is the larger button and comes first, the slider under whichever is open is as thick as a thumb, and nothing's left empty between them.
    /// All of it is in sight at once, and on a phone it's in the lower part, where a thumb is (N2b).
    @Test(arguments: [Device.phone, .small], [["-calendar", "yes", "-busy", "11-13,15-16.5"], ["-calendar", "unasked"], ["-calendar", "refused"]]) func whenHasThreeAnswersAndNothingElse(_ on: Device, _ calendar: [String]) async throws {
        let hands = MacHands(on); defer { hands.close() }
        for (page, others) in [("when", 0), ("whenfor", 0), ("change", 1)] {
            try await hands.open("start", with: ["-page", page] + calendar); try await hands.see("When?"); try await hands.tap("Tomorrow"); try await hands.see(Journey.tomorrow); try await hands.rest()
            if calendar.last == "unasked" { try await hands.picture("when-\(page)-\(on.name)") }
            let all = hands.things, now = try #require(all.first { $0.name.hasPrefix("Right now. ") }), later = try #require(all.first { $0.name == "Later today" }), then = try #require(all.first { $0.name.hasPrefix(Journey.tomorrow) }), slider = try #require(all.first { $0.name == Journey.slider }), names = try await hands.buttons(), context = "\(on.name), \(page), \(calendar)"
            #expect(names.count == 4 + others && names.contains(now.name) && names.contains(later.name) && names.contains(then.name) && names.contains(Journey.slider), "\(context): \(names)")
            #expect(now.frame.maxY < later.frame.minY && later.frame.maxY < then.frame.minY && then.frame.minY - later.frame.maxY < 20 && now.frame.height >= 60 && slider.frame.width > now.frame.width * 0.8, "\(context): \(now.frame), \(then.frame), \(slider.frame)")
            for one in [later, then, slider] { #expect(one.frame.height >= 44, "\(context): \(one.name) is only \(one.frame.height) high") }
            let window = try #require(hands.window), foot = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).minY + on.size.height - on.bar
            for one in [now, later, then, slider] { #expect(one.frame.maxY <= foot, "\(context): \(one.name) ends at \(one.frame.maxY) of \(foot)") }
            #expect(pages(window).allSatisfy { $0.contentSize.height <= $0.bounds.inset(by: $0.adjustedContentInset).height + 1 }, "\(context): some of it is a scroll away, \(pages(window).map { ($0.contentSize.height, $0.bounds.inset(by: $0.adjustedContentInset).height) })")
            if on.size.width < 500, page != "change" { #expect(now.frame.minY - (foot - on.size.height + on.bar) > on.size.height * 0.33, "\(context): out of reach for a thumb at \(now.frame.minY)") }
        }
    }
    private func pages(_ view: UIView) -> [UIScrollView] { [view as? UIScrollView].compactMap(\.self).filter { !MacHands.slides($0) } + view.subviews.flatMap(pages) }

    /// The place's name leads to their maps app on both sides of a card and of a plan, and says so. Everywhere else on the other side a tap turns it back, so the name keeps its own. Whoever is there already needs no map to it.
    @Test(arguments: [Device.phone, .small]) func theNameLeadsToTheirMapsOnBothSides(_ on: Device) async throws {
        let hands = MacHands(on); defer { hands.close() }
        func name() throws -> MacHands.Thing { try #require(hands.things.first { Journey.places.contains($0.name) }, "\(hands.things.map(\.name))") }
        for (scene, back) in [("offer", "Save it to Want to go"), ("going", "Back to the plan")] {
            try await hands.open(scene, "-maps", "google,waze"); let model = try #require(hands.model)
            for isOver in [false, true] {
                if isOver { try await hands.tap("What's there?"); try await hands.see(back); try await hands.rest() }
                let it = try name(); #expect(it.traits.contains(.button) && it.node.accessibilityHint == "Opens it in your maps app", "\(scene), \(isOver ? "the other side" : "in front")"); #expect(it.traits.contains(.header) == isOver)
                try await hands.tap(it.name); #expect(model.whichMaps?.place?.name == it.name && model.whichMaps?.start == nil, "\(scene): it leads nowhere"); model.keepMaps()
                if isOver { try await Task.sleep(for: .seconds(0.8)); try await hands.see(back) }
            }
            // The arrow takes its room from the letters, and nothing below them moves down for it.
            let last = try #require(hands.things.last { $0.traits.contains(.button) && $0.name == back }), foot = try #require(hands.window).bounds.height; #expect(last.frame.maxY < foot, "\(scene): \(last.frame)")
        }
        try await hands.open("paid", "-turned"); try await hands.see("Got it"); try await hands.picture("paid-back-\(on.name)"); let it = try name(); #expect(!it.traits.contains(.button) && it.traits.contains(.header), "they're there")
    }

    /// Whoever hears the other side waited on it for what's worth it there, and heard nothing when it came. It's read out now, once, in whole sentences. Their hours are there from the start, because nothing is suggested without them. Nobody is moved for it, and in front nothing is said.
    @Test func whatComesLateIsReadOutOnce() async throws {
        let hands = MacHands(.phone); defer { hands.close() }; let all = ["The first Meyer lemons are in. There's a mural round the corner."]
        func said(since before: Int) -> [String] { Aloud.said.dropFirst(before).sorted() }
        var before = Aloud.said.count; try await hands.open("lemons", "-late", "5"); try await hands.see("I'll go"); try await Task.sleep(for: .seconds(6)); #expect(said(since: before).isEmpty, "the front has nothing new on it")
        before = Aloud.said.count; try await hands.open("lemons", "-late", "5"); try await hands.tap("What's there?"); #expect(said(since: before).isEmpty)
        try await hands.see("Meyer lemons"); try await Task.sleep(for: .seconds(1)); #expect(said(since: before) == all)
        try await hands.tap("Back"); try await hands.tap("What's there?"); try await hands.see("Meyer lemons"); try await Task.sleep(for: .seconds(1)); #expect(said(since: before) == all, "once is enough")
    }

    /// Where words are set very large they have the whole width, and the place's name comes right under the big ones. The minutes were in between, over so much empty room that nobody saw whose they are.
    @Test(arguments: [["offer"], ["offer", "-want", "dumplings"], ["results"], ["nobody-knows"]]) func whoseMinutesTheyAreIsClear(_ board: [String]) async throws {
        let hands = MacHands(.large); defer { hands.close() }; try await hands.open(board[0], with: Array(board.dropFirst())); try await hands.see("home by"); _ = try await hands.places()
        let window = try #require(hands.window), model = try #require(hands.model), place = try #require(model.stall.current), top = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).minY
        func frame(_ beginning: String) throws -> CGRect { try #require(hands.things.first { $0.name.hasPrefix(beginning) }, "no \(beginning)").frame.offsetBy(dx: 0, dy: -top) }
        let name = try frame(place.spot.name), home = try frame(board == ["nobody-knows"] ? "Stay 20 minutes" : "Open until"), above = try #require(Drawn(window).painted(above: name.minY + 1), "nothing is painted above it")
        #expect(name.minY - above < 32, "\(name.minY - above) between the big words and the name"); #expect(home.minY - name.maxY > 100, "the ring is between the name and when they're home"); #expect(home.minY - name.maxY < 190, "and nothing else")
    }

    /// Just them, and no board brings up a friend. With a friend, each of those that can ask somebody along does. A plan has four things to tap in front and no more, so with a page to order on as well it's on the other side.
    @Test(arguments: [["offer", "-want", "dumplings"], ["offer", "-want", "dumplings", "-turned"], ["going", "-want", "pond"], ["going", "-want", "dumplings", "-turned"]]) func askingAlongIsForThoseWhoSaidWithAFriend(_ board: [String]) async throws {
        let hands = MacHands(.phone); defer { hands.close() }
        func asks(_ more: String...) async throws -> Bool {
            try await hands.open(board[0], with: Array(board.dropFirst()) + ["-friends", "eager"] + more); try await Task.sleep(for: .seconds(1.3))
            #expect(hands.things.count { $0.traits.contains(.button) } > 3, "\(board) came up"); return hands.things.contains { $0.traits.contains(.button) && $0.name == "Invite a friend" }
        }
        let alone = try await asks(), along = try await asks("-along"); #expect(!alone, "\(board): it's just them"); #expect(along, "\(board): it's with a friend")
    }

    /// Somebody plays tomorrow, and nobody says at what time. So there's no "I'll go" and no time to leave, and the button is the page that has it.
    @Test(arguments: [Device.phone, .small]) func withoutATimeThereIsNothingToSayYesTo(_ on: Device) async throws {
        let hands = MacHands(on); defer { hands.close() }; try await hands.open("show-day"); try await hands.see("See when it starts"); let model = try #require(hands.model)
        #expect(!hands.things.contains { $0.traits.contains(.button) && ["I'll go", "Let's go", "Look on Apple Maps"].contains($0.name) }, "\(hands.things.map(\.name))")
        try await hands.tap("See when it starts"); #expect(model.stall.plan == nil && model.stall.current?.spot.name == "The Cellar", "nothing is planned by that")
        // With a time it's a walk like any other.
        try await hands.open("show-next"); try await hands.see("What's there?"); #expect(hands.things.contains { $0.traits.contains(.button) && $0.name.hasPrefix("I'll go") } && !hands.things.contains { $0.name == "See when it starts" }, "\(hands.things.map(\.name))")
    }

    /// Nobody knows what the movie theater near them shows, or when. The card says so in one sentence, and one tap is their own website, in front, on the other side and on the plan. The yes stays, and nobody is told that anything is on.
    /// That button and that sentence are measured on each side, in both languages and in the largest words. With SHOTS and SHOTS_ALL set the pictures are kept.
    @Test(arguments: [Device.phone, .small, .large], Tongue.allCases) func aTheaterNobodyKnowsTheTimesOfLeadsToItsWebsite(_ on: Device, _ tongue: Tongue) async throws {
        let hands = MacHands(on); hands.tongue = tongue; defer { hands.close() }; func said(_ words: @autoclosure () -> String) -> String { Tongue.$pretend.withValue(tongue, operation: words) }
        let website = said(say("Their website")), unknown = said(say("We don't know what's playing or when.")), never = Tongue.$pretend.withValue(tongue) { [say("Look on Apple Maps"), say("Check what's on."), say("We couldn't find their hours."), say("Something's on!")] } + [tongue == .english ? "Open until" : "Abierto hasta"]
        try await hands.open("no-times"); try await hands.see(website); let model = try #require(hands.model)
        func leads(_ side: String) async throws {
            try await hands.picture("no-times-\(side)-\(tongue == .english ? "en" : "es")"); let all = hands.things.filter { $0.name == website }, it = try #require(all.first, "\(side): \(hands.things.map(\.name))"); #expect(all.count == 1 && it.traits.contains(.button) && it.node.accessibilityHint == said(say("Opens their page")), "\(side)")
            #expect(hands.things.contains { $0.name.contains(unknown) } && !hands.things.contains { thing in never.contains { thing.name.contains($0) } }, "\(side): \(hands.things.map(\.name))")
        }
        #expect(model.stall.current?.spot.name == "The Lantern"); try await leads("front")
        try await hands.tap(website); try await hands.see("https://thelantern.example"); try await hands.tap("Done"); #expect(model.stall.plan == nil && model.stall.current?.spot.name == "The Lantern", "nothing is planned by that")
        try await hands.tap(said(say("What's there?"))); try await hands.see(said(say("Save it to Want to go"))); try await hands.rest(); try await leads("back")
        await model.yes(); try await hands.see(said(say("Change of plan"))); try await hands.rest(); try await leads("plan"); let wrong = hands.faults.filter { $0.contains(website) || $0.contains(unknown) } + hands.unreachable; #expect(wrong.isEmpty, "\(wrong)")
    }

    /// Where nobody knows their hours, the plan says so, where there's a show it says who's playing, and where their menu doesn't have it, that. What the helper is up to isn't a second line beside any of them.
    @Test(arguments: [["nobody-knows", "We couldn't find their hours."], ["show-tonight", "Jo & the Slow Dogs"], ["without-it", "Their menu doesn't have dumplings"]]) func aPlanSaysOneThingMore(_ board: [String]) async throws {
        let hands = MacHands(.phone); defer { hands.close() }; try await hands.open(board[0]); for _ in 0..<40 where hands.model?.stall.current == nil { try await Task.sleep(for: .milliseconds(50)) }
        await hands.model?.yes(); let clock = ContinuousClock(), end = clock.now + .seconds(3); var wasOut = false, wasSaid = false
        while clock.now < end {
            let isOut = hands.model?.stall.run?.news?.state == .out, said = hands.things.map(\.name); wasOut = wasOut || isOut; wasSaid = wasSaid || said.contains { $0.hasPrefix(board[1]) }
            #expect(!said.contains { $0.hasPrefix("Your helper") }); try await Task.sleep(for: .milliseconds(50))
        }
        #expect(wasOut && wasSaid, "the helper was on its way: \(wasOut), and the plan said the other thing: \(wasSaid)")
    }

    /// One of three kinds of place was shut, so there are two plans, and a third card says that there are no others. Its other side says what else was looked into. No plan says anything about it, and once there's a plan it's gone.
    @Test(arguments: [Device.phone, .small, .large]) func whatDidntFitIsOnACardOfItsOwn(_ on: Device) async throws {
        let hands = MacHands(on); defer { hands.close() }; try await hands.open("two-fit"); try await hands.see("What's there?"); let model = try #require(hands.model), line = "A museum: shut at that time.", none = "No other matches right now"
        func says(_ words: String) -> [MacHands.Thing] { hands.things.filter { $0.name == words } }
        #expect(model.stall.others.count == 1); try await hands.tap("What's there?"); try await hands.see("Show the way"); #expect(says(line).isEmpty && says("What didn't fit").isEmpty, "that's about the place"); try await hands.tap("Back")
        let lead = model.stall.current?.id; try await hands.tap(none); try await hands.see("See why"); #expect(says("What's there?").isEmpty && model.stall.current?.id == lead, "it isn't a plan, so it never leads"); try await hands.tap("See why"); try await hands.see(line)
        #expect(says(line).count == 1 && says("What didn't fit").first?.traits.contains(.header) == true, "VoiceOver reads the heading and the whole line"); try await hands.tap("Turn it back"); try await hands.see("See why")
        // The one beside it was turned over when they went on, and lies face up again once they're back.
        let first = try #require(hands.things.first { $0.value == "1 of 3" }?.name); try await hands.tap(first); try await hands.tap("What's there?"); try await hands.see("Save it to Want to go"); try await hands.tap(none); try await hands.see("See why"); try await hands.tap(first); try await hands.see("What's there?"); try await hands.rest(); #expect(says("Save it to Want to go").isEmpty && says("What's there?").count == 1)
        await model.yes(); #expect(await hands.wait { !hands.things.contains { $0.name == none } })
    }

    /// The block with its one button and the field under it are in sight before anybody scrolls, on every phone, and both end above the bar at the foot.
    @Test(arguments: [["start"], ["start", "-nofriends"], ["bare"], ["start", "-page", "start"]], [Device.phone, .small, .large]) func theStartBoardEndsAboveTheBar(_ board: [String], _ on: Device) async throws {
        let hands = MacHands(on); defer { hands.close() }; try await hands.open(board[0], with: Array(board.dropFirst())); try await hands.see("Or tell me what you want"); try await Task.sleep(for: .seconds(1))
        let window = try #require(hands.window), corner = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).minY, end = hands.tabs ?? on.size.height, all = hands.things.filter { $0.traits.contains(.button) && $0.name.hasPrefix("Find ") }
        #expect(all.count == 1, "\(all.map(\.name))"); let go = try #require(all.first); #expect(!go.traits.contains(.notEnabled) && go.name == "Find a walk")
        // Very large words take more than a screen, and then the page scrolls.
        guard !on.text.isAccessibilitySize else { return }
        let field = try #require(hands.things.first { $0.name == "What you're in the mood for" }?.frame); #expect(go.frame.minY > corner && field.minY > go.frame.maxY && field.maxY - corner <= end + 1, "the button is at \(go.frame), the field at \(field), and the bar begins at \(end)")
    }

    /// A tap on something from their list is that very thing, whatever it's called, and nobody asks what kind of thing it is. Once they type on, it's their own words, and with nothing in the field that half is left out.
    @Test func aTapOnTheirListIsThatVeryThing() async throws {
        let hands = MacHands(.phone); defer { hands.close() }; try await hands.open("start"); let model = try #require(hands.model); #expect(model.add("something odd", .food) && model.add("a hammock", .place)); model.put("bouldering", as: .toDo)
        let all = model.stall.ideas(withFriend: true); #expect(all.count > 4 && all.contains { $0.words == "something odd" } && all.contains(where: \.isWhole) && all.contains { $0.kind == .person }, "\(all.map(\.words))")
        for idea in all {
            var draft = Draft(idea); #expect(model.want(draft) == idea && model.asks(30, draft) == .want(idea, within: 30) && model.asks(nil, draft) == .want(idea) && !draft.isUnclear && draft.says(Draft(idea)), "\(idea.words)")
            draft.words += " tomorrow"; #expect(!draft.says(Draft(idea))); draft.words = ""; #expect(!draft.says(Draft(idea)) && model.asks(30, draft) == .minutes(30) && model.asks(nil, draft) == .usual(model.stall.rules))
        }
    }

    /// What they type stands on the button, on When and back in the field in their words, also when the first place for it goes by another name on the list. That one is still what's looked for, and typed by its own name it's called that.
    @Test func whatTheyTypeStaysInTheirWords() async throws {
        let hands = MacHands(.phone); defer { hands.close() }; try await hands.open("bare"); let model = try #require(hands.model); #expect(model.stall.list.isEmpty)
        func typed(_ words: String) -> Draft { var draft = Draft(); draft.words = words; return draft }
        func says(_ what: Ask.What, _ name: String) { #expect(model.words.willLookFor(what, model.stall).hasPrefix("\(name), up to ") && what.words?.capitalizedFirst == name && what.want?.search == "live music venue", "\(model.words.willLookFor(what, model.stall))") }
        let what = model.asks(nil, typed("live music")); says(what, "Live music"); #expect(what.want?.words == "a small stage")
        let again = try #require(Draft(what)); #expect(again.words == "Live music" && again.typed == .toDo && !again.isUnclear && Draft(.minutes(20)) == nil); says(model.asks(nil, again), "Live music")
        // While that's the question, and when it's asked again after it.
        await model.look(for: what.at(.tomorrow)); #expect(model.stall.ask?.what.words == "live music"); says(model.asks(nil, typed("Live music")), "Live music")
        #expect(model.asks(nil, typed("a record shop")).words == "a record shop", "another of its places has a name of its own"); #expect(model.asks(40, typed("a hammock")).words == "a hammock")
    }

    /// The big words say the minutes too, so for VoiceOver they go on over the ring. What stands beside it is a button with the place's name, and a finger that feels its way there finds that, and on the ring the words.
    @Test(arguments: [["offer"], ["offer", "-want", "dumplings"], ["results"], ["going"]], [Device.phone, .large]) func aFingerThatListensFindsThePlace(_ board: [String], _ on: Device) async throws {
        let hands = MacHands(on); defer { hands.close() }; try await hands.open(board[0], with: Array(board.dropFirst())); try await hands.see("home by"); try await Task.sleep(for: .seconds(1.2)); let window = try #require(hands.window), corner = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).origin
        let place = try #require(hands.things.first { $0.traits.contains(.button) && Journey.places.contains($0.name) && $0.frame.minX - corner.x < on.size.width && $0.frame.maxX > corner.x }), at = place.frame.offsetBy(dx: -corner.x, dy: -corner.y)
        func heard(_ x: CGFloat, _ y: CGFloat) -> String { (window.accessibilityHitTest(CGPoint(x: x, y: y), event: nil) as? NSObject)?.accessibilityLabel ?? "nothing" }
        for x in [at.minX + 4, at.midX, at.maxX - 4] { #expect(heard(x, at.midY) == place.name) }
        // Over the name, and where words are very large under it on a suggestion and over it on a plan.
        let ring = !on.text.isAccessibilitySize ? heard(at.midX, at.minY - 60) : board == ["going"] ? heard(at.minX + 40, at.minY - 70) : heard(at.minX + 60, at.maxY + 70); #expect(ring.contains("minutes"), "on the ring it says \(ring)")
    }

    /// The only suggestion has its yes at the foot, where a thumb is, whatever else there is to tap: somebody to ask, a yes that asks nobody, or a look at Apple Maps.
    @Test(arguments: [["offer", "-want", "dumplings"], ["offer", "-want", "dumplings", "-along", "-friends", "eager"], ["offer", "-want", "dumplings", "-along", "-nofriends"], ["offer", "-want", "dumplings", "-with", "Maya", "-friends", "eager"]]) func theOnlyYesIsWhereAThumbIs(_ board: [String]) async throws {
        let hands = MacHands(.phone); defer { hands.close() }; try await hands.open(board[0], with: Array(board.dropFirst())); try await Task.sleep(for: .milliseconds(700))
        let window = try #require(hands.window), bar = try #require(hands.tabs, "the bar is up"), top = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).minY
        #expect(hands.model?.stall.others.isEmpty == true); let yes = try #require(hands.things.first { thing in thing.traits.contains(.button) && ["I'll go", "Let's go", "I'm in, ask "].contains { thing.name.hasPrefix($0) } }, "\(hands.things.map(\.name))")
        let above = bar - (yes.frame.maxY - top); #expect(above > 0 && above <= 110, "\(yes.name) ends \(above) above the bar")
    }

    /// The first 24 points from the left are for going back. So nothing that can be swiped reaches in there, wherever the cards are.
    @Test(arguments: [Device.phone, .small]) func aSwipeLeavesTheEdgeToBack(_ on: Device) async throws {
        let hands = MacHands(on); defer { hands.close() }; try await Journey.cards.aFew(hands); let window = try #require(hands.window)
        for n in 0..<2 { let row = try #require(rows(window).first), left = row.convert(row.bounds, to: window).minX; #expect(left >= 24, "card \(n) can be swiped from \(left)"); try await hands.swipe(on: true) }
    }

    /// Tomorrow is one swipe from today, wherever their day is, and nothing of today's is on it. The next swipe brings today back.
    @Test(arguments: ["calendar", "limits"]) func aSwipeTurnsTheDay(_ page: String) async throws {
        let hands = MacHands(.phone); defer { hands.close() }
        try await hands.open("start", with: ["-page", page, "-calendar", "yes", "-busy", "11-13,15-16.5"]); try await hands.show("Busy from")
        try await hands.swipe(on: true); try await hands.never("Busy from"); try await hands.see("Room for a walk"); try await hands.swipe(on: false); try await hands.see("Busy from")
    }

    /// Somebody moved the page with a finger that began a little to the side, and the minutes went from 5 to 90. Going across on purpose, it stays under the finger the whole way.
    @Test func aFingerOnItsWayUpMovesNoSlider() {
        func goes(_ way: [CGPoint]) -> [CGFloat] { var finger = Sideways.Way(); return way.flatMap { finger.goes($0, at: 200 + $0.x) ?? [] } }
        for side in [-1, 1] as [CGFloat] {
            for first in 10...15 as ClosedRange<Int> { #expect(goes([CGPoint(x: side * CGFloat(first), y: -2)] + (1...15).map { CGPoint(x: side * (CGFloat(first) + CGFloat($0)), y: -2 - CGFloat($0) * 11) }).isEmpty, "\(first) pt to the side, and then up") }
            let across = goes((1...12).map { CGPoint(x: side * CGFloat($0) * 10, y: CGFloat($0) * 3) }); #expect(across.first == 200 + side * 10 && across.last == 200 + side * 120)
        }
    }

    private func rows(_ view: UIView) -> [UIScrollView] { [view as? UIScrollView].compactMap(\.self).filter(MacHands.slides) + view.subviews.flatMap(rows) }
    /// Whatever is seen of the next card can be pulled, and so can the one before.
    /// And no card is any wider for that: each comes to rest where the words begin, and so do the dots under it.
    @Test(arguments: [Device.phone, .small]) func whatLooksInCanBePulled(_ on: Device) async throws {
        let hands = MacHands(on); defer { hands.close() }; try await Journey.cards.aFew(hands); let window = try #require(hands.window), wide = on.size.width, beside = 24.0 as CGFloat, corner = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).minX
        for n in 0..<2 {
            let row = try #require(rows(window).first), inset = row.adjustedContentInset, middle = row.convert(row.bounds.inset(by: inset), to: window), dots = hands.things.filter { $0.value.wholeMatch(of: /\d of \d/) != nil && $0.traits.contains(.button) }
            let missed = stride(from: 25, to: wide, by: 6).filter { !MacHands.gets(row, from: CGPoint(x: $0, y: on.size.height * 0.35), in: window) }; #expect(missed.isEmpty, "card \(n): nothing can be pulled from \(missed.map { Int($0) })")
            #expect(abs(middle.minX - beside) < 1 && abs(middle.width - (wide - beside * 2)) < 1, "card \(n) is at \(middle)"); #expect(abs(row.contentOffset.x + inset.left - CGFloat(n) * (middle.width + 10)) < 1, "card \(n) rests at \(row.contentOffset.x)")
            #expect(dots.count > 1 && abs(dots[0].frame.minX - corner - (beside - 16)) < 1, "card \(n): the dots begin at \(dots.map(\.frame.minX))"); #expect(abs(row.contentSize.width - CGFloat(dots.count) * (middle.width + 10) + 10) < 1, "\(row.contentSize.width) for \(dots.count) cards")
            try await hands.swipe(on: true)
        }
    }

    /// Whoever has got there can always say what they found, also where nobody knew of anything. And however much there is to say by then, the way on is in sight on the smallest phone too.
    @Test(arguments: [Device.phone, .small]) func whatTheyFoundIsAlwaysAsked(_ on: Device) async throws {
        let hands = MacHands(on); defer { hands.close() }; let own = "Something else you found"
        func shares(_ when: String) throws { let window = try #require(hands.window), foot = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).minY + on.size.height - on.bar, all = hands.things.filter { $0.name == "Share it" }; #expect(all.count == 1 && all[0].frame.maxY <= foot + 1, "\(when): it ends at \(all.map(\.frame.maxY)) of \(foot)") }
        for (want, isKnown) in [("bread", false), ("dumplings", true), ("lemons", true)] {
            try await hands.open("paid", "-want", want); try await hands.goOn(); try await hands.see("What did you find?"); try await Task.sleep(for: .milliseconds(700)); try shares(want)
            #expect(hands.things.contains { $0.name == own } != isKnown && hands.things.contains { $0.name == "Something else" && $0.traits.contains(.button) } == isKnown, "\(want): \(hands.things.map(\.name))")
            if isKnown { try await hands.tap("Something else") }; try await hands.write("a dog in a hat", in: own, above: "Add it"); try await hands.tap("Add it"); try await hands.see("A dog in a hat", filled: true)
            // The field fades, and until it has it can still be found.
            try await hands.rest(); #expect(hands.model?.stall.crate.last?.own == ["a dog in a hat"] && hands.model?.labels.last?.label == "A DOG IN A HAT" && !hands.things.contains { $0.name == own }); if on.size.height < 700 { try shares("\(want), with one more") }
            #expect(hands.model?.places.first?.own == ["a dog in a hat"]); try await hands.tap("A dog in a hat"); #expect(hands.model?.stall.crate.last?.own.isEmpty == true && hands.model?.places.first?.own.isEmpty == true)
        }
    }

    /// Everything that's said and asked after a walk, and the way on, is on one screen of the usual phone in both languages, with letters that have more than the least they need. Nothing moves from one question to the next.
    @Test(arguments: Tongue.allCases) func afterAWalkThereIsRoom(_ tongue: Tongue) async throws {
        let hands = MacHands(.phone), isEnglish = tongue == .english; hands.tongue = tongue; defer { hands.close() }; try await hands.open("paid", "-want", "lemons"); try await hands.see(isEnglish ? "How was it?" : "¿Qué tal?"); try await Task.sleep(for: .seconds(1)); _ = try await hands.places()
        try await hands.picture("after-a-walk-\(tongue)")
        let window = try #require(hands.window), top = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).minY, page = try #require(page(window)); var all = hands.things
        func at(_ name: String) throws -> CGRect { try #require(all.first { $0.name == name && $0.traits.contains(.button) }, "no \(name) among \(all.map(\.name))").frame.offsetBy(dx: 0, dy: -top) }
        #expect(page.contentSize.height + page.adjustedContentInset.top + page.adjustedContentInset.bottom <= page.bounds.height + 1, "it's \(page.contentSize.height) tall"); #expect(try at(isEnglish ? "Done" : "Listo").maxY <= Device.phone.size.height - Device.phone.bar)
        let letters = try #require(all.first { $0.traits.contains(.header) && !$0.traits.contains(.button) && $0.frame.height > 60 }, "no letters").frame.height; #expect(letters >= 116 + 18, "the letters are down to \(letters), and 116 is the least")
        // One question at a time, and the last has the goal it counts for.
        let next = isEnglish ? "Next question" : "Siguiente pregunta", done = try at(isEnglish ? "Done" : "Listo"); #expect(!all.contains { $0.name == (isEnglish ? "Yes, instead of ordering in" : "Sí, en vez de pedir a domicilio") })
        for _ in 0..<2 { try await hands.tap(next) }; try await hands.see(isEnglish ? "Did this replace ordering in?" : "¿Reemplazó pedir a domicilio?"); _ = try await hands.places(); all = hands.things; #expect(try at(isEnglish ? "Done" : "Listo") == done)
        #expect(all.contains { $0.name.hasPrefix(isEnglish ? "Order in less" : "Pedir menos a domicilio") }, "no goal among \(all.map(\.name))")
    }

    /// The page a finger in the middle would get. The other side is kept ready behind it, and has one too.
    private func page(_ window: UIWindow) -> UIScrollView? { sequence(first: window.hitTest(CGPoint(x: window.bounds.midX, y: window.bounds.midY), with: nil) ?? window, next: \.superview).lazy.compactMap { $0 as? UIScrollView }.first { $0.bounds.height > 300 } }

    /// In very large words the way on stays at the foot of every board of setup, the first and the last as well, and so does the way past signing in. The first ended with its sentence, and nothing said that there was a button under it. On the one that asks about help, the words that it's a yes to begin in sight above it.
    @Test(arguments: [Device.large, .smallLarge], Tongue.allCases) func theWayOnStaysAtTheFoot(_ on: Device, _ tongue: Tongue) async throws {
        let hands = MacHands(on), isEnglish = tongue == .english; hands.tongue = tongue; defer { hands.close() }
        for (board, name) in [(["door"], isEnglish ? "Use as a guest" : "Usar sin cuenta"), (["guest"], isEnglish ? "Continue as a guest" : "Seguir sin cuenta"), (["first"], isEnglish ? "Get started" : "Empezar"), (["ready"], isEnglish ? "Start my first walk" : "Empezar mi primer paseo"), (["ready", "-runner", "plain"], isEnglish ? "Yes, help me choose" : "Sí, ayúdame a elegir")] {
            try await hands.open(board[0], with: Array(board.dropFirst())); try await hands.see(name); _ = try await hands.places(); let what = "\(on.name), \(tongue), \(board.joined(separator: " "))"
            let window = try #require(hands.window), top = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).minY, page = try #require(page(window)), foot = on.size.height - page.adjustedContentInset.bottom, all = hands.things.filter { $0.name == name && $0.traits.contains(.button) }
            #expect(all.count == 1 && all[0].frame.minY - top >= foot - 1 && all[0].frame.maxY - top <= on.size.height - on.bar + 1, "\(what): it's at \(all.map(\.frame)), and the foot begins at \(foot)")
            if board.contains("plain") { let who = try #require(hands.things.first { $0.name.contains("DeepSeek") }, "\(what): nothing says who helps"); #expect(who.frame.minY - top < foot - 60, "\(what): who picks begins at \(who.frame.minY - top) of \(foot)") }
        }
    }

    /// The two boards of signing in by email, in both languages, on the smallest phone, the usual one, and in the largest words. Each is measured like every board of a walk-through. With SHOTS and SHOTS_ALL set the pictures are kept.
    @Test(arguments: [Device.small, .phone, .large, .smallLarge], Tongue.allCases) func signingInByEmail(_ on: Device, _ tongue: Tongue) async throws {
        let hands = MacHands(on); hands.tongue = tongue; defer { hands.close() }; func said(_ words: @autoclosure () -> String) -> String { Tongue.$pretend.withValue(tongue, operation: words) }
        func picture(_ name: String) async throws { try await hands.picture("email-\(name)-\(tongue == .english ? "en" : "es")") }
        let field = said(say("Your email address")), send = said(say("Send the code")), code = said(say("The code")), signIn = said(say("Sign in")), words = Words(calendar: .current, degrees: .fahrenheit, isPad: false)
        try await hands.open("first", "-account", "out", "-friends", "nobody"); try await hands.see(said(Member.Through.email.button))
        // In the largest words the way past stays at the foot, and what's behind it there is a slide away.
        if on.text.isAccessibilitySize { try await hands.show(said(say("What we store"))) }; try await picture("1-ways"); try await hands.tap(said(Member.Through.email.button)); try await hands.see(said(words.getsACode)); try await hands.see(said(words.addressStays)); try await picture("2-address")
        try await hands.write("sam", in: field); try await hands.tap(send); try await hands.see(said(words.isNoAddress)); try await picture("3-no-address"); try await hands.write("@mail.example", in: field); try await hands.tap(send); try await hands.see(said(words.isOnItsWay(to: "sam@mail.example"))); try await picture("4-code")
        try await hands.write("000000", in: code); try await hands.tap(signIn); try await hands.see(said(words.trouble(.wrong, .join))); try await picture("5-not-the-code"); try await hands.write("135790", in: code); try await picture("6-code-is-in"); try await hands.tap(signIn); try await hands.see(said(say("Get started")))
        for how in ["often", "nomail"] { try await hands.open("first", "-account", how, "-friends", "nobody"); try await hands.tap(said(Member.Through.email.button)); try await hands.write("sam@mail.example", in: field); try await hands.tap(send); try await hands.see(said(words.trouble(how == "often" ? .often : .post, .mail))); try await picture(how == "often" ? "7-often" : "8-not-sent") }
        #expect(hands.faults.isEmpty && hands.unreachable.isEmpty, "\(hands.faults) \(hands.unreachable)")
    }

    /// "My kind of walk" ended in a card that was cut in half behind the button, with round corners as if that was all of it. For as long as there's more, a small tab on the edge says so, and at the end it's gone.
    @Test(arguments: [Device.phone, .small]) func aPageSaysThatItGoesOn(_ on: Device) async throws {
        let hands = MacHands(on); defer { hands.close() }
        for board in [["kind"], ["paid", "-want", "lemons"]] where board[0] == "kind" || on.size.height < 700 {
            try await hands.open(board[0], with: Array(board.dropFirst())); try await Task.sleep(for: .seconds(1)); _ = try await hands.places(); let what = "\(on.name), \(board[0])"
            let window = try #require(hands.window), page = try #require(page(window)), foot = on.size.height - page.adjustedContentInset.bottom, tab = CGRect(x: on.size.width / 2 - 28, y: foot - 26, width: 56, height: 26), end = page.contentSize.height + page.adjustedContentInset.bottom - page.bounds.height
            /// How much of the tab is the board's own color. All of it is where nothing is painted, and next to nothing where a card is.
            func bare() -> Double { Photo(window, size: on.size, page: CGRect(origin: .zero, size: on.size)).bare(in: tab) }
            let goesOn = end - page.contentOffset.y > 40, first = bare(); #expect(goesOn, "\(what): all of it fits, so this looks at nothing"); #expect(first > 0.7 && first < 0.99, "\(what): \(first) of the tab is bare")
            // On both sides of the arrow there's nothing either, so it never lies on a line of words.
            if goesOn { let photo = Photo(window, size: on.size, page: CGRect(origin: .zero, size: on.size)); for beside in [CGRect(x: 0, y: tab.minY + 1, width: tab.minX, height: 24), CGRect(x: tab.maxX, y: tab.minY + 1, width: on.size.width - tab.maxX, height: 24)] { let its = photo.bare(in: beside); #expect(its > 0.99, "\(what): something lies beside the arrow, \(its) is bare") } }
            page.setContentOffset(CGPoint(x: 0, y: max(end, -page.adjustedContentInset.top)), animated: false); try await Task.sleep(for: .milliseconds(700)); let last = bare(); #expect(last > 0.99, "\(what), at the end: \(last) of it is bare")
        }
    }

    /// In very large words STAY IN was all there was to read: of the first good time only its rays were above the bar at the foot. How long the weather lasts comes after the times now.
    @Test func whenItsBetterComesBeforeHowLongItLasts() async throws {
        let hands = MacHands(.large); defer { hands.close() }; try await hands.open("stay-in"); try await hands.see("Go anyway"); _ = try await hands.places(); let all = hands.things, times = all.filter { $0.traits.contains(.button) && $0.name.contains(/\d{1,2}:\d\d/) }
        let until = try #require(all.first { !$0.traits.contains(.button) && $0.name.contains(/[Uu]ntil/) }, "nothing says how long it lasts, among \(all.map(\.name))"); #expect(!times.isEmpty && times.allSatisfy { $0.frame.maxY < until.frame.minY }, "\(times.map { "\($0.name) at \($0.frame)" }), and how long at \(until.frame)")
        // Elsewhere it stands where it did, right under why.
        let usual = MacHands(.phone); defer { usual.close() }; try await usual.open("stay-in"); try await usual.see("Go anyway"); _ = try await usual.places(); let said = try #require(usual.things.first { !$0.traits.contains(.button) && $0.name.contains(/[Uu]ntil/) }), first = try #require(usual.things.first { $0.traits.contains(.button) && $0.name.contains(/\d{1,2}:\d\d/) }); #expect(said.frame.maxY < first.frame.minY)
    }

    /// The gravest weather is there without a tap. Anything less is one line that opens and shuts.
    @Test func theGravestWarningIsThereWithoutATap() async throws {
        let hands = MacHands(.small), sign = "Weather news"; defer { hands.close() }
        try await hands.open("heads-up"); try await hands.see(sign); try await hands.never("Slick spots"); try await hands.tap(sign); try await hands.see("Slick spots developing late tonight into tomorrow morning"); try await hands.tap(sign); try await hands.never("Slick spots")
        try await hands.open("going", "-want", "dumplings", "-sky", "extreme"); try await hands.see("Weather warning"); try await hands.see("Tornado Warning"); try await hands.miss("Weather warning")
    }

    /// Which maps app is asked on a card over the board. Whoever listens finds the card there and none of the buttons under it.
    @Test(arguments: [Device.phone, .small]) func underACardThatComesUpNothingCanBeFound(_ on: Device) async throws {
        let hands = MacHands(on); defer { hands.close() }; func top() -> [String] { hands.offered.filter { MacHands.top.contains($0.name) && $0.traits.contains(.button) }.map(\.name) }
        try await hands.open("start", with: ["-page", "settings", "-maps", "google,waze"]); #expect(!top().isEmpty, "the scan is looking in the right place"); _ = try await hands.tap(beginning: "Show the way in"); try await hands.see("Not now"); #expect(top().isEmpty, "under the card on a page: \(top())")
        try await hands.open("going", with: ["-maps", "google,waze"]); try await hands.tap(try #require(hands.model?.stall.plan).spot.name); try await hands.see("Not now"); #expect(top().isEmpty, "under the card on a plan: \(top())")
        // The rows aren't there for VoiceOver either.
        func rows() -> [String] { hands.things.map(\.name).filter { name in ["Reminders,", "Language and units", "Privacy policy", "The app"].contains { name.hasPrefix($0) } } }
        try await hands.open("start", with: ["-page", "settings"]); #expect(rows().count > 2, "the scan is looking in the right place"); _ = try await hands.tap(beginning: "Reminders"); try await hands.see("Ten minutes before you leave"); try await hands.rest(); #expect(rows().isEmpty, "under the card with the reminders: \(rows())")
    }
    /// Somebody says that a place has closed for good, and one tap takes it back. On the smallest phone that button was behind the bar at the foot whenever the next card had a line of its own on top.
    @Test func undoIsInSightOnTheSmallestPhone() async throws {
        let on = Device.small, hands = MacHands(on); defer { hands.close() }; var lines = 0
        // Who has named something hears that there's no other one, so there's always a line after those. After the first look it depends on what comes up.
        for named in [nil, "dumplings", "bread"] as [String?] { try await hands.open("results"); let model = try #require(hands.model); if let named { await model.look(for: .want(try #require(Want(named, .food)), .soon)); try await hands.see("I'll go") }; for _ in 0..<3 {
            guard let lead = model.stall.current, lead.canClose else { break }
            try await hands.tap("Something else"); try await hands.tap("\(lead.spot.name) closed for good"); try await hands.see("Undo"); try await hands.rest()
            let window = try #require(hands.window), top = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).minY, undo = try #require(hands.things.first { $0.name == "Undo" }).frame; #expect(undo.maxY - top <= on.size.height - 64, "\(model.stall.current?.spot.name ?? ""): Undo ends at \(undo.maxY - top), and the bar begins at \(on.size.height - 64)")
            if let now = model.stall.current, model.words.above(now)?.about != nil { lines += 1 }
        } }
        #expect(lines > 0, "none of them had a line on top, so this looked at nothing")
    }
    /// "Nothing near" has farther first and by bike under it for whoever is on foot. By bike changes how they go and nothing else, and whoever goes as far as anybody does has only that one.
    @Test(arguments: [Device.phone, .small], Tongue.allCases) func onFootNothingNearHasBothWaysOn(_ on: Device, _ tongue: Tongue) async throws {
        let hands = MacHands(on); hands.tongue = tongue; defer { hands.close() }; let bike = Tongue.$pretend.withValue(tongue) { say("Look by bike too") }
        try await hands.open("nearby"); let model = try #require(hands.model); model.change { $0.pay = .foot }; try await hands.see(bike); let farther = try #require(model.stall.farther); try await hands.rest()
        let window = try #require(hands.window), top = UIAccessibility.convertToScreenCoordinates(window.bounds, in: window).minY, all = hands.things.filter { $0.traits.contains(.button) }, first = try #require(all.first { $0.name.contains("\(farther)") }, "\(all.map(\.name))"), second = try #require(all.first { $0.name == bike })
        #expect(first.frame.maxY < second.frame.minY && second.frame.maxY - top < on.size.height - on.bar - 64, "\(first.frame), \(second.frame)"); let longest = model.stall.rules.longestWalk
        try await hands.tap(bike); #expect(model.stall.rules.pay == .either && model.stall.rules.longestWalk == longest)
        try await hands.open("nearby"); let far = try #require(hands.model); far.change { $0.pay = .foot; $0.longestWalk = 120 }; try await hands.see(bike); #expect(far.stall.farther == nil && !hands.things.contains { $0.name.contains("135") }, "nobody walks farther than that")
    }

    /// A look that takes longer than three seconds takes turns between what it's checking and a warm word. Whoever listens hears the one line all along.
    @Test func aLongLookIsHeardAsOneLine() async throws {
        let hands = MacHands(.phone); defer { hands.close() }; try await hands.open("looking"); try await hands.see("Checking what's near"); let before = Aloud.said.count
        let words = try #require(hands.things.first { $0.name.hasPrefix("Checking what's near") }).frame.insetBy(dx: 0, dy: -4), first = try await hands.photo()
        for _ in 0..<5 { try await Task.sleep(for: .seconds(1)); #expect(hands.things.contains { $0.name.hasPrefix("Checking what's near") }) }; #expect(Aloud.said.count == before); let last = try await hands.photo(); #expect(last.differs(from: first, in: words) > 40, "it still says the same as at first")
    }
}
