import Foundation

/// Things people get out for, and where they'd be glad to be sent for each. It started from the joys in `model/`, and every line was checked by hand.
/// What no walk leads to, such as skydiving, isn't here, and goes the way of anything else nobody thought of.
enum Pastime {
    /// What people call it, in English and in Spanish, and the kinds of place for it, best first.
    typealias Line = (names: String, spanish: String, at: [Venue])
    static let lines: [Line] = outdoors + moving + making + shows + days + people + thinking + finding

    private static let outdoors: [Line] = [
        ("birds, birding, bird watching, birdwatching, bird feeding", "aves, pájaros, observar aves, avistamiento de aves", [.park, .trail]),
        ("ducks, feeding the ducks, geese, swans, herons, pigeons", "patos, cisnes, garzas", [.park, .marina]),
        ("hawks, eagles, owls, wildlife, animals, deer, foxes, squirrels, rabbits, bunnies, frogs, lizards, snakes, wild animals", "animales, ardillas, águilas, búhos, fauna", [.park, .trail]),
        ("bees, beekeeping, butterflies, bugs, insects, ladybugs", "abejas, mariposas, insectos", [.communityGarden, .park]),
        ("trees, leaves, leaf peeping, fall colors, fall foliage, autumn leaves, cherry blossoms, pine cones, acorns", "árboles, hojas, hojas de otoño, cerezos en flor", [.park, .trail]),
        ("nature, the outdoors, being outside, being outdoors, fresh air, sunshine, the sun, sunbathing, tanning, touching grass, being barefoot", "naturaleza, aire libre, aire fresco, el sol, tomar el sol, estar afuera", [.park, .trail]),
        ("the woods, forests, forest bathing, wildflowers, moss, ferns", "bosques, flores silvestres", [.trail, .park]),
        ("mountains, hills, valleys", "montañas, cerros, colinas", [.trail, .park]),
        ("grass, a bench, park benches, a lawn, a meadow, green space, clouds, cloud watching", "pasto, áreas verdes, las nubes", [.park]),
        ("the water, the waterside, the river, lakes, ponds, creeks, the sea, the ocean, harbors, docks, piers, canals, the waterfront, riverwalks, boardwalks, tide pools", "el agua, ríos, lagos, el mar, puertos, muelles", [.marina, .park]),
        ("boats, boating, boat watching, sailing, sailboats, yachts, ships, whale watching", "barcos, lanchas, veleros, navegar", [.marina]),
        ("kayaking, canoeing, rowing, paddling, paddleboarding, rafting, water sports", "kayak, canotaje, remar, remo", [.marina]),
        ("fishing, angling, fly fishing, crabbing, clamming", "pescar, pesca", [.marina]),
        ("sunsets, sunrises, golden hour", "atardeceres, amaneceres, puestas de sol", [.park, .marina]),
        ("snow, sledding, snowmen, snowball fights", "nieve, muñecos de nieve, trineo", [.park]),
        ("flowers, bouquets, flower arranging, floral design, ikebana, tulips, roses, sunflowers, lavender", "flores, ramos, arreglos florales, rosas, girasoles, lavanda", [.florist, .communityGarden, .farmersMarket]),
        ("plants, houseplants, succulents, cactus, bonsai", "plantas, suculentas, cactus", [.plantShop, .florist]),
        ("gardening, growing vegetables, urban farming, seeds, compost, composting", "jardinería, jardines, cultivar, sembrar, semillas, huertos", [.communityGarden, .plantShop]),
        ("foraging, mushroom hunting, wild food", "buscar hongos, buscar setas", [.trail, .farmersMarket]),
        ("apple picking, berry picking, strawberry picking, pumpkin patches, corn mazes, hayrides, fresh produce, seasonal vegetables", "productos frescos", [.farmersMarket]),
        ("walking, walks, strolling, wandering, exploring, long walks, power walking, hot girl walks, walking and talking, walking meetings, stretching my legs, hidden gems, secret spots, new places, trying new places", "caminar, caminatas, pasear, paseos, explorar, estirar las piernas, lugares nuevos, lugares escondidos", [.trail, .park, .landmark]),
        ("views, city views, skylines, skyline views, viewpoints, lookouts, rooftops", "vistas, miradores, azoteas", [.park, .landmark]),
        ("dogs, dog walking, puppies, corgis", "perros, pasear al perro, perritos, cachorros", [.dogPark, .park, .trail]),
        ("picnics, picnicking", "picnics, día de campo", [.park, .deli]),
        ("geocaching, letterboxing, orienteering, scavenger hunts, treasure hunts, metal detecting", "búsqueda del tesoro, buscar tesoros", [.park, .trail, .landmark]),
        ("kites, kite flying, RC cars, remote control cars", "cometas, papalotes, barriletes", [.park]),
        // Whoever has no idea gets one.
        ("surprise me, a surprise, anything, whatever, something new, something different, no idea, not sure, I don't know, idk", "sorpréndeme, una sorpresa, algo nuevo, algo diferente", [.landmark, .park, .museum]),
    ]

