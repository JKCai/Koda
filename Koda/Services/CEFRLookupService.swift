import Foundation

/// Static CEFR-tagged word reference data.
struct CEFRWordEntry: Codable {
    let word: String
    let level: String       // "A1", "A2", "B1", "B2", "C1", "C2"
    let pos: String?        // Part of speech
    let frequency: Int?     // Frequency rank (1 = most common)
}

/// Service to look up CEFR levels for any word.
/// Loads from a bundled JSON file on first access.
final class CEFRLookupService {

    static let shared = CEFRLookupService()

    private var wordMap: [String: CEFRWordEntry] = [:]

    init() {
        loadWordList()
    }

    private func loadWordList() {
        guard let url = Bundle.main.url(forResource: "cefr_words", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let words = try? JSONDecoder().decode([CEFRWordEntry].self, from: data) else {
            // Fall back to built-in basic list if JSON not found
            loadBuiltInList()
            return
        }
        for entry in words {
            wordMap[entry.word.lowercased()] = entry
        }
    }

    /// Built-in fallback list covering common words at each CEFR level.
    /// Used if the bundled JSON is missing.
    private func loadBuiltInList() {
        let builtIn: [(String, String)] = [
            // A1 — very basic
            ("apple", "A1"), ("water", "A1"), ("house", "A1"), ("cat", "A1"), ("dog", "A1"),
            ("food", "A1"), ("eat", "A1"), ("drink", "A1"), ("big", "A1"), ("small", "A1"),
            ("good", "A1"), ("bad", "A1"), ("happy", "A1"), ("hot", "A1"), ("cold", "A1"),
            ("fish", "A1"), ("meat", "A1"), ("bread", "A1"), ("milk", "A1"), ("egg", "A1"),
            ("rice", "A1"), ("sugar", "A1"), ("salt", "A1"), ("oil", "A1"), ("butter", "A1"),
            ("plate", "A1"), ("cup", "A1"), ("glass", "A1"), ("spoon", "A1"), ("fork", "A1"),
            ("knife", "A1"), ("pan", "A1"), ("pot", "A1"), ("cook", "A1"), ("cut", "A1"),
            ("run", "A1"), ("walk", "A1"), ("go", "A1"), ("come", "A1"), ("see", "A1"),
            ("look", "A1"), ("take", "A1"), ("give", "A1"), ("put", "A1"), ("make", "A1"),
            ("ball", "A1"), ("game", "A1"), ("play", "A1"), ("team", "A1"), ("win", "A1"),
            ("door", "A1"), ("window", "A1"), ("room", "A1"), ("table", "A1"), ("chair", "A1"),
            // A2 — elementary
            ("grocery", "A2"), ("receipt", "A2"), ("commute", "A2"), ("suburb", "A2"),
            ("colleague", "A2"), ("schedule", "A2"), ("budget", "A2"), ("ingredient", "A2"),
            ("recipe", "A2"), ("appointment", "A2"), ("comfortable", "A2"), ("vegetable", "A2"),
            ("fruit", "A2"), ("chicken", "A2"), ("cheese", "A2"), ("restaurant", "A2"),
            ("menu", "A2"), ("order", "A2"), ("breakfast", "A2"), ("lunch", "A2"), ("dinner", "A2"),
            ("kitchen", "A2"), ("fresh", "A2"), ("delicious", "A2"), ("hungry", "A2"),
            ("thirsty", "A2"), ("clean", "A2"), ("wash", "A2"), ("dry", "A2"), ("taste", "A2"),
            ("smell", "A2"), ("pour", "A2"), ("mix", "A2"), ("stir", "A2"), ("boil", "A2"),
            ("fry", "A2"), ("bake", "A2"), ("grill", "A2"), ("score", "A2"), ("goal", "A2"),
            ("player", "A2"), ("match", "A2"), ("sport", "A2"), ("swim", "A2"), ("race", "A2"),
            ("strong", "A2"), ("fast", "A2"), ("exercise", "A2"), ("gym", "A2"),
            ("house", "A2"), ("garden", "A2"), ("bed", "A2"), ("lamp", "A2"), ("paint", "A2"),
            // B1 — intermediate
            ("renovate", "B1"), ("warranty", "B1"), ("pharmacy", "B1"), ("recommend", "B1"),
            ("generous", "B1"), ("convenient", "B1"), ("navigate", "B1"), ("invoice", "B1"),
            ("landlord", "B1"), ("negotiate", "B1"), ("perspective", "B1"), ("sustainable", "B1"),
            ("initiative", "B1"), ("acknowledge", "B1"), ("facilitate", "B1"), ("legitimate", "B1"),
            ("resilient", "B1"), ("comprehensive", "B1"), ("elaborate", "B1"), ("threshold", "B1"),
            ("collaborate", "B1"), ("prioritise", "B1"), ("compelling", "B1"), ("cultivate", "B1"),
            ("momentum", "B1"), ("pragmatic", "B1"), ("ambitious", "B1"), ("compatible", "B1"),
            // B2 — upper intermediate
            ("marinate", "B2"), ("garnish", "B2"), ("tenderloin", "B2"), ("sauté", "B2"),
            ("infuse", "B2"), ("caramelize", "B2"), ("braise", "B2"), ("simmer", "B2"),
            ("versatile", "B2"), ("meticulous", "B2"), ("nuance", "B2"), ("eloquent", "B2"),
            ("articulate", "B2"), ("leverage", "B2"), ("streamline", "B2"), ("benchmark", "B2"),
            ("paradigm", "B2"), ("trajectory", "B2"), ("pivotal", "B2"), ("unprecedented", "B2"),
            ("iteration", "B2"), ("calibrate", "B2"), ("diligent", "B2"), ("astute", "B2"),
            // C1 — advanced
            ("julienne", "C1"), ("deglaze", "C1"), ("blanch", "C1"), ("sommelier", "C1"),
            ("brine", "C1"), ("crustacean", "C1"), ("aquaculture", "C1"), ("emulsify", "C1"),
            ("roux", "C1"), ("confit", "C1"), ("tannin", "C1"), ("decant", "C1"),
            ("terroir", "C1"), ("piscine", "C1"), ("roe", "C1"), ("offal", "C1"),
            ("perspicacious", "C1"), ("ameliorate", "C1"), ("recalcitrant", "C1"),
            ("propitious", "C1"), ("vicissitude", "C1"), ("ephemeral", "C1"),
            ("obfuscate", "C1"), ("sycophant", "C1"), ("peloton", "C1"), ("derailleur", "C1"),
            // C2 — proficient
            ("bain-marie", "C2"), ("umami", "C2"), ("piscatorial", "C2"), ("ceviche", "C2"),
            ("chiffonade", "C2"), ("degustation", "C2"), ("flambé", "C2"), ("velouté", "C2"),
            ("mise en place", "C2"), ("sous vide", "C2"), ("malfeasance", "C2"),
            ("sesquipedalian", "C2"), ("defenestrate", "C2"), ("pulchritudinous", "C2"),
            ("callipygian", "C2"), ("agglomeration", "C2"),
        ]
        for (word, level) in builtIn {
            wordMap[word.lowercased()] = CEFRWordEntry(word: word, level: level, pos: nil, frequency: nil)
        }
    }

    /// Look up the CEFR level of a word.
    func level(for word: String) -> CEFRLevel? {
        guard let entry = wordMap[word.lowercased()],
              let level = CEFRLevel(rawValue: entry.level) else { return nil }
        return level
    }

    /// Check if a word is below a given level (i.e., too easy)
    func isBelowLevel(_ word: String, level: CEFRLevel) -> Bool {
        guard let wordLevel = self.level(for: word) else { return false }
        return wordLevel < level
    }

    /// Get all words at a specific level
    func words(at level: CEFRLevel) -> [CEFRWordEntry] {
        wordMap.values.filter { $0.level == level.rawValue }
    }

    /// Filter a list of words, removing any below the user's level
    func filterAboveLevel(_ words: [String], userLevel: CEFRLevel) -> [String] {
        words.filter { word in
            guard let wordLevel = self.level(for: word) else {
                return true // Unknown words assumed at-level or above
            }
            return wordLevel >= userLevel
        }
    }
}
