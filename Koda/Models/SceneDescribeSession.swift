import Foundation
import SwiftData

@Model
final class SceneDescribeSession {
    var id: UUID
    var sceneId: UUID
    var sceneName: String
    var date: Date

    // Recording
    var audioFileURL: String?
    var durationSeconds: Double

    // Transcription
    var transcript: String?
    var transcriptionConfidence: Double?

    // AI Evaluation
    var isEvaluated: Bool
    var vocabularyCoverageScore: Double?
    var fluencyCoherenceScore: Double?
    var grammaticalRangeScore: Double?
    var pronunciationScore: Double?
    var overallBandScore: Double?

    // Feedback
    var wordsUsedCorrectly: [String]?
    var wordsMissed: [String]?
    var grammarCorrections: [String]?
    var improvementTips: [String]?
    var modelAnswer: String?

    // Metadata
    var targetWords: [String]
    var attemptNumber: Int

    init(sceneId: UUID, sceneName: String, targetWords: [String], attemptNumber: Int = 1) {
        self.id = UUID()
        self.sceneId = sceneId
        self.sceneName = sceneName
        self.date = Date()
        self.durationSeconds = 0
        self.isEvaluated = false
        self.targetWords = targetWords
        self.attemptNumber = attemptNumber
    }
}
