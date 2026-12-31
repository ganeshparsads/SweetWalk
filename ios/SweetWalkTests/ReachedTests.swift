@testable import SweetWalkCore
import SwiftUI
import Testing
import UIKit
@testable import SweetWalk

/// Where a tap leads, for whoever taps by a name, and for whoever is sent on to Settings.
@Suite(.serialized) @MainActor struct ReachedTests {
    /// Voice Control, Switch Control and a test tap in the middle of a thing, unless it says where. A number and the track under it are one thing, and the middle of that is on the track: "tap Minutes to get there" moved the slider, and no field came up.
    @Test(arguments: [["start"], ["start", "-page", "when"], ["start", "-page", "limits"]]) func aTapByItsNameIsOnTheNumber(_ scene: [String]) async throws {
        for on in [Device.phone, .large] {
            let hands = MacHands(on); defer { hands.close() }; try await hands.open(scene[0], with: Array(scene.dropFirst())); try await Task.sleep(for: .milliseconds(600))
            let numbers = hands.things.filter { $0.traits.contains(.adjustable) && $0.traits.contains(.button) }; #expect(!numbers.isEmpty, "\(scene), \(on.name): \(hands.things.map(\.name))")
            for it in numbers {
                // The track is 44 high and stands six under the number. Only where two numbers stand under each other has the first of them none.
                let to = it.node.accessibilityActivationPoint, hasTrack = it.frame.height >= 94, number = CGRect(x: it.frame.minX, y: it.frame.minY, width: it.frame.width, height: it.frame.height - (hasTrack ? 50 : 0))
                #expect(number.insetBy(dx: 1, dy: 1).contains(to), "\(on.name), \(it.name): a tap goes to \(to), and the number is at \(number)")
            }
        }
    }
    /// After that tap there's a field in place of the number.
    @Test func andThereIsAFieldThen() async throws {
        let hands = MacHands(.phone); defer { hands.close() }; try await hands.open("start"); try await hands.tap("Minutes to get there"); try await hands.write("15", in: "Minutes to get there"); try await hands.see("up to 15 minutes")
    }

    private static let ours = UIApplication.openSettingsURLString, switches = UIApplication.openNotificationSettingsURLString
    /// Where the only button on it leads that isn't a word about anything else.
    private func leads(_ view: some View) async throws -> [String] {
        var to: [String] = []; let place = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene), window = UIWindow(windowScene: place); defer { window.isHidden = true; window.rootViewController = nil }
        window.rootViewController = UIHostingController(rootView: view.environment(\.openURL, OpenURLAction { to.append($0.absoluteString); return .handled })); window.frame = CGRect(x: 0, y: 0, width: 402, height: 400); window.makeKeyAndVisible(); window.layoutIfNeeded(); try await Task.sleep(for: .milliseconds(1200))
        func all(_ node: NSObject) -> [NSObject] { node.isAccessibilityElement && node.accessibilityTraits.contains(.button) ? [node] : ((node.accessibilityElements ?? []) + ((node as? UIView)?.subviews ?? [])).compactMap { $0 as? NSObject }.flatMap(all) }
        #expect(try #require(all(window).first, "nothing to press").accessibilityActivate()); try await Task.sleep(for: .milliseconds(200)); return to
    }
    /// What says that notifications are off leads to the switch for them. What's about the calendar, and about looking while the app is closed, leads to the app's own page, because those are on it.
    @Test func whatIsOffLeadsToItsOwnSwitch() async throws {
        #expect(Self.ours != Self.switches && InSettings.ours.url.absoluteString == Self.ours && InSettings.notifications.url.absoluteString == Self.switches)
        let model = try #require(Staged.model(["-staged", "start"], tongue: .english, degrees: .fahrenheit)), words = model.words; var s = model.stall; s.tellsMe = true
        for (needs, to) in [(words.needs(friends: .no), Self.switches), (words.needs(Lets(calendar: .yes, notices: .no), s, now: model.now), Self.switches), (words.needs(Lets(calendar: .yes, notices: .yes, background: false), s, now: model.now), Self.ours), (words.needsToPlan(Lets(calendar: .yes, background: false)), Self.ours)] {
            let needs = try #require(needs); #expect(try await leads(WhatItNeeds(needs: needs, model: model)) == [to], "\(needs.text)")
        }
        #expect(try await leads(ToSettings(words: words.sees(Lets(calendar: .no)).text, .small)) == [Self.ours])
    }
    /// The same on a plan, after a no to iOS.
    @Test func thePlanLeadsThereToo() async throws {
        var to: [String] = []; let hands = MacHands(.phone); hands.leadsTo = { to.append($0.absoluteString) }; defer { hands.close() }
        try await hands.open("going", "-calendar", "refuses"); try await hands.model?.askToRemind(); try await hands.tap("Notifications are off, so there's no reminder."); #expect(to == [Self.switches])
    }
}
