import Foundation

/// What Wikipedia says about a place, or about something right next to it, in one sentence you could say out loud.
extension Sights {
    /// Where to ask, and only about the place itself.
    public static func storiesURL(near place: Dot) -> URL {
        url("en.wikipedia.org", "/w/api.php", [
            ("action", "query"), ("format", "json"), ("formatversion", "2"), ("generator", "geosearch"), ("ggscoord", "\(rounded(place.latitude))|\(rounded(place.longitude))"), ("ggsradius", "500"), ("ggslimit", "20"),
            // Unless it's asked for all 20, it only says where ten of them are.
            ("prop", "extracts|description|coordinates"), ("exintro", "1"), ("explaintext", "1"), ("exsentences", "3"), ("exlimit", "20"), ("colimit", "20"),
        ])
    }

    /// Wikipedia's answer. The place itself, or something right next to it.
    public static func stories(_ data: Data, near place: Dot, named name: String, now: Date) throws -> [Tip] {
        struct Page: Decodable { struct Spot: Decodable { var lat, lon: Double }; var title, extract: String; var description: String?; var coordinates: [Spot] }
        struct Answer: Decodable { struct Query: Decodable { var pages: [Readable<Page>] }; var batchcomplete: Bool?; var query: Query? }
        let answer: Answer = try read(data), name = Story.key(name)
        // When there's nothing near, it says it's complete and leaves the rest out. Without either it's no answer.
        guard answer.query != nil || answer.batchcomplete == true else { throw NoAnswer() }
        let near = (answer.query?.pages ?? []).prefix(20).compactMap(\.value).compactMap { page -> (tip: Tip, away: Double)? in
            guard let spot = page.coordinates.first else { return nil }
            let isThePlace = !name.isEmpty && Story.key(page.title) == name, away = isThePlace ? 0 : place.meters(to: Dot(spot.lat, spot.lon))
            guard away <= 150, let story = Story.best(page.title, page.extract, page.description ?? "", isThePlace: isThePlace) else { return nil }
            // It's what the article says now, and hardly any of this ever moves, so it's good for as long as the map is.
            let article = url("en.wikipedia.org", "/wiki/" + page.title.replacingOccurrences(of: " ", with: "_"))
            return (Tip(story.isArt ? .art : .story, story.thing, story.line, from: .encyclopedia, asOf: now, until: now + 30 * 86400, page: article.absoluteString), away)
        }
        return near.sorted { ($0.away, $0.tip.thing) < ($1.away, $1.tip.thing) }.map(\.tip)
    }

    /// The best line in one article. It puts nothing in other words: a line is the start of something the article says about that very thing, cut where it can end and still be true.
    struct Story {
        var thing: String, line: String, isArt: Bool

        /// Nil unless it says something short and worth knowing about a thing that's still there and that you could walk up to.
        static func best(_ title: String, _ text: String, _ description: String, isThePlace: Bool = false) -> Story? {
            // It was asked for three sentences, so anything long is something else.
            guard title.count + text.count + description.count < 4000, (text + " . " + description).range(of: gone, options: [.regularExpression, .caseInsensitive]) == nil else { return nil }
            let sentences = sentences(text)
            // "Cloud Gate is a public sculpture by ...". One that "was a restaurant" is gone, and one that "was designed by" somebody isn't.
            guard let first = sentences.first, let verb = first.firstIndex(where: { ["is", "are", "was"].contains($0) }), verb > 0, verb + 1 < first.count, first[verb] != "was" || !articles.contains(first[verb + 1]) else { return nil }
            if let found = likeness(Array(first[..<verb]), title) ?? likeness(Array(first[(verb + 1)...]), title) { return found }

            guard let subject = subject(Array(first[..<verb]), title) else { return nil }
            let thing = subject.hasPrefix("The ") ? String(subject.dropFirst(4)) : subject, says = Array(first[verb...]), short = short(description, text)
            // What it is, from the sentence or from the few words under the title. The place itself can be anything, even a restaurant.
            let noun = noun(in: Array(says.dropFirst()), of: places).map { $0 + 1 }, shortNoun = Self.noun(in: Array(short.dropFirst()), of: places).map { $0 + 1 }
            guard let kind = noun.map({ says[$0] }) ?? shortNoun.map({ short[$0] }) ?? (isThePlace ? "" : nil), noun.map({ !isItsOwnLikeness(thing, says, $0) }) ?? true else { return nil }

            var lines = [noun.flatMap { cut(subject, withoutWhere(says, after: $0), least: $0 + 1) }]
            if let shortNoun, !short[2].first!.isUppercase { lines.append(cut(subject, withoutWhere(short, after: shortNoun), least: shortNoun + 1)) }
            for (i, sentence) in sentences.enumerated() {
                // The next sentences count for as long as they're still about it.
                guard let more = i == 0 ? says : after(thing, in: sentence) else { break }
                // Once another building has come up, "It" could be that one.
                if i > 1, sentence[0] == "It", sentences[i - 1].contains(where: { $0.first!.isUppercase && places.contains(bare($0)) && !thing.contains(trimmed($0)) }) { break }
                if let opening = openings.first(where: { more.starts(with: $0) }) { lines.append(cut(subject, more, least: opening.count + 1, isClaim: true)) }
                if more.count > 2, more[0] == "is", more[1].first!.isNumber { lines.append(cut(subject, more, least: 3)) }
                if let known = more.firstIndex(of: "known"), known > 1, more[known - 1].hasSuffix(","), known + 2 < more.count, more[known + 1] == "for", !more[..<known].contains(where: clauses.contains) {
                    lines.append(cut(subject, [says[0]] + more[known...], least: 4, isClaim: true))
                }
            }
            return lines.compactMap { $0 }.max { $0.count < $1.count }.map { Story(thing: thing, line: $0, isArt: art.contains(bare(kind))) }
        }

