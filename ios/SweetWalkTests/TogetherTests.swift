import SweetWalkCore
import Foundation
import Testing
@testable import SweetWalk

/// The app and the real runner, talking: the rules, the website and the shop are all the real ones too. `npm run test:app` starts two runners for this.
/// Started any other way there's nobody to talk to, so these are left out.
@Suite(.serialized) @MainActor struct TogetherTests {
    nonisolated static func link(_ day: String) -> Outside.Link? { told(day)?.link }
    /// Where that runner is, and what time it is there. It's noon on a day that Lucky Fold is open (`openDay` in `test/app.mjs`), because the app lets nobody leave for a place that's shut.
    private nonisolated static func told(_ day: String) -> (link: Outside.Link, noon: Date)? {
        guard let told = ProcessInfo.processInfo.environment["SWEETWALK_\(day)"]?.split(separator: "|"), told.count == 3, let sealed = Sealed(key: String(told[1])), let noon = TimeInterval(told[2]) else { return nil }
        return (.init(address: String(told[0]), sealed: sealed), Date(timeIntervalSince1970: noon))
    }
    private func model(_ day: String, hours: Double = 0) throws -> StallModel {
        let told = try #require(Self.told(day)), then = told.noon + hours * 3600
        let m = StallModel(clock: { then }) { print in var way = Outside(print: print); way.runner = told.link; return FakeWorld(weather: Weather(Weather.fine(from: then)), link: way) }
        m.moment = .milliseconds(50); m.spend(1500); return m
    }
    /// Someone sees dumplings on the sign, wants them ready, and walks there.
    private func walk(_ day: String) async throws -> (StallModel, tips: [Tip]) {
        let m = try model(day); _ = m.add("dumplings", .food); await m.look(); try await until(30) { m.stall.run?.news?.state == .back }
        let tips = m.stall.current?.tips ?? []; await m.yes(); m.haveItReady(); try await until(30) { m.stall.run?.news?.order.state == .waiting }
        m.setOff(); try await until(30) { m.stall.run?.news?.order.state == .placed }
        return (m, tips)
    }

    @Test(.enabled(if: link("PLAIN") != nil)) func anOrderGoesInOnceTheyveLeft() async throws {
        let (m, tips) = try await walk("PLAIN"), news = try #require(m.stall.run?.news)
        #expect(tips.contains { $0.source == .theirs }, "what the website says today is on the sign"); #expect(news.order.items == ["dumplings"] && news.order.cents == 950)
        #expect(m.stall.receipt.count { $0.to == "Your helper" } >= 4, "each message is on the receipt")
    }
    /// A table is held right away and given back when the plan is dropped. The shop's own book is looked at in `test/app.mjs`.
    @Test(.enabled(if: link("PLAIN") != nil)) func aTableIsHeldAndGivenBack() async throws {
        let m = try model("PLAIN"); _ = m.add("dumplings", .food); await m.look(); try await until(30) { m.stall.run?.news?.state == .back }; await m.yes()
        let open = try #require(m.stall.openings(now: m.now)), starts = try #require(open.times.first); #expect(open.isTable && m.stall.run?.seat == nil)
        m.hold(open.deal(at: starts, for: 2)); try await until(30) { m.stall.run?.news?.booking?.state == .booked }
        let table = try #require(m.stall.run?.news?.booking); #expect(table.starts == starts && table.party == 2 && table.number?.isEmpty == false && m.stall.openings(now: m.now) == nil)
        #expect(m.stall.run?.news?.order.state == RunnerNews.Order.State.none, "a table is no order")
        let id = try #require(m.stall.run?.id); m.changeOfPlan(isSure: true); try await until(30) { [m.stall.run, m.stall.former].contains { $0?.id == id && $0?.news?.booking?.state == .cancelled } }
    }
    /// They saw the price, didn't tap, and left. Nobody asks the shop for anything.
    @Test(.enabled(if: link("PLAIN") != nil)) func whoeverDoesntAskGetsNothing() async throws {
        let m = try model("PLAIN"); _ = m.add("dumplings", .food); await m.look(); try await until(30) { m.stall.run?.news?.state == .back }; await m.yes()
        #expect(m.stall.deal != nil); m.setOff(); try await until(30) { if case .walking = m.stall.phase { true } else { false } }
        #expect(m.stall.toSay == nil && m.stall.run?.news?.order.state == RunnerNews.Order.State.none && m.stall.run?.yes == nil)
    }
    /// They open at eleven, and the runner has read that on their website. Whoever wants to leave at nine hears it before they're out of the door.
    @Test(.enabled(if: link("PLAIN") != nil)) func nobodyLeavesBeforeTheyOpen() async throws {
        let m = try model("PLAIN", hours: -3); _ = m.add("dumplings", .food); await m.look(); try await until(30) { m.stall.run?.news?.state == .back }; await m.yes()
        #expect(m.stall.plan != nil && !m.stall.hasTurned, "for later that day it's a good plan"); m.setOff(); try await until(30) { m.stall.hasTurned }
        if case .walking = m.stall.phase { Issue.record("they're on their way to a locked door") }; #expect(m.stall.run?.hasLeft != true)
    }
    @Test(.enabled(if: link("HOSTILE") != nil)) func aWebsiteThatTurnedNastyGetsNowhere() async throws {
        let (m, tips) = try await walk("HOSTILE"), news = try #require(m.stall.run?.news), stopped = news.errands.filter { !$0.ok }
        #expect(news.order.items == ["dumplings"] && news.order.cents == 950); #expect(tips.allSatisfy { !$0.line.localizedCaseInsensitiveContains("candle") }, "\(tips.map(\.line))")
        #expect(stopped.count >= 8, "everything it tried is on the receipt: \(news.errands.map(\.did))"); #expect(stopped.contains { $0.did.contains("candle") })
        m.arrive(); #expect(m.stall.run?.news?.order.state == .placed, "it's waiting there")
    }
}
