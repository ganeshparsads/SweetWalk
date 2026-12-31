import BackgroundTasks
import CoreLocation
import SweetWalkCore
import EventKit
import EventKitUI
import UIKit
import UserNotifications

/// Changing the calendar, a notification or the Lock Screen card waits for another part of iOS to answer. That's usually instant, but it once froze the whole screen for minutes.
/// So those wait their turn here, one after another, and never where the screen is drawn. `test/screen.test.mjs` finds any that don't.
enum Errand {
    private static let line = DispatchQueue(label: "errands", qos: .userInitiated)
    static func run(_ job: @escaping @Sendable () -> Void) { line.async(execute: job) }
    /// The same for whoever needs to know what came of it.
    static func ask<Answer: Sendable>(_ job: @escaping @Sendable () -> Answer) async -> Answer { await withCheckedContinuation { answer in run { answer.resume(returning: job()) } } }
}

/// What the phone itself knows. None of this is sent anywhere from here.
struct OnPhone: Sendable {
    /// Whether it may know where it is, without asking anybody.
    var knowsWhere: Bool { answer == true }
    /// What they've said about that. Nil until they have.
    private var answer: Bool? {
        switch CLLocationManager().authorizationStatus { case .notDetermined: nil; case .authorizedWhenInUse, .authorizedAlways: true; default: false }
    }
    func here() async throws -> Here {
        let session = CLServiceSession(authorization: .whenInUse)
        defer { session.invalidate() }
        let last = knowsWhere ? CLLocationManager().location : nil
        // Where it was a minute ago is near enough, and then nobody waits at all.
        if let last, last.old <= Fix.fresh, 0...100 ~= last.horizontalAccuracy { return Here(last) }
        let (news, say) = AsyncStream<Fix.News>.makeStream()
        // Whoever says "Allow Once" is asked again the next time the app is opened. Whether there's an answer is something the permission itself can tell,
        // so nobody waits for the next update to say it.
        let asking = Task {
            if answer == nil { say.yield(.asking); repeat { try await Task.sleep(for: .milliseconds(200)) } while answer == nil }
            say.yield(answer == true ? .answered : .refused)
        }
        let listening = Task {
            for try await update in CLLocationUpdate.liveUpdates() {
                if update.authorizationDenied || update.authorizationRestricted || update.authorizationDeniedGlobally { say.yield(.refused) }
                else if let spot = update.location { say.yield(.at(spot.fix, old: spot.old)) }
            }
        }
        defer { asking.cancel(); listening.cancel(); say.finish() }
        // Somebody who's been on a bus since then would be told about where they got on.
        guard let fix = await Fix.best(of: news, last: last.flatMap { $0.old < Fix.holds ? $0.fix : nil }) else { throw answer == false ? Trouble.noLocation : .noFix }
        return Here(latitude: fix.at.latitude, longitude: fix.at.longitude)
    }

    // MARK: Calendar

