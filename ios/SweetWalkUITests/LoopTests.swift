import Vision
import XCTest

/// Everything here is done by touch on made-up places, the way a person would do it.
@MainActor class SweetWalkUITestCase: XCTestCase {
    let app = XCUIApplication()
    /// Right after an install, iOS may start the app by itself, and that copy never sees our arguments. So the first launch doesn't count.
    private static let settled: Void = { let app = XCUIApplication(); app.launch(); app.terminate() }()
    override func setUp() async throws { continueAfterFailure = false; XCUIDevice.shared.orientation = .portrait; Self.settled }

    /// What the app calls the thing it's running on.
    var device: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "phone" }
    func open(_ scene: String, _ extra: String...) { open(scene, with: extra) }
    /// Taps since the app was opened, for whoever counts them.
    var taps = 0
    /// Since when it's been open.
    private(set) var opened = Date.now
    /// How often somebody asked since then whether something is there, and it was.
    var asked = 0
    /// What one of those questions costs Apple's own tool when the answer is on the screen already: a second or so, however quick the app is. It's the least of three, so a busy Mac doesn't make up for a slow app.
    private var toll: TimeInterval { (0..<3).map { _ in let began = Date.now; XCTAssert(app.buttons.firstMatch.waitForExistence(timeout: 5)); return Date.now.timeIntervalSince(began) }.min()! }
    /// How long it's been open, without the time the tool took to ask.
    var spent: TimeInterval { let all = Date.now.timeIntervalSince(opened), each = toll, own = all - Double(asked) * each; print("SPENT \(own) of \(all), with \(asked) questions at \(each)"); return own }
    func open(_ scene: String, with extra: [String]) {
        taps = 0; asked = 0
        app.launchArguments = ["-staged", scene, "-AppleLocale", "en_US", "-AppleLanguages", "(en)"] + extra
        app.launch(); opened = .now
    }
    func button(_ name: String) -> XCUIElement { app.buttons[name].firstMatch }
    /// What's at the top of every board, and at its foot. No board counts these among its own.
    static let frame = ["Sweet Walk", "Back", "Home", "Friends", "Profile", "Settings"]
    /// Where what stays at the bottom begins: the bar with the parts of the app, and a button above it or two. Something in the page that only happens to end down there is further up after one pull.
    var foot: CGFloat {
        let keys = app.keyboards.firstMatch, tabs = app.buttons["Profile"].firstMatch, hasTabs = !keys.exists && tabs.exists && tabs.isHittable, end = keys.exists ? keys.frame.minY : hasTabs ? tabs.frame.minY - 4 : app.frame.maxY; var top = hasTabs ? end : .infinity
        for one in app.buttons.matching(identifier: "shows-large").allElementsBoundByIndex.filter({ $0.exists && $0.frame.width > 150 }).map(\.frame).sorted(by: { $0.maxY > $1.maxY }) where one.maxY > (top.isFinite ? top - 16 : end - 60) { top = min(top, one.minY) }
        return top
    }
    /// iOS says a finger could hit what's behind the button at the bottom, also where only the board's color covers it. A tap there does nothing.
    func canHit(_ it: XCUIElement, above foot: CGFloat? = nil) -> Bool { it.isHittable && (it.identifier == "shows-large" || it.frame.midY < (foot ?? self.foot) - 10) }
    /// Scrolls until a finger can hit it, and gives up after a while. Looking for a name that isn't there once took a whole run with it.
    @discardableResult func reach(_ it: XCUIElement, up: Bool = false, _ name: String, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        XCTAssert(it.waitForExistence(timeout: 5), "There's no \u{201C}\(name)\u{201D}", file: file, line: line)
        for _ in 0..<12 where !canHit(it) { if up { app.swipeDown() } else { app.swipeUp() } }
        XCTAssert(canHit(it), "\u{201C}\(name)\u{201D} is there, but a finger can't get to it", file: file, line: line); return it
    }
    @discardableResult func reach(_ name: String, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement { reach(button(name), name, file: file, line: line) }
    func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssert(button(name).waitForExistence(timeout: 10), "No button called \(name)", file: file, line: line)
        button(name).tap()
    }
    /// The step before every look. What each of them means is part of its name, so it's found by how that begins.
    /// Right now is one tap. The other two are only their words until one opens them, and the next goes looking.
    func when(_ time: String, file: StaticString = #filePath, line: UInt = #line) {
        if time != "Right now" { let closed = app.buttons[time].firstMatch; if closed.waitForExistence(timeout: 5) { closed.tap() } }
        reach(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(time). ")).firstMatch, time, file: file, line: line).tap()
    }
    func see(_ words: String, file: StaticString = #filePath, line: UInt = #line) {
        let found = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
        XCTAssert(found.waitForExistence(timeout: 5), "Never saw \u{201C}\(words)\u{201D}", file: file, line: line)
    }
    /// What someone could read on the screen right now, or on a part of it. A label can be complete while the words on screen are cut short.
    func readable(_ part: CGRect? = nil) -> String {
        let request = VNRecognizeTextRequest(), screen = XCUIScreen.main.screenshot().image.cgImage!, scale = CGFloat(screen.width) / app.frame.width
        let seen = part.flatMap { screen.cropping(to: $0.applying(CGAffineTransform(scaleX: scale, y: scale)).integral) } ?? screen
        try? VNImageRequestHandler(cgImage: seen).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " | ")
    }
    /// Saves a picture when the test is run with TEST_RUNNER_SHOTS set to a folder.
    func picture(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS"] else { return }
        Thread.sleep(forTimeInterval: 0.9)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(filePath: folder).appending(path: "\(name).png"))
    }
}

/// A journey's steps, taken by touch.
@MainActor struct Fingers: Hands {
    let test: SweetWalkUITestCase
    private var app: XCUIApplication { test.app }
    private func anything(_ words: String) -> XCUIElementQuery { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)) }
    private func buttons(_ beginning: String) -> XCUIElementQuery { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", beginning)) }
    /// While one board covers another, the buttons of both are there for a moment. The one that counts is the one a finger can hit.
    /// Something that's under the buttons at the top shows a sliver at most, and nobody taps that. iOS says a finger could.
    private func inFront(_ all: XCUIElementQuery, orBehindTheFoot: Bool = false) -> XCUIElement? {
        let bar = ["Back", "Sweet Walk"].map { app.buttons[$0].firstMatch }.first { $0.exists }?.frame ?? .zero, foot = orBehindTheFoot ? .infinity : test.foot
        return all.allElementsBoundByIndex.first { $0.exists && test.canHit($0, above: foot) && ($0.frame.midY > bar.maxY || $0.frame.minY >= bar.minY - 4 && $0.frame.maxY <= bar.maxY + 4) }
    }
    private func comes(_ it: XCUIElement) -> Bool { let isThere = it.waitForExistence(timeout: 10); if isThere { test.asked += 1 }; return isThere }
    @discardableResult private func reach(_ all: XCUIElementQuery, _ name: String) throws -> XCUIElement {
        guard comes(all.firstMatch) else { throw Missed("There's no \u{201C}\(name)\u{201D}") }
        // A board that's still sliding in can't be hit yet, and nobody scrolls to find something they saw arrive.
        let landed = Date.now + 1.5; repeat { if let it = inFront(all) { return it }; Thread.sleep(forTimeInterval: 0.1) } while Date.now < landed
        // It may be further up the page than what was pressed last.
        for _ in 0..<16 { if let it = inFront(all) { return it }; pull(toward: all.firstMatch.frame.midY) }
        guard let it = inFront(all) else { throw Missed("\u{201C}\(name)\u{201D} is there, but a finger can't get to it") }
        return it
    }

    /// One pull on the page, in the part of it that shows. A flick goes past what's near, and one that starts on the keyboard moves nothing.
    private func pull(toward y: CGFloat) {
        let keys = app.keyboards.firstMatch, all = app.frame, typing = keys.exists, top = all.minY + 110, end = typing ? keys.frame.minY : all.maxY, middle = (top + end) / 2, up = y > middle
        if !typing, abs(y - middle) > all.height { return up ? app.swipeUp() : app.swipeDown() }
        let half = (end - top) * (up ? 0.16 : -0.16), corner = app.coordinate(withNormalizedOffset: .zero)
        corner.withOffset(CGVector(dx: all.midX, dy: middle + half)).press(forDuration: 0.05, thenDragTo: corner.withOffset(CGVector(dx: all.midX, dy: middle - half)))
    }

    var device: String { test.device }
    var taps: Int { test.taps }
    func open(_ scene: String, _ extra: String...) { test.open(scene, with: extra) }
    /// A button that has only just changed takes no taps yet.
    private func press(_ it: XCUIElement) { let until = Date.now + 1.5; while !it.isEnabled, Date.now < until { Thread.sleep(forTimeInterval: 0.1) }; it.tap(); test.taps += 1 }
    func tap(_ name: String) throws { press(try reach(app.buttons.matching(identifier: name), name)) }
    func tapTwice(_ name: String) throws { let it = try reach(app.buttons.matching(identifier: name), name), until = Date.now + 1.5; while !it.isEnabled, Date.now < until { Thread.sleep(forTimeInterval: 0.1) }; it.doubleTap(); test.taps += 2 }
    func tap(beginning: String) throws -> String { let it = try reach(buttons(beginning), beginning), name = it.label; press(it); return name }
    /// Where everything stands. A board that's still sliding in stands nowhere yet, so it's looked at until two looks agree.
    func places() -> [Placed] {
        var last = standing(); let until = Date.now + 3
        while Date.now < until { let now = standing(); if now.map(\.at) == last.map(\.at) { break }; last = now }
        return last
    }
    private func standing() -> [Placed] { [(app.buttons, true), (app.staticTexts, false)].flatMap { all, isButton in all.allElementsBoundByIndex.filter { $0.exists && $0.isHittable }.map { Placed(name: $0.label, at: $0.frame, isButton: isButton, which: nil) } } }
    func buttons() -> [String] { app.buttons.allElementsBoundByIndex.filter { $0.exists && $0.isHittable && !SweetWalkUITestCase.frame.contains($0.label) }.map(\.label) }
    /// The field on the start board only opens the one that's typed in.
    private func openTheField(_ name: String = "What you're in the mood for") { let it = app.buttons.matching(identifier: name).firstMatch; if it.exists, it.isHittable, !app.textFields.firstMatch.exists { it.tap(); _ = app.textFields.firstMatch.waitForExistence(timeout: 5) } }
    func write(_ words: String) throws { openTheField(); let field = try reach(app.textFields, "field"); field.tap(); field.typeText(words) }
    func write(_ words: String, in field: String) throws { openTheField(field); let it = try reach(app.textFields.matching(identifier: field), field); it.tap(); it.typeText(words) }
    func write(_ words: String, in field: String, above button: String) throws {
        try write(words, in: field); let keys = app.keyboards.firstMatch; guard keys.waitForExistence(timeout: 5) else { throw Missed("No keyboard came up. Is the simulator using the Mac's?") }; Thread.sleep(forTimeInterval: 1)
        for it in [app.textFields[field]] + (button == field ? [] : [app.buttons[button]]) where !it.isHittable || it.frame.maxY > keys.frame.minY + 1 { throw Missed("\(it) is behind the keyboard") }
    }
    func see(_ words: String) throws { guard comes(anything(words).firstMatch) else { throw Missed("Never saw \u{201C}\(words)\u{201D}") } }
    func show(_ words: String) throws { try reach(anything(words), words) }
    /// Whether it takes a tap in its first half second is over before anybody can ask from out here. The hands inside the app look at that (JourneyTests).
    func seeNew(_ name: String) throws { guard comes(app.buttons[name]) else { throw Missed("Never saw the button \(name)") } }
    func miss(_ beginning: String) throws {
        let until = Date.now + 5; while inFront(buttons(beginning), orBehindTheFoot: true) != nil, Date.now < until { Thread.sleep(forTimeInterval: 0.2) }
        guard inFront(buttons(beginning), orBehindTheFoot: true) == nil else { throw Missed("\u{201C}\(beginning)\u{201D} is still there") }
    }
    func pullFromTheEdge() { app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.55)).withOffset(CGVector(dx: 2, dy: 0)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.56))); test.taps += 1; Thread.sleep(forTimeInterval: 0.6) }
    /// It begins on what lies on the board, and never in the margin, because a drag from there goes back.
    func swipe(on: Bool, atTheSide: Bool) {
        let side = on ? 0.97 : max(0.05, 30 / app.frame.width)
        Thread.sleep(forTimeInterval: 0.6); let from = app.coordinate(withNormalizedOffset: CGVector(dx: atTheSide ? side : on ? 0.85 : 0.25, dy: 0.35)), to = app.coordinate(withNormalizedOffset: CGVector(dx: on ? 0.2 : 0.9, dy: 0.35))
        from.press(forDuration: 0.05, thenDragTo: to); Thread.sleep(forTimeInterval: 0.8)
    }
    func flip(_ name: String) throws { try reach(app.switches.matching(NSPredicate(format: "label ENDSWITH %@", name)), name).tap() }
    func never(_ words: String) throws { let it = anything(words).firstMatch; if it.exists { throw Missed("\u{201C}\(words)\u{201D} is there, and shouldn't be, in \u{201C}\(it.label)\u{201D}") } }
    func isOn(_ name: String) throws -> Bool { try reach(app.switches.matching(identifier: name), name).value as? String == "1" }
    /// Wherever it is on the page: this only looks, so nothing has to be scrolled.
    func see(_ chip: String, filled: Bool) throws {
        let it = app.buttons.matching(identifier: chip).firstMatch, until = Date.now + 10
        guard comes(it) else { throw Missed("There's no \u{201C}\(chip)\u{201D}") }
        while it.isSelected != filled, Date.now < until { Thread.sleep(forTimeInterval: 0.2) }
        guard it.isSelected == filled else { throw Missed("\u{201C}\(chip)\u{201D} isn't \(filled ? "filled" : "empty")") }
    }
    func picture(_ name: String) { test.picture(name) }
}

