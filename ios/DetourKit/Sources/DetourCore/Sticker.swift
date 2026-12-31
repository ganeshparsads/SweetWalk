import Foundation

/// A produce label for something that really happened on a walk.
///
/// `LabelKind` has the thirteen kinds there are, and My labels shows each from the start. Nothing counts down to one, nobody is told to go and get it, and nothing takes one away.
public struct Sticker: Equatable, Identifiable, Sendable {
    /// What it's for, whatever language it's read in.
    public var id: String
    public var label, story: String
    public var when: Date
    /// One mark on the rim for each.
    public var minutes: Int
    /// One of the five colors, and on a label it's only a color.
    public var paint: Paint
    /// The walk it came from.
    public var walk: UUID

    /// Fruit labels carry a four-digit number. Ours is the day.
    public func number(_ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.month, .day], from: when)
        return String(format: "%02d%02d", c.month!, c.day!)
    }

    fileprivate static func all(from stall: Stall, _ calendar: Calendar, _ degrees: Degrees) -> [Sticker] {
        var all: [Sticker] = [], has: Set<String> = [], days: [String: Set<Date>] = [:], spots: [Spot] = [], seasons: Set<String> = []
        let homes = stall.addresses()
        for slice in stall.crate {
            let words = slice.with == slice.words ? say("a walk with \(slice.words)") : slice.words, place = slice.place, id = homes[slice.id]!
            func stick(_ key: String, _ label: @autoclosure () -> String, _ story: @autoclosure () -> String, _ purpose: Purpose? = nil) {
                guard has.insert(key).inserted else { return }
                all.append(Sticker(id: key, label: label(), story: story(), when: slice.when, minutes: slice.minutes, paint: (purpose ?? slice.purpose).tile, walk: slice.id))
            }
            if all.isEmpty { stick("first", say("DAY ONE"), say("The first thing you went out for: \(words).")) }
            if let who = slice.with {
                if Words.apart(who).count > 1 { stick("with/\(who.lowercased())", say("ONE FOR ALL"), say("You, \(who), at \(place).")) } else { stick("with/\(who.lowercased())", say("TWO FOR ONE"), say("You and \(who), at \(place).")) }
            }
            if let habit = slice.tookThePlaceOf { stick("instead/\(habit)", say("FAIR TRADE"), say("\(words.capitalizedFirst), instead of \(Swap.said(habit)).")) }
            if (4..<9).contains(calendar.component(.hour, from: slice.when)) { stick("early", say("FIRST PICK"), say("You were at \(place) before nine.")) }
            if slice.spot?.way == .bike { stick("bike", say("BIKE RIDE"), say("You rode to \(place).")) }
            if let t = slice.tempF, t < 40 { stick("cold", say("COLD SNAP"), say("\(degrees.write(t)), and you went for \(words).")) }
            if let spot = slice.spot {
                if let sun = Daylight.on(slice.when, latitude: spot.latitude, longitude: spot.longitude, calendar: calendar), slice.when > sun.end - 3600, slice.when < sun.end + 900 { stick("golden", say("GOLDEN"), say("You got to \(place) as the sun went down.")) }
                if !spots.isEmpty, spots.allSatisfy({ $0.at.meters(to: spot.at) > 50_000 }) { stick("away/\(id)", say("IMPORTED"), say("\(words.capitalizedFirst) in another town.")) }
                spots.append(spot)
            }
            // The season they started in is nothing new. Every one after that is.
            let season = season(of: slice, calendar)
            if seasons.insert(season.id).inserted, seasons.count > 1 { stick("season/\(season.id)", season.label, say("Your first of the season, at \(place).")) }
            days[id, default: []].insert(calendar.startOfDay(for: slice.when))
            if days[id]!.count == 4 { stick("usual/\(id)", say("THE USUAL"), say("\(place) knows what you're having.")) }
            if days.count == 5 { stick("local", say("LOCAL"), say("You know your way around here now.")) }
            if let team = slice.team { stick("coach", say("TEAM EFFORT"), team.days == 1 ? say("You went out 1 day in a week, with coach.") : team.coached == 1 ? say("You went out \(team.days) days in a week, 1 of them with coach.") : say("You went out \(team.days) days in a week, \(team.coached) of them with coach."), .people) }
            for thing in slice.spotted.map(\.thing) + slice.own { stick("found/\(thing.lowercased())", thing.uppercased(with: Tongue.current.locale), say("You found it at \(place)."), .of(thing)) }
        }
        return all
    }
    private static func season(of slice: Stall.Slice, _ calendar: Calendar) -> (id: String, label: String) {
        let c = calendar.dateComponents([.year, .month], from: slice.when), south = (slice.spot?.latitude ?? 1) < 0
        let index = (c.month! % 12 / 3 + (south ? 2 : 0)) % 4
        // December belongs to the season it starts.
        return ("\(index) \(c.month! == 12 ? c.year! + 1 : c.year!)", [say("WINTER CROP"), say("SPRING CROP"), say("SUMMER CROP"), say("AUTUMN CROP")][index])
    }
}
extension Stall {
    /// Every label so far, oldest first. They're worked out from the walks each time, so the two can't disagree.
    public func stickers(calendar: Calendar, degrees: Degrees) -> [Sticker] { Sticker.all(from: self, calendar, degrees) }
}