        /// "A statue of Thomas Cass by Richard E. Brooks is installed in Boston's Public Garden", or "Victor Herbert is a bust of Victor Herbert", which nobody would say.
        private static func likeness(_ words: [String], _ title: String) -> Story? {
            guard ["a", "an"].contains(words[0].lowercased()), let noun = noun(in: words, of: art), noun + 2 < words.count, words[noun + 1] == "of", words[noun + 2].first!.isUppercase else { return nil }
            var end = noun + 3
            while end < words.count, !words[end - 1].hasSuffix(","), !canEnd(before: words[end]) { end += 1 }
            let whom = trimmed(words[noun..<end].joined(separator: " "))
            // It has to be who the article is about, and not somebody else in the same sentence.
            guard whom.count <= Tip.longestThing, key(title).split(separator: " ").last == key(whom).split(separator: " ").last else { return nil }
            return cut("There's", [words[0].lowercased()] + words.dropFirst(), least: end).map { Story(thing: whom, line: $0, isArt: true) }
        }
        /// "Samuel Finley Breese Morse is an outdoor bronze sculpture depicting American painter and inventor Samuel Morse." Nobody is a sculpture.
        private static func isItsOwnLikeness(_ thing: String, _ says: [String], _ noun: Int) -> Bool {
            let names = thing.split(separator: " ").map(String.init)
            guard noun + 1 < says.count, ["of", "depicting", "honoring"].contains(says[noun + 1]), says[noun] != "replica", !names.contains(where: { places.contains($0.lowercased()) }) else { return false }
            return says[(noun + 2)...].prefix { !canEnd(before: $0) }.contains { $0.first!.isUppercase && names.contains(trimmed($0)) }
        }
        /// What the sentence calls it, before "also known as". Nil if that's not what the article is about.
        private static func subject(_ words: [String], _ title: String) -> String? {
            let first = words.firstIndex { $0.hasSuffix(",") }.map { $0 + 1 } ?? words.count
            guard first == words.count || words.last!.hasSuffix(",") else { return nil }
            let title = tidy(title).components(separatedBy: ", ")[0], isThe = words[0] == "The" && first > 1
            var name = trimmed(words[(isThe ? 1 : 0)..<first].joined(separator: " "))
            // "The Parthenon in Centennial Park" is the Parthenon, and "the Public Garden" is Boston Public Garden. But "Toribio Losoya" isn't "Statue of Toribio Losoya".
            if key(name).hasPrefix(key(title)) { name = name.split(separator: " ").prefix(key(title).split(separator: " ").count).joined(separator: " ") }
            else if !key(title).contains(key(name)) || title.contains(" of ") && !name.contains(" of ") { return nil }
            return Sights.name(name) == name && (isThe || !name.first!.isLowercase) ? (isThe ? "The " : "") + name : nil
        }
        /// "Sculpture by Anish Kapoor in Chicago" becomes "is a sculpture by Anish Kapoor in Chicago". The capital stays if the article never writes that word without one.
        private static func short(_ description: String, _ text: String) -> [String] {
            guard var words = sentences(description + ".").first, let word = words.first else { return [] }
            if places.contains(word.lowercased()) || isSuperlative(word.lowercased()) || text.contains(" \(word.lowercased()) ") { words[0] = word.lowercased() }
            // "World's first reinforced concrete skyscraper": there's only one of those.
            let isOnly = words.prefix { !canEnd(before: $0) }.contains { isSuperlative($0.lowercased()) }
            return ["is"] + (isOnly ? ["the"] + words : words.joined(separator: " ").withArticle.split(separator: " ").map(String.init))
        }