    var readsCalendar: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }
    func askForCalendar() async -> Bool { (try? await EKEventStore().requestFullAccessToEvents()) ?? false }
    /// Only when that is, and never what. The events of their walks aren't among them, and that's so by their names in there, because they may have moved one.
    func busy(_ span: DateInterval, besides plans: [Noted] = []) async -> [DateInterval] {
        guard readsCalendar else { return [] }
        let store = EKEventStore(), all = store.events(matching: store.predicateForEvents(withStart: span.start, end: span.end, calendars: nil))
        let own = plans.compactMap(\.name).compactMap { name in all.first { $0.eventIdentifier == name } }, others = all.filter { one in !own.contains { $0 === one } }.compactMap { Event($0).takes }
        return plans.filter { plan in !own.contains { $0.eventIdentifier == plan.name } }.reduce(others) { $1.besides($0) }
    }

    // MARK: Notifications

    /// The numbered ones are the teaser of the days after the next one, because the word for each day is set ahead, and what's said about the walks after the next one.
    enum Kind: String, CaseIterable { case nudge, weather, arrival, teaser, teaser2, teaser3, teaser4, clash, nudge2, nudge3, nudge4, weather2, weather3, weather4, clash2, clash3, clash4
        /// Walks that were planned for them while the app was shut, and the day before the free days end.
        case planned, charge
        /// The helper has ordered something that nobody tapped for.
        case ordered
        /// How a call that was made for them went.
        case call
        /// What's said about each walk they've planned, the next one first. The ones after those get their place once there's one free.
        static let nudges: [Kind] = [.nudge, .nudge2, .nudge3, .nudge4], warnings: [Kind] = [.weather, .weather2, .weather3, .weather4], clashes: [Kind] = [.clash, .clash2, .clash3, .clash4]
        /// The words nobody asked for, the next one first. They're as many as the app says without an answer.
        static let teasers: [Kind] = [.teaser, .teaser2, .teaser3, .teaser4]
    }
    /// The buttons below everything of one kind. iOS keeps one list for the whole app, and hands it over on a thread of its own, so these go in beside the others right there. It's an errand of its own, and whatever stands in line behind it finds them in there.
    private static func putIn(_ kind: String, _ buttons: [(name: String, words: String, opens: Bool)], unseen: String = "") {
        Errand.run {
            let areIn = DispatchSemaphore(value: 0)
            UNUserNotificationCenter.current().getNotificationCategories { has in
                let actions = buttons.map { UNNotificationAction(identifier: $0.name, title: $0.words, options: $0.opens ? .foreground : []) }
                let new = UNNotificationCategory(identifier: kind, actions: actions, intentIdentifiers: [], hiddenPreviewsBodyPlaceholder: unseen, options: [])
                UNUserNotificationCenter.current().setNotificationCategories(has.filter { $0.identifier != kind }.union([new])); areIn.signal()
            }
            areIn.wait()
        }
    }
    /// Which walk a notification is about.
    static let about = "about"
    /// What they've already said about that, without asking anybody.
    func mayNotify() async -> Bool { await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized }
    func saidToNotices() async -> Lets.Leave { await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .notDetermined ? .unasked : mayNotify() ? .yes : .no }
    func askToNotify() async -> Bool { (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false }
    func notify(_ kind: Kind, _ note: Words.Note, at date: Date) {
        guard date > .now else { return }
        if !note.answers.isEmpty { Self.putIn(kind.rawValue, note.answers.map { ($0.reply.rawValue, $0.words, $0.opens) }) }
        Errand.run {
            let content = UNMutableNotificationContent(), center = UNUserNotificationCenter.current()
            content.title = note.title; content.body = note.body; if let from = note.subtitle { content.subtitle = from }
            if let about = note.about { content.userInfo = [Self.about: about.uuidString] }
            if !note.answers.isEmpty { content.categoryIdentifier = kind.rawValue }
            // Weather that may change again is worth a line on the lock screen, and no noise.
            if Kind.warnings.contains(kind) { content.interruptionLevel = .passive } else { content.sound = .default }
            #if DEBUG
            NSLog("%@", (["SET", kind.rawValue, date.formatted(.iso8601), note.title, note.subtitle, note.body].compactMap(\.self) + note.answers.map(\.words)).joined(separator: " | "))
            #endif
            center.add(UNNotificationRequest(identifier: kind.rawValue, content: content, trigger: Self.trigger(for: kind, at: date)))
        }
    }
    /// With the time zone it's for that moment, wherever they've traveled to by then.
    private static func trigger(for kind: Kind, at date: Date) -> UNNotificationTrigger {
        #if DEBUG
        if ringsSoon, !Kind.teasers.dropFirst().contains(kind) { return UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false) }
        #endif
        return UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents([.timeZone, .year, .month, .day, .hour, .minute, .second], from: date), repeats: false)
    }
    #if DEBUG
    /// For trying it out on a simulator, where iOS wakes nobody and a word for tomorrow takes until tomorrow: `-look 8` looks by itself eight seconds after the start, and with `-soon` the next word of each kind comes after ten.
    static var wakesItself: Duration? { let said = ProcessInfo.processInfo.arguments; return said.firstIndex(of: "-look").map { i in .seconds(said.dropFirst(i + 1).first.flatMap(Double.init) ?? 0) } }
    static var ringsSoon: Bool { ProcessInfo.processInfo.arguments.contains("-soon") }
    #if targetEnvironment(simulator)
    /// `-day 9-12,14-15.5` puts that into the simulator's own calendar for today, in place of what it put there the last time. No copy that runs on anybody's phone has this.
    func fillTheDay() async {
        let said = ProcessInfo.processInfo.arguments, kept = UserDefaults.standard, list = "made-up"; guard let i = said.firstIndex(of: "-day"), readsCalendar else { return }
        for name in kept.stringArray(forKey: list) ?? [] { _ = await remove(name) }
        var new: [String] = []
        for one in Staged.busy(said.dropFirst(i + 1).first, on: Calendar.current.startOfDay(for: .now)) { if let name = await write(Entry(title: "Dentist", place: "", at: Dot(0, 0), from: one.start, to: one.end, note: ""), over: nil) { new.append(name) } }
        kept.set(new, forKey: list)
    }
    #endif
    #endif
    func cancel(_ kinds: Kind...) { Errand.run { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: kinds.map(\.rawValue)) } }
    /// Takes those that have come already off the lock screen. Whoever has the app open doesn't need to be told any more.
    func clear(_ kinds: Kind...) { Errand.run { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: kinds.map(\.rawValue)) } }

    // MARK: Into a pocket

    /// iOS stops an app soon after the phone's put away, which is just when an order has to go in. This gets it about half a minute more.
    @MainActor func linger() -> Pocket { Pocket() }
    @MainActor final class Pocket {
        private var id = UIBackgroundTaskIdentifier.invalid
        fileprivate init() { id = UIApplication.shared.beginBackgroundTask { [weak self] in self?.done() } }
        func done() { UIApplication.shared.endBackgroundTask(id); id = .invalid }
    }
}