final class LoopTests: SweetWalkUITestCase {
    func go(_ journey: Journey) async throws { try await journey.go(Fingers(test: self)) }

    /// From the first board on. A busy simulator can take ten seconds to start the app, and that says nothing about a phone.
    func testFirstOffer() async throws {
        try await go(.firstOffer)
        // `TEST_RUNNER_SLOWER=60` shows that this still notices an app that keeps somebody waiting.
        if let more = ProcessInfo.processInfo.environment["SLOWER"].flatMap(TimeInterval.init) { try await Task.sleep(for: .seconds(more)) }
        XCTAssertLessThan(spent, 60, "a first offer in under a minute")
    }
    func testFoundIt() async throws { try await go(.foundIt) }
    func testOnlyOne() async throws { try await go(.onlyOne) }
    func testWhoOrders() async throws { try await go(.whoOrders) }
    func testSkippingItAll() async throws { try await go(.skippingItAll) }
    func testEveryAnswer() async throws { try await go(.everyAnswer) }
    func testHalfway() async throws { try await go(.halfway) }
    func testComingIn() async throws { try await go(.comingIn) }
    func testComesLate() async throws { try await go(.comesLate) }
    func testHowItWorks() async throws { try await go(.howItWorks) }
    func testBetterPicks() async throws { try await go(.betterPicks) }
    func testNoThanks() async throws { try await go(.noThanks) }
    func testAskedOnce() async throws { try await go(.askedOnce) }
    func testInTheMood() async throws { try await go(.inTheMood) }
    func testFirstWalk() async throws { try await go(.firstWalk) }
    func testJustOut() async throws { try await go(.justOut) }
    func testSeveralPicks() async throws { try await go(.severalPicks) }
    func testByBike() async throws { try await go(.byBike) }
    func testEitherWay() async throws { try await go(.eitherWay) }
    func testOneTap() async throws { try await go(.oneTap) }
    func testSomethingBetter() async throws { try await go(.somethingBetter) }
    func testCards() async throws { try await go(.cards) }
    func testTheirWordsStay() async throws { try await go(.theirWordsStay) }
    /// A tap on the card turns it, and a tap turns it back. So it does on the plan. The place's name keeps its own on both sides, and so do the buttons.
    func testATapTurnsTheCard() {
        for (scene, front) in [("offer", "I'll go at 12:30"), ("results", "I'll go"), ("going", "Leave now")] {
            open(scene); XCTAssert(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", front)).firstMatch.waitForExistence(timeout: 10), scene); Thread.sleep(forTimeInterval: 1.5)
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap(); XCTAssert(button(scene == "going" ? "Back to the plan" : "Save it to Want to go").waitForExistence(timeout: 5), "\(scene): a tap turns it over"); Thread.sleep(forTimeInterval: 1.5)
            let name = app.buttons.matching(NSPredicate(format: "label IN %@", Journey.places)).allElementsBoundByIndex.first(where: { canHit($0) }), back = button(scene == "going" ? "Back to the plan" : "Save it to Want to go"); name?.tap(); XCTAssertNotNil(name, "\(scene): the name on the other side is a button"); Thread.sleep(forTimeInterval: 1); XCTAssert(back.exists && canHit(back), "\(scene): the name leads to their maps, and the card stays as it is"); picture("name-on-the-back-\(scene)")
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "minutes on foot.")).allElementsBoundByIndex.first(where: { canHit($0) })?.tap(); XCTAssert(button("What's there?").waitForExistence(timeout: 5), "\(scene): and a tap anywhere else turns it back"); Thread.sleep(forTimeInterval: 1.5)
            // The second one lands while it's on its way round, and turns it back again.
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).doubleTap(); Thread.sleep(forTimeInterval: 1.5); XCTAssert(button("What's there?").exists && !back.exists, "\(scene): the second of two quick taps was lost")
        }
    }
    /// A finger that goes up on the back of a card moves what's to be read there, and nothing else. One that goes to the side brings the next card, and the one it left lies face up again.
    func testTheBackScrollsAndTheRowStillSwipes() {
        open("results"); let front = app.buttons.matching(NSPredicate(format: "selected == true AND value CONTAINS %@", " of ")).firstMatch
        XCTAssert(front.waitForExistence(timeout: 10)); Thread.sleep(forTimeInterval: 1.5); tap("What's there?"); let back = button("Save it to Want to go"); XCTAssert(back.waitForExistence(timeout: 5)); Thread.sleep(forTimeInterval: 1); let was = (back.frame, front.frame, front.value as? String); picture("card-turned")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.25))); Thread.sleep(forTimeInterval: 1.2); picture("card-scrolled")
        XCTAssert(back.exists, "a drag turned it back"); XCTAssertEqual(back.frame, was.0, "the foot moved"); XCTAssertEqual(front.frame, was.1, "the row moved"); XCTAssertEqual(front.value as? String, was.2)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.4)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.42))); Thread.sleep(forTimeInterval: 1.5); XCTAssert((front.value as? String)?.hasPrefix("2 of ") == true, "the swipe didn't bring the next card"); XCTAssertFalse(back.exists)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.4)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.4))); Thread.sleep(forTimeInterval: 1.5); XCTAssert((front.value as? String)?.hasPrefix("1 of ") == true); XCTAssertFalse(back.exists, "it was still turned over")
    }
    /// Show the way opens in the same app for maps as a tap on the place's name. Whoever has more than one is asked which each time, until they make one the default. The settings have the same card. `-maps` acts as if the others were on the phone.
    func testShowTheWayAsksWhichMaps() {
        open("offer", "-turned", "-want", "pond", "-maps", "google,waze"); reach("Show the way").tap(); see("Which maps app?")
        for name in ["Apple Maps", "Google Maps", "Waze", "Not now"] { XCTAssert(button(name).exists, "no \(name)") }
        picture("show-the-way-which-maps"); tap("Not now"); XCTAssert(button("Google Maps").waitForNonExistence(timeout: 5))
        reach("Show the way").tap(); tap("Google Maps"); XCTAssert(button("Google Maps").waitForNonExistence(timeout: 5)); reach("Show the way").tap(); see("Which maps app?")
        app.switches["Make this my default"].tap(); tap("Google Maps"); XCTAssert(button("Google Maps").waitForNonExistence(timeout: 5)); reach("Show the way").tap(); XCTAssertFalse(button("Google Maps").waitForExistence(timeout: 3), "it asked again")
        open("start", "-page", "settings", "-maps", "google,waze"); reach("Show the way in, Ask every time").tap(); see("Which maps app?"); picture("settings-which-maps"); tap("Waze"); XCTAssert(button("Show the way in, Waze").waitForExistence(timeout: 5))
        // With Apple's alone nothing is asked, as before.
        open("offer", "-turned", "-want", "pond"); reach("Show the way").tap(); XCTAssertFalse(button("Google Maps").waitForExistence(timeout: 3), "it asked with nothing to choose")
    }
    /// The other side of a card is about the place. On a wet day the weather is on the plan, and not there.
    func testNoWeatherOnTheBack() {
        open("going", "-want", "dumplings", "-sky", "rain"); see("Weather turned"); Thread.sleep(forTimeInterval: 1.5)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap(); XCTAssert(button("Back to the plan").waitForExistence(timeout: 5), "a tap turns it over"); Thread.sleep(forTimeInterval: 1)
        picture("no-weather-on-the-back")
        for words in ["US weather service", "Wet and"] { XCTAssertFalse(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch.exists, words) }
    }
    /// A pencil by the number on a slider says that it can be typed. It's part of the same button, so a tap on the pencil types too.
    func testThePencilTypesTheNumber() {
        open("start", "-page", "limits"); let number = reach("Most minutes to get there"); picture("slider-pencil")
        number.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        XCTAssert(app.textFields["Most minutes to get there"].waitForExistence(timeout: 5), "a tap on the pencil doesn't type")
    }
    /// The three reminders are on one card in the settings, each on or off by itself. The last is off until somebody turns it on.
    func testRemindersInTheSettings() {
        open("start", "-page", "settings", "-calendar", "unasked"); reach("Reminders, Asks the first time").tap()
        let next = app.switches["When there's time for a walk, once a day at most"], before = app.switches["Ten minutes before you leave"]; XCTAssert(next.waitForExistence(timeout: 5)); picture("settings-reminders")
        XCTAssertEqual(next.value as? String, "0"); XCTAssertEqual(before.value as? String, "1"); XCTAssertEqual(app.switches["When you should be there"].value as? String, "1")
        next.tap(); before.tap(); XCTAssertEqual(next.value as? String, "1"); XCTAssertEqual(before.value as? String, "0"); tap("Done"); XCTAssert(next.waitForNonExistence(timeout: 5))
        XCTAssert(button("Reminders, When you should be there. When there's time for a walk").waitForExistence(timeout: 5))
    }
    /// Nothing near and Nothing fits are a line the size of a heading with the small warning sign, and not two giant words. The reason, the buttons and what VoiceOver hears stay.
    func testNothingFitsIsAHeading() {
        for (scene, title, first) in [("nearby", "Nothing near", "Nothing on your list"), ("nothing", "Nothing fits", "I'm in the mood for something else")] {
            open(scene); let heading = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", title)).firstMatch
            XCTAssert(heading.waitForExistence(timeout: 10), "\(scene): VoiceOver doesn't hear \(title)"); see(first); picture("quiet-\(scene)")
            XCTAssertLessThan(heading.frame.height, 80, "\(scene): \(title) is still giant, at \(heading.frame)")
        }
    }
    /// At the largest text the suggestions are taller than the screen, and a finger that drags the page up gets to what's under them.
    func testTheSuggestionsScrollAtTheLargestText() {
        open("results", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"); let none = button("Something else")
        XCTAssert(none.waitForExistence(timeout: 10)); Thread.sleep(forTimeInterval: 1.5); let was = none.frame.minY
        for _ in 0..<8 where !canHit(none) { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))); Thread.sleep(forTimeInterval: 0.6) }
        picture("results-scrolled-largest"); XCTAssert(canHit(none), "a drag never gets to Something else, at \(none.frame)"); XCTAssertLessThan(none.frame.minY, was, "the page didn't move")
    }
    /// A finger that drags a card to the side brings the next one into the middle, and the dot under it says so.
    func testASwipeBringsTheNextCard() {
        open("results"); let front = app.buttons.matching(NSPredicate(format: "selected == true AND value CONTAINS %@", " of ")).firstMatch
        XCTAssert(front.waitForExistence(timeout: 10)); Thread.sleep(forTimeInterval: 1.5); let all = (front.value as? String)?.components(separatedBy: " of ").last ?? ""; XCTAssertEqual(front.value as? String, "1 of \(all)")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.4)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.4))); Thread.sleep(forTimeInterval: 1.5)
        picture("results-swiped"); XCTAssertEqual(front.value as? String, "2 of \(all)", "the swipe didn't bring the next card")
        XCTAssertFalse(button("Save it to Want to go").exists, "the drag turned the card over")
    }
    func testWholeLoop() async throws { try await go(.wholeLoop) }
    func testWhatGetsYouOut() async throws { try await go(.whatGetsYouOut) }
    func testTheirList() async throws { try await go(.theirList) }
    func testThereAtOnce() async throws { try await go(.thereAtOnce) }
    func testWhosGoing() async throws { try await go(.whosGoing) }
    func testInsteadOfWhat() async throws { try await go(.insteadOfWhat) }
    func testAboveTheKeyboard() async throws { try await go(.aboveTheKeyboard) }
    func testOwnWords() async throws { try await go(.ownWords) }
    func testOtherSide() async throws { try await go(.otherSide) }
    func testWhoSaidIt() async throws { try await go(.whoSaidIt) }
    func testKnownAndForgotten() async throws { try await go(.knownAndForgotten) }
    func testRunnerWaits() async throws { try await go(.runnerWaits) }
    func testChangeTheOrder() async throws { try await go(.changeTheOrder) }
    func testSoldOut() async throws { try await go(.soldOut) }
    func testClosedInTheMiddle() async throws { try await go(.closedInTheMiddle) }
    func testWhatsLeft() async throws { try await go(.whatsLeft) }
    func testAtTheCounter() async throws { try await go(.atTheCounter) }
    func testBackAgain() async throws { try await go(.backAgain) }
    func testYourAmount() async throws { try await go(.yourAmount) }
    func testTheirLimits() async throws { try await go(.theirLimits) }
    func testDaysAndGoals() async throws { try await go(.daysAndGoals) }
    func testNastyWebsite() async throws { try await go(.nastyWebsite) }
    func testNotToday() async throws { try await go(.notToday) }
    func testCalledOff() async throws { try await go(.calledOff) }
    func testRain() async throws { try await go(.rain) }
    func testNothingNear() async throws { try await go(.nothingNear) }
    func testCloseBy() async throws { try await go(.closeBy) }
    func testNextTime() async throws { try await go(.nextTime) }
    func testHeadsUp() async throws { try await go(.headsUp) }
    func testStayIn() async throws { try await go(.stayIn) }
    func testInTheirCalendar() async throws { try await go(.inTheirCalendar) }
    func testTurned() async throws { try await go(.turned) }
    func testTurnedAhead() async throws { try await go(.turnedAhead) }
    func testNextWalk() async throws { try await go(.nextWalk) }
    func testTheirGaps() async throws { try await go(.theirGaps) }
    func testAGapInTheirDay() async throws { try await go(.aGapInTheirDay) }
    func testCameUp() async throws { try await go(.cameUp) }
    func testSeveralPlans() async throws { try await go(.severalPlans) }
    func testWhichOne() async throws { try await go(.whichOne) }
    func testWentAnyway() async throws { try await go(.wentAnyway) }
    func testLookOutside() async throws { try await go(.lookOutside) }
    func testTypedWhere() async throws { try await go(.typedWhere) }
    func testNoFixYet() async throws { try await go(.noFixYet) }
    func testSignalBack() async throws { try await go(.signalBack) }
    func testNoReminder() async throws { try await go(.noReminder) }
    func testAfterDark() async throws { try await go(.afterDark) }
    func testTheySaySo() async throws { try await go(.theySaySo) }
    func testNobodySays() async throws { try await go(.nobodySays) }
    func testNotOnTheirMenu() async throws { try await go(.notOnTheirMenu) }
    func testAllShut() async throws { try await go(.allShut) }
    func testTonightsShow() async throws { try await go(.tonightsShow) }
    func testTheNextShow() async throws { try await go(.theNextShow) }
    func testShutAfterAll() async throws { try await go(.shutAfterAll) }
    func testGoneForGood() async throws { try await go(.goneForGood) }
    func testQuitting() async throws { try await go(.quitting) }
    func testErasing() async throws { try await go(.erasing) }
    func testAnswers() async throws { try await go(.answers) }
    func testWhoHelps() async throws { try await go(.whoHelps) }
    func testTakingItBack() async throws { try await go(.takingItBack) }
    func testNobodyYet() async throws { try await go(.nobodyYet) }
    func testYourPage() async throws { try await go(.yourPage) }
    func testTheirHelper() async throws { try await go(.theirHelper) }
    func testASurprise() async throws { try await go(.aSurprise) }
    func testOnlyWhatWorks() async throws { try await go(.onlyWhatWorks) }
    func testTheirPage() async throws { try await go(.theirPage) }
    func testByEmail() async throws { try await go(.byEmail) }
    func testEmailTrouble() async throws { try await go(.emailTrouble) }
    func testSignInFirst() async throws { try await go(.signInFirst) }
    func testSetupAsAGuest() async throws { try await go(.setupAsAGuest) }
    func testSetupSignedIn() async throws { try await go(.setupSignedIn) }
    func testAsAGuest() async throws { try await go(.asAGuest) }
    func testSignsInRightThere() async throws { try await go(.signsInRightThere) }
    func testInvitedAsAGuest() async throws { try await go(.invitedAsAGuest) }
    func testSigningIn() async throws { try await go(.signingIn) }
    func testChangedTheirMind() async throws { try await go(.changedTheirMind) }
    func testOneWeekForAll() async throws { try await go(.oneWeekForAll) }
    func testSignedOutHere() async throws { try await go(.signedOutHere) }
    func testLettingItGo() async throws { try await go(.lettingItGo) }
    func testWhyNotNow() async throws { try await go(.whyNotNow) }
    func testWhatFriendsDid() async throws { try await go(.whatFriendsDid) }
    func testAddingAFriend() async throws { try await go(.addingAFriend) }
    func testSomebodyAsks() async throws { try await go(.somebodyAsks) }
    func testAFriendsLink() async throws { try await go(.aFriendsLink) }
    func testTheySaidYes() async throws { try await go(.theySaidYes) }
    /// The way a link comes in when it's tapped in a message or on the page it leads to: iOS hands it to the app, whether that's running or not.
    func testALinkFromOutside() {
        let sams = URL(string: "sweetwalk://friend#" + String(repeating: "A", count: 43))!
        app.launchArguments = ["-staged", "start", "-friends", "nobody", "-page", "you", "-AppleLocale", "en_US", "-AppleLanguages", "(en)"]
        app.open(sams); see("Hello from Sam"); tap("No thanks"); see("Add a friend")
        // While it's running, on another page. iOS may ask first whether it should open the app.
        func fromOutside(_ link: URL) {
            XCUIDevice.shared.system.open(link)
            let ask = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Open"]; if ask.waitForExistence(timeout: 3) { ask.tap() }
            XCTAssert(app.wait(for: .runningForeground, timeout: 10))
        }
        tap("Profile"); XCTAssert(button("Yes, be friends").waitForNonExistence(timeout: 5)); fromOutside(sams); see("Hello from Sam"); XCTAssert(button("Yes, be friends").exists)
        // Another address of ours is none of a friend's, so everything stays where it was.
        tap("Decide later"); tap("Sweet Walk"); see("Get me moving"); fromOutside(URL(string: "sweetwalk://somewhere#else")!); see("Get me moving"); XCTAssertFalse(button("Yes, be friends").exists)
    }
    func testLettingGo() async throws { try await go(.lettingGo) }
    func testAskedAlong() async throws { try await go(.askedAlong) }
    func testWithAFriend() async throws { try await go(.withAFriend) }
    func testWithTwoFriends() async throws { try await go(.withTwoFriends) }
    func testTheyAskYou() async throws { try await go(.theyAskYou) }
    func testFriendsAway() async throws { try await go(.friendsAway) }
    func testTellingFriends() async throws { try await go(.tellingFriends) }
    func testNothingAtOnce() async throws { try await go(.nothingAtOnce) }
    func testFourParts() async throws { try await go(.fourParts) }
    func testPullingBack() async throws { try await go(.pullingBack) }
    func testBackFromAPlan() async throws { try await go(.backFromAPlan) }
    func testAnotherPrice() async throws { try await go(.anotherPrice) }
    func testTwoTaps() async throws { try await go(.twoTaps) }
    func testNoAnswer() async throws { try await go(.noAnswer) }
    func testNobodyKnows() async throws { try await go(.nobodyKnows) }
    func testNothingOrdered() async throws { try await go(.nothingOrdered) }
    func testYesSurvives() async throws { try await go(.yesSurvives) }
    func testOnTheirSite() async throws { try await go(.onTheirSite) }
    func testStillAsked() async throws { try await go(.stillAsked) }
    func testPractising() async throws { try await go(.practising) }
    func testFindingPractice() async throws { try await go(.findingPractice) }
    func testWishing() async throws { try await go(.wishing) }
    func testIntoHealth() async throws { try await go(.intoHealth) }
    func testNotIntoHealth() async throws { try await go(.notIntoHealth) }
    func testHealthOnceMore() async throws { try await go(.healthOnceMore) }
    func testHealthKeepsThem() async throws { try await go(.healthKeepsThem) }
    func testStepsAndCalories() async throws { try await go(.stepsAndCalories) }
    func testAWeekAhead() async throws { try await go(.aWeekAhead) }
    func testWhoHasThemPlanned() async throws { try await go(.whoHasThemPlanned) }
    func testWhatItCosts() async throws { try await go(.whatItCosts) }
    func testWhenItsOver() async throws { try await go(.whenItsOver) }
    func testOneYesForAll() async throws { try await go(.oneYesForAll) }
    func testPracticeMoneyBack() async throws { try await go(.practiceMoneyBack) }
    func testPracticeTrouble() async throws { try await go(.practiceTrouble) }
    func testTricking() async throws { try await go(.tricking) }
    func testTrickInTheirWords() async throws { try await go(.trickInTheirWords) }
    func testTrickNeedsAYes() async throws { try await go(.trickNeedsAYes) }
    func testTrickTrouble() async throws { try await go(.trickTrouble) }
    func testTheirTable() async throws { try await go(.theirTable) }
    func testAskThem() async throws { try await go(.askThem) }
    func testTextThem() async throws { try await go(.textThem) }
    func testGotASpot() async throws { try await go(.gotASpot) }
    func testAnySite() async throws { try await go(.anySite) }
    func testOnlyTheyCan() async throws { try await go(.onlyTheyCan) }
    func testATable() async throws { try await go(.aTable) }
    func testWhenTheyGo() async throws { try await go(.whenTheyGo) }
    func testTheTimeIsGone() async throws { try await go(.theTimeIsGone) }
    func testAskAboutIt() async throws { try await go(.askAboutIt) }
    func testGiveItBack() async throws { try await go(.giveItBack) }
    func testAnEvening() async throws { try await go(.anEvening) }
    func testGoNow() async throws { try await go(.goNow) }
    func testNotNow() async throws { try await go(.notNow) }
    func testTonightNow() async throws { try await go(.tonightNow) }
    func testNowAnyway() async throws { try await go(.nowAnyway) }
    func testNowInstead() async throws { try await go(.nowInstead) }
    func testPayAtSquare() async throws { try await go(.payAtSquare) }
    func testClosingIt() async throws { try await go(.closingIt) }
    func testOutOfTime() async throws { try await go(.outOfTime) }
    func testWithoutPaying() async throws { try await go(.withoutPaying) }
    func testMoneyBack() async throws { try await go(.moneyBack) }
    func testCantTell() async throws { try await go(.cantTell) }
    func testPayOnTheirPage() async throws { try await go(.payOnTheirPage) }
    func testOnlyYouKnow() async throws { try await go(.onlyYouKnow) }
    func testOneQuestion() async throws { try await go(.oneQuestion) }
    func testTheNextBest() async throws { try await go(.theNextBest) }
    func testFillsIn() async throws { try await go(.fillsIn) }
    func testThreeSteps() async throws { try await go(.threeSteps) }
    func testEveryWayIn() async throws { try await go(.everyWayIn) }
    func testThisEvening() async throws { try await go(.thisEvening) }
    func testPastTheirHours() async throws { try await go(.pastTheirHours) }
    func testThereAndBack() async throws { try await go(.thereAndBack) }
    func testChangeWhen() async throws { try await go(.changeWhen) }
    func testLateForecast() async throws { try await go(.lateForecast) }
    func testTheirTime() async throws { try await go(.theirTime) }
    func testNothingAfter() async throws { try await go(.nothingAfter) }
    func testTomorrowsGap() async throws { try await go(.tomorrowsGap) }
    func testWarned() async throws { try await go(.warned) }
    func testIOSAsks() async throws { try await go(.iOSAsks) }
    func testWantExtras() async throws { try await go(.wantExtras) }
    func testNoJourneyIsLeftOut() {
        let here = Self.defaultTestSuite.tests.map { $0.name.lowercased() }
        for journey in Journey.allCases { XCTAssert(here.contains { $0.contains("test" + journey.rawValue.lowercased()) }, "Nobody takes the journey \(journey.rawValue) by touch") }
    }

    /// Every card with a map on it, whatever it's a map of.
    private var map: XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "A map of")).firstMatch }
    /// Apple's link to its terms is whole on every map there is, and in sight: on a light board and on a dark one, on a long way and on a short one, at the usual size of text and at the largest.
    /// Whether a finger can hit it only a tap can say. Any map of Apple's answers for all of itself when iOS asks that, and never names its link.
    private func applesLink(_ name: String) -> XCUIElement {
        XCTAssert(map.waitForExistence(timeout: 10), name); let until = Date.now + 10
        func find() -> XCUIElement? { let card = map.frame; return app.links.allElementsBoundByIndex.first { card.contains($0.frame) } }
        while find() == nil, Date.now < until { Thread.sleep(forTimeInterval: 0.3) }
        guard let link = find() else { XCTFail("There's no link on the map: \(name)"); return app.links.firstMatch }
        func isInSight() -> Bool { link.frame.maxY < min(foot, app.frame.maxY - 34) - 4 }
        for _ in 0..<12 where !isInSight() { app.swipeUp() }
        XCTAssert(isInSight(), "Apple's link on \(name) never came into sight"); return link
    }
    func testApplesLinkIsOnEveryMap() {
        let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        for (scene, page) in [("start", ["-page", "places"]), ("start", ["-page", "place", "-want", "pond"]), ("start", ["-page", "place", "-want", "bread"]), ("offer", ["-turned", "-want", "pond"]), ("offer", ["-turned", "-want", "bread"])] {
            for way in [[], largest] {
                let name = ([scene] + page + way.prefix(1)).joined(separator: " "); open(scene, with: page + way)
                let it = applesLink(name).frame, card = map.frame; XCTAssert(card.insetBy(dx: 8, dy: 8).contains(it), "\(name): the link is at \(it), and the map at \(card)"); picture("map \(name)")
            }
        }
    }
    /// A tap on a place opens its page. A finger can move the map, and two taps show everything again. Here there's one place, and it's right where the way there ends.
    func testAPinOpensItsPlaceAndTwoTapsShowEverything() {
        func pin() -> XCUICoordinate { map.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: -12, dy: 48)) }
        func opens() -> Bool { app.staticTexts["What you went for"].waitForExistence(timeout: 4) }
        open("asking", "-page", "places"); XCTAssert(map.waitForExistence(timeout: 10)); Thread.sleep(forTimeInterval: 2.5); pin().tap(); XCTAssert(opens(), "a tap on the place did nothing")
        tap("Back"); XCTAssert(map.waitForExistence(timeout: 5)); Thread.sleep(forTimeInterval: 2.5); let middle = map.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: -110, dy: 70))); Thread.sleep(forTimeInterval: 1.5); picture("map-moved"); pin().tap(); XCTAssertFalse(opens(), "a finger didn't move the map")
        map.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.75)).doubleTap(); Thread.sleep(forTimeInterval: 1.5); picture("map-all-again"); pin().tap(); XCTAssert(opens(), "two taps didn't show everything again")
    }
    /// How many of them a finger can get at. The tests' own list also has what's on the side that's kept ready behind the board, which VoiceOver leaves out (`JourneyTests` goes by that one).
    private func reachable(_ name: String) -> Int { app.buttons.matching(identifier: name).allElementsBoundByIndex.filter(\.isHittable).count }
    /// With the usual letters and with the largest there are. Whatever is still beside the bar once a page has been pulled to its end, nobody could ever get at.
    func testTheBarAtTheFootCoversNothing() {
        let tabs = ["Home", "Friends", "Profile", "Settings"]
        for size in ["L", "AccessibilityXXXL"] { for (scene, page) in [("start", nil), ("offer", nil), ("going", nil), ("start", "you"), ("start", "month"), ("start", "settings"), ("start", "limits"), ("start", "privacy"), ("start", "friends"), ("start", "joys")] as [(String, String?)] {
            open(scene, with: (page.map { ["-page", $0] } ?? []) + ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + size]); let board = "\(page ?? scene), \(size)"
            XCTAssert(button("Profile").waitForExistence(timeout: 10), board); Thread.sleep(forTimeInterval: 1); picture("foot-\(page ?? scene)-\(size)")
            let bar = tabs.map { button($0) }; for one in bar { XCTAssert(one.isHittable && one.frame.height >= 44 && one.frame.width >= 44 && app.frame.contains(one.frame), "\(one.label) on \(board): \(one.frame)") }
            for (left, right) in zip(bar, bar.dropFirst()) { XCTAssertLessThanOrEqual(left.frame.maxX, right.frame.minX + 0.5, board) }
            var last: [CGRect] = []; for _ in 0..<24 { app.swipeUp(); let now = app.buttons.allElementsBoundByIndex.filter(\.exists).map(\.frame); if now == last { break }; last = now }
            let top = bar[0].frame.minY - 4, foot = bar[0].frame.maxY
            for it in app.buttons.allElementsBoundByIndex + app.staticTexts.allElementsBoundByIndex where it.exists && it.isHittable && !Self.frame.contains(it.label) { XCTAssertFalse(it.frame.maxY > top + 1 && it.frame.minY < foot, "\(it.label) stays under the bar on \(board): \(it.frame), and the bar begins at \(top)") }
        } }
    }
    /// A sign keeps its other side ready. iOS used to find the buttons at the top on that one too, and then it often said no finger could reach the ones in front.
    func testTheTopButtonsAreThereOnce() {
        let all = Self.frame, tabs = ["Home", "Friends", "Profile", "Settings"]
        for (scene, there) in [("offer", ["Back", "Sweet Walk"] + tabs), ("going", ["Back", "Sweet Walk", "Settings"] + tabs), ("walking", [])] {
            open(scene); XCTAssert(button("What's there?").waitForExistence(timeout: 10), scene)
            for name in all { XCTAssertEqual(reachable(name), there.contains(name) ? 1 : 0, "\u{201C}\(name)\u{201D} on \(scene)") }
            // Only the card turns over, so what's round it is there as before, once.
            tap("What's there?"); XCTAssert(button(scene == "offer" ? "Save it to Want to go" : "Back to the plan").waitForExistence(timeout: 5)); for name in all { XCTAssertEqual(reachable(name), there.contains(name) ? 1 : 0, "\u{201C}\(name)\u{201D} behind \(scene)") }
        }
    }

    /// Three sides lie on top of each other there: a suggestion, the plan it turns into, and what's on the back. A tool that asks for everything on the screen gets what's in front, once, and nothing off the map that's ready behind it.
    func testOnlyTheSideInFrontIsThere() {
        func all(_ name: String) -> [XCUIElement] { app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", name)).allElementsBoundByIndex.filter { [.button, .link, .staticText, .image].contains($0.elementType) } }
        func check(_ board: String, title: String? = nil) {
            Thread.sleep(forTimeInterval: 2.5); picture("one-side-\(board)"); let width = app.frame.width
            let marks = app.buttons.matching(identifier: "Sweet Walk").allElementsBoundByIndex, backs = all("Back"), gears = all("Settings"); XCTAssertEqual(marks.count, 1, "\u{201C}Sweet Walk\u{201D} on \(board)"); XCTAssertLessThanOrEqual(backs.count, 1, "\u{201C}Back\u{201D} on \(board)"); XCTAssertLessThanOrEqual(gears.count, 1, "\u{201C}Settings\u{201D} on \(board)")
            // Where they can be seen, and not the wrong way round.
            for it in backs { XCTAssert(it.isHittable && it.frame.midX < width / 2, "\(it.label) on \(board) is at \(it.frame)") }; for it in marks + gears { XCTAssert(it.isHittable && it.frame.midX > width / 2, "\(it.label) on \(board) is at \(it.frame)") }
            for inside in ["Map pin", "altitude"] { XCTAssertEqual(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", inside)).count, 0, "\u{201C}\(inside)\u{201D} on \(board)") }
            let maps = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "A map of")).count; XCTAssertLessThanOrEqual(app.links.matching(identifier: "Legal").count, maps, "Apple's link on \(board), and \(maps) maps in front")
        }
        for scene in ["offer", "results", "going"] {
            open(scene); XCTAssert(button("What's there?").waitForExistence(timeout: 10), scene); check(scene)
            tap("What's there?"); check(scene + "-back"); tap("Back"); XCTAssert(button("What's there?").waitForExistence(timeout: 5)); check(scene + "-again")
        }
        // The way a finger gets there: a suggestion, the yes, and the plan.
        open("offer"); tap("I'll go at 12:30"); see("See you out there"); check("from-offer-to-plan")
    }

    /// On the way there's no arrow at the top, and a card that's turned over brings none. It's turned back where it was turned, and that and the ways on can be reached there.
    func testOnTheWayTheBackHasNoArrow() {
        open("walking"); tap("What's there?"); XCTAssert(button("Back to the plan").waitForExistence(timeout: 5)); Thread.sleep(forTimeInterval: 1); picture("back-on-the-way"); XCTAssertFalse(button("Back").exists)
        for name in ["Back to the plan", "Show the way", "I'm there"] { XCTAssert(canHit(button(name)), name) }
        tap("Back to the plan"); see("Phone away")
    }

    /// The language is iOS's to set, and the app starts again when it changes: on the same page, with the same things picked.
    /// The unit goes by the region and not by the language, so in the United States it's Fahrenheit in Spanish too.
    func testAnotherLanguageGoesOnWhereItWas() {
        let keep = UUID().uuidString, spanish = ["-keep", keep, "-AppleLanguages", "(es)", "-AppleLocale", "es_US"]
        open("first", "-keep", keep); for name in ["Get started", "Skip intro", "Good food", "Coffee"] { tap(name) }
        app.terminate(); open("first", with: spanish); picture("touch-1b-spanish")
        for pick in ["Buena comida", "Café"] { XCTAssert(button(pick).waitForExistence(timeout: 5)); XCTAssert(button(pick).isSelected, "\(pick) was picked before the language was"); if pick != "Café" { tap(pick) } }
        tap("Eso me hace salir"); tap("Sin metas para mí"); see("¿En vez de qué podrías salir a caminar?"); tap("Pedir a domicilio"); see("Un buen café en vez de pedir a domicilio"); picture("touch-3b-instead-spanish"); tap("Me parece bien"); tap("Se ve bien"); tap("Empezar mi primer paseo"); tap("¡Vamos!"); see("¿Cuándo?"); when("Mañana. "); see("Seco y 61°.")
        // The made-up days these tests begin with open in Spanish as well.
        for (scene, name) in [("start", "¡Vamos!"), ("offer", "Voy a las 12:30")] { open(scene, with: Array(spanish.dropFirst(2))); XCTAssert(button(name).waitForExistence(timeout: 10), "\(scene) in Spanish") }
    }
    func testNamingItFindsThreeWaysToWalkThere() {
        open("start")
        tap("What you're in the mood for"); let field = app.textFields.firstMatch
        XCTAssert(field.waitForExistence(timeout: 5)); field.typeText("A park"); picture("touch-7-mood")
        tap("Close"); tap("Find a park"); see("When?"); when("Tomorrow"); see("Something else"); picture("touch-8-ways")
        // Whichever is in front, a tap on the dot of another brings that one, in the words they typed.
        let dots = app.buttons.matching(NSPredicate(format: "label CONTAINS ' minutes on foot, '")), other = dots.element(boundBy: 1); XCTAssert(other.waitForExistence(timeout: 5)); XCTAssertGreaterThan(dots.count, 1)
        let name = other.label, place = String(name[(name.range(of: " on foot, ")?.upperBound ?? name.startIndex)...]); XCTAssert(name.hasPrefix("A park"), name); other.tap(); XCTAssert(button(place).waitForExistence(timeout: 5)); XCTAssert(other.isSelected, name)
        tap("Back"); see("When?"); tap("Back"); XCTAssert(button("Find a park").waitForExistence(timeout: 5), "still filled in")
    }
    func testShareAndFriends() {
        open("offer", "-nowhere")
        tap("I'll go at 12:30"); see("Leave at 12:30"); picture("touch-9-going")
        tap("Leave now"); see("Phone away, eyes up"); XCTAssertFalse(button("Friends").exists, "nothing to browse during a walk")
        tap("I'm there"); see("How was it?"); picture("touch-11-sweet")
        tap("Needed that"); tap("Share it"); see("On the poster"); picture("touch-12-share")
        for look in ["Portrait", "Square", "Wide"] { tap(look); picture("touch-12-share-\(look)") }
        tap("Back"); see("How was it?"); tap("Next question"); tap("Next question"); tap("Yes, instead of ordering in"); tap("Done"); if Journey.aSeasonStarts { tap("Nice") }; see("Goals"); picture("touch-13-you")
        tap("Friends"); see("Say sweet!"); picture("touch-14-friends"); tap("This week"); see("Days out, not distance"); picture("touch-15-week")
    }
    func testAPlanSurvivesTheLogo() throws {
        open("going"); tap("Sweet Walk"); see("Get me moving"); see("Corner Market")
        XCTAssertFalse(button("Back").exists, "the line about it leads there already"); tap("Sweet Walk"); see("Get me moving"); _ = try Fingers(test: self).tap(beginning: "Corner Market"); see("Leave at 12:30")
    }
    /// "Something else" asks what would be better. It says what it was called.
    private func notThese() -> String {
        XCTAssert(button("What's there?").waitForExistence(timeout: 10)); let name = "Something else"; tap(name); see("What would be better?"); return name
    }
    /// Out of the question, then out of the no, one at a time.
    func testBackGoesOneStepAtATime() {
        open("offer", "-nowhere"); let not = notThese(); tap("Back"); XCTAssert(button(not).waitForExistence(timeout: 3))
        tap(not); tap("Not today"); see("See you tomorrow."); picture("touch-17-not-today")
        // One way to undo it, and the logo at the top for the way to the start.
        XCTAssertFalse(button("Back").exists); XCTAssert(button("Sweet Walk").exists)
        tap("I'll go after all"); XCTAssert(button(not).waitForExistence(timeout: 5)); tap("I'll go at 12:30"); see("Leave at 12:30")
    }
    /// Every board takes the next tap while it's still moving, so somebody who knows the way never has to wait for one.
    func testNobodyHasToWait() {
        open("offer"); for name in ["I'll go at 12:30", "Leave now", "I'm there"] { tap(name) }; see("How was it?")
        open("first"); for name in ["Get started", "Next", "Next", "Got it, my turn", "Good food", "That gets me out", "No goals for me", "Ordering in", "Sounds good", "Looks good", "Start my first walk", "Find a walk"] { tap(name) }; when("Tomorrow"); see("minutes on foot")
        open("paid", "-nowhere"); for name in ["Next question", "Next question", "Yes, instead of ordering in", "Done"] + (Journey.aSeasonStarts ? ["Nice"] : []) { tap(name) }; see("Goals")
    }
    /// The keyboard's own button leads on, like the one under the cards.
    func testGoOnTheKeyboardLeadsOn() {
        open("start"); let field = app.textFields.firstMatch; XCTAssert(field.waitForExistence(timeout: 5)); field.tap(); field.typeText("A park\n"); see("When?"); when("Tomorrow"); see("Heron Park")
        // On a board of its own the keyboard comes up by itself.
        open("nearby"); tap("I'm in the mood for something else"); XCTAssert(app.keyboards.firstMatch.waitForExistence(timeout: 5), "Nobody has to tap the field first. Is the simulator using the Mac's keyboard?")
        app.textFields.firstMatch.typeText("A park\n"); see("When?"); when("Tomorrow"); see("Nothing like that")
    }
    /// The usual number is an answer, and something from their list is one tap more. After that they only say when, with one tap, and it looks.
    func testTwoTapsAndItLooks() {
        for (name, time, hears) in [(nil, "Tomorrow", "Up to 25 minutes, tomorrow from "), (nil, "Later today", "Up to 25 minutes, today from "), ("Dumplings", "Later today", "Dumplings, today from ")] {
            open("start"); if let name { tap("What you're in the mood for"); app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch.tap(); XCTAssert(button("Find dumplings").waitForExistence(timeout: 5)); XCTAssertFalse(app.staticTexts["When?"].exists, "a tap on the list only fills it in") }; reach(name == nil ? "Find a walk" : "Find dumplings").tap(); see("When?"); XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "I'll go")).firstMatch.exists, "it looked before they'd said when"); picture("touch-18a-when"); when(time); see(hears); see("I'll go")
        }
        open("start"); tap("What you're in the mood for"); app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Dumplings")).firstMatch.tap(); reach("Find dumplings").tap(); when("Right now"); see("Let's go"); tap("Let's go"); see("Phone away")
    }
    /// Said at setup, on the start screen or here, it's the same setting.
    func testHowTheyGoIsOneSetting() throws {
        open("start"); tap("Bike"); tap("Settings"); _ = try Fingers(test: self).tap(beginning: "My kind of biking, Bike"); XCTAssert(button("Bike").waitForExistence(timeout: 5)); XCTAssert(button("Bike").isSelected)
    }
    func testAChangeOfPlanCanBeTakenBack() {
        let keep = UUID().uuidString
        open("walking", "-keep", keep); tap("Change of plan"); see("Plans change.")
        app.terminate(); open("first", "-keep", keep); see("Plans change.")
        tap("I'll go after all"); see("Phone away, eyes up"); tap("I'm there"); see("How was it?")
    }
    func testNothingFitsOffersAWayOn() {
        open("nothing"); see("gets you home before dark"); picture("touch-18-nothing")
        tap("Change how long, or when"); see("When?"); see("25 minutes each way"); tap("Back"); XCTAssert(button("Find a walk").waitForExistence(timeout: 5))
        // The big button takes away the one limit that was in the way, and looks again.
        open("nothing"); tap("After dark is fine"); see("I'll go")
    }
    func testLimitsAreKept() throws {
        let keep = UUID().uuidString
        open("start", "-keep", keep); tap("Settings"); _ = try Fingers(test: self).tap(beginning: "My kind of walk"); tap("Rain, Fine"); try Fingers(test: self).tap("Most minutes to get there"); try Fingers(test: self).write("85", in: "Most minutes to get there"); see("Up to 85 minutes"); picture("touch-19-limits")
        app.terminate(); open("first", "-keep", keep, "-page", "limits")
        XCTAssert(button("Rain, Fine").waitForExistence(timeout: 5)); XCTAssert(button("Rain, Fine").isSelected); see("Up to 85 minutes")
    }
    /// A slider goes with the finger, stops at its ends, and a tap on its track brings the handle there. A finger that goes up or down moves the page and nothing else (S14, S15).
    func testASliderFollowsTheFinger() throws {
        /// So far along the track, which is the lower part of the thing VoiceOver stops at. The number over it can be narrower than the track.
        func spot(_ slider: String, _ x: CGFloat) -> XCUICoordinate { let it = button(slider).frame; return app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: it.minX + x, dy: it.maxY - 22)) }
        open("start"); XCTAssert(button("Minutes to get there").waitForExistence(timeout: 10)); let wide = app.frame.width - 2 * button("Minutes to get there").frame.minX
        spot("Minutes to get there", 60).press(forDuration: 0.1, thenDragTo: spot("Minutes to get there", wide + 60)); see("25 minutes each way"); picture("touch-19b-slider")
        spot("Minutes to get there", wide - 22).press(forDuration: 0.1, thenDragTo: spot("Minutes to get there", -20)); see("5 minutes each way")
        spot("Minutes to get there", wide / 2).tap(); XCTAssert((button("Minutes to get there").value as? String)?.hasPrefix("1") == true); tap("Find a walk"); see("When?")
        open("start", "-page", "limits"); see("How far"); let was = button("Most minutes to get there").value as? String, from = spot("Most minutes to get there", 100)
        from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 8, dy: -160))); XCTAssertEqual(button("Most minutes to get there").value as? String, was, "scrolling moved the slider")
    }
    /// Somebody moved the page with a finger on the minutes, and they went from 5 to 90. Twenty times up or down from all along the track, slowly and fast, straight and leaning to either side as far as an arm does, and none of them moves it. Then once across, a little uneven, the way a finger goes on purpose, and that one does.
    func testAFingerOnItsWayUpNeverMovesASlider() {
        for (page, name) in [([], "Minutes to get there"), (["-page", "limits"], "Most minutes to get there")] as [([String], String)] {
            open("start", with: page); XCTAssert(button(name).waitForExistence(timeout: 10)); let it = button(name), was = it.value as? String, wide = app.frame.width - 2 * it.frame.minX
            func spot(_ x: CGFloat) -> XCUICoordinate { reach(it, name); return app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: it.frame.minX + x, dy: it.frame.maxY - 22)) }
            for n in 0..<10 {
                let from = spot(wide * CGFloat(n + 1) / 11), up: CGFloat = n % 3 == 2 ? 130 : -130, lean = [0, 8, -40, 70, -90, 95][n % 6] as CGFloat
                from.press(forDuration: n % 2 == 0 ? 0 : 0.1, thenDragTo: from.withOffset(CGVector(dx: lean, dy: up)), withVelocity: [.slow, .default, .fast][n % 3], thenHoldForDuration: 0)
                Thread.sleep(forTimeInterval: 0.6); XCTAssertEqual(it.value as? String, was, "\(name): finger \(n), \(lean) to the side and \(up) up or down, moved it")
            }
            let hold = spot(wide / 2); hold.press(forDuration: 0, thenDragTo: hold.withOffset(CGVector(dx: -90, dy: 30))); Thread.sleep(forTimeInterval: 0.6); XCTAssertNotEqual(it.value as? String, was, "\(name): a finger that goes across doesn't move it")
        }
    }

    /// During a walk the phone stays in a pocket, so the lock screen has to say enough by itself.
    func testTheLockScreenCarriesTheWalk() {
        open("going", "-ago", "7"); tap("Leave now"); see("Phone away, eyes up")
        XCUIDevice.shared.press(.home)
        // Pulling down from the top corner shows the lock screen without locking the phone.
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.001)).press(forDuration: 0.05, thenDragTo: home.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.8)))
        // iOS asks on the first walk and once more on the second. Until then the card is see-through.
        let allow = home.buttons.matching(NSPredicate(format: "label IN %@", ["Allow", "Always Allow"])).firstMatch
        if allow.waitForExistence(timeout: 5) { allow.tap() }
        for words in ["Lemons, basil, pasta", "Corner Market is coming up"] {
            let until = Date.now + 15; var seen = readable()
            while !seen.contains(words), Date.now < until { seen = readable() }
            XCTAssert(seen.contains(words), "The lock screen never said \u{201C}\(words)\u{201D}, only: \(seen)")
        }
        picture("7b-lock")
        app.activate(); tap("Change of plan")
    }
}

