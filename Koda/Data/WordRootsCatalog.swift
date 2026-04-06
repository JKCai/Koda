import Foundation

/// Hardcoded word root reference data.
/// Used to enrich AI-generated word lists and populate the Word Roots world.
enum WordRootsCatalog {

    struct RootSpec {
        let root: String
        let origin: RootOrigin
        let meaning: String
        let wordFamily: [String]
    }

    static let roots: [RootSpec] = [
        RootSpec(root: "port",   origin: .latin, meaning: "to carry",         wordFamily: ["export", "import", "transport", "portable", "report", "deport", "support", "portfolio"]),
        RootSpec(root: "spect",  origin: .latin, meaning: "to look",          wordFamily: ["inspect", "respect", "spectacle", "spectator", "perspective", "suspect", "expect", "aspect"]),
        RootSpec(root: "struct", origin: .latin, meaning: "to build",         wordFamily: ["construct", "destruct", "instruct", "structure", "infrastructure", "obstruct", "restructure"]),
        RootSpec(root: "dict",   origin: .latin, meaning: "to say/speak",     wordFamily: ["predict", "contradict", "dictate", "verdict", "dictionary", "indicate", "addicted", "dedicate"]),
        RootSpec(root: "aud",    origin: .latin, meaning: "to hear/listen",   wordFamily: ["audible", "inaudible", "audience", "auditorium", "audio", "audit", "audacious"]),
        RootSpec(root: "vert",   origin: .latin, meaning: "to turn",          wordFamily: ["convert", "divert", "revert", "vertical", "avert", "extrovert", "introvert", "advertise"]),
        RootSpec(root: "graph",  origin: .greek, meaning: "to write",         wordFamily: ["photograph", "paragraph", "biography", "autograph", "geography", "graphic", "calligraphy"]),
        RootSpec(root: "scrib",  origin: .latin, meaning: "to write",         wordFamily: ["describe", "subscribe", "prescribe", "inscribe", "manuscript", "scribble", "script"]),
        RootSpec(root: "duct",   origin: .latin, meaning: "to lead",          wordFamily: ["conduct", "produce", "educate", "reduce", "introduce", "deduct", "abduct", "viaduct"]),
        RootSpec(root: "cred",   origin: .latin, meaning: "to believe",       wordFamily: ["credit", "credible", "incredible", "credential", "accredit", "discredit", "creed"]),
        RootSpec(root: "fac",    origin: .latin, meaning: "to make/do",       wordFamily: ["factory", "manufacture", "beneficial", "faculty", "difficult", "efficient", "perfect"]),
        RootSpec(root: "mit",    origin: .latin, meaning: "to send",          wordFamily: ["transmit", "submit", "permit", "commit", "admit", "omit", "emit", "intermittent"]),
        RootSpec(root: "pos",    origin: .latin, meaning: "to place/put",     wordFamily: ["compose", "deposit", "expose", "impose", "oppose", "propose", "transpose", "postpone"]),
        RootSpec(root: "press",  origin: .latin, meaning: "to press",         wordFamily: ["express", "impress", "depress", "suppress", "compress", "oppress", "repress"]),
        RootSpec(root: "tract",  origin: .latin, meaning: "to pull/drag",     wordFamily: ["attract", "distract", "extract", "contract", "subtract", "tractor", "abstract"]),
        RootSpec(root: "tele",   origin: .greek, meaning: "far/distant",      wordFamily: ["telephone", "television", "telescope", "telegraph", "telepathy", "teleport"]),
        RootSpec(root: "bio",    origin: .greek, meaning: "life",             wordFamily: ["biology", "biography", "biome", "antibiotic", "biodegradable", "biomass"]),
        RootSpec(root: "geo",    origin: .greek, meaning: "earth",            wordFamily: ["geography", "geology", "geometry", "geothermal", "geocentric"]),
        RootSpec(root: "log",    origin: .greek, meaning: "word/study",       wordFamily: ["biology", "psychology", "dialogue", "analogy", "catalog", "epilogue", "monologue"]),
        RootSpec(root: "phil",   origin: .greek, meaning: "love",             wordFamily: ["philosophy", "philanthropy", "Philadelphia", "bibliophile", "philharmonic"]),
    ]

    // MARK: - Prefix reference

    struct AffixSpec {
        let affix: String
        let meaning: String
        let examples: [String]
    }

    static let commonPrefixes: [AffixSpec] = [
        AffixSpec(affix: "un-",   meaning: "not / opposite",        examples: ["unhappy", "undo", "unlikely", "unfair"]),
        AffixSpec(affix: "re-",   meaning: "again / back",          examples: ["redo", "return", "rebuild", "rethink"]),
        AffixSpec(affix: "pre-",  meaning: "before",                examples: ["preview", "prepare", "predict", "prevent"]),
        AffixSpec(affix: "dis-",  meaning: "not / away",            examples: ["disagree", "disappear", "disconnect"]),
        AffixSpec(affix: "over-", meaning: "too much / above",      examples: ["overwork", "overreact", "overlook"]),
        AffixSpec(affix: "mis-",  meaning: "wrongly",               examples: ["mistake", "misunderstand", "misjudge"]),
        AffixSpec(affix: "anti-", meaning: "against",               examples: ["antibiotic", "antisocial", "antivirus"]),
        AffixSpec(affix: "sub-",  meaning: "under / below",         examples: ["submarine", "subway", "subtract", "subtext"]),
    ]

    static let commonSuffixes: [AffixSpec] = [
        AffixSpec(affix: "-tion",  meaning: "act or result of",        examples: ["action", "creation", "direction"]),
        AffixSpec(affix: "-ible",  meaning: "capable of / able to",    examples: ["possible", "flexible", "visible"]),
        AffixSpec(affix: "-ous",   meaning: "full of / having",        examples: ["dangerous", "famous", "nervous"]),
        AffixSpec(affix: "-ment",  meaning: "action or resulting state", examples: ["movement", "agreement", "treatment"]),
        AffixSpec(affix: "-ful",   meaning: "full of",                 examples: ["hopeful", "careful", "powerful"]),
        AffixSpec(affix: "-less",  meaning: "without",                 examples: ["hopeless", "careless", "useless"]),
        AffixSpec(affix: "-ness",  meaning: "state or quality of",     examples: ["happiness", "kindness", "darkness"]),
        AffixSpec(affix: "-ly",    meaning: "in the manner of",        examples: ["quickly", "carefully", "seriously"]),
    ]

    // MARK: - Lookup

    static func root(for word: String) -> RootSpec? {
        roots.first { spec in
            spec.wordFamily.contains(where: { $0.lowercased() == word.lowercased() })
            || word.lowercased().contains(spec.root.lowercased())
        }
    }
}
