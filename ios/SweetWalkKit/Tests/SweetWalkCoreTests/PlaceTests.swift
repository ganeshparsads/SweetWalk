import Foundation
import Testing
@testable import SweetWalkCore

/// Lives through an outing from the sign to the last question.
func goOut(_ s: inout Stall, _ words: String = "dumplings", to name: String = "Lucky Fold", _ dot: Dot = Dot(40.71, -74), on day: Int, month: Int = 5, hour: Int = 12, minutes: Int = 14, way: Way = .foot, with who: String? = nil, tempF: Double = 61, tips: [Tip] = [], sees: Bool = true) {
    let now = at(hour - 1, 0, day: day, month: month), leave = at(hour, 0, day: day, month: month)
    var r = SplitMix(UInt64(day)), hour = clear(from: leave, hours: 1).hours[0]; hour.tempF = tempF
    var o = Outing(want: want(words), company: who, spot: Spot(name: name, latitude: dot.latitude, longitude: dot.longitude, minutes: minutes, way: way), leave: leave, hour: hour); o.tips = tips
    s.add(o.want); s.look(now: now, calendar: cal); s.found(.success([o]), now: now, calendar: cal, using: &r)
    s.yes(now: now, calendar: cal); s.setOff(now: leave); s.arrive(now: leave + Double(minutes) * 60, calendar: cal)
    if sees { for tip in tips { s.saw(tip, true) } }
    s.rate(true, now: leave + 1800, calendar: cal); s.tookItsPlace(true, now: leave + 1860)
}
func blank() -> Stall { var s = Stall(now: at(8), secret: secret); s.answerJoys(now: at(8)); return s }
let heron = Tip(.alive, "great blue heron", "A great blue heron was here on Sunday.", from: .sightings, asOf: at(8), until: at(20))

