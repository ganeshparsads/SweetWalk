import Foundation

/// Where a mood leads when nobody can be asked: no signal, no yes, or no answer in time. No map knows "weird", so a word like that never goes on one. A large model knows many more of these, and it's asked first.
struct Mood: Equatable {
    let places: [Venue], food: [String]

    /// Nil when none of the words says how it should feel.
    init?(in words: String) { guard let it = Gist.words(words).lazy.compactMap({ Self.all[Gist.stem($0)] }).first else { return nil }; self = it }
    private init(_ places: [Venue], _ food: [String]) { self.places = places; self.food = food }

    /// Whether this word says how something is and not what it is. The table has most of them, and the rest often end like one.
    static func isMood(_ word: String) -> Bool {
        let plain = Gist.words(word).joined()
        return all[Gist.stem(plain)] != nil || plain.count > 5 && endings.contains(where: plain.hasSuffix)
    }
    /// The same, and whatever only sounds like it. "Vibey" can't be told from "jerky", so by itself neither is taken for a dish, and a restaurant is right for both.
    static func soundsLikeOne(_ word: String) -> Bool { let plain = Gist.words(word).joined(); return isMood(plain) || ["y", "ish", "ic"].contains(where: plain.hasSuffix) }
    private static let endings = ["ful", "ous", "ish", "ive", "able", "ible", "less", "ical", "inal", "ional", "esque", "ante", "oso", "osa"]
    /// For something to eat nobody thought of, and for anywhere at all: what most people like, and the first of them is found nearly everywhere.
    static let anywhere = Mood([.park, .cafe, .bookshop], ["restaurant"])