/// The real map and the real forecast. It needs a network and a simulator that has been told where it is, so it only runs when asked:
///   xcrun simctl location booted set 33.4484,-112.0740
///   TEST_RUNNER_LIVE=1 xcodebuild test -scheme SweetWalk -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:SweetWalkUITests/LiveTests
final class LiveTests: SweetWalkUITestCase {
    func testARealOffer() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["LIVE"] != nil, "Set TEST_RUNNER_LIVE=1 to ask the real map and the real forecast")
        app.launchArguments = ["-AppleLocale", "en_US", "-AppleLanguages", "(en)"]; app.launch()
        let sign = app.descendants(matching: .any).matching(NSPredicate(format: "label MATCHES %@", ".*, [0-9]+ minutes on foot")).firstMatch
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow While Using App"]
        // The first run ends on the start board, and one tap there at a real place.
        if button("Get started").waitForExistence(timeout: 5) {
            for name in ["Get started", "Skip intro", "Good food", "That gets me out", "No goals for me", "Ordering in", "Sounds good", "Looks good"] { tap(name) }; if button("No, my \(device) can choose").waitForExistence(timeout: 3) { tap("No, my \(device) can choose") }
            tap("Start my first walk"); tap("Find a walk"); when("Tomorrow")
            if allow.waitForExistence(timeout: 15) { allow.tap() }
            XCTAssert(sign.waitForExistence(timeout: 40)); picture("live-first"); tap("Back")
        }
        if button("Find a walk").waitForExistence(timeout: 5) {
            tap("What you're in the mood for"); app.textFields.firstMatch.typeText("tacos"); tap("Close"); tap("Find tacos"); when("Tomorrow")
            if allow.waitForExistence(timeout: 3) { allow.tap() }
        }
        XCTAssert(sign.waitForExistence(timeout: 40)); picture("live-sign")
        XCTAssertGreaterThanOrEqual(Int(sign.label.filter(\.isNumber))!, 5, "tacos round the corner aren't an outing")
        app.terminate(); app.launchArguments += ["-page", "receipt"]; app.launch(); see("Apple Maps"); see("US weather service"); picture("live-went-out")
    }
}

