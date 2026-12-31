import Foundation

/// What's been seen alive there lately, from iNaturalist, where people post what they find and others check it.
extension Sights {
    private enum Way { case around, growing, inFlower }
    /// What people are glad to see: iNaturalist's number for each group, and how often somebody marks one as a favorite, against what's usual for a bird, a mammal, a flower and so on.
    /// It's worked out from the 1,000 species reported most in the United States in the year to November 2026. A species counts as the first group it's in, and one that's in none of them
    /// never comes up. That leaves out moss and slime mold, trees and grass, and also whatever could worry somebody: snakes, spiders, bears, coyotes, most mushrooms.
    /// The words are ones that say what it is, and a name with none of them gets the first: nobody should hear that a redhead, a merlin or a brown creeper was around here.
    private static let groups: [(id: Int, glad: Double, way: Way, words: [String])] = {
        let rows: [(Way, String, [(Int, Double)])] = [
            (.around, "", [(19350, 3.4), (71261, 1.7), (5562, 1.4), (67566, 1.1)]), // Owls, hawks and eagles, hummingbirds, herons and pelicans.
            (.around, "falcon kestrel caracara", [(67570, 2.5)]),
            (.around, "duck goose swan teal", [(6912, 0.9)]),
            (.around, "woodpecker", [(17599, 0.9)]),
            (.around, "warbler bird waterthrush", [(71349, 0.9)]),
            (.around, """
                bird sparrow wren thrush jay finch oriole swallow chickadee titmouse nuthatch kinglet vireo tanager grosbeak bunting catcher phoebe waxwing robin cardinal crow raven magpie grackle lark towhee
                junco martin kingfisher cormorant loon grebe coot crane gull tern piper plover turkey quail grouse parrot parakeet peafowl pheasant cuckoo roadrunner vulture stork swift shrike thrasher starling
                flamingo condor puffin dove pigeon
                """, [(2715, 0.9), (7251, 0.85), (67561, 0.7), (3, 1)]), // Doves, songbirds, gulls and sandpipers, every other bird.
            (.around, "", [(42054, 1.7), (42075, 1.7), (526556, 1.5), (526558, 1.5), (42646, 1.2), (41660, 1), (42219, 0.95), (43791, 0.9)]), // Foxes, gray foxes, otters, weasels, opossums, raccoons, deer, beavers.
            (.around, "turtle tortoise terrapin", [(39532, 1)]),
            (.around, "butterfly", [(48663, 2.1), (47223, 1.4), (47224, 1)]), // Monarchs, swallowtails, every other butterfly.
            (.growing, "mushroom fungus polypore agaric puffball bracket shelf", [(48715, 2), (47380, 0.86), (49159, 1), (48445, 1)]), // Fly agaric, brackets, lion's mane, puffballs. The rest are for people who know which is which.
            (.inFlower, "", [(47903, 2.3), (48232, 1.3), (47181, 1.2), (48536, 1.2), (47218, 1.2), (48040, 1.2), (47329, 1.1)]), // Cacti, buttercups and poppies, heaths, arums, orchids and irises, bellflowers, lilies.
            (.inFlower, "", [(47362, 0.85), (47122, 0.75), (48623, 0.75), (48150, 0.75), (47791, 0.75)]), // Milkweeds, lupines, mints, bluebells, fireweeds.
        ]
        return rows.flatMap { way, words, kin in kin.map { ($0.0, $0.1, way, words.split(whereSeparator: \.isWhitespace).map(String.init)) } }
    }()
    /// Anything less welcome than this is everyday: a mallard, a robin, a crow.
    private static let everyday = 0.75
    /// How many days back it looks. Before that there's no short way to say when it was.
    private static let lately = 13

