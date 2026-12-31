@testable import SweetWalkCore
import Foundation
import Synchronization
import Testing
@testable import SweetWalk

/// More than one walk that's planned, in the app: what rings for each, what stands in their calendar, and the one question there is about two at the same time. The rules are in the kit, and `PlansTests` is about those.
@MainActor struct PlansModelTests {
    /// A clock that only moves when it's told to.
    private final class Watch: Sendable { private let time = Mutex(Staged.opening); var now: Date { get { time.withLock { $0 } } set { time.withLock { $0 = newValue } } } }
    private let watch = Watch()
    private func at(_ hour: Double) -> Date { Calendar.current.startOfDay(for: Staged.opening) + hour * 3600 }
    /// Dumplings at half past twelve, the way a staged board has them, and a world that finds something for right now.
    private func planned(_ scene: String = "going", world: FakeWorld = FakeWorld()) throws -> (m: StallModel, plan: Outing) {
        let stall = try #require(Staged.model(["-staged", scene, "-want", "dumplings"])).stall, watch = watch, m = StallModel(stall: stall, clock: { watch.now }) { _ in world }
        m.moment = .milliseconds(20); m.change { $0.afterDark = true; $0.latestHour = 23 }; return (m, try #require(m.stall.plan))
    }
    private func isWalking(_ m: StallModel) -> Bool { if case .walking = m.stall.phase { true } else { false } }
    /// Ten past twelve, and they'd like to go right now. That's up, and it would keep them out past half past.
    private func torn(_ scene: String = "going") async throws -> (m: StallModel, plan: Outing, new: Outing) {
        let (m, plan) = try planned(scene); watch.now = at(12) + 600; await m.look(for: .minutes(25, .now)); let new = try #require(m.stall.current); #expect(new.goesNow && m.matter == nil, "looking is no question")
        m.letsGo(); #expect(m.matter == .either(new.id) && m.inQuestion?.id == new.id && m.torn?.over.map(\.id) == [plan.id] && !isWalking(m) && m.stall.plans.map(\.id) == [plan.id]); return (m, plan, new)
    }

    /// Whichever they tap is the one they keep. Before that nothing has happened to either.
    @Test func whicheverTheyTapIsTheOneTheyKeep() async throws {
        let (m, plan, new) = try await torn(); m.choose(new.id); try await until { isWalking(m) }; #expect(m.stall.plans.isEmpty && m.stall.missed.isEmpty && m.matter == nil)
        let (kept, old, _) = try await torn(); kept.choose(old.id); try await until { if case .going(let up) = kept.stall.phase { up.id == old.id } else { false } }
        // It's looked at again once it's up, so it can know a newer forecast. When and where are as they were.
        #expect(kept.matter == nil && kept.torn == nil && kept.stall.plan?.leave == old.leave && kept.stall.plan?.spot == old.spot && plan.leave == old.leave)
        // Back is neither: the suggestion is up, and the plan is still one.
        let (back, was, up) = try await torn(); back.keepThePlan(); #expect(back.matter == nil && back.stall.phase == .offer(back.stall.current!) && back.stall.current?.id == up.id && back.stall.plans.map(\.id) == [was.id])
    }
    /// With something arranged for the one that goes, that's asked about before anything happens, the way "Change of plan" does.
    @Test func whatHangsOnItIsAskedAboutFirst() async throws {
        let (m, plan, new) = try await torn("ordered"); #expect(m.costs(plan) != nil && m.costs(new) == nil); m.choose(new.id); let asks = try #require(m.matter); #expect(asks != .either(new.id) && m.inQuestion?.id == plan.id)
        m.keepThePlan(); #expect(m.matter == nil && !isWalking(m) && m.stall.plans.map(\.id) == [plan.id])
        m.letsGo(); m.choose(new.id); m.agree(to: try #require(m.matter)); try await until { isWalking(m) }; #expect(m.stall.plans.isEmpty)
    }
    /// "Change of plan" asks before anything happens. With another walk to take its place the plan stays one until there's a yes to that, and Back leads to it.
    @Test func anotherTakesItsPlaceOnlyWithAYes() async throws {
        let (m, plan) = try planned(); m.rethink(); #expect(m.matter == .change && m.inQuestion?.id == plan.id && m.stall.plan?.id == plan.id); m.keepThePlan(); #expect(m.matter == nil && m.stall.plan?.id == plan.id)
        m.rethink(); m.replaceWalk(); try await until { if case .offer = m.stall.phase { true } else { false } }; #expect(m.matter == nil && m.stall.isReplacing && m.stall.plans.map(\.id) == [plan.id])
        #expect(m.backToThePlan() && m.stall.plan?.id == plan.id && !m.stall.isReplacing && !m.backToThePlan())
        m.rethink(); m.replaceWalk(); try await until { if case .offer = m.stall.phase { true } else { false } }; let new = try #require(m.stall.current); await m.yes(); #expect(m.stall.plans.map(\.id) == [new.id] && m.matter == nil && !m.stall.isReplacing)
        // Cancelling asks nothing more when there's nothing to lose.
        m.rethink(); m.cancelWalk(); #expect(m.stall.plan == nil && m.matter == nil && m.stall.canGoBack)
        // What's been ordered is asked about, and one step back from that is the first question.
        let (its, one) = try planned("ordered"); its.rethink(); its.replaceWalk(); guard case .drop? = its.matter else { Issue.record("\(String(describing: its.matter))"); return }
        its.backFromTheQuestion(); #expect(its.matter == .change && its.stall.plan?.id == one.id); its.keepThePlan(); #expect(its.matter == nil && its.stall.plan?.id == one.id)
    }
    /// At any other time there's nothing to ask, and both are planned.
    @Test func atAnotherTimeNobodyAsks() async throws {
        let (m, plan) = try planned(); await m.look(for: .minutes(25, .now)); let new = try #require(m.stall.current); #expect(new.home < plan.leave); m.letsGo(); try await until { isWalking(m) }; #expect(m.stall.plans.map(\.id) == [plan.id])
    }

    /// Each rings before its own time, by a name of its own, and each has its own event. The one that's off takes only its own away.
    @Test func eachHasItsOwnWordAndItsOwnEvent() async throws {
        let diary = Jotter([:]), phone = StandInPhone(diary: diary), (m, lunch) = try planned(); (m.diary, m.bell, m.agenda) = (diary, phone, phone)
        await m.look(for: .minutes(25, .laterToday)); let later = try #require(m.stall.current); #expect(m.stall.clashes(with: later, now: m.now).isEmpty); await m.yes(); #expect(m.stall.plans.count == 2)
        let all = m.stall.plans; try await until { diary.all.count == 2 && phone.rings[.nudge2] != nil }
        #expect([phone.rings[.nudge], phone.rings[.nudge2]].map { $0?.at } == all.map { $0.leave - 600 } && [phone.rings[.nudge], phone.rings[.nudge2]].map { $0?.note.about } == all.map(\.id)); #expect(Set(diary.all.values.map(\.from)) == Set(all.map(\.leave)))
        // A tap on the word about one of them puts that one up.
        await m.opened(by: .nudge, about: all[0].id); #expect(m.stall.plan?.id == all[0].id); await m.opened(by: .nudge2, about: all[1].id); #expect(m.stall.plan?.id == all[1].id)
        m.drop(all[0].id); try await until { diary.all.values.map(\.from) == [all[1].leave] && phone.rings[.nudge]?.note.about == all[1].id }; #expect(phone.rings[.nudge2] == nil && lunch.id == all[0].id)
    }
    /// What else they have on is only ever a time, and only with the yes there already is. It's read for the day they've tapped and from now on, and it's written down nowhere.
    @Test func whatElseTheyHaveOnNeedsTheirYes() async throws {
        let call = DateInterval(start: at(15), end: at(16)), early = DateInterval(start: at(8), end: at(8.5))
        for (lets, isSeen) in [(Lets(calendar: .yes, notices: .yes), true), (Lets(), false), (Lets(calendar: .no), false)] {
            let (m, _) = try planned(world: FakeWorld(taken: [early, call])); m.agenda = StandInPhone(lets); let before = m.stall.receipt
            #expect(await m.busy(on: at(12)).contains(call) == isSeen); #expect(await m.busy(on: at(-12)).isEmpty, "a day that's over is nobody's business"); #expect(m.stall.receipt == before, "nothing leaves the phone for it")
        }
    }
    /// Whoever wants one that didn't happen gone taps once.
    @Test func oneThatDidntHappenCanBeTakenOut() async throws {
        let (m, plan) = try planned(); watch.now = plan.home + 3600; await m.wake(); #expect(m.stall.missed.map(\.id) == [plan.id] && m.stall.plans.isEmpty); m.takeOut(plan.id); #expect(m.stall.missed.isEmpty)
    }
}