    private static let moving: [Line] = [
        ("hiking, trekking, rambling, backpacking, camping, trails", "senderismo, excursionismo, acampar, senderos", [.trail, .park]),
        ("running, jogging, trail running, marathons, 5K", "correr, trotar, maratones", [.trail, .park]),
        ("cycling, biking, bikes, bike rides, bicycles, mountain biking, BMX", "ciclismo, bicicletas, bici, andar en bici, montar en bicicleta", [.trail, .bikeShop]),
        ("climbing, rock climbing, bouldering, mountaineering, mountain climbing", "escalar, escalada, escalada en roca, búlder, alpinismo, montañismo", [.climbingGym, .trail]),
        ("swimming, laps, lap swimming, water aerobics, water polo, diving, snorkeling, scuba diving, freediving, the pool, pool parties", "nadar, natación, buceo, clavados, la alberca, la piscina", [.pool]),
        ("yoga, stretching, breathwork", "estirarme, estiramientos", [.yogaStudio, .park]),
        ("hot yoga, pilates, barre", "yoga caliente", [.yogaStudio, .danceStudio]),
        ("meditation, meditate, mindfulness", "meditación, meditar", [.yogaStudio, .park, .library]),
        ("tai chi, qigong", "taichí", [.park, .martialArts]),
        ("martial arts, karate, judo, taekwondo, jiu jitsu, kung fu, aikido, kendo, capoeira, krav maga, self defense, kickboxing, muay thai, wrestling, boxing, sword fighting", "artes marciales, defensa personal, boxeo, lucha", [.martialArts, .gym]),
        ("weights, lifting, weightlifting, powerlifting, bodybuilding, bench press, crossfit, calisthenics, working out, strength training, HIIT, spin", "pesas, levantar pesas, entrenar, entrenamiento", [.gym]),
        ("gymnastics, trampolining, tumbling, cartwheels, acrobatics, cheerleading", "gimnasia, acrobacias", [.gym, .danceStudio]),
        ("parkour, monkey bars, swings, swing sets, slides", "columpios, resbaladillas", [.playground, .gym]),
        ("dancing, salsa, bachata, tango, swing dancing, ballroom, ballet, breakdancing, line dancing, square dancing, tap dancing, belly dancing, zumba, samba, flamenco", "baile, bailar, cumbia, merengue, bailar salsa, danza", [.danceStudio, .musicVenue]),
        ("tennis, padel, pickleball", "tenis, pádel", [.tennisCourt, .park]),
        ("table tennis, ping pong, badminton, squash, racquetball, dodgeball", "tenis de mesa, bádminton", [.communityCenter, .gym]),
        ("basketball, shooting hoops, volleyball, handball, playing sports", "básquet, básquetbol, baloncesto, voleibol, vóley, hacer deporte", [.gym, .communityCenter, .park]),
        ("soccer, futsal, field hockey, lacrosse", "fútbol, futbolito", [.soccerField, .park]),
        ("football, flag football, touch football, tailgating, rugby", "fútbol americano, rugby", [.stadium, .sportsBar, .park]),
        ("baseball, softball, cricket, playing catch, batting cages", "béisbol, sóftbol", [.ballField, .stadium]),
        ("sports, hockey games, basketball games, soccer games, football games, baseball games, a ball game", "deportes, partidos de fútbol, partidos", [.stadium, .sportsBar]),
        ("rodeos, monster trucks", "rodeos", [.stadium]),
        ("the big game, game day, gameday, the world cup, the super bowl, the playoffs, march madness, watching the game, watching sports, watching soccer, watching football, watching baseball, watching basketball, watching hockey", "el mundial, el super bowl, ver el partido, ver el fútbol", [.sportsBar, .stadium]),
        ("ice skating, figure skating, ice hockey, hockey, curling, speed skating, winter sports", "patinar sobre hielo, patinaje sobre hielo, patinaje artístico", [.iceRink]),
        ("skateboarding, skating, longboarding, roller skating, rollerblading, inline skating, roller derby, scooters", "patinar, patineta, monopatín, patines", [.skateShop, .park]),
        ("golf, putting, golfing, driving ranges", "golfear", [.golfCourse]),
        ("frisbee, ultimate frisbee, disc golf, lawn games, bocce, petanque, boules, croquet, cornhole, horseshoes, hacky sack", "frisbi, petanca, bochas", [.park]),
        ("juggling, yo-yo, slacklining, hula hoops, jump rope, skipping rope, double dutch, bubbles, water balloons, hopscotch, playing tag, hide and seek, jumping in puddles, puddles, splash pads, sprinklers", "malabares, trompo, yoyo, saltar la cuerda, burbujas, las escondidas", [.park, .playground]),
    ]

