import Foundation

/// Adaptive placement test engine using CEFR levels.
///
/// Algorithm:
/// - Tests across 6 categories, ~8-15 questions each
/// - Starts at B2 (assumed advanced for target audience)
/// - 3 consecutive correct → level up
/// - 2 consecutive wrong → level down
/// - Converges when 2+ correct in a row after min questions, or max questions reached
///
/// Question types alternate: multiple choice, fill-in-blank, word-to-definition
@Observable
final class PlacementTestEngine {

    // MARK: - State

    enum Phase: Equatable {
        case idle
        case testing
        case finished
    }

    private(set) var phase: Phase = .idle
    private(set) var currentQuestion: PlacementQuestionBank.Question?
    private(set) var currentCategoryName: String = ""
    private(set) var currentCategoryEmoji: String = ""
    private(set) var currentCategoryIndex: Int = 0
    private(set) var totalQuestionsAnswered: Int = 0
    private(set) var totalCorrect: Int = 0
    private(set) var resultLevel: UserLevel = .intermediate
    private(set) var categoryResults: [String: CEFRLevel] = [:]

    // MARK: - Configuration

    /// Categories to test, in order.
    static let categories: [(id: String, name: String, emoji: String)] = [
        ("food_cooking", "Food & Cooking", "🍳"),
        ("social_talk", "Social & Small Talk", "💬"),
        ("home_diy", "Home & DIY", "🏠"),
        ("shopping", "Shopping", "🛒"),
        ("sports", "Sports", "⚽"),
        ("outdoors", "Outdoors & Nature", "🏕"),
    ]

    private let levelUpThreshold = 3
    private let levelDownThreshold = 2
    private let maxQuestionsPerCategory = 15
    private let minQuestionsPerCategory = 5

    // MARK: - Internal state

    private var currentLevel: CEFRLevel = .B2
    private var consecutiveCorrect = 0
    private var consecutiveWrong = 0
    private var questionsInCategory = 0
    private var correctInCategory = 0
    private var availableQuestions: [PlacementQuestionBank.Question] = []
    private var usedQuestionPrompts: Set<String> = []   // Prevent repeats within a session
    private(set) var usedQuestionPromptsList: [String] = []  // Ordered list of prompts used
    private var excludedQuestionPrompts: Set<String> = []    // From previous tests, prefer to skip
    private var startTime: Date?
    private var singleCategoryMode = false
    private var singleCategoryId: String = ""

    // MARK: - Computed

    var progress: Double {
        let totalCategories = Double(Self.categories.count)
        let categoryProgress = Double(questionsInCategory) / Double(maxQuestionsPerCategory)
        return (Double(currentCategoryIndex) + categoryProgress) / totalCategories
    }

    var levelDescription: String { resultLevel.description }
    var levelEmoji: String        { resultLevel.emoji }
    var levelIcon: String         { resultLevel.icon }

    /// Overall CEFR level (most common across categories, or median)
    var overallCEFRLevel: CEFRLevel {
        guard !categoryResults.isEmpty else { return .B2 }
        let sorted = categoryResults.values.sorted()
        return sorted[sorted.count / 2]
    }

    // MARK: - Public API

    /// Start a full placement test across all categories.
    func start() {
        singleCategoryMode = false
        currentCategoryIndex = 0
        categoryResults = [:]
        currentLevel = .B2
        totalQuestionsAnswered = 0
        totalCorrect = 0
        usedQuestionPrompts = []
        usedQuestionPromptsList = []
        startTime = Date()
        phase = .testing
        startNextCategory()
    }

    /// Start a placement test for a single category (per-world entry).
    func startSingleCategory(_ categoryId: String) {
        singleCategoryMode = true
        singleCategoryId = categoryId
        currentCategoryIndex = 0
        categoryResults = [:]
        currentLevel = .B2
        totalQuestionsAnswered = 0
        totalCorrect = 0
        usedQuestionPrompts = []
        usedQuestionPromptsList = []
        startTime = Date()
        phase = .testing

        // Find the category info
        if let cat = Self.categories.first(where: { $0.id == categoryId }) {
            currentCategoryName = cat.name
            currentCategoryEmoji = cat.emoji
        } else {
            currentCategoryName = categoryId
            currentCategoryEmoji = ""
        }

        questionsInCategory = 0
        correctInCategory = 0
        consecutiveCorrect = 0
        consecutiveWrong = 0
        reloadQuestions(for: categoryId)
        generateNextQuestion()
    }

