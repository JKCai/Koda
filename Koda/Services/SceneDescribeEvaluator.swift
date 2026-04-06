import Foundation

@Observable
final class SceneDescribeEvaluator {

    var isEvaluating: Bool = false
    var error: String?

    private let apiService: APIService
    private let reviewTracker: AIReviewTracker

    init(apiService: APIService, reviewTracker: AIReviewTracker) {
        self.apiService = apiService
        self.reviewTracker = reviewTracker
    }

    func remainingReviews(isProSubscriber: Bool) -> Int {
        reviewTracker.remainingReviews(isProSubscriber: isProSubscriber)
    }

    func canReview(isProSubscriber: Bool) -> Bool {
        reviewTracker.canReview(isProSubscriber: isProSubscriber)
    }

    func evaluate(
        transcript: String,
        sceneName: String,
        targetWords: [String],
        wordConfidences: [SpeechTranscriptionService.WordConfidence],
        isProSubscriber: Bool
    ) async throws -> EvaluationResult {

        guard canReview(isProSubscriber: isProSubscriber) else {
            throw EvaluationError.dailyLimitReached
        }

        isEvaluating = true
        error = nil
        defer { isEvaluating = false }

        let prompt = buildEvaluationPrompt(
            transcript: transcript,
            sceneName: sceneName,
            targetWords: targetWords,
            wordConfidences: wordConfidences
        )

        let response = try await apiService.chatCompletion(
            systemPrompt: evaluationSystemPrompt,
            userMessage: prompt
        )

        let result = try parseEvaluationResponse(response)
        reviewTracker.recordReview()
        return result
    }

    // MARK: - Private

    private let evaluationSystemPrompt = """
    You are an expert English speaking assessor, modeled after IELTS speaking examiners.
    You evaluate descriptions of visual scenes by non-native English speakers.

    The speaker is an advanced English user (Mandarin native, living in Australia,
    professional fluency) who is learning everyday vocabulary.

    You MUST respond in valid JSON only. No markdown, no preamble, no backticks.

    Scoring criteria (each 0.0 to 9.0, in 0.5 increments):

    1. vocabulary_coverage: How many target words from the scene did they use correctly
       and naturally? Did they use them in proper context?
       - 7.0+: Used 80%+ of target words naturally
       - 5.0-6.5: Used 50-80% of target words
       - Below 5.0: Used fewer than 50%

    2. fluency_coherence: Does the description flow naturally? Are ideas connected
       logically? Are discourse markers used?
       - 7.0+: Speaks at length, natural flow, good connectors
       - 5.0-6.5: Some hesitation, basic connectors, mostly coherent
       - Below 5.0: Fragmented, disjointed

    3. grammatical_range: Variety of sentence structures? Mix of simple and complex?
       Accuracy of tenses, articles, prepositions?
       - 7.0+: Complex structures used accurately
       - 5.0-6.5: Mix of simple/complex with some errors
       - Below 5.0: Mostly simple structures, frequent errors

    4. pronunciation: Based on transcript anomalies (misrecognized words may
       indicate pronunciation issues).
       - 7.0+: Clear, easily understood
       - 5.0-6.5: Generally clear, some mispronunciations
       - Below 5.0: Frequent mispronunciations
    """

    private func buildEvaluationPrompt(
        transcript: String,
        sceneName: String,
        targetWords: [String],
        wordConfidences: [SpeechTranscriptionService.WordConfidence]
    ) -> String {
        let lowConfidenceWords = wordConfidences
            .filter { $0.confidence < 0.5 && $0.confidence > 0 }
            .map { "\($0.word) (confidence: \(String(format: "%.1f", $0.confidence)))" }

        let pronunciationHint = lowConfidenceWords.isEmpty ?
            "No significant pronunciation flags from speech recognition." :
            "Speech recognizer flagged these words with low confidence (possible pronunciation issues): \(lowConfidenceWords.joined(separator: ", "))"

        return """
        Scene: "\(sceneName)"

        Target vocabulary words for this scene (the words the user should try to use):
        \(targetWords.joined(separator: ", "))

        User's spoken description (transcribed):
        "\(transcript)"

        \(pronunciationHint)

        Evaluate this description and respond with this exact JSON structure:
        {
            "vocabulary_coverage": 6.5,
            "fluency_coherence": 7.0,
            "grammatical_range": 6.0,
            "pronunciation": 6.5,
            "overall_band": 6.5,
            "words_used_correctly": ["salmon", "fillet", "prawn"],
            "words_missed": ["scallop", "trout", "halibut"],
            "grammar_corrections": [
                "You said 'there is many fish' — should be 'there are many fish' (subject-verb agreement)"
            ],
            "improvement_tips": [
                "Try using more descriptive adjectives",
                "Connect your ideas with discourse markers",
                "Attempt more complex structures"
            ],
            "model_answer": "This vibrant fish market scene showcases a wide variety of seafood..."
        }

        Important:
        - overall_band is the arithmetic mean of the four scores, rounded to nearest 0.5
        - model_answer should naturally incorporate 80%+ of the target words
        - model_answer should be 3-4 sentences, band 7-8 level
        - grammar_corrections should quote what the user actually said and provide the correction
        - Be encouraging but honest — this is a learning tool, not a formal exam
        """
    }

    private func parseEvaluationResponse(_ jsonString: String) throws -> EvaluationResult {
        let cleaned = jsonString
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let data = cleaned.data(using: .utf8) else {
            throw EvaluationError.invalidResponse
        }

        do {
            return try JSONDecoder().decode(EvaluationResult.self, from: data)
        } catch {
            throw EvaluationError.evaluationFailed(error.localizedDescription)
        }
    }

    // MARK: - Types

    struct EvaluationResult: Codable {
        let vocabularyCoverage: Double
        let fluencyCoherence: Double
        let grammaticalRange: Double
        let pronunciation: Double
        let overallBand: Double
        let wordsUsedCorrectly: [String]
        let wordsMissed: [String]
        let grammarCorrections: [String]
        let improvementTips: [String]
        let modelAnswer: String

        enum CodingKeys: String, CodingKey {
            case vocabularyCoverage = "vocabulary_coverage"
            case fluencyCoherence = "fluency_coherence"
            case grammaticalRange = "grammatical_range"
            case pronunciation
            case overallBand = "overall_band"
            case wordsUsedCorrectly = "words_used_correctly"
            case wordsMissed = "words_missed"
            case grammarCorrections = "grammar_corrections"
            case improvementTips = "improvement_tips"
            case modelAnswer = "model_answer"
        }
    }

    enum EvaluationError: LocalizedError {
        case dailyLimitReached
        case invalidResponse
        case evaluationFailed(String)

        var errorDescription: String? {
            switch self {
            case .dailyLimitReached:
                return "You've used all 3 AI reviews for today."
            case .invalidResponse:
                return "Failed to parse AI evaluation response."
            case .evaluationFailed(let reason):
                return "Evaluation failed: \(reason)"
            }
        }
    }
}