        /// The longest start of a sentence that fits on the sign and can end there. `least` is how many of its words have to be in.
        /// What it is can stop wherever something new starts: "a cast iron bridge", without where. A claim about it can't, or it would be "known for its role".
        /// It can stop after a name, or before an aside.
        private static func cut(_ start: String, _ words: [String], least: Int, isClaim: Bool = false) -> String? {
            let known = openings.flatMap(\.self) + articles + start.split(separator: " ").map { bare(String($0)) }
            for end in stride(from: min(words.count, 24), through: least, by: -1) {
                let head = words[..<end], plain = head.map(bare), last = plain[end - 1], next = end < words.count ? words[end] : ""
                let line = start + " " + trimmed(head.joined(separator: " ")) + "."
                guard line.count <= Tip.longestLine, !canEnd(before: last), !isSuperlative(last), !(articles + ["and", "or", "&", "are"]).contains(last) else { continue }
                let isWhole = next.isEmpty || ",;:".contains(words[end - 1].last!) || next == "and" && (end + 1 < words.count && verbs.contains(words[end + 1]) || end == least && places.contains(last))
                let canStop = !isClaim || asides.contains(next) || trimmed(words[end - 1]).first?.isUppercase ?? false
                // "One of the oldest houses in the French Quarter" isn't one of the oldest houses, and nor is the oldest one "that was built in Central Park".
                guard isWhole || canStop && canEnd(before: next) && !plain.contains(where: isSuperlative) && (next != "of" || places.contains(last)), !dangles(trimmed(words[end - 1])), plain.filter({ $0 == "by" }).count < 2 else { continue }
                guard isWholeList(words, end), saysWho(plain, head), tells(plain, head), plain.contains(where: { !known.contains($0) }), Sights.isPlain(line), line.range(of: dull, options: [.regularExpression, .caseInsensitive]) == nil else { continue }
                // Taking out "1893\u{2013}1894" can leave the wrong one of "a" and "an". And "the second-tallest in the city" doesn't say what.
                guard zip(plain, plain.dropFirst()).allSatisfy({ !["a", "an"].contains($0) || $1.withArticle.hasPrefix($0 + " ") }), !zip(plain, plain.dropFirst()).contains(where: { isSuperlative($0) && !["one", "among"].contains($0) && canEnd(before: $1) }) else { continue }
                return line
            }
            return nil
        }
        /// Not "was designed by Albert J. Wilcox and finished", or "a small wooden statue of the Madonna and Child now".
        private static func dangles(_ word: String) -> Bool {
            word.first?.isLowercase ?? true && !places.contains(word) && (["ed", "ing", "ly"].contains { word.hasSuffix($0) } || ["now", "also", "still", "once", "then", "today", "so", "such", "very", "not", "just", "about", "both", "its", "their"].contains(word))
        }
        /// Half a list isn't the list. A comma is fine if the "and" is in too, or if it's the one in "Seville, Spain".
        private static func isWholeList(_ words: [String], _ end: Int) -> Bool {
            if let comma = words[..<(end - 1)].firstIndex(where: { $0.hasSuffix(",") }), !words[(comma + 1)..<end].contains(where: { ["and", "&"].contains($0) }), !words[(comma + 1)..<end].allSatisfy({ $0.first!.isUppercase }) { return false }
            // It's half a list if the next piece is short and there's an "and" further on.
            let rest = words[end...].prefix(16)
            guard words[end - 1].hasSuffix(","), let and = rest.firstIndex(where: { ["and", "or", "&"].contains($0) }), and + 1 < words.count, and <= end + 2 || rest.prefix(5).contains(where: { $0.hasSuffix(",") }) else { return true }
            return verbs.contains(words[and + 1])
        }
        /// Not "designed by the noted American architect", who turns out to have a name.
        private static func saysWho(_ plain: [String], _ words: ArraySlice<String>) -> Bool {
            guard let by = plain.firstIndex(of: "by") else { return true }
            return words[(by + 1)...].prefix { $0 == "of" || $0 != "and" && !canEnd(before: $0) }.last?.first?.isUppercase ?? false
        }
        /// Something you wouldn't guess from what it is: who made it, what it's made of, how old or tall it is, what it shows.
        private static func tells(_ plain: [String], _ words: ArraySlice<String>) -> Bool {
            plain.contains { telling.contains($0) || isSuperlative($0) || $0.first?.isNumber ?? false }
                || plain.indices.contains { plain[$0] == "by" && words[($0 + 1)...].contains { $0.first!.isUppercase } || plain[$0] == "of" && $0 > 0 && art.contains(plain[$0 - 1]) }
        }
        /// The word that says what it is: the bridge in "a cast iron bridge located in", but not the one in "a bridge club", or the park in "a club in a park".
        private static func noun(in words: [String], of kinds: Set<String>) -> Int? {
            guard let start = words.first?.lowercased(), articles.contains(start) else { return nil }
            for i in words.indices.dropFirst() {
                if canEnd(before: words[i]) { return nil }
                if kinds.contains(bare(words[i])), i + 1 == words.count || words[i] != trimmed(words[i]) || canEnd(before: words[i + 1]) || words[i + 1] == "and" { return i }
            }
            return nil
        }
        /// Someone who's there knows what city it's in. But if it's the oldest one there, that has to stay.
        private static func withoutWhere(_ words: [String], after noun: Int) -> [String] {
            guard !words[...noun].contains(where: { isSuperlative(bare($0)) }) else { return words }
            return Array(words[...noun] + words[(noun + 1)...].prefix { !["in", "at", "on", "near", "within", "located", "installed", "situated"].contains($0) })
        }
        /// The rest of a sentence that starts with "It", with the name, or with "the bridge", perhaps after "Completed in 1788,".
        private static func after(_ thing: String, in sentence: [String]) -> [String]? {
            let name = thing.split(separator: " ").map(String.init)
            for start in [0, sentence.firstIndex { $0.hasSuffix(",") }.map { $0 + 1 } ?? 0] where start + 2 < sentence.count {
                let words = Array(sentence[start...]), first = words[0].lowercased()
                if first == "it" { return Array(words.dropFirst()) }
                if first == "the", places.contains(words[1]) || ["building", "structure", "hall", "piece", "work", "site"].contains(words[1]) { return Array(words.dropFirst(2)) }
                let rest = first == "the" ? Array(words.dropFirst()) : words
                if rest.starts(with: name) { return Array(rest.dropFirst(name.count)) }
            }
            return nil
        }

