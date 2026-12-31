import Foundation
@testable import SweetWalkCore

let repo = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

func calendar(_ zone: String = "America/New_York") -> Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: zone)!; return c }
let cal = calendar()
/// Tuesday 12 May 2026, New York. Long, mild days, so daylight isn't the thing being tested.
func at(_ h: Int, _ m: Int = 0, day: Int = 12, month: Int = 5) -> Date { cal.date(from: DateComponents(year: 2026, month: month, day: day, hour: h, minute: m))! }

func clear(from start: Date = at(0), hours: Int = 48, change: (inout Sky.Hour) -> Void = { _ in }, alerts: [Sky.Alert] = []) -> Sky {
    Sky(hours: (0..<hours).map { i in
        var h = Sky.Hour(start: start + Double(i) * 3600, end: start + Double(i + 1) * 3600, tempF: 61, windMph: 5, rainPct: 0)
        change(&h); return h
    }, alerts: alerts)
}
func want(_ words: String, _ kind: Want.Kind = .food) -> Want { Want(words, kind)! }
func spot(_ name: String = "Lucky Fold", _ minutes: Int = 14, site: String? = nil) -> Spot { Spot(name: name, latitude: 40.71, longitude: -74, minutes: minutes, site: site) }
func outing(_ words: String = "dumplings", minutes: Int = 14, leave: Date = at(12, 30), company: String? = nil, kind: Want.Kind = .food) -> Outing {
    Outing(want: want(words, kind), company: company, spot: spot("Lucky Fold", minutes), leave: leave, hour: clear().hours[12])
}

/// Dumplings at Lucky Fold tomorrow at ten past twelve, for a friend. The same every time, unless a test wants another one.
func lunch(_ meet: Date = at(12, 10, day: 13), id: Along.ID = "iT1bgR4joyFuzJnLlide9g", what: String? = "dumplings", place: String? = "Lucky Fold", zone: String? = "America/New_York") -> Along {
    Along(id: id, what: what, place: place, at: Dot(40.7323, -73.9874), meet: meet, zone: zone)
}

/// Any number will do. It's the one the coins for private answers come from.
let secret: UInt64 = 0x5EED
let dumplings = want("dumplings"), bread = want("bread")

/// A stall with one offer up, for someone who has already said what gets them out. `JoyTests` is about being asked.
func offered(_ now: Date = at(9), site: String? = nil, asked: Bool = true) -> Stall {
    var s = Stall(now: now, secret: secret), r = SplitMix(3); s.rules.week = 1500
    if asked { s.answerJoys(now: now) }
    s.add(dumplings); s.look(now: now, calendar: cal)
    var o = Outing(want: dumplings, spot: spot(site: site), leave: at(12, 30), hour: clear().hours[12]); o.outlook = .init(asked: now, mayOrder: true)
    s.found(.success([o]), now: now, calendar: cal, using: &r)
    return s
}

/// Pens that sign anything with nothing, for whatever comes after a yes. Real ones are in `YesTests`.
struct FakePens: Pens {
    struct Pen: SweetWalkCore.Pen {
        var number: UUID, isBroken = false
        var saved: Data { Data(number.uuidString.utf8) }
        var key: Data { Data([4]) + saved + Data(count: 28) }
        func sign(_ text: Data) throws -> Data { if isBroken { throw Broken() }; return Data(count: 64) }
    }
    struct Broken: Error {}
    var isBroken = false
    func new() throws -> any SweetWalkCore.Pen { Pen(number: UUID(), isBroken: isBroken) }
    func pen(from saved: Data) throws -> any SweetWalkCore.Pen { guard let number = UUID(uuidString: String(decoding: saved, as: UTF8.self)) else { throw Broken() }; return Pen(number: number, isBroken: isBroken) }
}
extension Stall {
    /// A tap on whatever the board offers, if it offers anything.
    mutating func haveItReady(now: Date = at(9)) { if let deal { haveItReady(deal, pens: FakePens(), now: now) } }
}
extension Stall {
    /// The goal a suggestion would count toward, if that goal still needs it. No board says it any more, and what goes up is still chosen with goals in mind.
    func goal(metBy o: Outing, now: Date, calendar: Calendar) -> Goal? { goals.first { $0.fits(o, been: been) && progress(on: $0, now: now, calendar: calendar) < target(for: $0) } }
}
