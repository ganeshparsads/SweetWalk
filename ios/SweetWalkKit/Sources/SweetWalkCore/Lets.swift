import Foundation

/// What it needs from somebody to look by itself, and what they've said to each of those.
public struct Lets: Equatable, Sendable {
    public enum Leave: Equatable, Sendable { case unasked, yes, no }
    /// Seeing when they're busy, and sending notifications.
    public var calendar, notices: Leave
    /// Being woken by iOS while it's closed. Nobody is asked for that. It's a switch in Settings, and on until somebody turns it off.
    public var background: Bool
    public init(calendar: Leave = .unasked, notices: Leave = .unasked, background: Bool = true) { self.calendar = calendar; self.notices = notices; self.background = background }
}

extension Words {
    /// One sentence about that, and the one button that goes with it. Never two questions at once. For seeing their calendar there's no button anywhere: iOS asks on the way on from setup, or once they open or tap their day.
    public struct Needs: Equatable, Sendable {
        /// `tellMe` is the word about the next walk, and `notices` what iOS has to allow for anything else.
        /// `settings` is this app's page in Settings, and `switches` the one for its notifications.
        public enum Button: Equatable, Sendable { case tellMe, notices, settings, switches }
        public var text: String, button: Button?
        init(_ text: String, _ button: Button? = nil) { self.text = text; self.button = button }
    }
    /// What setup says about their calendar, on the board about their hours, and iOS asks on the way on from there. After that it's how it is now.
    public func why(_ lets: Lets) -> String {
        switch lets.calendar {
        case .unasked: say("It finds the gap for a walk in your calendar, and only sees when you're busy, never what with.")
        case .yes: say("It finds the gap for a walk in your calendar now.")
        case .no: say("Then it goes by the hours you've set here.")
        }
    }
    /// The one small line under their day: what a tap on it is for, while nobody has asked them yet, and then how much of it the app sees. After a no it's where they can change that.
    public func sees(_ lets: Lets) -> Needs {
        switch lets.calendar {
        case .unasked: Needs(say("Tap your day to let it see when you're busy, and only that."))
        case .yes: Needs(say("It only sees when you're busy."))
        case .no: Needs(say("It can't see when you're busy. In Settings that's Calendars, with Full Access."), .settings)
        }
    }
    /// What My kind of walk says about telling them: the first thing that's missing and where that is, or how it's going. Nil for as long as it can't see when they're busy, because the line under their day says so.
    public func needs(_ lets: Lets, _ s: Stall, now: Date) -> Needs? {
        guard lets.calendar == .yes else { return nil }
        // It doesn't until they say so.
        if s.saysNothing == nil, lets.notices != .no { return gap }
        guard s.tellsMe else { return Needs(say("It looks at your calendar while you're here, and says nothing by itself.")) }
        switch lets.notices {
        case .unasked: return gap
        case .no: return Needs(say("It can't tell you about a gap, because its notifications are off in Settings."), .switches)
        case .yes: break
        }
        guard lets.background else { return Needs(say("It can't look while it's closed, so it only knows your day from when you were last here. In Settings that's Background App Refresh."), .settings) }
        return Needs([say("Once a day at most, and never while you're busy."), lastLook(s, now: now)].compactMap(\.self).joined(separator: " "))
    }
    /// What walks that are planned ahead still need beside their calendar: leave to look while the app is shut. Without either it still plans, whenever the app is open.
    public func needsToPlan(_ lets: Lets) -> Needs? {
        lets.calendar != .yes || lets.background ? nil : Needs(say("It can't look while it's closed, so walks are planned while you're here. In Settings that's Background App Refresh."), .settings)
    }
    private var gap: Needs { Needs(say("When there's a gap that fits, it can tell you. Once a day at most."), .tellMe) }
    private func lastLook(_ s: Stall, now: Date) -> String? {
        guard let (then, isCut) = s.lastLook else { return nil }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: then), to: calendar.startOfDay(for: now)).day ?? 0
        // Nobody needs the hour of something that's days ago.
        guard days < 2 else { return say("It last looked by itself \(days) days ago.") }
        return days == 1 ? isCut ? say("It last looked by itself yesterday \(at(then)), and ran out of time.") : say("It last looked by itself yesterday \(at(then)).")
            : isCut ? say("It last looked by itself today \(at(then)), and ran out of time.") : say("It last looked by itself today \(at(then)).")
    }
}
