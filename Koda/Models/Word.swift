import Foundation
import SwiftData

@Model
final class Word {
    // MARK: - Core fields
    var id: UUID
    var english: String
    var ipa: String                    // IPA pronunciation e.g. /ˈsæl.mən/
    var partOfSpeechRaw: String        // Backed by PartOfSpeech enum
    var definition: String
    var mandarin: String
    var pinyin: String

    // MARK: - Dual example sentences
    var exampleDaily: String           // Everyday Australian context
    var exampleDailyZh: String         // Mandarin translation
    var exampleWork: String            // PM / workplace context
    var exampleWorkZh: String          // Mandarin translation

    // MARK: - Scene positioning (for word bubble overlay on image)
    var positionX: Double              // 0.0 – 1.0 relative to image width
    var positionY: Double              // 0.0 – 1.0 relative to image height

    // MARK: - Word root / etymology
    var rootId: UUID?
    var rootHighlight: String?         // The root portion to highlight, e.g. "aud"
    var wordPrefix: String?            // e.g. "in-"
    var wordSuffix: String?            // e.g. "-ible"
    var wordFamily: [String]           // Related words sharing the same root

    // MARK: - Slang fields (nil for non-slang words)
    var appropriatenessFriends: Double?       // 0.0 – 1.0
    var appropriatenessCasualWork: Double?
    var appropriatenessFormalWork: Double?
    var appropriatenessClientFacing: Double?
    var slangContext: String?

    // MARK: - Image grouping (which image this word appears in: 1 or 2)
    var imageGroup: Int

    // MARK: - Learning stats
    var timesSeenInScene: Int
    var timesCorrectInDragDrop: Int
    var timesIncorrectInDragDrop: Int

    // Supabase sync
    var supabaseId: String?

    init(
        id: UUID = UUID(),
        english: String,
        ipa: String = "",
        partOfSpeech: PartOfSpeech = .noun,
        definition: String,
        mandarin: String,
        pinyin: String = "",
        exampleDaily: String = "",
        exampleDailyZh: String = "",
        exampleWork: String = "",
        exampleWorkZh: String = "",
        positionX: Double = 0.5,
        positionY: Double = 0.5,
        wordFamily: [String] = []
    ) {
        self.id = id
        self.english = english
        self.ipa = ipa
        self.partOfSpeechRaw = partOfSpeech.rawValue
        self.definition = definition
        self.mandarin = mandarin
        self.pinyin = pinyin
        self.exampleDaily = exampleDaily
        self.exampleDailyZh = exampleDailyZh
        self.exampleWork = exampleWork
        self.exampleWorkZh = exampleWorkZh
        self.positionX = positionX
        self.positionY = positionY
        self.wordFamily = wordFamily
        self.imageGroup = 1
        self.timesSeenInScene = 0
        self.timesCorrectInDragDrop = 0
        self.timesIncorrectInDragDrop = 0
    }

    var partOfSpeech: PartOfSpeech {
        get { PartOfSpeech(rawValue: partOfSpeechRaw) ?? .noun }
        set { partOfSpeechRaw = newValue.rawValue }
    }

    var firstAttemptAccuracy: Double {
        let total = timesCorrectInDragDrop + timesIncorrectInDragDrop
        guard total > 0 else { return 0 }
        return Double(timesCorrectInDragDrop) / Double(total)
    }
}

enum PartOfSpeech: String, Codable, CaseIterable {
    case noun, verb, adjective, adverb, phrase, idiom, slang, other
}