    /// Pre-populate excluded prompts so the engine prefers different questions on retake.
    /// The engine will still fall back to reusing questions if no others are available.
    func setExcludedQuestionPrompts(_ prompts: Set<String>) {
        excludedQuestionPrompts = prompts
    }

    /// Answer the current question. Returns whether the answer was correct.
    @discardableResult
    func answer(selectedAnswer: String) -> Bool {
        guard let question = currentQuestion else { return false }

        let isCorrect = selectedAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() == question.correctAnswer.lowercased()

        questionsInCategory += 1
        totalQuestionsAnswered += 1

        if isCorrect {
            correctInCategory += 1
            totalCorrect += 1
            consecutiveCorrect += 1
            consecutiveWrong = 0

            if consecutiveCorrect >= levelUpThreshold && currentLevel != .C2 {
                currentLevel = currentLevel.nextLevel
                consecutiveCorrect = 0
            }
        } else {
            consecutiveWrong += 1
            consecutiveCorrect = 0

            if consecutiveWrong >= levelDownThreshold && currentLevel != .A1 {
                currentLevel = currentLevel.previousLevel
                consecutiveWrong = 0
            }
        }

        // Check if we should move to next category
        let hasConverged = consecutiveCorrect >= 2 && consecutiveWrong == 0
            && questionsInCategory >= minQuestionsPerCategory
        let reachedMax = questionsInCategory >= maxQuestionsPerCategory

        if hasConverged || reachedMax {
            if singleCategoryMode {
                // Single category — just record result and finish
                categoryResults[singleCategoryId] = currentLevel
                conclude()
            } else {
                let category = Self.categories[currentCategoryIndex]
                categoryResults[category.id] = currentLevel

                currentCategoryIndex += 1
                if currentCategoryIndex < Self.categories.count {
                    startNextCategory()
                } else {
                    conclude()
                }
            }
        } else {
            generateNextQuestion()
        }

        return isCorrect
    }

    /// Legacy support: answer with known/unknown (maps to the old interface)
    func answer(known: Bool) {
        if known {
            // For backward compatibility, treat "I know this" as correct
            answer(selectedAnswer: currentQuestion?.correctAnswer ?? "")
        } else {
            answer(selectedAnswer: "__wrong__")
        }
    }

    // MARK: - Private

    private func startNextCategory() {
        let category = Self.categories[currentCategoryIndex]
        currentCategoryName = category.name
        currentCategoryEmoji = category.emoji
        questionsInCategory = 0
        correctInCategory = 0
        consecutiveCorrect = 0
        consecutiveWrong = 0

        // Load questions for this category at all levels, so we can adaptively pick
        reloadQuestions(for: category.id)
        generateNextQuestion()
    }

    private func reloadQuestions(for category: String) {
        availableQuestions = PlacementQuestionBank.questions(for: category, level: currentLevel)
            .filter { !usedQuestionPrompts.contains($0.prompt) }

        // If not enough at current level, supplement from adjacent levels
        if availableQuestions.count < 3 {
            let adjacent = PlacementQuestionBank.questions(for: category, level: currentLevel.previousLevel)
                + PlacementQuestionBank.questions(for: category, level: currentLevel.nextLevel)
            availableQuestions.append(contentsOf: adjacent
                .filter { !usedQuestionPrompts.contains($0.prompt) }
                .shuffled())
        }
    }

    private func pickAndUse(_ q: PlacementQuestionBank.Question) {
        availableQuestions.removeAll { $0.id == q.id }
        usedQuestionPrompts.insert(q.prompt)
        usedQuestionPromptsList.append(q.prompt)
        currentQuestion = q
    }

