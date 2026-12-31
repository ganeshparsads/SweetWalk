import Foundation
import Testing
@testable import SweetWalkCore

/// What both sides agreed on about the coach, in `shared/coach.json`. The server is tested against the same examples.
struct CoachFile {
    static var kept: [String: Any] { try! JSONSerialization.jsonObject(with: Data(contentsOf: repo.appending(path: "shared/coach.json"))) as! [String: Any] }
    static func words(_ key: String) -> [String] { kept[key] as! [String] }
}

struct CoachTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    /// Somebody who has said yes to better picks. Without that nobody has a coach.
    private func said() -> Stall { var s = offered(); s.getHelp(true); return s }
    private func coached() -> Stall { var s = said(); s.getCoached(true, now: at(9), calendar: cal); return s }
    private let plan = CoachPlan(aim: .init(days: 3, minutes: 14, turn: .up), week: .init(days: 1, minutes: 24), next: .init(kind: .dumplings, part: .midday, minutes: 14), because: .further)
    /// Says what there is to say, and hears that.
    private func talk(_ s: inout Stall, _ said: CoachSays? = nil, now: Date = at(9)) -> CoachAsk? {
        guard let ask = s.toCoach(pens: FakePens(), now: now, calendar: cal) else { return nil }
        s.hear(said ?? (ask.want == .forget ? .init(.gone) : .init(.set, plan: plan)), to: ask, now: now); return ask
    }
    private func walk(_ s: inout Stall) { s.yes(now: at(9), calendar: cal); s.setOff(now: at(12, 30)); s.arrive(now: at(12, 44), calendar: cal) }

    @Test func itSaysAndHearsWhatWasAgreedOn() throws {
        for one in CoachFile.kept["asks"] as! [Any] {
            let bytes = PayFile.bytes(one), ask = try RunnerJSON.decoder.decode(RunnerAsk.self, from: bytes)
            guard case .coach(let own) = ask else { Issue.record("not for the coach"); continue }
            #expect(own.want != nil); #expect(try RunnerJSON.decoder.decode(RunnerAsk.self, from: RunnerJSON.encoder.encode(ask)) == ask)
        }
        let answers = try (CoachFile.kept["answers"] as! [Any]).map { try RunnerJSON.decoder.decode(CoachSays.self, from: PayFile.bytes($0)) }
        #expect(Set(answers.map(\.state)) == [.set, .gone, .full]); #expect(answers.allSatisfy { ($0.state == .set) == ($0.plan != nil) })
        #expect(CoachFile.words("turns") == CoachPlan.Aim.Turn.allCases.map(\.rawValue)); #expect(CoachFile.words("because") == CoachPlan.Because.allCases.map(\.rawValue))
        #expect(CoachFile.words("why") == Stroll.Why.allCases.map(\.rawValue)); #expect(CoachFile.words("goals") == CoachProfile.goals.map(\.rawValue))
        let most = CoachFile.kept["most"] as! [String: Int]; #expect(most["strolls"] == CoachAsk.most && most["back"] == CoachAsk.back)
    }
    @Test func nothingGoesUntilItIsTurnedOn() {
        var s = said(); #expect(!s.isCoached); walk(&s); s.say(.worthIt, now: at(13), calendar: cal)
        let said1 = s.toCoach(pens: FakePens(), now: at(13), calendar: cal); #expect(said1 == nil); #expect(s.coaching == nil)
    }
    @Test func turnedOnItBeginsWithTheWalksTheyHave() throws {
        var s = self.said(); walk(&s); s.say(.worthIt, now: at(13), calendar: cal); s.getCoached(true, now: at(14), calendar: cal)
        let said2 = talk(&s, now: at(14)); let said = try #require(said2?.said), one = try #require(said.strolls?.first)
        #expect(one.did == .went && one.kind == .dumplings && one.minutes == 14 && one.part == .midday && one.worth == true && one.day == Stall.key(at(12), cal))
        let said3 = talk(&s, now: at(14)); #expect(said3 == nil, "and once it's heard there's nothing more to say"); #expect(s.coachPlan(now: at(14), calendar: cal) == plan)
    }
    @Test func itNeverHearsWhichPlaceItWas() throws {
        var s = coached(); walk(&s); let said4 = talk(&s); let text = try #require(said4).say
        for word in ["Lucky", "Fold", "latitude", "want", "dumplings at"] { #expect(!text.contains(word), "\(word)") }
    }
    @Test func aNoSaysWhyAndCanBeTakenBack() throws {
        var s = coached(); _ = talk(&s); s.no(.tooFar, now: at(9), calendar: cal); #expect(s.coaching?.untold.map(\.why) == [.far]); s.back(now: at(9)); #expect(s.coaching?.untold.isEmpty == true)
        s.no(.gone, now: at(9), calendar: cal); #expect(s.coaching?.untold.isEmpty == true, "a place that closed says nothing about them")
    }
    @Test func aWalkSaidAgainIsOneWalk() {
        var s = coached(); walk(&s); #expect(s.coaching?.untold.count == 1); s.say(.worthIt, now: at(13), calendar: cal); #expect(s.coaching?.untold.count == 1 && s.coaching?.untold.first?.worth == true)
    }
    /// They rated the walk while the first message was on its way. That still has to go.
    @Test func whatHappensMeanwhileIsNotLost() throws {
        var s = coached(); walk(&s); let said5 = s.toCoach(pens: FakePens(), now: at(13), calendar: cal); let ask = try #require(said5); s.say(.worthIt, now: at(13), calendar: cal); s.hear(.init(.set, plan: plan), to: ask, now: at(13)); #expect(s.coaching?.untold.count == 1)
    }
    @Test func turnedOffItIsForgottenEverywhere() throws {
        var s = coached(); _ = talk(&s); s.getCoached(false, now: at(10), calendar: cal); #expect(!s.isCoached && s.coachPlan(now: at(10), calendar: cal) == nil)
        let said6 = s.toCoach(pens: FakePens(), now: at(10), calendar: cal); let ask = try #require(said6); #expect(ask.want == .forget)
        let said7 = s.toCoach(pens: FakePens(), now: at(9, day: 30), calendar: cal); #expect(said7?.want == .forget, "until our server has heard it"); s.hear(.init(.gone), to: ask, now: at(10)); #expect(s.coaching == nil)
    }
    @Test func turnedOnAgainItForgetsFirst() { var s = coached(); _ = talk(&s); s.getCoached(false, now: at(10), calendar: cal); s.getCoached(true, now: at(10), calendar: cal); let said8 = talk(&s, now: at(10)); #expect(said8?.want == .forget); let said9 = talk(&s, now: at(10)); #expect(said9?.want == .hear) }
    @Test func erasingEverythingReachesTheCoachWithTheSameKey() throws {
        var s = coached(); let said10 = talk(&s); let key = try #require(said10).key; walk(&s); s.forgetEverything(); #expect(s.isCoached && s.coaching?.untold.isEmpty == true); let said11 = talk(&s); let ask = try #require(said11); #expect(ask.want == .forget && ask.key == key)
    }
    @Test func theKeyStaysAsLongAsTheCoachKnowsThemByIt() throws { var s = coached(); let said12 = talk(&s); let key = try #require(said12).key; s.wake(now: at(9, day: 30), calendar: cal); let said13 = talk(&s, now: at(9, day: 30)); #expect(said13?.key == key) }
    @Test func oneMessageHasTwelveAtMost() { var s = coached(); let one = { var t = s; walk(&t); return t.coaching!.untold[0] }(); s.coaching!.untold = (0..<30).map { _ in var o = one; o.id = UUID(); return o }; let said14 = talk(&s); #expect(said14?.strolls == 12); let said15 = talk(&s); #expect(said15?.strolls == 12); let said16 = talk(&s); #expect(said16?.strolls == 6); let said17 = talk(&s); #expect(said17 == nil) }

    // MARK: Whose it is

    /// A guest gets no picks of their own, so a guest has no coach either. An account alone turns nothing on, and neither does the yes alone.
    @MainActor @Test func onlyWhoeverSignedInAndSaidYesHasOne() async throws {
        let one = PretendKeeper(); one.stall = offered(); one.stall.holdBack(); one.stall.getHelp(true); one.stall.getCoached(true, now: at(9), calendar: cal); #expect(!one.stall.isCoached && one.stall.coaching == nil, "a guest")
        walk(&one.stall); let nothing = one.stall.toCoach(pens: FakePens(), now: at(13), calendar: cal); #expect(nothing == nil)
        one.stall.getHelp(false); #expect(await one.signIn() == nil); one.stall.getCoached(true, now: at(13), calendar: cal); #expect(!one.stall.isCoached && one.stall.coaching == nil, "no yes to better picks")
        one.stall.getHelp(true); #expect(!one.stall.isCoached, "it's off until they turn it on"); one.stall.getCoached(true, now: at(13), calendar: cal); #expect(one.stall.isCoached)
        var here = coached(); #expect(here.isCoached, "a copy that signs nobody in has no guests"); here.holdBack(); #expect(!here.isCoached && here.coachPlan(now: at(9), calendar: cal) == nil)
    }
    /// Then the coach would know more than anybody was asked for. So it's off, our server forgets it all, and it doesn't come back by itself.
    @MainActor @Test(arguments: ["signs out", "stops it at Apple", "takes the yes back"]) func signingOutOrTakingTheYesBackEndsIt(_ how: String) async throws {
        let one = PretendKeeper(); one.stall = offered(); one.stall.holdBack(); _ = await one.signedIn(); one.stall.getHelp(true); one.stall.getCoached(true, now: at(9), calendar: cal)
        let first = talk(&one.stall), key = try #require(first).key; #expect(one.stall.coachPlan(now: at(9), calendar: cal) == plan)
        switch how { case "signs out": #expect(await one.signOut() == nil); case "stops it at Apple": one.stillHolds = false; await one.askWhetherItHolds(); #expect(!one.isIn); one.stillHolds = true; default: one.stall.getHelp(false) }
        #expect(!one.stall.isCoached && one.stall.coachPlan(now: at(9), calendar: cal) == nil && one.stall.coached([outing()], now: at(9), calendar: cal) == nil)
        if one.isIn { one.stall.getHelp(true) } else { #expect(await one.signIn() == nil) }; #expect(one.stall.letsItPick && !one.stall.isCoached)
        let bye = talk(&one.stall); #expect(bye?.want == .forget && bye?.key == key); #expect(one.stall.coaching == nil)
    }
    /// What's planned for them goes by what they like and how often they'd like it, and nothing the coach says changes a plan.
    @Test func whatIsPlannedStaysPlanned() async throws {
        var off = RhythmTests.planned(), on = off; on.getCoached(true, now: at(9), calendar: cal); _ = talk(&on); #expect(on.coachPlan(now: at(9), calendar: cal) == plan)
        await off.plansAhead(RhythmTests.around()); await on.plansAhead(RhythmTests.around()); func walks(_ s: Stall) -> [String] { s.plans.map { "\($0.words) \($0.spot.key) \($0.leave)" } }
        #expect(walks(on).count == 3 && walks(on) == walks(off)); let was = on.plans
        var r = SplitMix(1); on.look(for: .minutes(30, .soon), now: at(9), calendar: cal); on.found(.success([outing("bread", minutes: 24, leave: at(9, 30)), outing(leave: at(9, 30))]), now: at(9), calendar: cal, using: &r)
        #expect(on.current?.minutes == 14, "what's left to the app is the coach's to narrow"); #expect(on.plans == was)
    }
    /// They've named it, so it's what goes up, however the coach sees it.
    @Test func whatTheyAskForGoesFirst() {
        var s = coached(), r = SplitMix(1); _ = talk(&s); let bread = outing("bread", minutes: 24, leave: at(12, 30)); s.look(for: .want(bread.want, .soon), now: at(9), calendar: cal); s.found(.success([bread]), now: at(9), calendar: cal, using: &r); #expect(s.current?.id == bread.id)
    }

    /// It only ever narrows what the phone allows, and says nothing about yesterday.
    @Test func itsPlanDecidesAmongWhatMayGoUp() {
        var s = coached(); let near = outing(), far = outing(minutes: 24), park = outing("a park", minutes: 9, kind: .place); #expect(s.coached([near, far, park], now: at(9), calendar: cal) == nil); _ = talk(&s)
        #expect(s.coached([far, park, near], now: at(9), calendar: cal)?.map(\.id) == [near.id]); #expect(s.coached([far, park], now: at(9), calendar: cal)?.map(\.id) == [park.id]); #expect(s.coached([far], now: at(9), calendar: cal) == nil); #expect(s.coached([near], now: at(9, day: 13), calendar: cal) == nil)
    }
    /// It says why only as long as that's true of the walk, and never how much it aims for: the one number for a week is their own goal.
    @Test func itSpeaksPlainly() {
        var o = outing(); #expect(words.coach(plan, on: o) == nil, "it isn't the coach's"); o.isCoached = true; #expect(words.coach(plan, on: o) == "A little further than lately." && words.coach(nil, on: o) == nil)
        var short = outing(minutes: 6), park = outing("a park", minutes: 14, kind: .place), plan = plan; short.isCoached = true; park.isCoached = true; #expect(words.coach(plan, on: short) == nil && words.coach(plan, on: park) == nil)
        for (because, says) in [(CoachPlan.Because.kind, "It's something that gets you out."), (.change, "Something you haven't had in a while.")] { plan.because = because; #expect(words.coach(plan, on: o) == says && words.coach(plan, on: park) == nil) }
        plan.because = .part; #expect(words.coach(plan, on: park) == "That's your time of day."); park.leave = at(18); #expect(words.coach(plan, on: park) == nil)
        plan.because = .easy; #expect(words.coach(plan, on: short) == "A short one, for an easy day."); plan.because = nil; #expect(words.coach(plan, on: short) == nil)
    }

    // MARK: What came from it

    /// Looks for today's sign among these.
    private func look(_ s: inout Stall, for ask: Ask? = nil, among some: [Outing], now: Date = at(9)) { var r = SplitMix(3); s.look(for: ask, now: now, calendar: cal); s.found(.success(some), now: now, calendar: cal, using: &r) }
    private let park = outing("a park", minutes: 24, kind: .place)

    @Test func whatItPickedIsMarkedAllTheWay() throws {
        var s = coached(); look(&s, among: [outing(), park]); #expect(s.current?.isCoached == nil, "nobody has heard from it yet"); #expect(!s.hasWordFromCoach(now: at(9), calendar: cal) && words.title(of: s) == "Today's suggestion")
        _ = talk(&s); #expect(s.hasWordFromCoach(now: at(9), calendar: cal)); look(&s, among: [outing(), park]); #expect(s.current?.isCoached == true && s.current?.want.words == "dumplings" && words.title(of: s) == "Suggestion from coach")
        #expect(s.others.allSatisfy { $0.isCoached == nil }, "only the one it had in mind"); #expect(s.hasWordFromCoach(now: at(9), calendar: cal), "they've only seen it")
        s.yes(now: at(9), calendar: cal); #expect(!s.hasWordFromCoach(now: at(9), calendar: cal) && s.plan?.isCoached == true); let kept = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(kept.plan?.isCoached == true)
        s.setOff(now: at(12, 30)); s.arrive(now: at(12, 44), calendar: cal); #expect(s.crate.last?.isCoached == true)
    }
    @Test func whatTheyAskedForByNameIsTheirs() {
        var s = coached(); _ = talk(&s); look(&s, for: .want(dumplings, .now), among: [outing(leave: at(9))]); #expect(s.current != nil && s.current?.isCoached == nil)
        look(&s, for: .minutes(25, .soon), among: [outing(), park]); #expect(s.current?.isCoached == true, "minutes leave it to the app what for"); #expect(words.title(of: s) == "Up to 25 minutes")
    }
    @Test func notTodayAnswersItAndSoDoesNothingNear() {
        var s = coached(); _ = talk(&s); look(&s, among: [outing()]); s.no(nil, now: at(9), calendar: cal); #expect(!s.hasWordFromCoach(now: at(9), calendar: cal))
        var far = coached(); _ = talk(&far); look(&far, among: [park]); #expect(far.current?.isCoached == nil && !far.hasWordFromCoach(now: at(9), calendar: cal), "the page doesn't go on promising one")
        // An ordinary one before the coach has said anything answers nothing.
        var early = coached(); look(&early, among: [outing()]); _ = talk(&early); #expect(early.hasWordFromCoach(now: at(9), calendar: cal)); #expect(!early.hasWordFromCoach(now: at(9, day: 13), calendar: cal))
    }
    @Test func turnedOffNothingThatIsUpIsStillFromIt() {
        var s = coached(); _ = talk(&s); look(&s, among: [outing()]); s.getCoached(false, now: at(9), calendar: cal); #expect(s.current != nil && s.current?.isCoached == nil && words.title(of: s) == "Today's suggestion" && !s.hasWordFromCoach(now: at(9), calendar: cal))
    }

    /// The word once a day is about what the coach picked, too, and says so.
    @Test func theNextWalkFollowsIt() throws {
        var s = coached(); let some = [outing(leave: at(12, 30, day: 13)), outing("a park", minutes: 8, leave: at(12, 30, day: 13), kind: .place), outing("a park", minutes: 24, leave: at(12, 30, day: 13), kind: .place)]
        func next(_ s: Stall, _ seed: UInt64) -> Outing? { var r = SplitMix(seed); return s.next(from: .up(some, beside: []), now: at(9), calendar: cal, using: &r)?.outing }
        #expect((1..<9).allSatisfy { next(s, $0)?.isCoached == nil }); _ = talk(&s); #expect((1..<9).allSatisfy { next(s, $0)?.isCoached == true && next(s, $0)?.want.words == "dumplings" })
        var o = outing(); let up = { HeadsUp(at: at(12), about: .walk($0, Gap(from: nil, to: at(14)), isDry: true)) }; #expect(words.note(up(o)).subtitle == nil); o.isCoached = true; let note = words.note(up(o))
        #expect(note.title == "Dumplings at 12:30?"); #expect(note.subtitle == "Suggestion from coach"); #expect(note.body == "You're free until 2. Lucky Fold is 14 minutes away, and it stays dry."); #expect(note.answers.count == 3)
    }

    // MARK: Together

    /// Out on some days of one week, from Monday the 11th. Every second one came from the coach, unless none did.
    private func out(_ days: Int, aim: Int = 3, coached: Bool = true, goals: [Goal] = [.outFiveDays]) -> Stall {
        var s = Stall(now: at(8, day: 11), secret: secret); s.answerJoys(now: at(8, day: 11)); s.aim(for: goals, numbers: [.outFiveDays: aim], calendar: cal); s.add(dumplings)
        for day in 0..<days {
            let now = at(9, day: 11 + day); var o = outing(leave: at(12, 30, day: 11 + day)); o.isCoached = coached && day % 2 == 0 ? true : nil
            s.look(now: now, calendar: cal); s.putUp(o, now: now); s.yes(now: now, calendar: cal); s.setOff(now: at(12, 30, day: 11 + day)); s.arrive(now: at(12, 44, day: 11 + day), calendar: cal); s.say(.sweet, now: at(12, 45, day: 11 + day), calendar: cal)
        }
        return s
    }
    @Test func theirGoalSaysHowManyWereWithTheCoach() throws {
        let week = try #require(out(2).withCoach(now: at(20, day: 12), calendar: cal)); #expect(words.withCoach(week) == "2 of 3 days this week, 1 with coach"); #expect(out(2, goals: [.withAFriend]).withCoach(now: at(20, day: 12), calendar: cal) == nil)
    }
    @Test func gettingThereTogetherIsOneLabel() throws {
        func label(_ s: Stall) -> [Sticker] { s.stickers(calendar: cal, degrees: .fahrenheit).filter { LabelKind($0) == .coach } }
        #expect(label(out(2)).isEmpty && label(out(3, coached: false)).isEmpty && label(out(3, goals: [.withAFriend])).isEmpty)
        let one = try #require(label(out(3)).first); #expect(one.label == "TEAM EFFORT" && one.story == "You went out 3 days in a week, 2 of them with coach." && one.paint == Purpose.people.tile)
        var more = out(4); #expect(label(more).count == 1 && label(more).first?.story == one.story, "once, for the week it was"); more.aim(for: [.outFiveDays], numbers: [.outFiveDays: 6], calendar: cal); #expect(label(more).count == 1, "also when they aim for more later")
        #expect(label(out(1, aim: 1)).first?.story == "You went out 1 day in a week, with coach." && label(out(2, aim: 2)).first?.story == "You went out 2 days in a week, 1 of them with coach.")
    }

    // MARK: Saying that there is one

    @Test func theyHearOfItFromTheSecondDay() throws {
        var s = Stall(now: at(9, day: 1), secret: secret); s.answerJoys(now: at(9, day: 1)); s.add(dumplings)
        func opens(_ day: Int) -> Bool { _ = s.greet(mayLook: false, now: at(9, day: day), calendar: cal); return s.offersCoach(now: at(9, day: day), calendar: cal) }
        #expect(!s.isNew && !opens(1) && !opens(1)); #expect(!opens(2) && !opens(3), "without a yes to better picks nobody can have one"); s.getHelp(true); #expect(opens(4) && opens(4) && opens(10)); s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(!opens(11), "a week is enough")
        var no = Stall(now: at(9, day: 1), secret: secret); no.add(dumplings); no.answerJoys(now: at(9, day: 1)); no.getHelp(true); for day in 1...2 { _ = no.greet(mayLook: false, now: at(9, day: day), calendar: cal) }
        #expect(no.offersCoach(now: at(9, day: 2), calendar: cal)); var on = no; no.passCoach(); #expect(!no.offersCoach(now: at(9, day: 2), calendar: cal)); no.forgetEverything(); #expect(!no.offersCoach(now: at(9, day: 2), calendar: cal), "asked once is asked once")
        on.getCoached(true, now: at(9, day: 2), calendar: cal); on.getCoached(false, now: at(9, day: 2), calendar: cal); #expect(!on.offersCoach(now: at(9, day: 2), calendar: cal))
    }
    @Test func anOlderFileHasNoCoach() throws {
        var file = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(said())) as? [String: Any]); file["coaching"] = nil; #expect(try JSONDecoder().decode(Stall.self, from: JSONSerialization.data(withJSONObject: file)).coaching == nil)
    }
}