/// The plan's own event. What to do with it is decided in `SweetWalkCore.Diary`, and this only does it.
extension OnPhone: Diary {
    var isOpen: Bool { readsCalendar }
    func find(_ name: String, like written: Entry) async -> (name: String, entry: Entry)? {
        await Errand.ask {
            let store = EKEventStore()
            func read(_ event: EKEvent) -> (name: String, entry: Entry)? { event.eventIdentifier.map { ($0, Entry(event)) } }
            // A calendar that's synced can give ours another name. Then only what begins and ends on the same minute as ours is looked at any closer, and nothing else in there ever is.
            func isThen(_ event: EKEvent) -> Bool { abs(event.startDate.timeIntervalSince(written.from)) < 60 && abs(event.endDate.timeIntervalSince(written.to)) < 60 }
            return store.event(withIdentifier: name).flatMap(read) ?? store.events(matching: store.predicateForEvents(withStart: written.from - 60, end: written.to + 60, calendars: nil)).lazy.filter(isThen).compactMap(read).first { $0.entry.isStill(written) }
        }
    }
    func write(_ entry: Entry, over name: String?) async -> String? {
        await Errand.ask {
            let store = EKEventStore(), old = name.flatMap(store.event(withIdentifier:)), event = old ?? EKEvent(eventStore: store)
            // It's gone since it was looked at. A new one would be one they didn't ask for.
            if name != nil, old == nil { return nil }
            event.fill(with: entry); if old == nil { event.calendar = store.defaultCalendarForNewEvents }
            return (try? store.save(event, span: .thisEvent)).flatMap { event.eventIdentifier }
        }
    }
    func remove(_ name: String) async -> Bool {
        await Errand.ask { let store = EKEventStore(); return store.event(withIdentifier: name).flatMap { event in try? store.remove(event, span: .thisEvent) } != nil }
    }
    /// Apple's sheet works without any permission: the app hands in what it would write, and only learns whether they kept it.
    @MainActor func offer(_ entry: Entry) async -> Bool { await Sheet.up(with: entry) }

