import Foundation
import SwiftData

@Model
final class WordRoot {
    var id: UUID
    var root: String           // e.g. "aud"
    var originRaw: String      // Backed by RootOrigin enum
    var meaning: String        // e.g. "to hear, listen"
    var wordFamily: [String]   // Canonical list of words sharing this root

    // Supabase sync
    var supabaseId: String?

    init(
        id: UUID = UUID(),
        root: String,
        origin: RootOrigin,
        meaning: String,
        wordFamily: [String] = []
    ) {
        self.id = id
        self.root = root
        self.originRaw = origin.rawValue
        self.meaning = meaning
        self.wordFamily = wordFamily
    }

    var origin: RootOrigin {
        get { RootOrigin(rawValue: originRaw) ?? .latin }
        set { originRaw = newValue.rawValue }
    }
}

enum RootOrigin: String, Codable, CaseIterable {
    case latin = "Latin"
    case greek = "Greek"
    case oldEnglish = "Old English"
    case french = "French"
    case other = "Other"
}