        /// The same name, however it's typed: "The Caf\u{E9} (Boston)" and "cafe", "Saint Mary's" and "St. Mary's".
        static func key(_ name: String) -> String {
            let key = tidy(name).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).filter { $0.isLetter || $0.isNumber || $0 == " " }.replacingOccurrences(of: "saint ", with: "st ")
            return key.hasPrefix("the ") ? String(key.dropFirst(4)) : key
        }
        /// Without asides, quotation marks and spans of years.
        private static func tidy(_ text: String) -> String {
            var out = "", depth = 0
            for c in text.replacingOccurrences(of: "\u{2019}", with: "'").replacingOccurrences(of: "\u{2011}", with: "-") {
                if c == "(" { depth += 1 } else if c == ")" { depth = max(0, depth - 1) } else if depth == 0, !"\"\u{201C}\u{201D}".contains(c) { out.append(c.isWhitespace ? " " : c) }
            }
            out = out.replacingOccurrences(of: #"\b\d{4}\x{2013}\d{2,4} "#, with: "", options: .regularExpression).replacingOccurrences(of: #"\b(work|piece) of (public )?art\b|\bart work\b"#, with: "$2artwork", options: .regularExpression)
            return out.split(separator: " ").joined(separator: " ").replacingOccurrences(of: " ,", with: ",")
        }
        /// The words of each sentence. "St.", "D.C." and "J." don't end one. If the last one isn't finished, it says so, and then no line can end there.
        private static func sentences(_ text: String) -> [[String]] {
            var out: [[String]] = [[]]
            for word in tidy(text).split(separator: " ") {
                let ends = word.hasSuffix(".") && word.count > 2 && word.dropLast().suffix(2).allSatisfy { $0.isLowercase || $0.isNumber }
                out[out.count - 1].append(String(ends ? word.dropLast() : word))
                if ends { out.append([]) }
            }
            return out.filter { !$0.isEmpty }.enumerated().map { $0 < out.count - 1 ? $1 : $1 + ["\u{2026}"] }
        }
        private static func trimmed(_ words: String) -> String { words.trimmingCharacters(in: CharacterSet(charactersIn: ",;:. ")) }
        private static func bare(_ word: String) -> String { trimmed(word).lowercased().replacingOccurrences(of: "saint", with: "st") }
        /// "Oldest", and "second-oldest" too.
        private static func isSuperlative(_ word: String) -> Bool { word.split(separator: "-").contains { superlatives.contains(String($0)) } }
        private static func canEnd(before word: String) -> Bool { phrases.contains(word) || clauses.contains(word) }

        private static func list(_ text: String) -> Set<String> { Set(text.split(whereSeparator: \.isWhitespace).map(String.init)) }
        private static let articles = ["a", "an", "the", "one"], verbs = list("is was has stands sits serves features houses contains")
        private static let art = list("sculpture statue mural mosaic fountain memorial monument bust relief obelisk artwork cenotaph lantern totem replica")
        /// What you can walk up to and look at. That leaves out neighborhoods, companies, battles, hotels and plain buildings.
        private static let places = art.union(list("""
            bridge footbridge garden arboretum conservatory greenhouse museum church cathedral chapel basilica synagogue temple mosque monastery theatre theater amphitheatre amphitheater bandshell bandstand pavilion lighthouse tower
            skyscraper pier wharf boardwalk library market carousel house mansion cottage arch gate cemetery observatory planetarium zoo aquarium park plaza square meadow lake pond pool beach island waterfall trail staircase stairway mission
            fort castle palace windmill mill barn cabin tree
            """))
        /// A sentence can end before any of these. The first ones start a new thought, and the others say more about the same one.
        private static let clauses = list("that which who whose where with but while as including featuring because")
        private static let phrases = list("""
            in on at by near along within inside outside over across beside behind above under between from to for of located situated installed built constructed designed created erected completed commissioned founded opened featured displayed depicting
            commemorating dedicated honoring crossing serving standing sitting seated holding wearing riding is was
            """)
        private static let asides = list("with while including featuring because holding wearing standing sitting seated riding")
        private static let superlatives = list("first only last one among most oldest older largest tallest longest smallest highest earliest widest biggest newest finest busiest deepest official")
        private static let telling = list("""
            bronze granite marble steel iron aluminum copper brass stone limestone sandstone wooden wood timber log glass concrete brick terracotta ceramic mosaic tile adobe neon life-size giant miniature floating interactive artificial
            depicts commands overlooks represents named nicknamed known called referred decorated gift carved modeled inspired dedicated devoted
            """)
        /// What a sentence about it can start with and be worth repeating.
        private static let openings = """
            depicts/represents/commands/overlooks/is the/is one of/is among/is named for/is named after/is nicknamed/is known for/is best known for/is sometimes called/is often called/is sometimes referred to as/is often referred to as
            /is decorated/is made/was a gift/was designed by/was carved/was inspired by/was modeled/was named for/was named after
            """.split(separator: "/").map { $0.split(whereSeparator: \.isWhitespace).map(String.init) }
        /// Anything that hints it isn't there now, or won't be for long. "The work was displayed at Embarcadero Plaza from April 2025 to October 2026."
        private static let gone = #"\b(demolished|destroyed|dismantled|disassembl\w*|razed|torn down|removed|removal|relocated|moved (to|in|from)|(was|been|be) (moved|sold|replaced)|stolen|toppled|defunct|decommissioned|no longer|closed|vacant|undergoing|in storage|on loan"#
            + #"|temporar(y|ily)|(was|were|has been) (displayed|exhibited|on (display|view))|will be|set to be|scheduled to|formerly (in|at)|stood until|under construction|unbuilt|not open to the public|private residence)\b"#
            + #"|\b(is|are) (a|an|the) (\S+ )?(former|proposed|planned|abandoned|disused)\b|\. (former|proposed|planned) "#
        /// Who runs it, how many acres it has, and what's too sad for a sign that promises dumplings.
        private static let dull = #"\d\.\d|\b(\d+(st|nd|rd|th)[- ]\w+est|owned|operated|managed|maintained|funded|administered|listed|registered|acres?|\S+-acre|approximately|war|confederate|killed|murder\w*|massacre|victims?|lynch\w*|holocaust|genocide|slave\w*|terror\w*|attacks?"#
            + #"|shooting|bombing|died|dead|deaths?|buried|graves?|tombs?|prison|jail|disaster|crash)\b"#
    }
}
