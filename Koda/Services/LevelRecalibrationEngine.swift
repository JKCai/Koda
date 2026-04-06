import Foundation
import SwiftData

/// Continuous recalibration engine.
/// Processes performance signals and adjusts per-category CEFR levels.
@Observable
final class LevelRecalibrationEngine {

    struct RecalibrationSignal {
        let category: String
        let signalType: SignalType
        let value: Double
        let timestamp: Date

        enum SignalType {
            case quizScore              // 0.0-1.0
            case dragDropAccuracy       // 0.0-1.0 (first-try correct rate)
            case sceneDescribeBand      // 0.0-9.0
            case tooEasyTapped          // 1.0 (binary signal)
            case markAsKnown            // 1.0 per word marked
        }
    }

    /// Process a new performance signal and recalibrate if needed.
    /// Returns the new level if changed, nil otherwise.
    func processSignal(_ signal: RecalibrationSignal, categoryLevel: CategoryLevel) -> CEFRLevel? {
        // Add to rolling window
        switch signal.signalType {
        case .quizScore:
            categoryLevel.recentQuizScores.append(signal.value)
            if categoryLevel.recentQuizScores.count > 10 {
                categoryLevel.recentQuizScores.removeFirst()
            }

        case .dragDropAccuracy:
            categoryLevel.recentDragDropAccuracy.append(signal.value)
            if categoryLevel.recentDragDropAccuracy.count > 10 {
                categoryLevel.recentDragDropAccuracy.removeFirst()
            }

        case .sceneDescribeBand:
            categoryLevel.recentDescribeBands.append(signal.value)
            if categoryLevel.recentDescribeBands.count > 5 {
                categoryLevel.recentDescribeBands.removeFirst()
            }

        case .tooEasyTapped:
            categoryLevel.tooEasyCount += 1

        case .markAsKnown:
            categoryLevel.wordsMarkedAsKnown += 1
        }

        categoryLevel.lastUpdated = Date()
        return evaluateForLevelChange(categoryLevel)
    }

    /// Evaluate all signals and decide if level should change
    private func evaluateForLevelChange(_ categoryLevel: CategoryLevel) -> CEFRLevel? {
        let currentLevel = categoryLevel.currentLevel
        var levelUpScore: Double = 0
        var levelDownScore: Double = 0

        // Signal 1: Quiz scores
        if categoryLevel.recentQuizScores.count >= 3 {
            let recent = Array(categoryLevel.recentQuizScores.suffix(5))
            let avg = recent.reduce(0, +) / Double(recent.count)
            if avg >= 0.90 { levelUpScore += 2.0 }
            else if avg >= 0.80 { levelUpScore += 1.0 }
            else if avg <= 0.50 { levelDownScore += 2.0 }
            else if avg <= 0.60 { levelDownScore += 1.0 }
        }

        // Signal 2: Drag-drop accuracy
        if categoryLevel.recentDragDropAccuracy.count >= 3 {
            let recent = Array(categoryLevel.recentDragDropAccuracy.suffix(5))
            let avg = recent.reduce(0, +) / Double(recent.count)
            if avg >= 0.85 { levelUpScore += 1.5 }
            else if avg <= 0.40 { levelDownScore += 1.5 }
        }

        // Signal 3: Scene describe band scores
        if categoryLevel.recentDescribeBands.count >= 2 {
            let recent = Array(categoryLevel.recentDescribeBands.suffix(3))
            let avg = recent.reduce(0, +) / Double(recent.count)
            if avg >= 7.0 { levelUpScore += 2.0 }
            else if avg <= 4.0 { levelDownScore += 1.5 }
        }

        // Signal 4: "Too Easy" taps (strong signal)
        if categoryLevel.tooEasyCount >= 2 {
            levelUpScore += 3.0
            categoryLevel.tooEasyCount = 0
        }

        // Signal 5: Words marked as known
        if categoryLevel.wordsMarkedAsKnown >= 10 {
            levelUpScore += 1.0
            categoryLevel.wordsMarkedAsKnown = 0
        }

        // Decision thresholds
        let levelUpThreshold: Double = 4.0
        let levelDownThreshold: Double = 3.0

        if levelUpScore >= levelUpThreshold && currentLevel != .C2 {
            let newLevel = currentLevel.nextLevel
            categoryLevel.currentLevel = newLevel
            categoryLevel.confidenceScore = min(1.0, categoryLevel.confidenceScore + 0.1)
            categoryLevel.recentQuizScores = []
            categoryLevel.recentDragDropAccuracy = []
            categoryLevel.recentDescribeBands = []
            return newLevel
        }

        if levelDownScore >= levelDownThreshold && currentLevel != .A1 {
            let newLevel = currentLevel.previousLevel
            categoryLevel.currentLevel = newLevel
            categoryLevel.confidenceScore = max(0.0, categoryLevel.confidenceScore - 0.1)
            categoryLevel.recentQuizScores = []
            categoryLevel.recentDragDropAccuracy = []
            categoryLevel.recentDescribeBands = []
            return newLevel
        }

        return nil
    }

    // MARK: - Helper to get or create CategoryLevel

    static func getOrCreateLevel(
        for category: String,
        defaultLevel: CEFRLevel = .B2,
        context: ModelContext
    ) -> CategoryLevel {
        let descriptor = FetchDescriptor<CategoryLevel>(
            predicate: #Predicate { $0.category == category }
        )
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let newLevel = CategoryLevel(category: category, level: defaultLevel)
        context.insert(newLevel)
        try? context.save()
        return newLevel
    }
}