    private static let making: [Line] = [
        ("knitting, crochet, needlework, needlepoint, embroidery, cross stitch, sewing, quilting, weaving, spinning wool, wool, macrame, yarn", "lana, tejer, tejido, croché, ganchillo, bordar, bordado, coser, costura", [.cafe, .library, .communityCenter]),
        ("pottery, ceramics, clay, throwing pots, wheel throwing", "cerámica, alfarería, barro", [.potteryStudio, .gallery]),
        ("painting, watercolor, watercolors, oil painting, drawing, sketching, sketchbooks, illustration, calligraphy, printmaking, doodling, coloring, pen and ink, life drawing, making art, art classes", "pintar, pintura, acuarela, dibujar, dibujo, ilustración, caligrafía, clases de arte", [.artShop, .gallery, .park]),
        ("crafts, arts and crafts, crafting, scrapbooking, origami, beading, jewelry making, candle making, soap making", "manualidades, artesanías, hacer joyería", [.artShop, .communityCenter, .library]),
        ("photography, photos, taking pictures, photo walks, cameras, film photography, photo spots, Instagram spots", "fotografía, fotos, sacar fotos, cámaras", [.landmark, .park, .gallery]),
        ("filmmaking, making movies, making films, making videos", "hacer películas, hacer videos, grabar videos", [.landmark, .park, .cinema]),
        ("writing, journaling, blogging, creative writing, poems, diaries", "escribir, escritura, poemas, diarios", [.cafe, .library]),
        ("letters, letter writing, postcards, stamps, stamp collecting, pen pals, postcrossing, mail, packages", "escribir cartas, postales, estampillas, sellos", [.postOffice, .cafe]),
        ("woodworking, carpentry, DIY, tools, tinkering, home improvement, fixing things, repairs, wood carving, whittling, wallpaper, getting keys copied", "tallar madera, carpintería, bricolaje, herramientas, arreglar cosas", [.hardwareStore]),
        ("baking, baking bread, cake decorating, baking cookies, baking cakes", "hornear, hacer pan, repostería", [.bakery, .groceryStore, .farmersMarket]),
        ("cooking, home cooking, grilling, barbecuing, canning, fermenting, pickling, recipes, new recipes, grocery shopping, food shopping", "cocinar, cocina, recetas, asar", [.farmersMarket, .groceryStore]),
        ("playing music, making music, guitar, piano, drums, violin, ukulele, banjo, bass, saxophone, trumpet, flute, cello, bagpipes, harmonica, jamming, songwriting", "guitarra, piano, batería, violín, ukelele, flauta, acordeón, tocar música", [.musicShop, .musicVenue]),
        ("singing, sing alongs, a cappella", "cantar, canto", [.musicVenue, .theater]),
        ("choir, gospel music, organ music, church bells", "coro, música góspel", [.church, .musicVenue]),
    ]

