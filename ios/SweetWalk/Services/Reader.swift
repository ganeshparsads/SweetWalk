import SweetWalkCore
import Foundation
import FoundationModels
import Synchronization

/// Works out where to go for something nobody thought of, with the model that's on the phone, for whoever keeps what they type there and whenever nobody else answers. Nothing leaves it.
enum Reader {
    /// What to search a map for. The rules know nearly everything, so the model is asked only about the rest.
    static func lookup(for want: Want) async -> Lookup {
        let rules = Lookup.rules(for: want)
        guard Lookup.known(for: want) == nil else { return rules }
        let all = await places(for: want.words, from: want.kind == .food ? Venue.withFood : Venue.allCases)
        guard let first = all.first else { return rules }
        return Lookup(query: first.search, newOnly: rules.newOnly, foodOnly: rules.foodOnly && all.allSatisfy(\.isFood), then: all.dropFirst().map(\.search), isGuess: true)
    }
    /// The kinds of place something typed opens into. Empty when this phone has no model, and then the small table says where such a thing could be.
    static func kinds(of joy: String) async -> [Joy.Kind] { await places(for: joy).map(\.kind) }

    /// What it said about words it was asked about before. It always says the same, so nobody waits for that twice, and an answer that took too long is there for the next look.
    private static let said = Mutex<[[String]: [Venue]]>([:])
    static func places(for words: String, from places: [Venue] = Venue.allCases, ask: @Sendable (String, [Venue]) async -> [Venue] = think) async -> [Venue] {
        let key = [words] + places.map(\.name)
        if let known = said.withLock({ $0[key] }) { return known }
        let answer = await Meaning(places: ask(words, places)).checked(for: words).places.filter(places.contains)
        if !answer.isEmpty { said.withLock { $0[key] = answer } }
        return answer
    }
    private static func think(_ words: String, _ places: [Venue]) async -> [Venue] {
        guard case .available = SystemLanguageModel.default.availability, let shape = try? shape(of: places) else { return [] }
        let session = LanguageModelSession(instructions: Venue.says)
        let answer = try? await session.respond(to: Venue.ask(words), schema: shape, options: GenerationOptions(samplingMode: .greedy)).content
        return Venue.picked(from: (try? answer?.value([String].self, forProperty: "places")) ?? [])
    }
    /// An answer can only be names from the list, one to three of them. There's no room in it for anything the model writes itself.
    static func shape(of places: [Venue]) throws -> GenerationSchema {
        let names = DynamicGenerationSchema(arrayOf: DynamicGenerationSchema(name: "Place", anyOf: places.map(\.name)), minimumElements: 1, maximumElements: Venue.most)
        return try GenerationSchema(root: DynamicGenerationSchema(name: "Answer", properties: [.init(name: "places", schema: names)]), dependencies: [])
    }
}