    private func generateNextQuestion() {
        // Try to get a question at the current adaptive level, preferring non-excluded
        let unused = { (q: PlacementQuestionBank.Question) in !self.usedQuestionPrompts.contains(q.prompt) }
        let notExcluded = { (q: PlacementQuestionBank.Question) in !self.excludedQuestionPrompts.contains(q.prompt) }

        // Best: right level + unused + not excluded
        if let q = availableQuestions.first(where: { $0.level == currentLevel && unused($0) && notExcluded($0) }) {
            pickAndUse(q); return
        }
        // Good: right level + unused (allow excluded as fallback)
        if let q = availableQuestions.first(where: { $0.level == currentLevel && unused($0) }) {
            pickAndUse(q); return
        }
        // OK: any level + unused + not excluded
        if let q = availableQuestions.first(where: { unused($0) && notExcluded($0) }) {
            pickAndUse(q); return
        }
        // Fallback: any level + unused
        if let q = availableQuestions.first(where: { unused($0) }) {
            pickAndUse(q); return
        } else {
            // Ran out of unused questions — try reloading from a different level
            let categoryId: String
            if singleCategoryMode {
                categoryId = singleCategoryId
            } else {
                categoryId = Self.categories[currentCategoryIndex].id
            }
            reloadQuestions(for: categoryId)

            if let q = availableQuestions.first(where: { unused($0) }) {
                pickAndUse(q)
            } else {
                // Truly out of unique questions — finish this category
                if singleCategoryMode {
                    categoryResults[singleCategoryId] = currentLevel
                    conclude()
                } else {
                    let cat = Self.categories[currentCategoryIndex]
                    categoryResults[cat.id] = currentLevel
                    currentCategoryIndex += 1
                    if currentCategoryIndex < Self.categories.count {
                        startNextCategory()
                    } else {
                        conclude()
                    }
                }
            }
        }
    }

    private func conclude() {
        // Map CEFR to UserLevel for backward compatibility
        resultLevel = UserLevel.from(cefr: overallCEFRLevel)
        phase = .finished
        currentQuestion = nil
    }

    // MARK: - World → Category mapping

    /// Maps a world name to a placement test category ID.
    /// Returns nil if no placement test is available for this world.
    static func categoryId(for worldName: String) -> String? {
        let name = worldName.lowercased()
        if name.contains("food") || name.contains("cooking") { return "food_cooking" }
        if name.contains("social") || name.contains("small talk") { return "social_talk" }
        if name.contains("home") || name.contains("diy") { return "home_diy" }
        if name.contains("sport") { return "sports" }
        if name.contains("outdoor") || name.contains("nature") { return "outdoors" }
        if name.contains("shopping") { return "shopping" }
        return nil  // No placement test for this world (e.g., Word Roots, Entertainment, Slang)
    }
}

// MARK: - User level (backward compatible)

enum UserLevel: String, CaseIterable {
    case beginner, elementary, intermediate, advanced, expert

    init(tier: Int) {
        switch tier {
        case 1:  self = .beginner
        case 2:  self = .elementary
        case 3:  self = .intermediate
        case 4:  self = .advanced
        default: self = .expert
        }
    }

    static func from(cefr: CEFRLevel) -> UserLevel {
        switch cefr {
        case .A1: return .beginner
        case .A2: return .elementary
        case .B1: return .intermediate
        case .B2: return .advanced
        case .C1, .C2: return .expert
        }
    }

    var description: String {
        switch self {
        case .beginner:     return "Beginner"
        case .elementary:   return "Elementary"
        case .intermediate: return "Intermediate"
        case .advanced:     return "Advanced"
        case .expert:       return "Expert"
        }
    }

    var emoji: String {
        switch self {
        case .beginner:     return "🌱"
        case .elementary:   return "📖"
        case .intermediate: return "💬"
        case .advanced:     return "🚀"
        case .expert:       return "🏆"
        }
    }

    var icon: String {
        switch self {
        case .beginner:     return "leaf"
        case .elementary:   return "book"
        case .intermediate: return "bubble.left.and.bubble.right"
        case .advanced:     return "paperplane.fill"
        case .expert:       return "trophy.fill"
        }
    }

    var subtitleText: String {
        switch self {
        case .beginner:
            return "Great starting point! We'll build your foundation with everyday vocabulary."
        case .elementary:
            return "You know the basics. Time to fill the gaps with contextual vocabulary."
        case .intermediate:
            return "Solid foundation! We'll sharpen the everyday words you're missing."
        case .advanced:
            return "Impressive! We'll target the specialised and cultural vocabulary gaps."
        case .expert:
            return "Near-native level! We'll focus on slang, nuance, and cultural depth."
        }
    }

    /// Worlds unlocked at the start based on level
    var unlockedWorldOrders: [Int] {
        switch self {
        case .beginner:     return [1]
        case .elementary:   return [1, 2]
        case .intermediate: return [1, 2, 3]
        case .advanced:     return [1, 2, 3, 4, 6]
        case .expert:       return [1, 2, 3, 4, 5, 6, 7, 8]
        }
    }
}