    /// Where to ask, and only about the place itself. It doesn't ask who saw anything, and leaves out what `alive` would refuse anyway.
    public static func aliveURL(near place: Dot, now: Date, calendar: Calendar) -> URL {
        let calendar = gregorian(calendar), first = calendar.dateComponents([.year, .month, .day], from: calendar.date(byAdding: .day, value: -lately, to: now) ?? now)
        return url("api.inaturalist.org", "/v2/observations", [
            ("lat", rounded(place.latitude)), ("lng", rounded(place.longitude)), ("radius", "0.4"), ("d1", String(format: "%04d-%02d-%02d", first.year ?? 0, first.month ?? 0, first.day ?? 0)),
            ("quality_grade", "research"), ("captive", "false"), ("geoprivacy", "open"), ("taxon_geoprivacy", "open"), ("acc_below_or_unknown", "400"), ("rank", "species"),
            ("taxon_id", groups.map { String($0.id) }.joined(separator: ",")), ("order_by", "observed_on"), ("order", "desc"), ("per_page", "200"), ("locale", "en"), ("preferred_place_id", "1"),
            ("fields", "(id:!t,quality_grade:!t,observed_on:!t,time_observed_at:!t,captive:!t,obscured:!t,geoprivacy:!t,taxon_geoprivacy:!t,positional_accuracy:!t,"
                + "annotations:(controlled_attribute_id:!t,controlled_value_id:!t,vote_score:!t),taxon:(preferred_common_name:!t,rank:!t,observations_count:!t,introduced:!t,ancestor_ids:!t))"),
        ])
    }

    private struct Sighting: Decodable {
        struct Note: Decodable { var controlledAttributeId, controlledValueId: Int; var voteScore: Int? }
        struct Taxon: Decodable { var preferredCommonName, rank: String; var observationsCount: Int; var introduced: Bool; var ancestorIds: [Int] }
        /// Its number, which is where its page is.
        var id: Int?
        var qualityGrade, observedOn: String
        var timeObservedAt: Date?
        var captive, obscured: Bool
        var geoprivacy, taxonGeoprivacy: String?
        var positionalAccuracy: Double?
        var annotations: [Note]?
        var taxon: Taxon

        /// Never one whose place is hidden, never one in captivity, and never one that nobody else has checked. A record that doesn't say can't be read, so it's refused too.
        var isOpen: Bool { !captive && !obscured && ["open", nil].contains(geoprivacy) && ["open", nil].contains(taxonGeoprivacy) && qualityGrade == "research" && positionalAccuracy ?? 0 <= 400 }
        /// What people have added about it, unless more of them disagree, by iNaturalist's number for each question and each answer.
        private func answers(_ question: Int) -> [Int] { (annotations ?? []).filter { $0.controlledAttributeId == question && $0.voteScore ?? 0 >= 0 }.map(\.controlledValueId) }
        /// Dead, an egg, or only what was left behind: a feather, a track, a bone.
        var isGone: Bool { answers(17).contains(19) || answers(1).contains(7) || answers(22).contains { $0 != 24 } }
        var isInFlower: Bool { answers(12).contains(13) }
    }

