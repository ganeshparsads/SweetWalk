import Synchronization
import XCTest

/// Hands and eyes for somebody who has never seen the app: a language model that's being a person, one step at a time.
///   node test/hands.mjs maya start      starts this, in a simulator of its own
///   node test/hands.mjs maya tap "…"    leaves one thing to do in a folder, and waits there for what was seen
/// This does what it's told and says all that's there. Which of it a person could see, and what somebody meant by a name, is decided in test/hands.mjs, where every case has a test.
/// Nothing is put into the app. Language, text size and place are the simulator's own, and iOS's questions wait for whoever holds the phone.
/// It isn't a SweetWalkUITestCase, because those open the app once before anything else, and here somebody opens it for the first time.
@MainActor final class HandsTests: XCTestCase {
    private struct Ask: Decodable { var id: String, step: Int, act: String, on: String?, at: [Double]?, to: [Double]?, words: String?, seconds: Double?, picture: String? }
    private struct Answer: Encodable { var id: String, look: Look, changed: Double?, heard: [String], trouble: [String] }
    /// What's in front, and what iOS has laid over it.
    private struct Look: Encodable, Equatable { var front: String, screen: [Double], tree: Thing?, above: [Thing] }
    private struct Thing: Encodable, Equatable {
        var kind: String, words: String, value: String, hint: String, mark: String, isOn: Bool, isChosen: Bool, at: [Double], inside: [Thing]
        @MainActor init(_ it: any XCUIElementSnapshot) {
            kind = HandsTests.kinds[it.elementType] ?? "other"; words = it.label; mark = it.identifier; hint = it.placeholderValue ?? ""
            value = it.value as? String ?? (it.value as? NSNumber)?.stringValue ?? ""; isOn = it.isEnabled; isChosen = it.isSelected; at = Self.place(it.frame)
            inside = it.children.map { Thing($0) }
        }
        /// Something that's nowhere has a frame without an end, and no JSON can say that.
        static func place(_ it: CGRect) -> [Double] { [it.minX, it.minY, it.width, it.height].map { $0.isFinite ? (Double($0) * 10).rounded() / 10 : 0 } }
    }
    private static let kinds: [XCUIElement.ElementType: String] = [
        .button: "button", .link: "link", .switch: "switch", .toggle: "switch", .slider: "slider", .stepper: "stepper", .icon: "icon", .key: "key", .menuItem: "menu item", .tab: "tab", .pickerWheel: "wheel", .cell: "row",
        .textField: "field", .secureTextField: "field", .searchField: "field", .textView: "field", .staticText: "text", .image: "picture",
        .alert: "alert", .sheet: "sheet", .popover: "popover", .keyboard: "keyboard", .statusBar: "status bar",
    ]

    private let app = XCUIApplication(), home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    /// Where a tap in the app can lead.
    private let others = ["com.apple.mobilesafari", "com.apple.SafariViewService", "com.apple.Maps", "com.apple.mobilecal", "com.apple.MobileSMS", "com.apple.mobilemail", "com.apple.Preferences", "com.apple.AuthKitUIService"].map { XCUIApplication(bundleIdentifier: $0) }
    private var front: XCUIApplication { ([app] + others).first { $0.state == .runningForeground } ?? home }
    /// What Apple's tool couldn't do. It goes into the record, and the walk goes on: somebody whose tap did nothing taps again.
    private let trouble = Mutex<[String]>([])
    nonisolated override func record(_ issue: XCTIssue) { let words = issue.compactDescription; trouble.withLock { $0.append(words) } }

    func testHands() throws {
        guard let path = ProcessInfo.processInfo.environment["HANDS"] else { throw XCTSkip("node test/hands.mjs starts this one") }
        let folder = URL(filePath: path), asked = folder.appending(path: "ask.json"), long: TimeInterval = 30 * 60
        // Apple's tool answers a question of iOS's by itself when it's in the way of a tap. That's for whoever holds the phone to do.
        addUIInterruptionMonitor(withDescription: "It's their question") { _ in true }
        var heard = Date.now, waiting: (step: Int, from: Date, seen: Look)?
        // Whoever started this may be gone. The simulator isn't held for them forever.
        while Date.now.timeIntervalSince(heard) < long {
            guard let data = try? Data(contentsOf: asked), let ask = try? JSONDecoder().decode(Ask.self, from: data) else {
                Thread.sleep(forTimeInterval: 0.03); RunLoop.current.run(until: .now)
                // What comes while somebody is still thinking is written down too, with how long after their step it came.
                if let it = waiting, Date.now.timeIntervalSince(it.from) > 60 { waiting = nil } else if let it = waiting, recent(0.5) != it.seen { waiting = nil; try note(["step": Double(it.step), "later": Date.now.timeIntervalSince(it.from)], in: folder) }
                continue
            }
            try FileManager.default.removeItem(at: asked); trouble.withLock { $0 = [] }
            // Without a picture it's only a glance, to find what somebody means.
            let before = recent(ask.picture == nil ? 0.2 : 0.7), from = Date.now, said = act(ask), (seen, changed) = ask.picture == nil ? (before, nil) : rest(from: before, since: from, ask)
            if let name = ask.picture { try picture().write(to: folder.appending(path: name)) }
            try JSONEncoder().encode(Answer(id: ask.id, look: seen, changed: changed, heard: said, trouble: trouble.withLock { $0 })).write(to: folder.appending(path: "answer.json"), options: .atomic)
            if ask.act == "end" { return }
            heard = .now; if ask.act != "look" { waiting = (ask.step, from, seen) }
        }
    }