    private static let shows: [Line] = [
        ("music, live music, concerts, gigs, bands, jazz, blues, rock, rock music, rock and roll, punk, metal, heavy metal, hip hop, rap, R&B, country music, folk music, indie music, electronic music, techno, house music, drum and bass, reggae, soul music, funk, K-pop, EDM, raves, open mics", "música, música en vivo, conciertos, bandas, mariachi, reguetón, norteñas", [.musicVenue, .recordShop]),
        ("classical music, opera, symphonies, orchestras, chamber music, string quartets", "música clásica, ópera, sinfonías, orquestas", [.musicVenue, .theater]),
        ("theater, theatre, a show, shows, a play, plays, stage plays, musicals, drama, acting, broadway, shakespeare, watching ballet, puppets, puppet shows, ventriloquism, magic, magic shows, magic tricks", "teatro, un espectáculo, obras de teatro, musicales, actuar, actuación, títeres, magia", [.theater]),
        ("comedy, stand-up, stand-up comedy, improv, laughing, laughter, jokes", "comedia, reír, chistes, improvisación", [.comedyClub, .theater]),
        ("movies, films, film, documentaries, horror movies, old movies, westerns, movie marathons, K-dramas", "películas, cine, documentales, ver películas", [.cinema]),
        ("art, galleries, art galleries, art museums, modern art, contemporary art, art shows, design", "arte, galerías, galerías de arte, arte moderno, arte contemporáneo, diseño", [.gallery, .museum]),
        ("sculpture, sculptures, statues, monuments", "esculturas, estatuas, monumentos", [.statue, .gallery]),
        ("street art, murals, mosaics, graffiti, public art", "arte callejero, murales, mosaicos, grafiti", [.gallery, .landmark]),
        ("museums, exhibitions, exhibits", "museos, exposiciones, exhibiciones", [.museum, .gallery]),
        ("dinosaurs, fossils, geology, minerals, gems, crystals, rocks, rock collecting, mummies, magnets, submarines", "dinosaurios, fósiles, rocas, minerales, gemas, momias, imanes, submarinos", [.museum]),
        ("science, physics, chemistry, space, outer space, astronomy, stars, stargazing, star gazing, planets, the moon landing, telescopes, robots, inventions", "ciencia, ciencias, física, química, el espacio, astronomía, las estrellas, robots, inventos", [.museum, .library]),
        ("the weather, volcanoes, tornadoes, hurricanes, storms, earthquakes", "el clima, volcanes, tornados, huracanes, tormentas, terremotos", [.museum, .library]),
        ("christmas lights, holiday lights, christmas trees", "luces de navidad, luces navideñas, árboles de navidad", [.landmark, .park]),
    ]

    /// These are on some days and not on others. A place only comes up for one as the kind of place it is.
    private static let days: [Line] = [
        ("fireworks, parades", "fuegos artificiales, desfiles", [.park, .landmark]),
        ("street fairs, block parties, festivals, food festivals, craft fairs, art fairs, book fairs, county fairs, christmas markets, holiday markets, night markets", "ferias, festivales, mercados navideños", [.market, .foodHall]),
    ]

    private static let people: [Line] = [
        ("people watching, eavesdropping", "ver gente, ver pasar gente", [.cafe, .park]),
        ("hanging out, catching up, chatting, gossip, good conversation, small talk, talking to strangers, meeting people, making friends, friends, seeing friends, old friends, company, socializing", "conversar, platicar, charlar, chismear, conocer gente, hacer amigos, amigos, ver amigos", [.cafe, .pub, .park]),
        ("a fireplace, somewhere cozy, a cozy place, a cozy spot, somewhere warm, getting warm, warming up", "un lugar acogedor, un lugar calientito", [.cafe, .library, .pub]),
        ("a date, first dates, dating, romance, date nights", "una cita, citas, primera cita, romance", [.cafe, .restaurant, .park]),
        ("nightlife, night life, a night out, partying, parties, clubbing, bars, bar hopping, pub crawls, happy hour, drinking, nightclubs, night clubs, girls night, guys night, ladies night", "vida nocturna, fiestas, bares, ir de fiesta, ir de copas", [.pub, .musicVenue]),
        ("kids, the kids, playgrounds, toddlers, my children, babies, playdates, play dates", "niños, jugar con mis hijos, mis hijos", [.playground, .childrensMuseum, .library]),
        ("volunteering, helping out, community service, community events, charity, giving back, food banks, soup kitchens, donating blood", "voluntariado, ayudar, ser voluntario", [.communityCenter, .communityGarden]),
        ("sunday mass, bible study, the bible, church, cathedrals", "misa, la misa, estudio bíblico, la biblia", [.church]),
        // Which house of prayer is theirs isn't ours to guess, so the first is a quiet place for anybody.
        ("praying, prayer", "rezar, orar, la oración", [.park, .church]),
        ("massages, saunas, hot tubs, steam rooms, pampering, facials, self care, bubble baths", "masajes, sauna, cuidarme, consentirme", [.spa]),
        ("eating out, eating, food, foodie things, trying new restaurants, fine dining, brunching", "comer afuera, comer fuera, comer, restaurantes, comida", [.restaurant, .foodHall]),
        ("street food, food trucks", "comida callejera, comida de la calle, puestos de comida", [.foodTruck, .foodHall]),
        ("coffee tasting, cafe hopping, latte art, coffee culture", "catar café, cafeterías", [.cafe]),
        ("tea ceremonies, tea parties, afternoon tea, high tea, tea tasting", "ceremonia del té, tomar el té", [.teaHouse]),
        ("wine tasting", "catar vinos, cata de vinos", [.wineShop, .restaurant]),
        ("beer tasting, breweries, beer gardens, home brewing, homebrewing, beer brewing", "cata de cerveza, hacer cerveza, cervecerías", [.brewery, .pub]),
        ("cheese tasting, cheese making", "cata de quesos, hacer queso", [.farmersMarket, .wineShop, .deli]),
        ("chocolate tasting, chocolate making", "hacer chocolate, cata de chocolate", [.chocolateShop]),
    ]

