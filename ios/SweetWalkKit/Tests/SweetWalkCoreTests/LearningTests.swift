import Foundation
import Testing
@testable import SweetWalkCore

struct TasteTests {
    let o = outing(minutes: 24)
    var features: [String] { Taste.features(of: o, been: [], calendar: cal) }

    @Test(arguments: [(Taste.Reason.tooFar, "far/"), (.badTime, "time/"), (.notInTheMood, "want/")])
    func aReasonBlamesOneThing(_ reason: Taste.Reason, _ blamed: String) {
        var taste = Taste()
        taste.learn(features, yes: false, because: reason)
        for f in features { if f.hasPrefix(blamed) { #expect(taste.belief(f).mean < Taste.prior(f).mean) } else { #expect(taste.belief(f) == Taste.prior(f)) } }
    }
    @Test func answersMoveTheChanceTheRightWay() {
        var up = Taste(), down = Taste()
        let before = up.chance(features)
        up.learn(features, yes: true); down.learn(features, yes: false)
        #expect(up.chance(features) > before && down.chance(features) < before)
    }
    /// The very next sign is always nearer (see `NextTimeTests`). This is about all the ones after it.
    @Test func tooFarIsRemembered() {
        var nearer = 0
        for seed in 0..<400 as Range<UInt64> {
            var taste = Taste(), random = SplitMix(seed)
            for _ in 0..<3 { taste.learn(features, yes: false, because: .tooFar) }
            let options = [24, 9].map { Outing(want: o.want, spot: spot("Place \($0)", $0), leave: o.leave, hour: o.hour) }
            nearer += Planner.choose(from: options, taste: taste, been: [], last: nil, calendar: cal, using: &random)!.minutes == 9 ? 1 : 0
        }
        print("NEARER after three times too far: \(nearer) of 400")
        #expect(nearer > 340, "\(nearer) of 400")
    }
    @Test func theSignGoesUpForTheMomentOfTheOldHabit() {
        let options = (8...18).map { h in Outing(want: o.want, spot: o.spot, leave: at(h), hour: o.hour) }, swap = Swap("scrolling", around: 15)
        var close = 0, stubborn = 0
        for seed in 0..<300 as Range<UInt64> {
            var taste = Taste(), random = SplitMix(seed); taste.expect([swap], calendar: cal)
            if Planner.choose(from: options, taste: taste, been: [], last: nil, habits: [swap], calendar: cal, using: &random)!.leave == at(15) { close += 1 }
            for _ in 0..<3 { taste.learn(["time/afternoon"], yes: false, because: .badTime) }
            if Planner.choose(from: options, taste: taste, been: [], last: nil, habits: [swap], calendar: cal, using: &random)!.leave == at(15) { stubborn += 1 }
        }
        #expect(close > 170, "\(close) of 300"); #expect(stubborn < 60, "answers overrule it: \(stubborn) of 300")
    }
    @Test func forgettingIsComplete() {
        var taste = Taste()
        for f in 0..<5 { taste.learn(features, yes: f % 2 == 0) }
        taste.forget("time/midday")
        #expect(taste.belief("time/midday") == Taste.prior("time/midday"))
        taste.forgetEverything()
        #expect(taste == Taste())
    }
    @Test func aPreferenceNeedsBothSides() {
        var taste = Taste()
        for _ in 0..<6 { taste.learn(["company/alone", "place/known"], yes: true) }
        #expect(taste.opinions(wants: []).isEmpty, "going alone six times doesn't mean liking it better")
        for _ in 0..<4 { taste.learn(["company/together", "place/new"], yes: false) }
        #expect(Set(taste.opinions(wants: []).map(\.words)) == ["You'd rather go alone.", "You like places you know."])
    }
    @Test func opinionsNeedEvidence() {
        var taste = Taste()
        taste.learn(features, yes: false, because: .tooFar)
        #expect(taste.opinions(wants: [o.want]).isEmpty, "one answer isn't an opinion")
        for _ in 0..<3 { taste.learn(features, yes: false, because: .tooFar) }
        #expect(taste.opinions(wants: [o.want]).map(\.words) == ["More than twenty minutes is too far."])
    }

    /// People with made-up tastes, to see whether the phone finds them out quickly enough to matter.
    struct Person {
        var likes: [String: Double]
        init(wants: [Want], _ random: inout SplitMix) {
            likes = [:]
            for w in wants { likes["want/\(w.id)"] = Double.random(in: -2...2, using: &random) }
            for f in ["time/morning", "time/midday", "time/afternoon", "far/short", "far/middle", "far/long"] { likes[f] = Double.random(in: -1.5...1.5, using: &random) }
        }
        func score(_ f: [String]) -> Double { f.reduce(-0.5) { $0 + (likes[$1] ?? 0) } }
        func reason(_ f: [String]) -> Taste.Reason {
            let worst = f.min { (likes[$0] ?? 9) < (likes[$1] ?? 9) }!
            return worst.hasPrefix("far/") ? .tooFar : worst.hasPrefix("time/") ? .badTime : .notInTheMood
        }
    }
    static func simulate(people: Int, days: Int = 28, learns: Bool, reasons: Bool) -> (firstWeek: Double, lastWeek: Double) {
        var yes = [Double](repeating: 0, count: days)
        for seed in 0..<UInt64(people) {
            var random = SplitMix(seed &* 7919 &+ 13)
            let wants = ["dumplings", "bread", "coffee", "books", "gelato"].map { want($0) }
            // Ids are random, so pin them: the same seed must always mean the same person.
            let pinned = wants.enumerated().map { i, w in Want(w.words, .food, id: UUID(uuidString: "00000000-0000-0000-0000-00000000000\(i)")!)! }
            let person = Person(wants: pinned, &random)
            let options = pinned.flatMap { w in [8, 15, 24].flatMap { m in [9, 12, 15].map { h in Outing(want: w, spot: spot("\(w.words)\(m)", m), leave: at(h), hour: clear().hours[h]) } } }
            var taste = Taste(), last: UUID?
            for day in 0..<days {
                let o = learns ? Planner.choose(from: options, taste: taste, been: [], last: last, calendar: cal, using: &random)! : options.randomElement(using: &random)!
                let f = Taste.features(of: o, been: [], calendar: cal), says = Double.random(in: 0..<1, using: &random) < 1 / (1 + exp(-person.score(f)))
                taste.learn(f, yes: says, because: !says && reasons ? person.reason(f) : nil)
                yes[day] += says ? 1 : 0; last = o.want.id
            }
        }
        func rate(_ r: Range<Int>) -> Double { yes[r].reduce(0, +) / Double(people * r.count) }
        return (rate(0..<7), rate(days - 7..<days))
    }
    @Test func learnsFromDaysNotMonths() throws {
        let guessing = Self.simulate(people: 400, learns: false, reasons: false), quietly = Self.simulate(people: 400, learns: true, reasons: false), told = Self.simulate(people: 400, learns: true, reasons: true)
        print("SIMULATED share of signs accepted, 400 made-up people. Guessing \(guessing) | learning from yes and no \(quietly) | also from reasons \(told)")
        #expect(told.lastWeek > guessing.lastWeek + 0.2)
        #expect(told.firstWeek > guessing.firstWeek + 0.05, "it helps in the first week")
        #expect(told.lastWeek >= quietly.lastWeek - 0.02, "asking why never makes it worse")
    }
}

/// Every combination of coin flips, so the promise is checked exactly instead of sampled.
struct Coins: RandomNumberGenerator { var flips: [Bool]; mutating func next() -> UInt64 { flips.removeFirst() ? .max : 0 } }

struct PrivateAnswerTests {
    /// The collector follows the same file, in test/answers.test.mjs. If either side changes alone, one of the two goes red.
    @Test func thePhoneAndTheCollectorFollowTheSameRules() throws {
        struct Rules: Decodable { var truthOdds: Double, lifetime: Int, fewest: Int, schedule: [PrivateAnswer.Question], good: [PrivateAnswer] }
        let file = try Data(contentsOf: repo.appending(path: "shared/answers.json")), rules = try JSONDecoder().decode(Rules.self, from: file)
        #expect(rules.lifetime == PrivateAnswer.lifetime && rules.fewest == PrivateAnswer.Total.fewest)
        #expect((0..<rules.lifetime).map { PrivateAnswer.due(week: $0, countsWalks: true) } == rules.schedule)
        let honest = [(false, false), (false, true), (true, false), (true, true)].filter { a, b in var c = Coins(flips: [a, b]); return PrivateAnswer.maybeLie(true, using: &c) }.count
        #expect(Double(honest) / 4 == rules.truthOdds)
        // Every message a phone can send is one the collector is tested with, letter for letter.
        let raw = try #require((JSONSerialization.jsonObject(with: file) as? [String: Any])?["good"] as? [[String: Any]])
        for (message, sent) in zip(raw, rules.good) { #expect(Set(try #require(JSONSerialization.jsonObject(with: Data(sent.json.utf8)) as? [String: Any]).keys) == Set(message.keys)) }
        for q in PrivateAnswer.Question.allCases { for day in q == .walk ? [PrivateAnswer.Day.sign, .quiet] : [nil] { #expect(rules.good.contains { $0.q == q && $0.day == day }) } }
    }
    @Test func oneAnswerInFourIsALieWhateverTheTruth() {
        for truth in [true, false] {
            let sent = [(false, false), (false, true), (true, false), (true, true)].map { a, b -> Bool in var c = Coins(flips: [a, b]); return PrivateAnswer.maybeLie(truth, using: &c) }
            #expect(sent.filter { $0 == truth }.count == 3)
        }
        // So any message is at most 3 times likelier from one person than from another. That is the whole promise.
    }
    @Test func theLiesCancelOut() throws {
        for truth in [0.1, 0.35, 0.8] {
            var random = SplitMix(5), yes = 0
            let n = 40_000
            for _ in 0..<n { yes += PrivateAnswer.maybeLie(Double.random(in: 0..<1, using: &random) < truth, using: &random) ? 1 : 0 }
            let total = try #require(PrivateAnswer.Total(yes: yes, of: n))
            #expect(abs(total.share - truth) < 0.015 && total.give < 0.011, "\(truth): \(total)")
        }
    }
    @Test func theStatedRangeIsHonest() {
        var random = SplitMix(11), inside = 0
        for _ in 0..<400 {
            var yes = 0
            for _ in 0..<1000 { yes += PrivateAnswer.maybeLie(Double.random(in: 0..<1, using: &random) < 0.4, using: &random) ? 1 : 0 }
            let t = PrivateAnswer.Total(yes: yes, of: 1000)!
            inside += abs(t.share - 0.4) <= t.give ? 1 : 0
        }
        #expect(inside > 368 && inside < 392, "\(inside) of 400 should be about 380")
    }
    @Test func smallGroupsStayUnknown() { #expect(PrivateAnswer.Total(yes: 500, of: 999) == nil); #expect(PrivateAnswer.Total(yes: 500, of: 1000) != nil) }
    @Test func theMessageSaysNothingElse() throws {
        var random = SplitMix(1)
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let walk = try JSONSerialization.jsonObject(with: encoder.encode(PrivateAnswer(.walk, day: .quiet, truth: true, using: &random))) as! [String: Any]
        #expect(Set(walk.keys) == ["v", "q", "day", "a"])
        let worth = try JSONSerialization.jsonObject(with: encoder.encode(PrivateAnswer(.worth, truth: true, using: &random))) as! [String: Any]
        #expect(Set(worth.keys) == ["v", "q", "a"])
    }
}
