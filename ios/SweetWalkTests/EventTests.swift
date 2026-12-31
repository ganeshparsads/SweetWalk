import SweetWalkCore
import EventKit
import Foundation
import Testing
@testable import SweetWalk

/// What the app makes of events of Apple's own kind. These are made here, in memory: none of them is ever kept, and nobody's own are looked at or asked for.
@MainActor struct EventTests {
    /// What only a server can say about an event, this one says itself. Apple only hands out plain ones, so one of those is turned into this kind, and what it says is kept beside it.
    private final class Made: EKEvent {
        private final class Says { var stands = EKEventStatus.confirmed, counts = EKEventAvailability.busy, guests: [EKParticipant]? }
        private static let beside: StaticString = "what it says"
        private var says: Says {
            if let kept = objc_getAssociatedObject(self, Self.beside.utf8Start) as? Says { return kept }
            let new = Says(); objc_setAssociatedObject(self, Self.beside.utf8Start, new, .OBJC_ASSOCIATION_RETAIN); return new
        }
        static func one(in store: EKEventStore) -> Made { let plain = EKEvent(eventStore: store); object_setClass(plain, Made.self); return plain as! Made }
        var stands: EKEventStatus { get { says.stands } set { says.stands = newValue } }
        var counts: EKEventAvailability { get { says.counts } set { says.counts = newValue } }
        var guests: [EKParticipant]? { get { says.guests } set { says.guests = newValue } }
        override var status: EKEventStatus { stands }
        override var availability: EKEventAvailability { get { counts } set { counts = newValue } }
        override var attendees: [EKParticipant]? { guests }
        override var hasAttendees: Bool { guests?.isEmpty == false }
    }
    /// Nobody can make one of these by hand, not even Apple's own code. So this is only the room for one, with nothing in it, and it's never asked about anything else.
    private final class Guest: EKParticipant {
        var isThem = false, says = EKParticipantStatus.unknown
        static func one(_ says: EKParticipantStatus, isThem: Bool) -> Guest { let it = class_createInstance(Guest.self, 0) as! Guest; it.isThem = isThem; it.says = says; return it }
        override var isCurrentUser: Bool { isThem }
        override var participantStatus: EKParticipantStatus { says }
    }
    private let nobodys = EKEventStore(), noon = Calendar.current.startOfDay(for: .now) + 12 * 3600
    private func made(_ from: Date, _ to: Date, _ change: (Made) -> Void = { _ in }) -> Event { let it = Made.one(in: nobodys); it.title = "Dentist"; it.startDate = from; it.endDate = to; change(it); return Event(it) }
    private func guest(_ says: EKParticipantStatus, isThem: Bool = true) -> Guest { .one(says, isThem: isThem) }

    @Test func onlyWhatKeepsThemCounts() {
        let span = DateInterval(start: noon, duration: 3600); #expect(made(noon, noon + 3600) == Event(from: noon, to: noon + 3600) && made(noon, noon + 3600).takes == span)
        #expect(made(noon, noon + 3600) { $0.isAllDay = true }.takes == nil, "all day"); #expect(made(noon, noon + 3600) { $0.counts = .free }.takes == nil, "marked as free"); #expect(made(noon, noon + 3600) { $0.stands = .canceled }.takes == nil, "called off")
        // Not sure, away, or a calendar that has no such thing: they're busy.
        for counts in [EKEventAvailability.tentative, .unavailable, .notSupported] { #expect(made(noon, noon + 3600) { $0.counts = counts }.takes == span, "\(counts.rawValue)") }
        for stands in [EKEventStatus.none, .tentative] { #expect(made(noon, noon + 3600) { $0.stands = stands }.takes == span, "\(stands.rawValue)") }
    }
    /// A no is a no, and it has to be theirs.
    @Test func whatTheySaidToIt() {
        #expect(made(noon, noon + 3600) { $0.guests = [guest(.accepted, isThem: false), guest(.declined)] }.takes == nil)
        for says in [EKParticipantStatus.unknown, .pending, .accepted, .tentative] { #expect(made(noon, noon + 3600) { $0.guests = [guest(.declined, isThem: false), guest(says)] }.takes != nil, "\(says.rawValue)") }
        #expect(made(noon, noon + 3600) { $0.guests = [guest(.declined, isThem: false)] }.takes != nil, "somebody else isn't coming")
    }
    /// Across midnight, over three days, and written down where it's another hour.
    @Test func theHoursAreTheOnesHere() {
        #expect(made(noon + 10 * 3600, noon + 14 * 3600).takes == DateInterval(start: noon + 10 * 3600, duration: 4 * 3600)); #expect(made(noon, noon + 71 * 3600).takes == DateInterval(start: noon, duration: 71 * 3600))
        #expect(made(noon, noon + 3600) { $0.timeZone = TimeZone(identifier: "Asia/Tokyo") }.takes == DateInterval(start: noon, duration: 3600))
    }
}
