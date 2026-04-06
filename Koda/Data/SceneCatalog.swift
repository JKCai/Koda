import Foundation

/// Static catalog of all worlds and scenes.
/// Used to seed the database on first launch and to define progression order.
/// Content (word lists) is AI-generated at runtime; only metadata is hardcoded here.
enum SceneCatalog {

    struct WorldSpec {
        let name: String
        let emoji: String
        let description: String
        let order: Int
        let scenes: [SceneSpec]
    }

    struct SceneSpec {
        let name: String
        let description: String
        let order: Int
        let type: SceneType
        let estimatedWords: Int
        let dayCount: Int      // How many learning units this scene spans
    }

    // MARK: - Full catalog

    static let worlds: [WorldSpec] = [
        WorldSpec(
            name: "Food & Cooking",
            emoji: "🍳",
            description: "Kitchen, markets, dining — the words behind every meal",
            order: 1,
            scenes: [
                SceneSpec(name: "Fish Market",            description: "A bustling Australian fish market with fresh seafood", order: 1, type: .standard, estimatedWords: 40, dayCount: 5),
                SceneSpec(name: "Sunday BBQ",             description: "A classic Aussie backyard barbecue",                  order: 2, type: .standard, estimatedWords: 30, dayCount: 5),
                SceneSpec(name: "Kitchen Tools",          description: "Every utensil and appliance in a well-stocked kitchen", order: 3, type: .standard, estimatedWords: 30, dayCount: 5),
                SceneSpec(name: "Cooking Methods",        description: "Sear, blanch, julienne, deglaze — chef vocabulary",  order: 4, type: .standard, estimatedWords: 30, dayCount: 5),
                SceneSpec(name: "Asian Grocery Store",    description: "Ingredients found in Asian supermarkets in Melbourne", order: 5, type: .standard, estimatedWords: 45, dayCount: 5),
                SceneSpec(name: "Bakery & Pastry",        description: "Knead, proof, fold, glaze — artisan bakery terms",   order: 6, type: .standard, estimatedWords: 30, dayCount: 5),
                SceneSpec(name: "Butcher Shop",           description: "Cuts, marbling, tenderloin — meat vocabulary",       order: 7, type: .standard, estimatedWords: 30, dayCount: 5),
                SceneSpec(name: "Farmers Market",         description: "Fresh fruits and vegetables at a weekend market",    order: 8, type: .standard, estimatedWords: 45, dayCount: 5),
                SceneSpec(name: "Spice Rack",             description: "Cumin, turmeric, coriander — the spice world",      order: 9, type: .standard, estimatedWords: 30, dayCount: 5),
                SceneSpec(name: "Coffee Culture",         description: "Flat white, pour-over, tamper — Melbourne coffee",   order: 10, type: .standard, estimatedWords: 25, dayCount: 5),
                SceneSpec(name: "Wine & Cheese Tasting",  description: "Tannin, bouquet, rind — dinner party vocabulary",   order: 11, type: .standard, estimatedWords: 30, dayCount: 5),
                SceneSpec(name: "Making Cocktails",       description: "Muddle, jigger, garnish — cocktail bar terminology", order: 12, type: .standard, estimatedWords: 25, dayCount: 5),
                SceneSpec(name: "Restaurant Dining",      description: "Sommelier, prix fixe, à la carte — dining out",     order: 13, type: .standard, estimatedWords: 25, dayCount: 5),
            ]
        ),

        WorldSpec(
            name: "Social & Small Talk",
            emoji: "💬",
            description: "Conversations, culture, and connecting with Australians",
            order: 2,
            scenes: [
                SceneSpec(name: "Monday Morning Chat",    description: "Office small talk around the coffee machine",        order: 1, type: .standard, estimatedWords: 30, dayCount: 5),
                SceneSpec(name: "Weekend Plans",          description: "Talking about what you did on the weekend",          order: 2, type: .standard, estimatedWords: 25, dayCount: 5),
                SceneSpec(name: "Melbourne Weather",      description: "Four seasons in one day — Melbourne weather talk",   order: 3, type: .standard, estimatedWords: 20, dayCount: 5),
                SceneSpec(name: "Pub & Bar Culture",      description: "Shout, round, tab, pint — Australian pub etiquette", order: 4, type: .standard, estimatedWords: 25, dayCount: 5),
                SceneSpec(name: "Holiday & Travel",       description: "Sharing travel stories and holiday plans",           order: 5, type: .standard, estimatedWords: 30, dayCount: 5),
                SceneSpec(name: "Party & Social Events",  description: "RSVP, plus-one, potluck — social vocabulary",       order: 6, type: .standard, estimatedWords: 25, dayCount: 5),
            ]
        ),

        WorldSpec(
            name: "Home & DIY",
            emoji: "🏠",
            description: "Garden, tools, plumbing, and everything around the house",
            order: 3,
            scenes: [
                SceneSpec(name: "Garden & Backyard",      description: "Pruning, mulch, compost — Australian garden vocabulary", order: 1, type: .standard, estimatedWords: 30, dayCount: 5),
                SceneSpec(name: "Bathroom & Plumbing",    description: "Tap washer, grout, sealant — fixing things yourself", order: 2, type: .standard, estimatedWords: 25, dayCount: 5),
                SceneSpec(name: "Power Tools",            description: "Drill, jigsaw, router — workshop vocabulary",        order: 3, type: .standard, estimatedWords: 30, dayCount: 5),
                SceneSpec(name: "Painting & Decorating",  description: "Primer, roller, skirting board — renovation terms",  order: 4, type: .standard, estimatedWords: 25, dayCount: 5),
                SceneSpec(name: "Moving House",           description: "Lease, bond, landlord — Australian renting terms",   order: 5, type: .standard, estimatedWords: 25, dayCount: 5),
            ]
        ),

        WorldSpec(
            name: "Word Roots & Families",
            emoji: "🌱",
            description: "Master Latin and Greek roots to unlock hundreds of words",
            order: 5,
            scenes: [
                SceneSpec(name: "The Port Family",   description: "port = carry: export, import, transport, portable",        order: 1, type: .abstractDefinition, estimatedWords: 8,  dayCount: 3),
                SceneSpec(name: "The Spect Family",  description: "spect = look: inspect, respect, spectacle, perspective",   order: 2, type: .abstractDefinition, estimatedWords: 8,  dayCount: 3),
                SceneSpec(name: "The Struct Family", description: "struct = build: construct, destruct, instruct, structure",  order: 3, type: .abstractDefinition, estimatedWords: 7,  dayCount: 3),
                SceneSpec(name: "The Dict Family",   description: "dict = say: predict, contradict, dictate, verdict",        order: 4, type: .abstractDefinition, estimatedWords: 7,  dayCount: 3),
                SceneSpec(name: "The Aud Family",    description: "aud = hear: audible, audience, audio, auditorium, audit",  order: 5, type: .abstractDefinition, estimatedWords: 7,  dayCount: 3),
                SceneSpec(name: "The Vert Family",   description: "vert = turn: convert, divert, revert, vertical, avert",   order: 6, type: .abstractDefinition, estimatedWords: 7,  dayCount: 3),
                SceneSpec(name: "Common Prefixes",   description: "un-, re-, pre-, dis-, over-, mis-, anti-, sub-",           order: 7, type: .abstractDefinition, estimatedWords: 16, dayCount: 3),
                SceneSpec(name: "Common Suffixes",   description: "-tion, -ible, -ous, -ment, -ful, -less, -ness, -ly",      order: 8, type: .abstractDefinition, estimatedWords: 16, dayCount: 3),
            ]
        ),

        WorldSpec(
            name: "Entertainment",
            emoji: "🎬",
            description: "Characters, actors, TV shows — culture for small talk",
            order: 6,
            scenes: [
                SceneSpec(name: "Breaking Bad",         description: "Match characters to their actors",  order: 1, type: .nameMatch, estimatedWords: 5,  dayCount: 3),
                SceneSpec(name: "The Office (US)",      description: "Match characters to their actors",  order: 2, type: .nameMatch, estimatedWords: 8,  dayCount: 3),
                SceneSpec(name: "Game of Thrones",      description: "Match characters to their actors",  order: 3, type: .nameMatch, estimatedWords: 10, dayCount: 5),
                SceneSpec(name: "Stranger Things",      description: "Match characters to their actors",  order: 4, type: .nameMatch, estimatedWords: 8,  dayCount: 3),
                SceneSpec(name: "Succession",           description: "Match characters to their actors",  order: 5, type: .nameMatch, estimatedWords: 6,  dayCount: 3),
                SceneSpec(name: "Ted Lasso",            description: "Match characters to their actors",  order: 6, type: .nameMatch, estimatedWords: 6,  dayCount: 3),
                SceneSpec(name: "The Bear",             description: "Match characters to their actors",  order: 7, type: .nameMatch, estimatedWords: 5,  dayCount: 3),
            ]
        ),

        WorldSpec(
            name: "Sports",
            emoji: "⚽",
            description: "Players, rules, and terminology across major sports",
            order: 7,
            scenes: [
                SceneSpec(name: "Tennis — Top Players",   description: "Match tennis players to their names",       order: 1, type: .nameMatch, estimatedWords: 8,  dayCount: 3),
                SceneSpec(name: "Tennis — Court & Rules", description: "Love, deuce, tiebreak, ace, volley",        order: 2, type: .standard,   estimatedWords: 20, dayCount: 3),
                SceneSpec(name: "AFL — Stars",            description: "Match AFL players to their names",          order: 3, type: .nameMatch, estimatedWords: 8,  dayCount: 3),
                SceneSpec(name: "AFL — Rules & Slang",    description: "Speccy, behind, mark, sausage roll",        order: 4, type: .standard,   estimatedWords: 20, dayCount: 3),
                SceneSpec(name: "Cricket — Stars",        description: "Match cricketers to their names",           order: 5, type: .nameMatch, estimatedWords: 8,  dayCount: 3),
                SceneSpec(name: "Cricket — Terms",        description: "Maiden, duck, wicket, crease, silly mid-on", order: 6, type: .standard,  estimatedWords: 20, dayCount: 3),
                SceneSpec(name: "Gym & Fitness",          description: "Kettlebell, deadlift, lunge, HIIT",         order: 7, type: .standard,   estimatedWords: 20, dayCount: 3),
            ]
        ),

        WorldSpec(
            name: "Aussie Slang",
            emoji: "🦘",
            description: "Sound like a local — with the appropriateness meter",
            order: 8,
            scenes: [
                SceneSpec(name: "Office Slang",        description: "Arvo, sickie, smoko, reckon, heaps, no worries",        order: 1, type: .slang, estimatedWords: 15, dayCount: 5),
                SceneSpec(name: "Food & Drink Slang",  description: "Brekkie, barbie, chook, snag, coldie, goon",            order: 2, type: .slang, estimatedWords: 15, dayCount: 5),
                SceneSpec(name: "People & Personality", description: "Bloke, sheila, mate, bogan, legend, larrikin",         order: 3, type: .slang, estimatedWords: 15, dayCount: 5),
                SceneSpec(name: "Reactions",           description: "Stoked, gutted, chuffed, suss, dodgy, ripper",          order: 4, type: .slang, estimatedWords: 12, dayCount: 3),
                SceneSpec(name: "Melbourne Specific",  description: "Tram, hook turn, parma vs parmi, footy, MCG",           order: 5, type: .slang, estimatedWords: 12, dayCount: 5),
                SceneSpec(name: "Workplace Phrases",   description: "Give it a burl, she'll be right, flat out, hard yakka", order: 6, type: .slang, estimatedWords: 12, dayCount: 5),
            ]
        ),

        WorldSpec(
            name: "Cars & Transport",
            emoji: "🚗",
            description: "Car brands, parts, driving, and Melbourne transport",
            order: 10,
            scenes: [
                SceneSpec(name: "Car Parts & Mechanics",    description: "Bonnet, boot, windscreen, sump, camshaft",      order: 1, type: .standard,  estimatedWords: 30, dayCount: 5),
                SceneSpec(name: "Luxury European Brands",   description: "Match logos to brand names",                    order: 2, type: .logoMatch, estimatedWords: 6,  dayCount: 3),
                SceneSpec(name: "Japanese & Korean Brands", description: "Match logos to brand names",                    order: 3, type: .logoMatch, estimatedWords: 8,  dayCount: 3),
                SceneSpec(name: "American Brands",          description: "Match logos to brand names",                    order: 4, type: .logoMatch, estimatedWords: 6,  dayCount: 3),
                SceneSpec(name: "Melbourne Transport",      description: "Myki, tram zone, platform, overtake lane",      order: 5, type: .standard,  estimatedWords: 15, dayCount: 3),
            ]
        ),

        WorldSpec(
            name: "Photography",
            emoji: "📸",
            description: "Camera settings, composition, and editing vocabulary",
            order: 11,
            scenes: [
                SceneSpec(name: "Camera Settings",    description: "Aperture, ISO, shutter speed, depth of field",      order: 1, type: .standard, estimatedWords: 20, dayCount: 5),
                SceneSpec(name: "Composition",        description: "Rule of thirds, leading lines, negative space",     order: 2, type: .standard, estimatedWords: 20, dayCount: 5),
                SceneSpec(name: "Lighting",           description: "Golden hour, backlit, diffused, catchlight",        order: 3, type: .standard, estimatedWords: 15, dayCount: 3),
                SceneSpec(name: "Editing & Post",     description: "Crop, saturation, vignette, clarity, dehaze",       order: 4, type: .standard, estimatedWords: 20, dayCount: 5),
            ]
        ),

        WorldSpec(
            name: "Tech & Work",
            emoji: "💻",
            description: "Product management, startup, and tech workplace vocabulary",
            order: 12,
            scenes: [
                SceneSpec(name: "PM Vocabulary",         description: "Stakeholder, sprint, backlog, OKR, KPI",          order: 1, type: .standard, estimatedWords: 25, dayCount: 5),
                SceneSpec(name: "Tech Jargon",           description: "Deploy, iterate, scalable, bandwidth, latency",   order: 2, type: .standard, estimatedWords: 25, dayCount: 5),
                SceneSpec(name: "Meetings & Presenting",  description: "Agenda, action item, deck, run through, sign off", order: 3, type: .standard, estimatedWords: 20, dayCount: 5),
                SceneSpec(name: "Startup Culture",       description: "Pivot, runway, MVP, unicorn, pre-seed, Series A", order: 4, type: .standard, estimatedWords: 20, dayCount: 3),
            ]
        ),
    ]

    // MARK: - Lookup helpers

    static func worldSpec(order: Int) -> WorldSpec? {
        worlds.first { $0.order == order }
    }

    static var totalEstimatedWords: Int {
        worlds.flatMap { $0.scenes }.reduce(0) { $0 + $1.estimatedWords }
    }
}