    private static let thinking: [Line] = [
        ("reading, books, novels, fiction, science fiction, sci-fi, literature, mystery novels, romance novels, fantasy novels, book clubs, library books", "leer, libros, lectura, novelas, literatura, ciencia ficción", [.library, .bookshop, .cafe]),
        ("newspapers, magazines, the news, reading the news, reading the paper", "periódicos, revistas, las noticias, leer el periódico", [.cafe, .library]),
        ("poetry, poetry readings, spoken word, storytelling, story time", "poesía, recitales de poesía", [.bookshop, .cafe, .library]),
        ("comics, comic books, graphic novels, manga, anime, cosplay, superheroes, dragons, wizards, witches, vampires, zombies, monsters, unicorns, fairies, mermaids, trading cards, baseball cards", "cómics, historietas, manga, anime, superhéroes, dragones, magos, vampiros, zombis, monstruos, unicornios, hadas, sirenas", [.comicShop, .bookshop]),
        ("crosswords, crossword puzzles, sudoku, word games, scrabble, puzzles, jigsaw puzzles, brain teasers", "crucigramas, sudoku, rompecabezas, sopas de letras", [.cafe, .library, .park]),
        ("chess, checkers, backgammon", "ajedrez, damas", [.cafe, .park, .library]),
        ("board games, game nights, card games, cards, dominoes, mahjong, cribbage, bingo", "juegos de mesa, juegos de cartas, jugar cartas, dominó, lotería", [.cafe, .communityCenter, .library]),
        ("dungeons and dragons, D&D, role playing games, tabletop games, warhammer, magic the gathering", "juegos de rol, calabozos y dragones", [.comicShop, .cafe]),
        ("games, video games, retro games, arcade games, Nintendo, Zelda, pinball, air hockey, skee ball", "juegos, videojuegos, maquinitas", [.arcade]),
        ("escape rooms, riddles, mysteries, detective stories", "salas de escape, cuartos de escape, acertijos, misterios", [.escapeRoom, .bookshop]),
        ("billiards, snooker, shooting pool, playing pool, poker, darts, foosball, shuffleboard", "billar, póker, dardos, futbolín", [.pub, .sportsBar]),
        ("trivia, pub quizzes, quizzes", "trivias, juegos de preguntas", [.pub, .library]),
        ("history, local history, archaeology, military history, ancient history, cowboys, the wild west, vikings, knights, samurai", "historia, historia local, arqueología, vaqueros, vikingos, samuráis", [.historyMuseum, .landmark, .library]),
        ("genealogy, family history, ancestry, family trees", "genealogía, historia familiar, mis antepasados", [.library, .historyMuseum]),
        ("architecture, old buildings, historic buildings, beautiful buildings, tall buildings, old houses, skyscrapers, art deco", "arquitectura, edificios antiguos, casas antiguas, rascacielos", [.landmark, .campus]),
        ("ghosts, ghost hunting, ghost stories, ghost tours, haunted houses, urban legends", "fantasmas, historias de fantasmas, leyendas, casas embrujadas", [.landmark, .historyMuseum]),
        ("sightseeing, walking tours, city tours, being a tourist, tourist attractions", "turismo, hacer turismo, conocer la ciudad, lugares turísticos", [.landmark, .museum, .statue]),
        ("languages, learning Spanish, learning English, language exchange, sign language", "idiomas, aprender inglés, lenguas, lengua de señas", [.library, .cafe, .campus]),
        ("a class, classes, lessons, a course, courses, a workshop, workshops", "clases, un curso, cursos, un taller, talleres", [.communityCenter, .library, .campus]),
        ("job hunting, finding a job, job interviews, my resume", "buscar trabajo, mi currículum", [.library, .cafe, .communityCenter]),
        ("learning, learning new things, practicing, lectures, author talks, studying, homework, debate, philosophy", "aprender, aprender cosas nuevas, estudiar, tareas, conferencias, filosofía", [.library, .campus, .cafe]),
        ("coding, programming, work, remote work, getting work done, my laptop, computers, side projects, startups, coworking", "programar, trabajar, trabajo remoto", [.cafe, .library]),
        ("travel, maps, planning trips, atlases", "viajes, viajar, mapas, planear viajes", [.bookshop, .library]),
        ("podcasts, audiobooks, thinking, clearing my head, me time, alone time, being alone, solitude", "podcasts, audiolibros, pensar, despejarme, despejar la mente, estar solo, estar sola", [.trail, .park]),
        ("quiet, a quiet place, a quiet spot, somewhere quiet, peace and quiet, silence, relaxing, relax, resting, doing nothing, sitting, daydreaming, unwinding, napping", "paz, silencio, tranquilidad, relajarme, descansar, no hacer nada, un lugar tranquilo", [.park, .library, .cafe]),
    ]