    private func act(_ ask: Ask) -> [String] {
        switch ask.act {
        case "look", "wait", "end": break
        case "tap": point(ask.at, ask.on).tap()
        // It rests at the end, so the page stops where the finger does and nothing flies past.
        case "drag": point(ask.at, ask.on).press(forDuration: 0.05, thenDragTo: point(ask.to, ask.on), withVelocity: .default, thenHoldForDuration: 0.1)
        case "type": part(ask.on).typeText(ask.words ?? "")
        case "leave": XCUIDevice.shared.press(.home)
        case "open": app.activate()
        case "hear": do { return try hear() } catch { let why = "\(error)"; trouble.withLock { $0.append(why) } }
        default: trouble.withLock { $0.append("Nobody knows how to \(ask.act)") }
        }
        return []
    }
    /// A question of iOS's is answered on the question itself. For Apple's tool everything else is in the way of it.
    private func part(_ on: String?) -> XCUIElement { on == "alert" ? home.alerts.firstMatch : on == "home" ? home : front }
    private func point(_ at: [Double]?, _ on: String?) -> XCUICoordinate {
        let it = part(on), corner = it.frame.origin, at = at ?? [0, 0]
        return it.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: at[0] - corner.x, dy: at[1] - corner.y))
    }

    private var latest: (at: Date, look: Look)?
    /// A look costs Apple's tool a moment, so one that's this new counts again.
    private func recent(_ seconds: TimeInterval) -> Look { if let it = latest, Date.now.timeIntervalSince(it.at) < seconds { return it.look }; return look() }
    private func look() -> Look {
        let it = front, all = try? it.snapshot(), system = it === home ? all : try? home.snapshot()
        let seen = Look(front: it === app ? "app" : it === home ? "home" : "other", screen: Array(Thing.place((system ?? all)?.frame ?? .zero).suffix(2)), tree: all.map { Thing($0) }, above: system.map(over) ?? [])
        latest = (.now, seen); return seen
    }
    /// A question, a note that slides in at the top, and the way back that iOS puts beside the clock.
    private func over(_ it: any XCUIElementSnapshot) -> [Thing] { it.elementType == .alert || ["NotificationShortLookView", "breadcrumb"].contains(it.identifier) ? [Thing(it)] : it.children.flatMap(over) }
    /// Looks until something has changed and stands still, and no longer than somebody would before they go on. It also says how long the first change took, if there was one by then.
    private func rest(from before: Look, since: Date, _ ask: Ask) -> (Look, Double?) {
        var last = look(), changed = last == before ? nil : Date.now.timeIntervalSince(since); let waits = ask.act == "wait", until = Date.now + (waits ? ask.seconds ?? 0 : 1.5)
        while Date.now < until {
            Thread.sleep(forTimeInterval: waits ? 0.2 : 0.05); RunLoop.current.run(until: .now); let now = look()
            if changed == nil, now != before { changed = Date.now.timeIntervalSince(since) }
            // Whoever only looks has nothing to wait for but that it stands still.
            if !waits, changed != nil || ask.act == "look", now == last { return (now, changed) }
            last = now
        }
        return (last, changed)
    }
    /// One pixel for a point, so a place in the picture is the place to tap.
    private func picture() -> Data {
        let screen = XCUIScreen.main.screenshot().image, one = UIGraphicsImageRendererFormat(); one.scale = 1
        return UIGraphicsImageRenderer(size: screen.size, format: one).pngData { $0.cgContext.interpolationQuality = .high; screen.draw(in: CGRect(origin: .zero, size: screen.size)) }
    }
    /// The real VoiceOver, from the first thing on the screen until it says the same twice. That's slow, and the page moves along with it.
    private func hear() throws -> [String] {
        let voice = XCUIDevice.shared.voiceOverService; try voice.enable(); defer { try? voice.disable() }
        var said = [try voice.currentSpeech().utterance]
        while said.count < 80, let next = try? voice.moveForward().utterance, next != said.last { said.append(next) }
        return said
    }
    private func note(_ line: [String: Double], in folder: URL) throws {
        let book = try FileHandle(forWritingTo: folder.appending(path: "record.jsonl")); defer { try? book.close() }
        try book.seekToEnd(); try book.write(contentsOf: JSONEncoder().encode(line) + Data("\n".utf8))
    }
}