/// Apple's own checks: contrast, touch size, labels, clipped text and text that won't grow.
/// Nothing is let off by its name or for the board it's on. What's let off has something about it that gets checked right here, each time.
class AuditTestCase: SweetWalkUITestCase {
    override func setUp() async throws { try await super.setUp(); continueAfterFailure = true }
    private static let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
    /// Words that Apple's check says stop growing somewhere, with the height they have. It keeps measuring the ones that were there when it began, and those are gone once a larger size puts others in their place. So the ones that are there then get measured.
    private var doubted: [String: CGFloat] = [:], measures = false
    /// What shows large at a long press, by the mark that `ShowsLarge` puts on it along with the long press.
    private var large: [any XCUIElementSnapshot]?
    private func showsLarge(_ e: XCUIElement, only kind: XCUIElement.ElementType = .any) -> Bool {
        if large == nil {
            large = []; func look(_ it: any XCUIElementSnapshot) { if it.identifier == "shows-large" { large?.append(it) }; it.children.forEach(look) }
            if let all = try? app.snapshot() { look(all) }
        }
        let middle = CGPoint(x: e.frame.midX, y: e.frame.midY)
        return large!.contains { $0.frame.contains(middle) && (kind == .any || $0.elementType == kind) }
    }
    /// iOS draws the keyboard in a window of its own. It keeps three places for suggestions at the top, and an empty one has no name. We can't give it one.
    private func isTheKeyboards(_ e: XCUIElement) -> Bool {
        guard app.keyboards.firstMatch.exists else { return false }
        let frame = e.frame; func has(_ windows: XCUIElementQuery) -> Bool { windows.descendants(matching: e.elementType).allElementsBoundByIndex.contains { $0.frame == frame } }
        return has(app.windows.containing(.keyboard, identifier: nil)) && !has(app.windows.containing(.button, identifier: "Sweet Walk"))
    }
    /// Whether it's on the side of a sign that's kept ready behind the one in front. The tree has that side as well, but where it says it is, nobody can read it or touch it.
    private func isBehind(_ e: XCUIElement) -> Bool { app.frame.contains(CGPoint(x: e.frame.midX, y: e.frame.midY)) && !e.isHittable && !isReadable(e) }
    /// Whether it's the link to Apple's terms, which is on every map and has to stay the way Apple makes it. No other link is ever on a map: what's ours is beside it.
    private func isOnAMap(_ e: XCUIElement) -> Bool {
        e.elementType == .link && app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "A map of")).allElementsBoundByIndex.contains { $0.frame.contains(e.frame) }
    }
    /// Whether all of its words can be read off the screen.
    func isReadable(_ e: XCUIElement) -> Bool {
        func letters(_ words: String) -> String { words.lowercased().filter { $0.isLetter || $0.isNumber } }
        return letters(readable(e.frame.insetBy(dx: -6, dy: -6))).contains(letters(e.label))
    }
    /// The contrast between a word and what's behind it, the way WCAG counts it, measured on the screen. A few odd pixels at either end don't count.
    private func contrast(of word: XCUIElement) -> Double {
        let image = word.screenshot().image.cgImage!, all = image.width * image.height
        let page = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        page.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let bytes = UnsafeRawBufferPointer(start: page.data!, count: all * 4)
        func light(_ byte: UInt8) -> Double { let c = Double(byte) / 255; return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let lights = (0..<all).map { 0.2126 * light(bytes[$0 * 4]) + 0.7152 * light(bytes[$0 * 4 + 1]) + 0.0722 * light(bytes[$0 * 4 + 2]) }.sorted()
        return (lights[all * 49 / 50] + 0.05) / (lights[all / 50] + 0.05)
    }
    /// Only a few things are let off, each for a reason that isn't about our design.
    func isFine(_ issue: XCUIAccessibilityAuditIssue, on scene: String) -> Bool {
        if let e = issue.element, e.exists {
            // Some words can't grow: what stays put while a page scrolls, a number that has to fit its square, a picture that goes out as it is. A long press shows them large.
            if issue.auditType == .dynamicType, showsLarge(e) || isBehind(e) { return true }
            if issue.auditType == .dynamicType, measures, e.elementType == .staticText, issue.compactDescription.contains("partially") { doubted[e.label] = e.frame.height; return true }
            // The words in a picture are drawn smaller than they're set, and the check compares the one with the other.
            if issue.auditType == .textClipped, showsLarge(e, only: .image), isReadable(e) { return true }
            // A one-line field scrolls its text.
            if issue.auditType == .textClipped, e.elementType == .textField { return true }
            if issue.auditType == .sufficientElementDescription, isTheKeyboards(e) { return true }
            if isOnAMap(e) { return true }
            // Contrast can't be measured on something half behind the top bar or cut off by the bottom of the page. `audit(whole:)` scrolls to it next.
            // The board in front comes last.
            var page = (app.scrollViews.allElementsBoundByIndex.last ?? app).frame.insetBy(dx: 0, dy: 24)
            if let bar = ["Back", "Sweet Walk"].lazy.map({ self.button($0) }).first(where: \.exists) { page = page.intersection(CGRect(x: page.minX, y: bar.frame.maxY, width: page.width, height: 4000)) }
            if issue.auditType == .contrast, !page.contains(e.frame) { return true }
            // The check guesses which two colors there are, and in a letter as thin as a T it can guess wrong. Words have only those two, so here they get measured.
            if issue.auditType == .contrast, e.elementType == .staticText, contrast(of: e) >= 4.5 { return true }
        }
        print("AUDIT \(scene): \(issue.compactDescription) | \(issue.detailedDescription) | \(issue.element?.debugDescription.prefix(180) ?? "")")
        return false
    }
    /// Two of the checks make all the text larger and smaller, which moves a scrolled page under the other checks. So they go last.
    func check(_ scene: String) throws {
        let resizing: XCUIAccessibilityAuditType = [.dynamicType, .textClipped]
        for kind in [XCUIAccessibilityAuditType.all.subtracting(resizing), resizing] { large = nil; try inTime { try app.performAccessibilityAudit(for: kind) { self.isFine($0, on: scene) } } }
    }
    /// On a busy Mac the checks can run out of time. That says nothing about the page, so they get two more tries.
    private func inTime(_ checks: () throws -> Void) throws {
        for canWait in [true, true, false] { do { return try checks() } catch let late as NSError where canWait && late.domain.hasSuffix("accessibilityAudit") && late.code == -56 { continue } }
    }
    /// Does the checks, and then opens the same board at the largest text. Whatever was said to stop growing has to be there, and nearly twice as high or more.
    private func measuring(_ scene: String, _ checks: () throws -> Void) rethrows {
        doubted = [:]; measures = true; defer { measures = false }; try checks()
        guard !doubted.isEmpty else { return }
        app.launchArguments += Self.largest; app.launch(); _ = app.buttons.firstMatch.waitForExistence(timeout: 5); Thread.sleep(forTimeInterval: 0.8)
        // A long page only puts up what's near the screen.
        for _ in 0..<24 where !doubted.isEmpty {
            for (words, height) in doubted { let it = app.staticTexts[words].firstMatch; if it.exists {
                doubted[words] = nil; print("AUDIT \(scene): \u{201C}\(words)\u{201D} is \(height) high, and \(it.frame.height) at the largest text"); XCTAssertGreaterThan(it.frame.height, height * 1.8, "\(scene): \u{201C}\(words)\u{201D} hardly grows")
            } }
            if !doubted.isEmpty { app.swipeUp() }
        }
        XCTAssertEqual(doubted.keys.sorted(), [], "\(scene): not there at the largest text")
    }
    func audit(_ scenes: String..., with extra: [String] = []) throws {
        for scene in scenes {
            let name = extra.isEmpty ? scene : "\(scene) with a runner"
            open(scene, with: extra); _ = app.buttons.firstMatch.waitForExistence(timeout: 5); Thread.sleep(forTimeInterval: 0.8); try measuring(name) { try check(name) }
        }
    }
    /// Boards of practice. See `Staged.practices` for what each of them is in the middle of.
    func audit(practice names: String...) throws {
        for name in names {
            open("start", "-practice", name); _ = app.buttons.firstMatch.waitForExistence(timeout: 5); Thread.sleep(forTimeInterval: 0.8); try measuring("practice \(name)") { try check("practice \(name)") }
        }
    }
    func audit(whole page: String) throws {
        // A page that's still gliding gets measured in the wrong place, so let it stop.
        try measuring(page) { for _ in 0..<3 { Thread.sleep(forTimeInterval: 1.6); try check(page); app.swipeUp(velocity: .slow) } }
    }
}
final class AuditOffersTests: AuditTestCase {
    func testOffers() throws { try audit("start", "offer", "better", "going", "walking") }
    func testWhatTheySay() throws { try audit("all-known", "nobody-knows", "all-shut", "show-tonight", "show-next", "show-day", "no-times", "shut-after-all", "gone-after-all", "two-fit") }
}
final class AuditSetupTests: AuditTestCase {
    func testComingIn() throws { try audit("door", "guest", "picks") }
    func testHowItWorks() throws { try audit("first", "how", "how2", "how3") }
    func testFirstHalf() throws { try audit("tiles", "out", "wantsgoal", "pickgoal") }
    func testSecondHalf() throws { try audit("instead", "named", "kind", "ready"); try audit("ready", with: ["-runner", "plain"]) }
}
final class AuditEndingsTests: AuditTestCase { func testEndings() throws { try audit("paid", "swapped", "weather") } }
final class AuditTroubleTests: AuditTestCase { func testTrouble() throws { try audit("declined", "calledoff", "nearby", "nothing", "location", "lost") } }
final class AuditJoysTests: AuditTestCase {
    func testAsking() throws {
        open("asking"); see("What else gets you out?"); Thread.sleep(forTimeInterval: 0.8); try check("what else"); tap("Games & sport"); tap("Climbing"); Thread.sleep(forTimeInterval: 0.8); try check("what else, open")
    }
    /// Five things to tap stood on a plan for another day as soon as there was something to tell about the place.
    func testAPlanForAnotherDayHasFourThingsToTap() throws {
        open("stay-in", "-along", "-calendar", "closed"); for name in ["The view", "I'll go"] { let it = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch; XCTAssert(it.waitForExistence(timeout: 8), name); it.tap() }
        see("There's a lookout at the top."); Thread.sleep(forTimeInterval: 1)
        let all = app.buttons.allElementsBoundByIndex.filter { $0.exists && $0.isHittable }.map(\.label).filter { !Self.frame.contains($0) }
        XCTAssertEqual(all.sorted(), ["Invite a friend", "Change of plan", "Put it in my calendar", "What's there?"]); picture("plan-for-another-day")
    }
    func testBackOfSign() throws { open("offer"); tap("What's there?"); XCTAssert(button("Show the way").waitForExistence(timeout: 5)); Thread.sleep(forTimeInterval: 0.8); try check("back") }
    func testBetterPicks() throws { open("ready", "-runner", "plain", "-page", "gets"); see("This is all it would get:"); try audit(whole: "what it gets") }
}
final class AuditRunnerTests: AuditTestCase {
    func testTheirPage() throws { try audit("theirpage", "sayso", "askfirst", "ifyoupaid") }
    func testRunner() throws { try audit("offer", "waiting", "walking", "paid", with: ["-want", "dumplings", "-runner", "hostile"]) }
}
final class AuditPracticeTests: AuditTestCase {
    func testAnOrder() throws { try audit(practice: "open", "wet", "silent", "plan", "unpaid", "paid", "walk", "over") }
    func testTricks() throws {
        for (name, words) in [("tricks", "Or write your own"), ("stopped", "What it tried"), ("through", "What it tried"), ("mixed", "What it tried"), ("own", "What the page says"), ("trick-enough", "Come back tomorrow.")] {
            open("start", "-practice", name); see(words); try audit(whole: "practice \(name)")
        }
    }
}
final class AuditPagesTests: AuditTestCase {
    func open(page: String, _ words: String, _ extra: String...) throws { open("start", with: ["-answers", "-page", page] + extra); see(words); try audit(whole: page) }
    func testAsking() throws { try open(page: "when", "Leave between"); try open(page: "whenfor", "Leave between"); try open(page: "change", "Leave between"); try open(page: "mood", "From your list") }
    /// What it may see of their day: the two answers before and after a yes, the day by itself, the card for it after a no, and something that has landed on the plan.
    func testWhenTheyreFree() throws {
        try open(page: "when", "Leave between", "-calendar", "unasked"); try open(page: "when", "You're busy until", "-calendar", "yes", "-busy", "11-13,15-16.5"); try open(page: "limits", "When you're free", "-calendar", "refused")
        try open(page: "calendar", "Busy from", "-calendar", "yes", "-busy", "11-13,15-16.5")
        try audit("going", with: ["-want", "dumplings", "-calendar", "yes", "-busy", "12.5"])
    }
    func testYou() throws { try open(page: "you", "Goals"); try open(page: "calendar", "See them as a list"); try open(page: "walks", "Where you've been"); try open(page: "goals", "You set the weekly number."); try open(page: "limits", "weather warning") }
    func testPrivacy() throws { try open(page: "privacy", "written down before it went"); see("Our privacy policy"); try open(page: "receipt", "was told who you are") }
    /// With a runner there's more on each of these.
    func testPrivacyWithARunner() throws {
        try open(page: "you", "Goals", "-runner", "plain"); try open(page: "budget", "The most your helper may spend", "-runner", "plain"); try open(page: "privacy", "Who picks your walks", "-runner", "plain"); try open(page: "gets", "The next message", "-runner", "plain"); try open(page: "helper", "It never does this", "-runner", "plain")
        open("waiting", "-want", "dumplings", "-runner", "hostile", "-page", "errands"); see("Stopped"); try audit(whole: "what it did")
    }
    /// The board to sign in, for everything that takes an account, and the pages about one.
    func testAccount() throws {
        for page in ["signin", "signinhelper", "signinfriends", "betterplans"] { try open(page: page, "Continue with Apple", "-account", "out") }; try open(page: "stored", "Orders: 8 days.", "-account", "out"); try open(page: "account", "on your 2 devices together", "-account", "two"); try open(page: "account", "has a new key", "-account", "key"); try open(page: "deleteaccount", "Gone for good", "-account", "two")
    }
    /// Every page with a map on it, with a long way and with a short one.
    func testMaps() throws {
        for (page, words) in [(["you"], "Goals"), (["places"], "A regular, "), (["place", "-want", "pond"], "What you went for"), (["place", "-want", "bread"], "What you went for")] { open("start", with: ["-page"] + page); see(words); try audit(whole: page.joined(separator: " ")) }
        for want in ["pond", "bread"] { open("offer", with: ["-turned", "-want", want]); see("Show the way"); try audit(whole: ["back", want].joined(separator: " ")) }
    }
    func testPlacesAndJoys() throws { try open(page: "insteadof", "Pick as many as you like"); try open(page: "places", "A regular, "); try open(page: "wishes", "Two Scoops", "-wishes"); try open(page: "place", "What you went for"); try open(page: "joys", "Books & art"); try open(page: "joys", "Tap a kind", "-tile", "games"); try open(page: "labels", "My labels"); open("paid", "-page", "newlabels"); see("A new label"); try audit(whole: "a new label") }
    func testFriendsAndSharing() throws { try open(page: "friends", "Say sweet"); try open(page: "share", "On the poster") }
    func testAddingAndLettingGo() throws {
        try open(page: "friends", "Add a friend", "-friends", "nobody"); try open(page: "friends", "Hello from Sam", "-friends", "invited"); try open(page: "friends", "Priya asked you along", "-friends", "asked"); try open(page: "friends", "No signal", "-friends", "away")
        try open(page: "friends", "Maya said yes to your link", "-friends", "joined"); try open(page: "friends", "Used up", "-friends", "used", "-link", "sams"); try open(page: "friends", "It works for a week", "-friends", "away", "-link", "sams"); try open(page: "friends", "Your own link", "-link", "own")
        try open(page: "people", "Share my friend link"); try open(page: "friend", "Find a walk with Maya"); try open(page: "letgo", "Maya isn't told"); try open(page: "addfriend", "Share my friend link"); try open(page: "me", "What do your friends call you?")
    }
}