    private static let finding: [Line] = [
        ("thrifting, thrift shopping, thrift stores, thrift shops, charity shops, vintage, vintage clothes, fashion, clothes, sneakers, shoes, boots, cowboy boots, dresses, jeans, jackets, hats, handbags, jewelry, watches, wigs, costumes, second hand clothes", "ropa, moda, zapatos, botas, suéteres, disfraces, ropa vintage, ropa de segunda mano", [.vintageShop, .antiqueShop]),
        ("shopping, window shopping, window displays, browsing, souvenirs, gifts, gift shopping, christmas shopping, holiday shopping, bargain hunting", "ir de compras, compras, ver vitrinas, regalos, ofertas", [.market, .vintageShop, .bookshop]),
        ("antiques, antiquing, garage sales, yard sales, estate sales, collecting, collectibles, coins, coin collecting, auctions, knick knacks, snow globes, chandeliers, dolls, old toys", "antigüedades, coleccionar, monedas, muñecas, juguetes antiguos", [.antiqueShop, .market]),
        ("vinyl, records, record collecting, crate digging, albums, mixtapes", "vinilos, discos, discos de vinilo", [.recordShop]),
        ("furniture, interior design, home decor, lamps", "muebles, decoración, diseño de interiores", [.antiqueShop, .gallery]),
        ("errands, running errands, chores", "mandados, hacer mandados, recados", [.groceryStore, .postOffice, .market]),
        ("pokemon go", "", [.park, .landmark]),
    ]

