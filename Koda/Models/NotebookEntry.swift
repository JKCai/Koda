import Foundation
import SwiftData

/// A Notebook entry represents a word that the user needs to review
/// using the Leitner spaced-repetition system (5 boxes).
@Model
final class NotebookEntry {
    var id: UUID
    var wordId: UUID
    // Denormalised for display without a join
    var wordEnglish: String
    var wordMandarin: String
    var wordIPA: String

    var leitnerBox: Int        // 1–5; 5 = mastered
    var nextReviewDate: Date
    var lastReviewedAt: Date?
    var correctCount: Int
    var incorrectCount: Int
    var addedAt: Date
    var addedReasonRaw: String  // Backed by AddedReason enum

    // Supabase sync
    var supabaseId: String?

    init(
        id: UUID = UUID(),
        wordId: UUID,
        wordEnglish: String,
        wordMandarin: String,
        wordIPA: String = "",
        addedReason: AddedReason = .quizError
    ) {
        self.id = id
        self.wordId = wordId
        self.wordEnglish = wordEnglish
        self.wordMandarin = wordMandarin
        self.wordIPA = wordIPA
        self.leitnerBox = 1
        self.nextReviewDate = Date()
        self.addedAt = Date()
        self.addedReasonRaw = addedReason.rawValue
        self.correctCount = 0
        self.incorrectCount = 0
    }

    var addedReason: AddedReason {
        get { AddedReason(rawValue: addedReasonRaw) ?? .quizError }
        set { addedReasonRaw = newValue.rawValue }
    }

    var isDueForReview: Bool {
        nextReviewDate <= Date()
    }
}

enum AddedReason: String, Codable {
    case dragDropError = "drag_drop_error"
    case quizError = "quiz_error"
    case manuallyAdded = "manually_added"
    case sceneDescribeMissed = "scene_describe_missed"
}

/// Leitner interval in days for each box level.
extension NotebookEntry {
    static let leitnerIntervals: [Int: Int] = [
        1: 1,
        2: 3,
        3: 7,
        4: 14,
        5: 30,
    ]

    /// Advance or reset the Leitner box after a review attempt.
    func recordReview(correct: Bool) {
        if correct {
            correctCount += 1
            leitnerBox = min(leitnerBox + 1, 5)
        } else {
            incorrectCount += 1
            leitnerBox = 1
        }
        lastReviewedAt = Date()
        let interval = Self.leitnerIntervals[leitnerBox] ?? 1
        nextReviewDate = Calendar.current.date(byAdding: .day, value: interval, to: Date()) ?? Date()
    }
}