final class FitTests: AuditTestCase {
    /// The brightness of every pixel in a button.
    func look(of button: XCUIElement) -> [Int] {
        Thread.sleep(forTimeInterval: 0.8)
        let image = button.screenshot().image.cgImage!, page = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
        page.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return UnsafeRawBufferPointer(start: page.data!, count: image.width * image.height).map(Int.init)
    }
    func large(_ main: KeyValuePairs<String, String>, practice: Bool = false) {
        for (scene, name) in main {
            open(practice ? "start" : scene, with: (practice ? ["-practice", scene] : []) + ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
            XCTAssert(button(name).waitForExistence(timeout: 5), "\(scene): \(name)")
            let bar = button("Friends"), before = bar.exists ? look(of: bar) : nil
            // Five things it tried, in the largest words there are, take more than four screens.
            for _ in 0..<12 where !canHit(button(name)) { app.swipeUp() }
            picture(practice ? "large-practice-\(scene)" : "large-\(scene)"); XCTAssert(canHit(button(name)), "\(scene): can't reach \(name)")
            if let before { XCTAssertLessThan(zip(before, look(of: bar)).filter { abs($0 - $1) > 40 }.count, 40, "\(scene): something shows through the top buttons") }
        }
    }
    func testTheLargestTextOnSigns() { large(["door": "Use as a guest", "guest": "Sign in instead", "picks": "No, my \(device) can choose", "first": "Get started", "how": "Next", "tiles": "Skip for now", "out": "Those get me out", "wantsgoal": "No goals for me", "pickgoal": "No goals for me", "instead": "Sounds good", "named": "Sounds good", "kind": "Looks good", "ready": "Start my first walk", "start": "Find a walk", "offer": "I'll go at 12:30", "better": "Not today", "going": "Leave now", "walking": "I'm there"]) }
    /// The way on is there before anybody has scrolled. The first board ended with its sentence, and nothing said that there was a button under it.
    func testTheWayOnIsInSightAtTheLargestText() {
        for (scene, name) in ["door": "Use as a guest", "guest": "Continue as a guest", "picks": "Yes, help me choose", "first": "Get started", "how": "Next", "how2": "Next", "how3": "Got it, my turn", "tiles": "Skip for now", "wantsgoal": "No goals for me", "pickgoal": "No goals for me", "instead": "Sounds good", "named": "Sounds good", "kind": "Looks good", "ready": "Start my first walk"] as KeyValuePairs {
            open(scene, with: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]); XCTAssert(button(name).waitForExistence(timeout: 5), "\(scene): \(name)"); Thread.sleep(forTimeInterval: 1)
            XCTAssert(canHit(button(name)) && button(name).frame.maxY <= app.frame.maxY, "\(scene): \(name) is out of sight, at \(button(name).frame)")
        }
    }
    /// The first board and the last, in both languages. The board before the last has a yes to somebody who helps to pick, so who that is has to be in sight above it, and not only the button.
    func testTheFirstAndTheLastButtonAreInSightAtTheLargestText() {
        for (tongue, start, go, yes, past, stay) in [("en", "Get started", "Start my first walk", "Yes, help me choose", "Use as a guest", "Continue as a guest"), ("es", "Empezar", "Empezar mi primer paseo", "Sí, ayúdame a elegir", "Usar sin cuenta", "Seguir sin cuenta")] {
            let size = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL", "-AppleLanguages", "(\(tongue))", "-AppleLocale", "\(tongue)_US"]
            for (scene, extra, name) in [("door", [], past), ("guest", [], stay), ("first", [], start), ("ready", [], go), ("ready", ["-runner", "plain"], yes)] as [(String, [String], String)] {
                open(scene, with: extra + size); XCTAssert(button(name).waitForExistence(timeout: 5), "\(tongue), \(scene): \(name)"); Thread.sleep(forTimeInterval: 1); picture("in-sight-\(tongue)-\(scene)\(extra.isEmpty ? "" : "-asks")")
                XCTAssert(canHit(button(name)) && button(name).frame.maxY <= app.frame.maxY, "\(tongue), \(scene): \(name) is out of sight, at \(button(name).frame)")
                guard !extra.isEmpty else { continue }
                let who = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'DeepSeek'")).firstMatch; XCTAssert(who.exists, "\(tongue): nothing says who picks"); XCTAssertLessThan(who.frame.minY, button(name).frame.minY - 60, "\(tongue): who picks isn't in sight")
            }
        }
    }
    /// STAY IN at the largest text says when it's better before anybody scrolls. Of the first good time only the rays and the chevron were above the bar.
    func testTheFirstGoodTimeIsInSightAtTheLargestText() {
        open("stay-in", with: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]); let first = app.buttons.matching(NSPredicate(format: "label MATCHES %@", ".*\\d{1,2}:\\d\\d.*")).firstMatch, bar = button("Friends")
        XCTAssert(first.waitForExistence(timeout: 8)); Thread.sleep(forTimeInterval: 1); picture("in-sight-stay-in"); XCTAssertGreaterThan(bar.frame.minY - first.frame.minY, 70, "the first good time begins at \(first.frame.minY), and the bar at \(bar.frame.minY)")
    }
    /// The words beside "Back" say how far and when, and "when" comes last. They were cut off with larger text, and by bike with the usual text too.
    func testTheWordsBesideBackAreWhole() throws {
        let hands = Fingers(test: self)
        for size in ["L", "XXXL", "AccessibilityXXXL"] {
            open("start", with: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + size]); for name in ["Bike", "Find a walk"] { try hands.tap(name) }; when("Tomorrow")
            let it = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND identifier == 'shows-large'", "Up to 25 minutes by bike, tomorrow from \(Journey.clock(8))")).firstMatch
            XCTAssert(it.waitForExistence(timeout: 10), size); Thread.sleep(forTimeInterval: 1); picture("beside-back-\(size)")
            XCTAssert(isReadable(it), "\(size): only \u{201C}\(readable(it.frame.insetBy(dx: -6, dy: -6)))\u{201D} can be read"); XCTAssertGreaterThan(it.frame.minX, button("Back").frame.maxX, size); XCTAssertLessThan(it.frame.maxX, app.frame.maxX, size)
        }
    }
    /// What only grows so far shows large while a finger is on it, and letting go somewhere else does nothing.
    func testALongPressShowsLarge() {
        let size = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        /// What it says large can't be asked for, so somebody has to look at the screen in the meantime.
        func press(_ name: String, _ scene: String, _ extra: String...) {
            open(scene, with: extra + size); let it = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ AND identifier == 'shows-large'", name)).firstMatch; reach(it, name)
            Thread.sleep(forTimeInterval: 1); print("PRESSING \(name)"); it.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 5, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))); XCTAssert(it.exists, name)
        }
        press("Later", "asking"); press("The picture", "start", "-answers", "-page", "share")
        for name in ["Monday, Tuesday", ", no walk"] { press(name, "start", "-answers", "-page", "calendar") }
        press("Lucky Fold", "start", "-answers", "-page", "places")
    }
    func testTheLargestTextOnTheRest() { large(["paid": "Share it", "asking": "Later", "nothing": "After dark is fine", "weather": "Go anyway", "declined": "I'll go after all"]) }
    func testTheLargestTextOnWhatsDoneAhead() { large(["didyou": "Open it again", "gotaspot": "No, show me other plans", "byphone": "Call (503) 555-0142", "theysaid": "No answer yet", "noanswer": "They answered", "calloff": "Drop the plan", "ordered": "Leave now", "onlythey": "Drop the plan", "taken": "Go without a table", "askthem": "Show the way", "yourtable": "I'm there", "stillheld": "I'll go after all"]) }
    /// The price and the yes to it are in sight together before anybody scrolls, and so is what to say at the counter.
    func testTheLargestTextOnTheLastLook() throws {
        let size = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        for (scene, extra, says, name) in [("going", ["-want", "dumplings", "-runner", "plain", "-page", "lastlook"], "$9.50 at Lucky Fold", "Have it ready, $9.50"), ("going", ["-want", "dumplings", "-runner", "square-theirs", "-page", "lastlook"], "$9.50 at Lucky Fold", "Have it ready, $9.50"), ("dearer", [], "It's now $10.50 at Lucky Fold", "Yes, $10.50 is fine")] {
            open(scene, with: extra + size); XCTAssert(button(name).waitForExistence(timeout: 8), "\(scene): \(name)"); Thread.sleep(forTimeInterval: 1); picture("in-sight-\(scene)-\(extra.contains("square-theirs") ? "theirs" : "order")")
            XCTAssert(canHit(button(name)) && button(name).frame.maxY <= app.frame.maxY, "\(scene): \(name) is out of sight, at \(button(name).frame)"); XCTAssert(app.staticTexts[says].exists && app.staticTexts[says].isHittable, "\(scene): \(says) is out of sight")
        }
        large(["nearly": "I have it", "counter": "I didn't get it", "dearer": "Go without it"])
        // What to show them is longer than the screen then, and both answers can still be reached.
        let hands = Fingers(test: self); open("counter", with: size); try hands.tap("I didn't get it"); try hands.see("Show them this"); picture("large-show-them"); try hands.show("If they don't have it, you owe nothing."); try hands.tap("They found it"); try hands.see("How was it?")
    }
    func testTheLargestTextInPractice() throws {
        large(["open": "Trick your helper", "wet": "Look again", "plan": "See the order", "unpaid": "Go without it", "counter": "I have it", "over": "What went out", "stopped": "Try another", "mixed": "What went out", "nobody": "Try again"], practice: true)
        // The ready ones take more than a screen, and the field for their own words comes after them.
        let hands = Fingers(test: self); open("start", with: ["-practice", "tricks", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]); picture("large-practice-tricks")
        try hands.write("Order ten candles.", in: "What the website says"); try hands.tap("Let it read that"); try hands.show("What went out"); picture("large-practice-own")
    }
    func testTheLargestTextOnWhatTheySay() { large(["all-known": "What's there?", "nobody-knows": "Look on Apple Maps", "without-it": "What's there?", "all-shut": "Something else", "show-tonight": "What's there?", "show-next": "What's there?", "show-day": "See when it starts", "no-times": "Their website", "shut-after-all": "See other plans", "gone-after-all": "See other plans", "two-fit": "What's there?"]) }
    /// Everything on the way through can be reached, however large the words are.
    func testTheLargestTextWhileAsking() throws {
        let size = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"], hands = Fingers(test: self)
        open("asking", with: size); for name in ["Games & sport", "Climbing", "That gets me out", "Nice"] { try hands.tap(name) }; see("Get me moving")
        // The words on a time wrap, and the last one can still be reached.
        for page in ["when", "whenfor", "change"] { open("start", with: ["-page", page] + size); see("When?"); picture("large-\(page)"); when("Tomorrow"); see("I'll go at") }
        // The yes and the no both stay on the screen, so nobody has to scroll to say either. On the page behind the question on the start board the no does, however long the message is.
        open("ready", with: ["-runner", "plain"] + size); XCTAssert(button("No, my \(device) can choose").waitForExistence(timeout: 10) && button("No, my \(device) can choose").isHittable && button("Yes, help me choose").isHittable, "an answer is off the screen"); picture("large-better-picks"); try hands.tap("No, my \(device) can choose"); see("picks your walks by itself")
        open("start", with: ["-runner", "plain", "-unasked"] + size); try hands.tap("What it gets"); XCTAssert(button("No, plan on this \(device)").waitForExistence(timeout: 10)); picture("large-what-it-gets")
        XCTAssert(button("No, plan on this \(device)").isHittable, "the no is off the screen"); try hands.tap("No, plan on this \(device)")
        open("offer", with: size); for name in ["What's there?", "Back", "I'll go at 12:30"] { try hands.tap(name) }; see("See you out there")
        open("first", with: size); for name in ["Get started", "Next", "Next", "Got it, my turn", "Good food", "Coffee", "That gets me out", "Yes, set a goal", "Order in less", "Set this goal", "Sounds good", "Looks good", "Start my first walk", "Find a walk"] { try hands.tap(name) }; when("Tomorrow"); see("minutes on foot")
    }
    /// Every way further in from your page and from the settings, and the way back.
    func testTheLargestTextBehindYou() throws {
        let hands = Fingers(test: self); open("start", with: ["-page", "you", "-runner", "plain", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]); see("Goals"); picture("large-you")
        for (door, inside) in [("My places", "A regular"), ("Want to go", "A place you've heard about"), ("My labels", "My labels")] { _ = try hands.tap(beginning: door); see(inside); picture("large-\(door)"); try hands.tap("Back") }
        try hands.tap("Settings"); see("What we suggest"); picture("large-settings")
        for (door, inside) in [("My kind of walk", "weather warning"), ("What gets me out", "Books & art"), ("Instead of", "Pick as many as you like"), ("Better picks", "Show me the note"), ("My helper", "It never does this"), ("My data", "written down before it went")] { _ = try hands.tap(beginning: door); see(inside); picture("large-\(door)"); try hands.tap("Back") }
    }
    /// The last tile opens below all the others, and comes into sight by itself, down to its field.
    func testATileOpensIntoSight() {
        open("out"); tap("Games & sport"); let field = app.textFields["Type your own"]; XCTAssert(field.waitForExistence(timeout: 5)); Thread.sleep(forTimeInterval: 1.2); picture("last-tile")
        XCTAssert(field.isHittable && field.frame.maxY <= button("Those get me out").frame.minY + 1, "the field is at \(field.frame)")
    }
}