    /// What has a kind of place all its own: where that is, and what to ask a map for it. It isn't in every city, or it's good for nothing else. No other place will do, so no model is asked.
    typealias Named = (names: String, spanish: String, there: String, search: String)
    static let named: [Named] = [
        ("bowling", "boliche, bolos", "at a bowling alley", "bowling alley"), ("karaoke", "karaoke", "at a karaoke bar", "karaoke"), ("mini golf, miniature golf, putt putt, putt putt golf, crazy golf", "minigolf", "at a mini golf course", "mini golf"),
        ("laser tag", "", "at a laser tag arena", "laser tag"), ("go karts, go karting", "karts", "at a go kart track", "go karts"), ("axe throwing, ax throwing", "lanzar hachas", "at an axe throwing range", "axe throwing"),
        ("archery", "tiro con arco", "at an archery range", "archery"), ("paintball", "paintball", "at a paintball field", "paintball"), ("trampoline parks", "camas elásticas", "at a trampoline park", "trampoline park"),
        ("theme parks, amusement parks, roller coasters", "parques de diversiones, montañas rusas", "at an amusement park", "amusement park"), ("water parks, water slides", "parques acuáticos, toboganes", "at a water park", "water park"),
        ("zoos, zoo animals, farm animals, goats, lions, tigers, elephants, giraffes, monkeys, pandas, penguins", "zoológicos, leones, tigres, elefantes, jirafas, monos, pandas, pingüinos", "at a zoo", "zoo"),
        ("aquariums, sharks, dolphins, jellyfish", "acuarios, tiburones, delfines, medusas, peces", "at an aquarium", "aquarium"), ("planetariums", "planetarios", "at a planetarium", "planetarium"),
        ("botanical gardens", "jardines botánicos", "in a botanical garden", "botanical garden"), ("flea markets, swap meets", "mercados de pulgas", "at a flea market", "flea market"), ("beaches, surfing, beachcombing, seashells", "playas, surf, surfear", "at a beach", "beach"),
        ("waterfalls", "cascadas", "by a waterfall", "waterfall"), ("hot springs", "aguas termales", "at a hot spring", "hot springs"), ("vineyards, wineries", "viñedos", "at a winery", "winery"),
        ("lighthouses", "faros", "by a lighthouse", "lighthouse"), ("castles", "castillos", "at a castle", "castle"), ("skateparks, skate parks", "", "at a skatepark", "skatepark"),
        ("horses, horse riding, horseback riding", "caballos, montar a caballo", "at a riding stable", "horseback riding"), ("malls, shopping malls", "centros comerciales", "at a mall", "shopping mall"), ("distilleries, whiskey tasting", "destilerías", "at a distillery", "distillery"),
        ("haircuts, barbers, barbershops, hair salons, getting my hair cut, getting my hair done", "peluquerías, barberías, un corte de pelo, cortarme el pelo", "at a hair salon", "hair salon"),
        // A model would send all of these to a church.
        ("mosques, islam, friday prayers", "mezquitas", "at a mosque", "mosque"), ("synagogues, judaism, shabbat", "sinagogas", "at a synagogue", "synagogue"), ("temples, buddhist temples, hindu temples, buddhism, hinduism", "templos, budismo", "at a temple", "temple"),
    ]

    // MARK: Finding it

    /// Where to go for something people do, however they put it, or nil if it isn't here.
    /// The whole of it counts first, and then its end or its start: "street photography" is photography, and "painting outside" is painting.
    /// Whatever else somebody learns, there's a place for learning.
    static func at(_ words: String) -> [Venue]? { let gist = Gist(words); return exactly(gist) ?? (gist.runs + gist.lessons).lazy.compactMap { places[$0] }.first }
    /// The same when it's all they say, and nothing is left over.
    static func exactly(_ words: String) -> [Venue]? { exactly(Gist(words)) }
    private static func exactly(_ gist: Gist) -> [Venue]? { places[gist.whole] ?? places[gist.key] }
    /// The place for something that has a kind of place all its own.
    static func itsOwn(_ words: String) -> Joy.Kind? { let gist = Gist(words); return (own[gist.whole] ?? own[gist.key]).map { Joy.Kind(say(kept: $0.there), $0.search) } }
    /// Whether these very words are a name for it. "Chocolate" isn't the same as making it.
    static func isListed(_ words: String) -> Bool { let whole = Gist(words).whole; return listed[whole] != nil || own[whole] != nil }

    /// "A street fair", "festivals" and "fireworks".
    static func isOnADay(_ words: String) -> Bool { let gist = Gist(words); return onADay.contains(gist.whole) || onADay.contains(gist.key) }
    private static let onADay: Set<String> = Set(days.flatMap { split($0.names) + split($0.spanish) }.map { Gist($0).whole })

    static let names: [(name: String, at: [Venue])] = lines.flatMap { line in [line.names, line.spanish].flatMap(split).map { ($0, line.at) } }
    static let ownNames: [(name: String, at: Named)] = named.flatMap { line in [line.names, line.spanish].flatMap(split).map { ($0, line) } }
    private static func split(_ names: String) -> [String] { names.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
    private static let own: [String: Named] = Dictionary(ownNames.flatMap { [(Gist($0.name).whole, $0.at), (Gist($0.name).key, $0.at)] }) { a, _ in a }
    static let listed: [String: [Venue]] = Dictionary(names.map { (Gist($0.name).whole, $0.at) }) { a, _ in a }
    /// With what's left of each when the small words are gone, unless that's another line's: "playing music" isn't the same as "music". The places themselves count too.
    private static let places: [String: [Venue]] = listed.merging(names.map { (Gist($0.name).key, $0.at) }) { a, _ in a }.merging(Venue.allCases.flatMap { venue in venue.names.map { (Gist($0).whole, [venue]) } }) { a, _ in a }
}