    /// iNaturalist's answer, as the few finds most worth walking to. It never says where inside the place an animal was.
    public static func alive(_ data: Data, now: Date, calendar: Calendar) throws -> [Tip] {
        struct Answer: Decodable { var results: [Readable<Sighting>] }
        let decoder = JSONDecoder(), calendar = gregorian(calendar)
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601

        let answer: Answer = try read(data, with: decoder)
        var finds: [String: (tips: [Tip], worth: Double)] = [:]
        for sighting in answer.results.compactMap(\.value) where sighting.isOpen && !sighting.isGone {
            let taxon = sighting.taxon
            guard taxon.rank == "species", let group = groups.first(where: { taxon.ancestorIds.contains($0.id) }), group.way != .inFlower || sighting.isInFlower && !taxon.introduced else { continue }
            // What's reported ten times as often is two thirds as welcome, and what people brought here is four fifths.
            let glad = group.glad * pow(0.67, log10(Double(max(1000, taxon.observationsCount)) / 100_000)) * (taxon.introduced ? 0.82 : 1)
            guard glad >= everyday, let thing = called(taxon.preferredCommonName, group.words), let day = day(sighting.observedOn, calendar), day <= now else { continue }
            let days = calendar.dateComponents([.day], from: day, to: now).day ?? -1, asOf = sighting.timeObservedAt ?? min(now, day + 43200), worth = glad * pow(0.5, Double(days) / 7)
            guard asOf <= now, (worth, asOf) > finds[thing].map({ ($0.worth, $0.tips[0].asOf) }) ?? (0, asOf) else { continue }
            let page = sighting.id.map { url("www.inaturalist.org", "/observations/\($0)").absoluteString }
            let tips = when(day, days, now, calendar).map { said, until in Tip(.alive, thing, line(thing, group.way, said), from: .sightings, asOf: asOf, until: until, page: page) }.filter { $0.line.count <= Tip.longestLine }
            if !tips.isEmpty { finds[thing] = (tips, worth) }
        }
        // The app shows the newest of these, so none of them is much less of a find than the best.
        let best = finds.values.map(\.worth).max() ?? 0
        return finds.values.filter { $0.worth >= best * 2 / 3 }.sorted { ($0.worth, $1.tips[0].thing) > ($1.worth, $0.tips[0].thing) }.prefix(4).flatMap(\.tips)
    }

    private static func line(_ thing: String, _ way: Way, _ when: String) -> String {
        // Their names are in English. In another language they stay a name, without an English "a" in front. Every one of these sentences starts with it.
        let one = (Tongue.current == .english ? thing.withArticle : thing).capitalizedFirst
        switch way {
        case .around: return say("\(one) was around here \(when).")
        case .growing: return say("\(one) was growing around here \(when).")
        case .inFlower:
            // Bluebells were, and so were bluets. A columbine was, and so was an iris or a cactus.
            let many = thing.hasSuffix("s") && !["ss", "us", "is", "os"].contains { thing.hasSuffix($0) }
            let some = thing.capitalizedFirst
            return many ? say("\(some) were in flower around here \(when).") : say("\(some) was in flower around here \(when).")
        }
    }