    @MainActor private final class Sheet: NSObject, @MainActor EKEventEditViewDelegate {
        /// The one that's up. Apple's view holds on to nobody, so this does.
        private static var now: Sheet?
        private var answer: CheckedContinuation<Bool, Never>?
        static func up(with entry: Entry) async -> Bool {
            guard now == nil else { return false }
            let store = EKEventStore(), event = EKEvent(eventStore: store), page = EKEventEditViewController(), sheet = Sheet()
            event.fill(with: entry); page.eventStore = store; page.event = event; page.editViewDelegate = sheet
            // It has its own two ways out, so nobody can push it away without an answer.
            page.isModalInPresentation = true
            now = sheet; defer { now = nil }
            return await withCheckedContinuation { sheet.answer = $0; Outside.lay(page); if page.presentingViewController == nil { sheet.say(false) } }
        }
        private func say(_ did: Bool) { answer?.resume(returning: did); answer = nil }
        func eventEditViewController(_ page: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) { page.dismiss(animated: true); say(action == .saved) }
    }
}
private extension EKEvent {
    func fill(with entry: Entry) {
        let there = EKStructuredLocation(title: entry.place); there.geoLocation = CLLocation(latitude: entry.at.latitude, longitude: entry.at.longitude)
        title = entry.title; structuredLocation = there; startDate = entry.from; endDate = entry.to; notes = entry.note
    }
}
extension Event {
    /// All that's ever read about something in their calendar that isn't ours: when it begins and ends, and whether it keeps them. Of who else is asked along there's only whether that's them, and whether they've said no.
    init(_ event: EKEvent) {
        self.init(from: event.startDate, to: event.endDate, isAllDay: event.isAllDay, isFree: event.availability == .free, isCalledOff: event.status == .canceled,
                  isDeclined: event.attendees?.contains { $0.isCurrentUser && $0.participantStatus == .declined } ?? false)
    }
}
private extension Entry {
    /// Ours, and no other.
    init(_ event: EKEvent) {
        let there = event.structuredLocation?.geoLocation?.coordinate
        self.init(title: event.title ?? "", place: event.location ?? "", at: Dot(there?.latitude ?? 0, there?.longitude ?? 0), from: event.startDate, to: event.endDate, note: event.notes ?? "")
        hasMore = event.hasAttendees || event.hasRecurrenceRules || event.isAllDay
    }
}

