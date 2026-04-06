import Foundation

/// 100 hardcoded words across 5 difficulty tiers for the placement test.
/// Hardcoded (not AI-generated) for reliability, consistency, and zero API cost on signup.
enum PlacementTestWords {

    struct TestWord: Identifiable {
        let id = UUID()
        let word: String
        let tier: Int   // 1 (easiest) → 5 (hardest)
    }

    static let all: [TestWord] = (tier1 + tier2 + tier3 + tier4 + tier5)

    /// Tier 1 — Basic everyday English
    static let tier1: [TestWord] = [
        "apple", "water", "house", "money", "friend",
        "morning", "dinner", "office", "music", "weather",
        "coffee", "market", "travel", "colour", "phone",
        "family", "school", "happy", "paper", "street",
    ].map { TestWord(word: $0, tier: 1) }

    /// Tier 2 — Functional everyday vocabulary
    static let tier2: [TestWord] = [
        "grocery", "receipt", "commute", "suburb", "colleague",
        "schedule", "budget", "landlord", "ingredient", "recipe",
        "renovate", "warranty", "pharmacy", "recommend", "generous",
        "appointment", "convenient", "navigate", "comfortable", "invoice",
    ].map { TestWord(word: $0, tier: 2) }

    /// Tier 3 — Educated everyday / professional vocabulary
    static let tier3: [TestWord] = [
        "eloquent", "pragmatic", "ambiguous", "collaborate", "prioritise",
        "negotiate", "perspective", "sustainable", "initiative", "elaborate",
        "threshold", "momentum", "compelling", "cultivate", "acknowledge",
        "facilitate", "legitimate", "resilient", "compatible", "comprehensive",
    ].map { TestWord(word: $0, tier: 3) }

    /// Tier 4 — Specialised / contextual vocabulary
    static let tier4: [TestWord] = [
        "deglaze", "julienne", "sommelier", "tannin", "aperture",
        "peloton", "domestique", "marbling", "tenderloin", "garnish",
        "muddle", "derailleur", "switchback", "scree", "blanch",
        "tiebreak", "cassette", "sear", "backstroke", "larrikin",
    ].map { TestWord(word: $0, tier: 4) }

    /// Tier 5 — Advanced / niche vocabulary
    static let tier5: [TestWord] = [
        "inaudible", "perspicacious", "ephemeral", "obfuscate", "sycophant",
        "ameliorate", "recalcitrant", "propitious", "vicissitude", "malfeasance",
        "circumlocution", "equivocate", "supercilious", "loquacious", "obstreperous",
        "magnanimous", "soliloquy", "perfidious", "concatenate", "infrastructure",
    ].map { TestWord(word: $0, tier: 5) }

    static func words(forTier tier: Int) -> [TestWord] {
        all.filter { $0.tier == tier }.shuffled()
    }
}
