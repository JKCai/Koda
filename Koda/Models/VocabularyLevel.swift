import Foundation
import SwiftData

/// CEFR levels as used throughout the app
enum CEFRLevel: String, Codable, CaseIterable, Comparable {
    case A1, A2, B1, B2, C1, C2

    var numericValue: Int {
        switch self {
        case .A1: return 1
        case .A2: return 2
        case .B1: return 3
        case .B2: return 4
        case .C1: return 5
        case .C2: return 6
        }
    }

    var displayName: String {
        switch self {
        case .A1: return "Beginner"
        case .A2: return "Elementary"
        case .B1: return "Intermediate"
        case .B2: return "Upper Intermediate"
        case .C1: return "Advanced"
        case .C2: return "Proficient"
        }
    }

    var frequencyRange: ClosedRange<Int> {
        switch self {
        case .A1: return 1...1000
        case .A2: return 1001...2000
        case .B1: return 2001...3500
        case .B2: return 3501...5000
        case .C1: return 5001...10000
        case .C2: return 10001...25000
        }
    }

    static func < (lhs: CEFRLevel, rhs: CEFRLevel) -> Bool {
        lhs.numericValue < rhs.numericValue
    }

    var nextLevel: CEFRLevel {
        switch self {
        case .A1: return .A2
        case .A2: return .B1
        case .B1: return .B2
        case .B2: return .C1
        case .C1: return .C2
        case .C2: return .C2
        }
    }

    var previousLevel: CEFRLevel {
        switch self {
        case .A1: return .A1
        case .A2: return .A1
        case .B1: return .A2
        case .B2: return .B1
        case .C1: return .B2
        case .C2: return .C1
        }
    }

    /// Maps the old 1–10 vocabularyLevel scale to CEFR
    static func from(vocabularyLevel: Int) -> CEFRLevel {
        switch vocabularyLevel {
        case 1...2:  return .A2
        case 3...4:  return .B1
        case 5...6:  return .B2
        case 7...8:  return .C1
        case 9...10: return .C2
        default:     return .B2
        }
    }

    /// Maps CEFR back to the 1–10 scale for backward compatibility
    var vocabularyLevelValue: Int {
        switch self {
        case .A1: return 1
        case .A2: return 2
        case .B1: return 4
        case .B2: return 5
        case .C1: return 7
        case .C2: return 9
        }
    }
}

/// Tracks the user's CEFR level for each scene category independently.
@Model
final class CategoryLevel {
    var id: UUID
    var category: String
    var currentLevelRaw: String
    var confidenceScore: Double

    // Performance tracking for auto-recalibration
    var recentQuizScores: [Double]
    var recentDragDropAccuracy: [Double]
    var recentDescribeBands: [Double]
    var tooEasyCount: Int
    var wordsMarkedAsKnown: Int

    var lastUpdated: Date

    /// Date of the last placement/challenge test for this category.
    var lastTestDate: Date?

    var currentLevel: CEFRLevel {
        get { CEFRLevel(rawValue: currentLevelRaw) ?? .B2 }
        set { currentLevelRaw = newValue.rawValue }
    }

    /// Whether the user can retake the placement test (nil date or 7+ days ago).
    var canRetakeTest: Bool {
        guard let lastTest = lastTestDate else { return true }
        return Calendar.current.dateComponents([.day], from: lastTest, to: Date()).day ?? 0 >= 7
    }

    /// Days remaining until the user can retake the test (0 if available now).
    var daysUntilRetake: Int {
        guard let lastTest = lastTestDate else { return 0 }
        let daysSince = Calendar.current.dateComponents([.day], from: lastTest, to: Date()).day ?? 0
        return max(0, 7 - daysSince)
    }

    init(category: String, level: CEFRLevel = .B2) {
        self.id = UUID()
        self.category = category
        self.currentLevelRaw = level.rawValue
        self.confidenceScore = 0.5
        self.recentQuizScores = []
        self.recentDragDropAccuracy = []
        self.recentDescribeBands = []
        self.tooEasyCount = 0
        self.wordsMarkedAsKnown = 0
        self.lastUpdated = Date()
        self.lastTestDate = nil
    }
}

/// Tracks individual words the user has explicitly marked as "already known".
/// These words will never appear in learning content again.
@Model
final class KnownWord {
    var id: UUID
    var word: String
    var category: String
    var dateMarked: Date

    init(word: String, category: String) {
        self.id = UUID()
        self.word = word.lowercased()
        self.category = category
        self.dateMarked = Date()
    }
}

/// Result from the adaptive placement test, stored for reference
@Model
final class PlacementTestResult {
    var id: UUID
    var date: Date
    var categoryLevels: [String: String]  // ["food_cooking": "C1"]
    var totalQuestionsAnswered: Int
    var totalCorrect: Int
    var durationSeconds: Double
    /// Prompts of questions used in this test, for excluding on retake.
    var questionPrompts: [String]

    init(categoryLevels: [String: String], totalQuestions: Int, totalCorrect: Int, duration: Double, questionPrompts: [String] = []) {
        self.id = UUID()
        self.date = Date()
        self.categoryLevels = categoryLevels
        self.totalQuestionsAnswered = totalQuestions
        self.totalCorrect = totalCorrect
        self.durationSeconds = duration
        self.questionPrompts = questionPrompts
    }
}