    private static let all: [String: Mood] = Dictionary(table.flatMap { words, mood in words.split(separator: " ").map { (Gist.stem(Gist.words(String($0)).joined()), mood) } }) { a, _ in a }
    /// English, and then Spanish.
    private static let table: [(String, Mood)] = [
        ("weird strange odd unusual quirky bizarre eccentric oddball wacky funky curious curiosity random surprising surprise unexpected different raro rara extrano extrana curioso curiosa insolito insolita peculiar diferente sorpresa sorprendente",
         Mood([.antiqueShop, .museum, .gallery], ["food hall", "food truck", "restaurant"])),
        ("cozy cosy snug homely homey comfy comfortable warm warming toasty comfort comforting hearty hygge acogedor acogedora calido calida calentito calentita comodo comoda reconfortante",
         Mood([.cafe, .teaHouse, .bookshop], ["soup", "ramen", "cafe"])),
        ("quiet silent silence calm calming peaceful peace relaxing relaxed relax chill mellow restful soothing serene serenity slow gentle still tranquil zen mindful meditative tranquilo tranquila tranquilidad calma calmado sereno serena silencioso silenciosa silencio relajante relajado paz",
         Mood([.park, .library, .teaHouse], ["tea house", "cafe", "bakery"])),
        ("romantic romance date dreamy intimate romantico romantica cita intimo intima", Mood([.park, .cafe, .landmark], ["dessert", "chocolate shop", "restaurant"])),
        ("fun funny silly playful playfulness laugh laughing goofy cheerful happy joyful joy divertido divertida gracioso graciosa alegre feliz alegria reir", Mood([.arcade, .park, .comedyClub], ["ice cream", "pizza", "food hall"])),
        ("exciting thrilling thrill adventurous adventure wild daring crazy adrenaline intense emocionante aventura aventurero aventurera atrevido loco loca intenso intensa", Mood([.climbingGym, .trail, .escapeRoom], ["street food", "food hall", "restaurant"])),
        ("active energetic energizing sporty physical activo activa energia deportivo deportiva", Mood([.trail, .gym, .climbingGym], ["salad", "smoothie", "restaurant"])),
        ("creative artsy arty inspiring inspiration inspired crafty expressive creativo creativa artistico artistica inspirador inspiradora inspiracion", Mood([.gallery, .artShop, .museum], ["cafe", "bakery", "food hall"])),
        ("beautiful pretty scenic picturesque lovely gorgeous stunning breathtaking bonito bonita hermoso hermosa lindo linda precioso preciosa bello bella", Mood([.park, .landmark, .trail], ["bakery", "cafe", "restaurant"])),
        ("green natural nature outdoorsy leafy sunny airy verde natural naturaleza soleado soleada", Mood([.park, .trail, .communityGarden], ["salad", "smoothie", "cafe"])),
        ("old historic historical ancient nostalgic nostalgia vintage retro antique antiguo antigua historico historica nostalgico nostalgica", Mood([.museum, .antiqueShop, .landmark], ["diner", "deli", "bakery"])),
        ("interesting educational informative smart nerdy geeky brainy clever interesante educativo educativa inteligente", Mood([.museum, .library, .bookshop], ["food hall", "cafe", "restaurant"])),
        ("spooky scary creepy haunted eerie dark gothic gloomy macabre escalofriante miedo tenebroso tenebrosa oscuro oscura siniestro siniestra", Mood([.landmark, .museum, .antiqueShop], ["chocolate shop", "cafe", "restaurant"])),
        ("magical magic whimsical enchanted mystical mysterious mystery magico magica misterioso misteriosa encantado encantada", Mood([.communityGarden, .bookshop, .park], ["chocolate shop", "tea house", "bakery"])),
        ("fancy elegant classy posh luxurious luxury glamorous sophisticated chic elegante lujoso lujosa lujo sofisticado sofisticada", Mood([.gallery, .theater, .spa], ["restaurant", "chocolate shop", "sushi"])),
        ("lively buzzing social loud crowded festive vibrant party animado animada festivo festiva ruidoso ruidosa concurrido fiesta", Mood([.market, .foodHall, .musicVenue], ["food hall", "tacos", "pizza"])),
        ("cheap free budget frugal thrifty barato barata gratis economico economica", Mood([.park, .library, .vintageShop], ["tacos", "food truck", "pizza"])),
        ("cute adorable sweet dulce dulces sugary mono mona tierno tierna adorable", Mood([.bakery, .florist, .bookshop], ["bakery", "ice cream", "chocolate shop"])),
        ("cool hip trendy edgy hipster stylish moderno moderna guay", Mood([.recordShop, .vintageShop, .gallery], ["food hall", "tacos", "ramen"])),
        ("spicy hot picante", Mood([.market, .foodHall, .restaurant], ["curry", "thai food", "tacos"])),
        ("salty savory savoury salado salada sabroso sabrosa", Mood([.deli, .foodHall, .restaurant], ["sandwich", "ramen", "pizza"])),
        ("healthy fresh light clean sano sana saludable fresco fresca ligero ligera", Mood([.farmersMarket, .park, .trail], ["salad", "smoothie", "poke"])),
        ("crunchy crispy crujiente greasy cheesy filling grasoso", Mood([.foodHall, .market, .deli], ["fried chicken", "tacos", "burger"])),
        ("refreshing cold icy refrescante frio fria helado", Mood([.park, .pool, .marina], ["ice cream", "smoothie", "cafe"])),
        ("tasty delicious yummy scrumptious hungry delicioso deliciosa rico rica hambre antojo", Mood([.foodHall, .bakery, .restaurant], ["restaurant", "food hall", "bakery"])),
        ("sad lonely melancholic melancholy blue moody heartbroken triste solo sola melancolico melancolica melancolia", Mood([.park, .cafe, .library], ["soup", "ice cream", "bakery"])),
        ("bored boring tired stressed stress anxious overwhelmed aburrido aburrida cansado cansada estresado estresada ansioso ansiosa", Mood([.park, .trail, .cafe], ["cafe", "bakery", "ice cream"])),
        ("spiritual sacred holy espiritual sagrado sagrada", Mood([.church, .park, .library], ["tea house", "cafe", "restaurant"])),
    ]
}