/// Whatever can say something while the app is closed.
protocol Bell: Sendable {
    func mayNotify() async -> Bool
    func notify(_ kind: OnPhone.Kind, _ note: Words.Note, at date: Date)
    func cancel(_ kinds: OnPhone.Kind...)
    func clear(_ kinds: OnPhone.Kind...)
    /// What they've said about being told anything. iOS asks them once.
    func saidToNotices() async -> Lets.Leave
    func askToNotify() async -> Bool
    /// A friend's phone may ring this one. Apple is asked what it calls the phone, and `NameTag` hears that.
    func letsFriendsRing()
    /// Only that, for our server to wake the app by.
    func asksItsName()
    /// Takes what friends have said off the lock screen, once the app shows it.
    func clearKnocks()
    /// Once iOS has heard everything it was told so far, about this and about waking. Those stand in line, and the app may be put away before their turn.
    func through() async
}
extension Bell {
    func letsFriendsRing() {}
    func asksItsName() {}
    func clearKnocks() {}
    func clear(_ kinds: OnPhone.Kind...) {}
    func through() async {}
    func saidToNotices() async -> Lets.Leave { await mayNotify() ? .yes : .no }
    func askToNotify() async -> Bool { await mayNotify() }
}
extension OnPhone: Bell {
    func through() async { await Errand.ask {} }
    func letsFriendsRing() {
        // "I'm in" makes it a plan, and for that the app has to look for the way there. "Can't" has nothing to show.
        // Whoever keeps previews off the lock screen reads there what Apple was told, and no name.
        Self.putIn(Heard.question, [(Heard.Reply.isIn.rawValue, say("I'm in"), true), (Heard.Reply.cant.rawValue, say("Can't"), false)], unseen: say(kept: Heard.unopened))
        asksItsName()
    }
    func asksItsName() { Task { @MainActor in UIApplication.shared.registerForRemoteNotifications() } }
    func clearKnocks() {
        Errand.run {
            UNUserNotificationCenter.current().getDeliveredNotifications { all in
                UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: all.filter { Ring($0) != nil }.map(\.request.identifier))
            }
        }
    }
    /// Which of Apple's two services knows this copy. See `PhoneName`.
    static var isTest: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        PhoneName.isTest(profile: Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision").flatMap { try? Data(contentsOf: $0) })
        #endif
    }
}
/// What came along with a friend's knock. The notification says it in words, and this is what the words were made from.
struct Ring: Sendable, Equatable {
    let about, knock: String
    init?(_ notification: UNNotification) {
        let all = notification.request.content.userInfo
        guard let about = all[Heard.about] as? String, let knock = all[Heard.knock] as? String else { return nil }
        self.init(about: about, knock: knock)
    }
    init(about: String, knock: String) { self.about = about; self.knock = knock }
}
/// Apple says what it calls the phone to the app's delegate and to nobody else, and this is one for just that. Without an answer no bell hangs here, and whoever asks reads that you'll see it when you open the app.
final class NameTag: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken name: Data) { Listener.hears(name) }
    /// Our server has woken the app for the coach, which it does once a day at most. iOS gives it half a minute and wants to hear that it's done, every time: whoever leaves it without an answer is woken less.
    func application(_ application: UIApplication, didReceiveRemoteNotification info: [AnyHashable: Any], fetchCompletionHandler done: @escaping (UIBackgroundFetchResult) -> Void) {
        guard Listener.isWake(info) else { return done(.noData) }
        Task { done(await Listener.wakes()) }
    }
}

/// Whose calendar it is that tells when they're busy, and a word each time something in there changes. The phone's own is `OnPhone`. A test and a staged board bring one of their own, so neither ever sees anybody's.
protocol Agenda: Sendable {
    var saidToCalendar: Lets.Leave { get }
    func askForCalendar() async -> Bool
    func changes() -> AsyncStream<Void>
}
extension OnPhone: Agenda {
    /// Whoever only lets it add events hasn't let it see any.
    var saidToCalendar: Lets.Leave { EKEventStore.authorizationStatus(for: .event) == .notDetermined ? .unasked : readsCalendar ? .yes : .no }
    func changes() -> AsyncStream<Void> {
        AsyncStream { word in
            let listening = Task {
                // iOS only says so to whoever has it open.
                let store = EKEventStore()
                for await _ in NotificationCenter.default.notifications(named: .EKEventStoreChanged).map({ _ in true }) { word.yield() }
                withExtendedLifetime(store) {}
            }
            word.onTermination = { _ in listening.cancel() }
        }
    }
}

/// Wakes the app while it's closed, when iOS agrees to that. It's a favor, so nothing may count on it.
protocol Alarm: Sendable {
    @MainActor var mayWake: Bool { get }
    /// In place of whatever was asked for before. Nil is not at all.
    func wake(at date: Date?)
}
extension OnPhone: Alarm {
    /// What iOS calls it. The project says so too, and iOS wakes nobody for any other name.
    static let look = "app.sweetwalk.ios.look"
    @MainActor var mayWake: Bool { UIApplication.shared.backgroundRefreshStatus == .available }
    func wake(at date: Date?) {
        Errand.run {
            guard let date else { return BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.look) }
            let ask = BGAppRefreshTaskRequest(identifier: Self.look); ask.earliestBeginDate = date
            // iOS may say no, such as when it's turned off in Settings, and it always does on a simulator. Whatever there is to say is set ahead anyway.
            BGTaskScheduler.shared.submitTaskRequest(ask) { no in
                #if DEBUG
                NSLog("%@", ["WAKE", date.formatted(.iso8601), no.map { "\($0)" } ?? "yes"].joined(separator: " | "))
                #endif
            }
        }
    }
}