    static let weekdays = ["on Sunday", "on Monday", "on Tuesday", "on Wednesday", "on Thursday", "on Friday", "on Saturday"]
    /// How to say when, and how long that's right. What's from today or yesterday is said a second way too, for a walk that isn't until tomorrow.
    private static func when(_ day: Date, _ days: Int, _ now: Date, _ calendar: Calendar) -> [(String, until: Date)] {
        func end(_ later: Int) -> Date { (calendar.date(byAdding: .day, value: later + 1, to: day) ?? day) - 1 }
        let weekday = say(kept: weekdays[calendar.component(.weekday, from: day) - 1])
        switch days {
        case 0: return [(say("today"), end(0)), (weekday, end(6))]
        case 1: return [(say("yesterday"), end(1)), (weekday, end(6))]
        case 2...6: return [(weekday, end(6))]
        default:
            // Last week is the one before this one, and not just any day more than a week ago.
            guard days > 6, let week = calendar.dateInterval(of: .weekOfYear, for: now), calendar.dateInterval(of: .weekOfYear, for: week.start - 3600)?.contains(day) ?? false else { return [] }
            return [(say("last week"), week.end - 1)]
        }
    }
    /// The start of a day written "2026-12-20".
    private static func day(_ text: String, _ calendar: Calendar) -> Date? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard text.count == 10, parts.count == 3 else { return nil }
        let date = DateComponents(calendar: calendar, year: parts[0], month: parts[1], day: parts[2])
        return date.isValidDate ? date.date : nil
    }
    /// Their dates are in the usual calendar, whichever one the phone is set to.
    private static func gregorian(_ calendar: Calendar) -> Calendar {
        var usual = Calendar(identifier: .gregorian)
        usual.timeZone = calendar.timeZone; usual.firstWeekday = calendar.firstWeekday
        return usual
    }

    /// What to call it: its name, and what it is if the name doesn't say.
    private static func called(_ typed: String, _ words: [String]) -> String? {
        guard let name = name(species(typed)), !["poison", "death", "deadly"].contains(where: name.lowercased().contains) else { return nil }
        guard let what = words.first, !words.contains(where: name.lowercased().contains), name.count + what.count < Tip.longestThing else { return name }
        return "\(name) \(what)"
    }
    /// A species in the middle of a sentence: "great blue heron", "Steller's jay", "Canada goose". iNaturalist writes most of them in Title Case,
    /// and only what's named after somebody or somewhere keeps its capital.
    static func species(_ typed: String) -> String {
        let titled = typed.first?.isUppercase ?? false
        func written(_ part: Substring) -> String {
            let word = String(part), small = word.lowercased()
            if places.contains(small) { return word.capitalizedFirst }
            // If it isn't in Title Case, its capitals are there for a reason. If it is, whatever belongs to somebody is a name, unless it's a lion's or a lady's.
            if !titled || (small.hasSuffix("'s") || small.hasSuffix("s'")) && !anyones.contains(small) { return word }
            return word.prefix(1).lowercased() + word.dropFirst()
        }
        let words = typed.replacingOccurrences(of: "\u{2019}", with: "'").split(separator: " ").map { $0.split(separator: "-", omittingEmptySubsequences: false).map(written).joined(separator: "-") }
        return ["Queen Anne", "Rocky Mountain", "Great Basin", "Great Plains", "Blue Ridge", "West Coast", "Gulf Coast", "Pacific Coast"].reduce(words.joined(separator: " ")) { $0.replacingOccurrences(of: $1, with: $1, options: .caseInsensitive) }
    }
    private static let anyones = Set("""
        artist's baby's bear's beggar's bird's bishop's cat's colt's cow's crane's crow's dame's deer's devil's dog's dove's dryad's dyer's fairy's fox's frog's goat's goose's hare's hen's hog's horse's hound's
        lady's lamb's lion's lizard's maiden's man's mare's miner's monk's mouse's rat's sailor's sheep's shepherd's snake's sorcerer's stork's toad's traveler's viper's virgin's widow's witch's wolf's
        """.split(whereSeparator: \.isWhitespace).map(String.init))
    /// Places, peoples, and the people and gods that butterflies and flowers are named after.
    private static let places = Set("""
        acmon adam african alabama alaska allegheny altamira american amur antarctic aphrodite appalachian arctic arizona arkansas asian asiatic atlantic atlantis australian bahama baltimore bengal bermuda bethlehem
        blackburnian bohemian brazilian british caesar california callery canada canadian cape caribbean carolina caspian cassius catawba ceraunus cherokee chihuahuan chilean chinese christmas colorado compton connecticut
        cuban dakota delaware deptford diana dion dorantes douglas dutch east egyptian england english eufala eurasian european eve florida french georgia german gila guadalupe gulf hawaii hawaiian hobomok hudsonian huron
        hydaspe iceland idaho illinois inca indian indiana iowa irish italian jamaican japanese java jenny jersey jerusalem joe johnny joshua julia kansas karner kentucky key labrador lapland laviana laysan louisiana maine
        manx maryland may mediterranean melissa mexican mexico michigan minnesota mississippi missouri mohave mojave montana monterey montezuma mormon muscovy mylitta nashville nebraska nevada new nootka north norway
        norwegian ocola ohio oklahoma oregon osage oswego ouachita ozark pacific palamedes pennsylvania persian peruvian phaon philadelphia propertius pye rio robert russian san sandwich santa sara savannah scotch seminole siberian
        sierra sinaloa sitka sonoran south spanish st. susan suwannee swedish tennessee texan texas theona turkish utah venus vermont vesta virginia washington west william wisconsin wyoming york zabulon zarucco zealand
        """.split(whereSeparator: \.isWhitespace).map(String.init))
}