struct PlaceTests {
    @Test func youGetToKnowSomewhereByGoingBack() {
        var s = blank(); let w = Words(calendar: cal, locale: Locale(identifier: "en_US"))
        func say() -> String { w.known(s.place(at: spot(), calendar: cal), "Lucky Fold") }
        #expect(say() == "You and Lucky Fold haven't met.")
        goOut(&s, on: 12); #expect(say() == "You've met once, for dumplings.")
        goOut(&s, on: 12, hour: 17); #expect(say() == "You've met once, for dumplings.", "twice in a day is still one day")
        goOut(&s, "soup", on: 13); #expect(say() == "You're on nodding terms, usually for dumplings.")
        goOut(&s, on: 14); goOut(&s, on: 18); #expect(say() == "You're a regular. The usual is dumplings.")
        #expect(s.places(calendar: cal).count == 1 && s.places(calendar: cal)[0].visits.count == 5)
    }
    @Test func twoPlacesWithOneNameAreTwoPlaces() {
        var s = blank(); goOut(&s, on: 12); goOut(&s, to: "Lucky Fold", Dot(40.75, -74), on: 13)
        #expect(s.places(calendar: cal).map(\.at) == [Dot(40.75, -74), Dot(40.71, -74)], "newest first")
    }
    @Test func aPlaceCanBeForgottenCompletely() throws {
        var s = blank(); goOut(&s, on: 12, tips: [heron]); goOut(&s, "a book", to: "Second Chapter", Dot(40.72, -74), on: 13)
        s.print(ReceiptLine(at: at(9), to: "Apple Maps", sent: "Walking time to Lucky Fold")); s.avoid(spot().key, true)
        s.forget(place: spot().key)
        #expect(s.places(calendar: cal).map(\.name) == ["Second Chapter"] && !s.hasBeen(to: spot()) && s.avoided.isEmpty)
        #expect(try !String(decoding: JSONEncoder().encode(s), as: UTF8.self).contains("Lucky Fold"), "not anywhere in the file")
    }
    @Test func aPlaceToAvoidIsNeverOffered() {
        var s = blank(), r = SplitMix(1); s.add(dumplings); s.avoid(spot().key, true); s.look(now: at(9), calendar: cal)
        s.found(.success([Outing(want: dumplings, spot: spot(), leave: at(12), hour: clear().hours[12])]), now: at(9), calendar: cal, using: &r)
        #expect(s.phase == .closed(.nearby)); s.avoid(spot().key, false); #expect(s.avoided.isEmpty)
    }
    @Test func whatTheSignSaidIsOnlyFoundIfTheySayso() {
        var s = blank(); goOut(&s, on: 12, tips: [heron], sees: false); #expect(s.places(calendar: cal)[0].spotted.isEmpty)
        goOut(&s, on: 13, tips: [heron]); goOut(&s, on: 14, tips: [heron]); #expect(s.places(calendar: cal)[0].spotted == [heron], "once")
        var t = offered(); t.learn([heron], about: UUID()); #expect(t.current?.tips.isEmpty == true, "about another outing")
        t.learn((0..<30).map { Tip(.view, "thing \($0)", "A thing.", from: .map, asOf: at(8), until: at(20)) }, about: t.current!.id); #expect(t.current?.tips.count == 12)
    }
    @Test func aRunnerCanOnlyTalkAboutThisOutingAndOnlyInWordsThatAreThere() {
        var s = offered(site: "https://luckyfold.example"); s.sendRunner(); let id = s.current!.id, now = at(9), ask = RunnerAsk.news(id)
        let good = Tip(.taste, "pork dumplings", "The pork dumplings are made at noon.", from: .theirs, asOf: now, until: at(20), quote: "Our pork dumplings are made fresh at noon every day")
        var invented = good; invented.thing = "crab"; invented.line = "The crab is half price at Bob's."
        var unquoted = good; unquoted.thing = "rice"; unquoted.quote = nil
        var posing = good; posing.source = .sightings
        var forever = good; forever.thing = "noon"; forever.until = now + 400 * 86400
        s.hear(RunnerNews(trip: UUID(), state: .back, tips: [good]), to: ask, now: now, calendar: cal); #expect(s.current!.tips.isEmpty && s.run!.news == nil)
        s.hear(RunnerNews(trip: id, state: .back, errands: [Errand(at: now, did: "Read luckyfold.example", ok: true)], tips: [good, invented, unquoted, posing, forever]), to: ask, now: now, calendar: cal)
        #expect(s.current!.tips == [good] && s.run!.news?.state == .back && s.errands.count == 1)
        s.hear(RunnerNews(trip: id, state: .back, errands: s.errands, tips: [good]), to: ask, now: now, calendar: cal); #expect(s.errands.count == 1 && s.current!.tips.count == 1, "hearing it twice changes nothing")
    }
}

struct RunnerTripTests {
    /// The whole message, so nothing can be added to it by accident.
    @Test func theRunnerLearnsNothingAboutYou() throws {
        var o = outing("lemons, basil", company: "Maya"); o.spot.site = "https://cornermarket.example"; o.spot.latitude = 40.712345
        let said = try String(decoding: RunnerJSON.encoder.encode(RunnerAsk.go(.init(o))), as: UTF8.self)
        #expect(said == #"{"do":"go","items":[],"leave":"2026-05-12T16:30:00Z","minutes":14,"pays":true,"place":{"area":"40.71,-74.00","name":"Lucky Fold","site":"https://cornermarket.example"},"trip":"\#(o.id)","v":1,"want":"lemons, basil"}"#)
        let friend = RunnerAsk.Trip(outing("Maya", kind: .person))
        #expect(friend.want == "a visit" && friend.items.isEmpty, "a friend's name isn't the runner's business")
    }
    @Test func aTipSaysWhoAndWhen() {
        let w = Words(calendar: cal, locale: Locale(identifier: "en_US"))
        let tip = heron; #expect(w.source(tip, now: at(9)) == "iNaturalist, today" && w.source(tip, now: at(9, 0, day: 13)) == "iNaturalist, yesterday" && w.source(tip, now: at(9, 0, day: 20)) == "iNaturalist, May 12")
    }
}