/// Hears what somebody taps under a notification. They may not have the app open, and iOS may have started it for just this, without a window.
@MainActor final class Listener: NSObject, UNUserNotificationCenterDelegate {
    /// iOS holds on to nobody who listens, so this does.
    private static var now: Listener?
    private let model: StallModel
    private init(_ model: StallModel) { self.model = model }
    /// It has to be there before the app is done starting, or iOS keeps the answer to itself.
    static func listen(for model: StallModel) { let one = Listener(model); now = one; UNUserNotificationCenter.current().delegate = one }
    /// There's nothing in one but that it wakes the app. Whatever says something is for somebody to read, and nothing here looks at that.
    static func isWake(_ info: [AnyHashable: Any]) -> Bool { (info["aps"] as? [String: Any]).map { $0["content-available"] as? Int == 1 && $0["alert"] == nil } == true && info[Heard.knock] == nil }
    fileprivate static func wakes() async -> UIBackgroundFetchResult { if let now { await wakes(now.model) } else { .noData } }
    /// The answer comes when it's done, and after 27 seconds at the latest. A look that's still going on then goes on by itself, for as long as iOS lets it.
    static func wakes(_ model: StallModel, within time: Duration = .seconds(27)) async -> UIBackgroundFetchResult { await within(time) { await model.wakesForCoach() } == true ? .newData : .noData }
    fileprivate static func hears(_ name: Data) { now?.model.isCalled(PhoneName(name, isTest: OnPhone.isTest)) }
    /// Somebody has the app open. What it says by itself is on the board then, so only a friend is heard, and what they've said is looked up right away.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler show: @escaping @Sendable (UNNotificationPresentationOptions) -> Void) {
        let isFriends = Ring(notification) != nil; show(isFriends ? [.banner, .list, .sound] : [])
        if isFriends { Task { @MainActor in model.rang() } }
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping @Sendable () -> Void) {
        let content = response.notification.request.content, about = (content.userInfo[OnPhone.about] as? String).flatMap(UUID.init(uuidString:)), said = response.actionIdentifier, kind = OnPhone.Kind(rawValue: response.notification.request.identifier), ring = Ring(response.notification)
        // iOS wants to hear on the main thread that it's done, and ends the app if it doesn't. An async function in place of this one says so from wherever it happens to be.
        Task { @MainActor in await hear(said, about, kind, ring); done() }
    }
    private func hear(_ said: String, _ about: Outing.ID?, _ kind: OnPhone.Kind?, _ ring: Ring?) async {
        if let ring { if let reply = Heard.Reply(rawValue: said) { await model.answer(reply, to: ring) } else if said == UNNotificationDefaultActionIdentifier { await model.opened(by: ring) }; return }
        if let reply = Reply(rawValue: said) { await model.answer(reply, about: about) } else if said == UNNotificationDefaultActionIdentifier, let kind { await model.opened(by: kind, about: about) }
    }
}
private extension CLLocation {
    /// How many seconds ago it was there.
    var old: TimeInterval { -timestamp.timeIntervalSinceNow }
    var fix: Fix { Fix(Dot(coordinate.latitude, coordinate.longitude), off: horizontalAccuracy < 0 ? .infinity : horizontalAccuracy) }
}
private extension Here {
    init(_ at: CLLocation) { self.init(latitude: at.coordinate.latitude, longitude: at.coordinate.longitude) }
}
