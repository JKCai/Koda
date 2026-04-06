# Koda — Vocabulary Level Calibration System: Implementation Instructions for Claude Code

## Problem Statement

The current placement test is producing words that are too easy for advanced users. The root causes are:
1. The placement test uses "tap words you know" which tests passive recognition, not active knowledge
2. There is no per-scene difficulty calibration — scenes generate at one global level
3. The AI word generation prompt doesn't explicitly exclude basic words
4. There is no mechanism for the level to adjust after initial placement

This document implements a three-layer calibration system to fix all four issues.

---

## Architecture Overview

```
LAYER 1: Adaptive Placement Test (onboarding, ~5 min)
    → Determines initial CEFR level PER CATEGORY
    → Uses multiple-choice + fill-in-blank, not "tap to select"
    → Adaptive: difficulty adjusts based on answers

LAYER 2: Per-Scene Pre-Filter (before each learning session)
    → Quick 5-word check: "do you already know these?"
    → Dynamically swaps out known words for harder ones
    → Explicit exclusion list in AI generation prompt

LAYER 3: Continuous Recalibration (ongoing, automatic)
    → Quiz scores, drag-drop accuracy, scene describe bands
    → Rolling performance average adjusts level per category
    → "Too Easy" escape valve button always available
    → "Mark as Known" lets users skip individual words
```

---

## 1. New Data Models

### 1.1 VocabularyLevel.swift — Per-category proficiency tracking

```swift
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
    
    /// Word frequency rank ranges for each level
    /// Based on research: top 2K = A1-A2, 2K-5K = B1-B2, 5K-10K = C1, 10K+ = C2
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
    
    /// Return the next level up, capped at C2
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
    
    /// Return the previous level, capped at A1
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
}

/// Tracks the user's CEFR level for each scene category independently.
/// A user can be C1 in Food & Cooking but B2 in Sports.
@Model
final class CategoryLevel {
    var id: UUID
    var category: String            // "food_cooking", "sports", "home_diy", etc.
    var currentLevel: CEFRLevel
    var confidenceScore: Double     // 0.0-1.0, how confident we are in this level
    
    // Performance tracking for auto-recalibration
    var recentQuizScores: [Double]          // Last 10 quiz scores (0.0-1.0)
    var recentDragDropAccuracy: [Double]    // Last 10 drag-drop first-try rates
    var recentDescribeBands: [Double]       // Last 5 scene describe band scores
    var tooEasyCount: Int                   // Times user tapped "Too Easy"
    var wordsMarkedAsKnown: Int             // Words user skipped as already known
    
    var lastUpdated: Date
    
    init(category: String, level: CEFRLevel = .B2) {
        self.id = UUID()
        self.category = category
        self.currentLevel = level
        self.confidenceScore = 0.5  // Start at medium confidence
        self.recentQuizScores = []
        self.recentDragDropAccuracy = []
        self.recentDescribeBands = []
        self.tooEasyCount = 0
        self.wordsMarkedAsKnown = 0
        self.lastUpdated = Date()
    }
}

/// Tracks individual words the user has explicitly marked as "already known"
/// These words will NEVER appear in learning content again.
@Model
final class KnownWord {
    var id: UUID
    var word: String                // Lowercase English word
    var category: String            // Which scene category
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
    var categoryLevels: [String: String]    // ["food_cooking": "C1", "sports": "B2"]
    var totalQuestionsAnswered: Int
    var totalCorrect: Int
    var durationSeconds: Double
    
    init(categoryLevels: [String: String], totalQuestions: Int, totalCorrect: Int, duration: Double) {
        self.id = UUID()
        self.date = Date()
        self.categoryLevels = categoryLevels
        self.totalQuestionsAnswered = totalQuestions
        self.totalCorrect = totalCorrect
        self.durationSeconds = duration
    }
}
```

### 1.2 CEFR Word Reference Data

Bundle a static CEFR-tagged word list into the app. Source: [Words-CEFR-Dataset](https://github.com/Maximax67/Words-CEFR-Dataset) (MIT license).

```swift
/// Static reference data bundled with the app.
/// Load from a JSON file in the app bundle.
struct CEFRWordEntry: Codable {
    let word: String
    let level: String       // "A1", "A2", "B1", "B2", "C1", "C2"
    let pos: String?        // Part of speech: "noun", "verb", "adj", etc.
    let frequency: Int?     // Frequency rank (1 = most common)
}

/// Service to look up CEFR levels for any word
class CEFRLookupService {
    
    private var wordMap: [String: CEFRWordEntry] = [:]
    
    init() {
        loadWordList()
    }
    
    private func loadWordList() {
        // Load from bundled JSON file: "cefr_words.json"
        guard let url = Bundle.main.url(forResource: "cefr_words", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let words = try? JSONDecoder().decode([CEFRWordEntry].self, from: data) else {
            return
        }
        for entry in words {
            wordMap[entry.word.lowercased()] = entry
        }
    }
    
    /// Look up the CEFR level of a word. Returns nil if not in database.
    func level(for word: String) -> CEFRLevel? {
        guard let entry = wordMap[word.lowercased()],
              let level = CEFRLevel(rawValue: entry.level) else { return nil }
        return level
    }
    
    /// Check if a word is at or below a given level (i.e., too easy)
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
                return true // Unknown words are assumed to be at-level or above
            }
            return wordLevel >= userLevel
        }
    }
}
```

**Setup task**: Download the CEFR dataset from GitHub, convert to a flat JSON array of `{word, level, pos, frequency}`, and add it to the Xcode project as `cefr_words.json` in the Resources folder. This file will be ~2-4MB.

---

## 2. Layer 1: Redesigned Adaptive Placement Test

### 2.1 PlacementTestEngine.swift

```swift
import Foundation

@Observable
final class PlacementTestEngine {
    
    // MARK: - State
    
    enum TestPhase {
        case notStarted
        case inProgress(question: PlacementQuestion, questionNumber: Int, total: Int)
        case completed(results: [String: CEFRLevel])
    }
    
    var phase: TestPhase = .notStarted
    var currentCategory: String = ""
    var progress: Double = 0    // 0.0 to 1.0
    
    // MARK: - Configuration
    
    /// Categories to test, in order. Each gets ~15-20 questions.
    static let categories: [(id: String, name: String, emoji: String)] = [
        ("food_cooking", "Food & Cooking", "🍳"),
        ("social_talk", "Social & Small Talk", "💬"),
        ("home_diy", "Home & DIY", "🏠"),
        ("shopping", "Shopping", "🛒"),
        ("sports", "Sports", "⚽"),
        ("outdoors", "Outdoors & Nature", "🏕"),
    ]
    
    /// How many consecutive correct answers to level up
    private let levelUpThreshold = 3
    /// How many consecutive wrong answers to level down
    private let levelDownThreshold = 2
    
    // MARK: - Internal state
    
    private var results: [String: CEFRLevel] = [:]
    private var currentCategoryIndex = 0
    private var currentLevel: CEFRLevel = .B2     // Start at B2 (assumed advanced)
    private var consecutiveCorrect = 0
    private var consecutiveWrong = 0
    private var questionsInCategory = 0
    private var correctInCategory = 0
    private let maxQuestionsPerCategory = 15
    private let minQuestionsPerCategory = 8
    private var cefrLookup: CEFRLookupService
    
    init(cefrLookup: CEFRLookupService) {
        self.cefrLookup = cefrLookup
    }
    
    // MARK: - Public API
    
    func startTest() {
        currentCategoryIndex = 0
        results = [:]
        currentLevel = .B2  // Assume upper-intermediate starting point
        startNextCategory()
    }
    
    func answerQuestion(selectedOption: String, isCorrect: Bool) {
        questionsInCategory += 1
        
        if isCorrect {
            correctInCategory += 1
            consecutiveCorrect += 1
            consecutiveWrong = 0
            
            // Level up after N consecutive correct
            if consecutiveCorrect >= levelUpThreshold && currentLevel != .C2 {
                currentLevel = currentLevel.nextLevel
                consecutiveCorrect = 0
            }
        } else {
            consecutiveWrong += 1
            consecutiveCorrect = 0
            
            // Level down after N consecutive wrong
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
            // Record result for this category
            let category = Self.categories[currentCategoryIndex]
            results[category.id] = currentLevel
            
            // Move to next category
            currentCategoryIndex += 1
            if currentCategoryIndex < Self.categories.count {
                startNextCategory()
            } else {
                // Test complete!
                phase = .completed(results: results)
            }
        } else {
            // Generate next question at current level
            generateNextQuestion()
        }
        
        // Update progress
        let totalCategories = Double(Self.categories.count)
        let categoryProgress = Double(questionsInCategory) / Double(maxQuestionsPerCategory)
        progress = (Double(currentCategoryIndex) + categoryProgress) / totalCategories
    }
    
    // MARK: - Private
    
    private func startNextCategory() {
        let category = Self.categories[currentCategoryIndex]
        currentCategory = category.name
        questionsInCategory = 0
        correctInCategory = 0
        consecutiveCorrect = 0
        consecutiveWrong = 0
        // Don't reset currentLevel — carry it from previous category as starting point
        generateNextQuestion()
    }
    
    private func generateNextQuestion() {
        let category = Self.categories[currentCategoryIndex]
        let questionNumber = questionsInCategory + 1
        let total = maxQuestionsPerCategory
        
        // Generate a question at the current adaptive level
        // This calls the AI or pulls from a pre-generated question bank
        let question = generateQuestionAtLevel(
            category: category.id,
            level: currentLevel
        )
        
        phase = .inProgress(
            question: question,
            questionNumber: questionNumber,
            total: total
        )
    }
    
    /// Generate a placement test question at a specific CEFR level.
    /// Uses a MIX of question types to test both recognition and production.
    private func generateQuestionAtLevel(category: String, level: CEFRLevel) -> PlacementQuestion {
        // Alternate between question types:
        let questionType: PlacementQuestionType
        switch questionsInCategory % 3 {
        case 0: questionType = .multipleChoice      // "What does 'julienne' mean?"
        case 1: questionType = .fillInBlank         // "To briefly boil then ice: ____"
        default: questionType = .imageToWord        // [Image of whisk] → "What is this?"
        }
        
        // This should either:
        // (a) Pull from a pre-generated question bank bundled with the app
        // (b) Use AI to generate questions on-the-fly (costs 1 API call)
        // 
        // RECOMMENDED: Pre-generate a question bank of ~200 questions per category
        // at each CEFR level and bundle as JSON. This avoids API calls during onboarding.
        
        return PlacementQuestion(
            type: questionType,
            level: level,
            category: category,
            // ... question content
            prompt: "",
            options: [],
            correctAnswer: "",
            explanation: ""
        )
    }
}

// MARK: - Question Types

enum PlacementQuestionType: String, Codable {
    case multipleChoice     // Definition → pick the word (4 options)
    case fillInBlank        // Sentence with blank → type the word
    case imageToWord        // Image → pick or type the word
    case wordToDefinition   // Word → pick the correct definition (4 options)
    case contextUsage       // Sentence → is this word used correctly? (yes/no)
}

struct PlacementQuestion {
    let type: PlacementQuestionType
    let level: CEFRLevel
    let category: String
    let prompt: String              // The question text or image reference
    let options: [String]           // For multiple choice (empty for fill-in-blank)
    let correctAnswer: String
    let explanation: String         // Shown after answering
}
```

### 2.2 Pre-Generated Question Bank

Instead of calling the AI during the placement test (which burns API calls), pre-generate a question bank. Create a JSON file `placement_questions.json` with this structure:

```json
{
  "food_cooking": {
    "B1": [
      {
        "type": "multipleChoice",
        "prompt": "What does 'sauté' mean?",
        "options": ["To boil in water", "To fry quickly in a little oil", "To bake in an oven", "To steam with a lid on"],
        "correctAnswer": "To fry quickly in a little oil",
        "explanation": "'Sauté' comes from French, meaning to jump. Food is tossed quickly in hot oil."
      },
      {
        "type": "fillInBlank",
        "prompt": "To cut food into very thin, long strips is called to ____.",
        "options": [],
        "correctAnswer": "julienne",
        "explanation": "Julienne is a French cutting technique for vegetables."
      }
    ],
    "B2": [ ... ],
    "C1": [ ... ],
    "C2": [ ... ]
  },
  "social_talk": { ... },
  "sports": { ... }
}
```

**Generation instructions**: Use Claude or GPT to pre-generate 20 questions per level per category. That's 20 × 4 levels (B1-C2) × 6 categories = 480 questions. This is a one-time task. Store as a bundled JSON asset (~200KB). No API calls needed during the test.

### 2.3 Placement Test UI

```swift
struct PlacementTestView: View {
    @State private var engine: PlacementTestEngine
    
    var body: some View {
        VStack(spacing: 24) {
            // Progress bar across all categories
            ProgressView(value: engine.progress)
                .tint(.blue)
            
            // Current category indicator
            Text("Testing: \(engine.currentCategory)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            switch engine.phase {
            case .notStarted:
                startView
            case .inProgress(let question, let num, let total):
                questionView(question, number: num, total: total)
            case .completed(let results):
                resultsView(results)
            }
        }
        .padding()
    }
    
    // questionView renders differently based on question.type:
    // .multipleChoice → 4 tappable option cards
    // .fillInBlank → text field with submit button
    // .imageToWord → image + 4 options or text field
    // .wordToDefinition → word displayed + 4 definition options
    // .contextUsage → sentence + correct/incorrect toggle
    
    // resultsView shows per-category levels:
    // "🍳 Food & Cooking: C1 (Advanced)"
    // "💬 Social & Small Talk: B2 (Upper Intermediate)"
    // etc.
}
```

---

## 3. Layer 2: Per-Scene Pre-Filter + AI Prompt Fix

### 3.1 ScenePreFilter.swift

This runs BEFORE each learning session. It shows 5 sample words and asks the user to mark which they already know. Based on results, it adjusts the word list.

```swift
import Foundation

@Observable
final class ScenePreFilter {
    
    struct FilterResult {
        let knownWords: [String]        // Words user already knows
        let unknownWords: [String]      // Words user doesn't know
        let adjustedLevel: CEFRLevel    // May bump up if user knows most words
        let shouldRegenerate: Bool      // True if most words are too easy
    }
    
    /// Run a quick 5-word pre-filter before a scene.
    /// Shows 5 sample words from the scene and asks user to mark known ones.
    func preFilter(
        sampleWords: [String],
        userLevel: CEFRLevel,
        cefrLookup: CEFRLookupService
    ) -> FilterResult {
        // This is called AFTER the user marks words in the UI.
        // sampleWords = the 5 words that were shown
        // The UI collects which ones the user tapped as "known"
        
        // Logic is handled in evaluatePreFilter below
        fatalError("Use evaluatePreFilter instead — this is just a placeholder")
    }
    
    /// Evaluate the pre-filter results
    func evaluatePreFilter(
        sampleWords: [String],
        userMarkedKnown: [String],
        currentLevel: CEFRLevel
    ) -> FilterResult {
        let knownCount = userMarkedKnown.count
        let totalCount = sampleWords.count // Should be 5
        let knownRatio = Double(knownCount) / Double(totalCount)
        
        let unknownWords = sampleWords.filter { !userMarkedKnown.contains($0) }
        
        if knownRatio >= 0.8 {
            // User knows 4-5 out of 5 → content is too easy
            // Bump level up and request regeneration with harder words
            return FilterResult(
                knownWords: userMarkedKnown,
                unknownWords: unknownWords,
                adjustedLevel: currentLevel.nextLevel,
                shouldRegenerate: true
            )
        } else if knownRatio >= 0.6 {
            // User knows 3 out of 5 → slightly too easy
            // Don't change level, but swap out the known words for harder ones
            return FilterResult(
                knownWords: userMarkedKnown,
                unknownWords: unknownWords,
                adjustedLevel: currentLevel,
                shouldRegenerate: false // Just swap individual words
            )
        } else if knownRatio <= 0.2 {
            // User knows 0-1 out of 5 → might be too hard
            // Consider dropping level (but don't go below B1 for advanced users)
            let adjustedLevel = currentLevel > .B1 ? currentLevel.previousLevel : currentLevel
            return FilterResult(
                knownWords: userMarkedKnown,
                unknownWords: unknownWords,
                adjustedLevel: adjustedLevel,
                shouldRegenerate: knownRatio == 0 // Only regenerate if 0/5
            )
        } else {
            // 2 out of 5 → good calibration, proceed normally
            return FilterResult(
                knownWords: userMarkedKnown,
                unknownWords: unknownWords,
                adjustedLevel: currentLevel,
                shouldRegenerate: false
            )
        }
    }
}
```

### 3.2 Pre-Filter UI

```swift
struct ScenePreFilterView: View {
    let sceneName: String
    let sampleWords: [String]       // 5 sample words from the scene
    let onComplete: (ScenePreFilter.FilterResult) -> Void
    
    @State private var markedKnown: Set<String> = []
    private let preFilter = ScenePreFilter()
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Quick Check")
                .font(.title2.bold())
            
            Text("Before we start \"\(sceneName)\", tap any words you already know well:")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            
            // 5 word cards in a flow layout
            FlowLayout(spacing: 12) {
                ForEach(sampleWords, id: \.self) { word in
                    WordCheckButton(
                        word: word,
                        isMarked: markedKnown.contains(word),
                        onTap: {
                            if markedKnown.contains(word) {
                                markedKnown.remove(word)
                            } else {
                                markedKnown.insert(word)
                            }
                        }
                    )
                }
            }
            
            Text("Tap = I know this word. Leave untapped = new to me.")
                .font(.caption)
                .foregroundStyle(.tertiary)
            
            Button("Continue") {
                let result = preFilter.evaluatePreFilter(
                    sampleWords: sampleWords,
                    userMarkedKnown: Array(markedKnown),
                    currentLevel: .B2 // Pass actual category level
                )
                onComplete(result)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}

struct WordCheckButton: View {
    let word: String
    let isMarked: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            Text(word)
                .font(.body)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(isMarked ? Color.green.opacity(0.2) : Color(.systemGray6))
                .foregroundStyle(isMarked ? .green : .primary)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(isMarked ? Color.green : Color.clear, lineWidth: 1.5)
                )
        }
    }
}
```

### 3.3 Fixed AI Word Generation Prompt

**This is the most critical fix.** The word generation prompt must include:
1. The user's CEFR level for this category
2. An explicit exclusion list of basic words
3. An explicit exclusion list of words the user has marked as known

```swift
/// Build the word generation prompt with proper level calibration.
/// This replaces the existing content generation prompt.
func buildWordGenerationPrompt(
    sceneName: String,
    sceneDescription: String,
    categoryLevel: CEFRLevel,
    knownWords: [String],           // Words user has marked as "already known"
    preFilterKnownWords: [String],  // Words from pre-filter marked as known
    wordCount: Int = 20
) -> String {
    
    // Build the exclusion list from multiple sources
    let allExclusions = Set(knownWords + preFilterKnownWords)
    let exclusionList = allExclusions.sorted().joined(separator: ", ")
    
    // Build basic word exclusion based on CEFR level
    let basicWordNote: String
    switch categoryLevel {
    case .C1, .C2:
        basicWordNote = """
        The user is at \(categoryLevel.rawValue) level (\(categoryLevel.displayName)).
        
        CRITICAL RULES:
        - Do NOT include ANY words from the A1-B1 frequency range (top 3,500 most common English words)
        - Do NOT include words like: fish, cook, buy, sell, eat, make, food, water, ice, hot, cold, 
          big, small, good, bad, nice, clean, put, take, give, get, see, look, come, go, have, use, 
          need, want, like, try, cut, mix, add, pour, open, close, wash, dry, taste, smell
        - Focus EXCLUSIVELY on C1-C2 vocabulary: technical terms, domain-specific jargon, 
          advanced descriptors, and words that even fluent non-native speakers often don't know
        - Every word should make the user think "oh, I didn't know that word" — if a fluent 
          professional might already know it, it's TOO EASY
        """
    case .B2:
        basicWordNote = """
        The user is at B2 level (Upper Intermediate).
        
        RULES:
        - Do NOT include any A1-A2 words (top 2,000 most common words)
        - Mix B2 and C1 words: ~70% B2 (frequency rank 3,500-5,000) and ~30% C1 (rank 5,000-10,000)
        - Avoid very basic nouns and verbs. Focus on specific, descriptive, nuanced vocabulary.
        """
    default:
        basicWordNote = """
        The user is at \(categoryLevel.rawValue) level.
        Generate words appropriate for this level.
        """
    }
    
    return """
    You are a vocabulary teacher generating words for the Koda vocabulary app.
    
    Scene: "\(sceneName)"
    Description: \(sceneDescription)
    Number of words needed: \(wordCount)
    
    \(basicWordNote)
    
    \(exclusionList.isEmpty ? "" : "EXCLUDE these words the user already knows: \(exclusionList)")
    
    QUALITY GUIDELINES:
    - Each word must be genuinely useful in real-life conversation about this topic
    - Include a mix of: nouns (40%), verbs (25%), adjectives (20%), phrases (15%)
    - Prefer Australian English where applicable (e.g., "capsicum" over "bell pepper")
    - Include collocations and multi-word expressions, not just single words
    - Every word should teach something the user CANNOT guess from context
    
    For each word, provide:
    - english: the word/phrase
    - mandarin: Chinese translation
    - pinyin: pronunciation in pinyin
    - phonetic: IPA pronunciation
    - partOfSpeech: noun/verb/adj/phrase
    - definition: clear English definition
    - definitionZh: Mandarin definition
    - exampleDaily: natural sentence in everyday Australian context
    - exampleWork: sentence in PM/tech workplace context
    - contextNote: when/where you'd use this word
    - cefrLevel: the CEFR level of this word (B2/C1/C2)
    - frequencyRank: approximate frequency rank (higher = rarer)
    - root: Latin/Greek root if applicable (null if none)
    - rootMeaning: meaning of the root
    - wordFamily: 2-3 related words sharing the root
    
    Return as a JSON array. No markdown, no backticks, no preamble.
    """
}
```

---

## 4. Layer 3: Continuous Recalibration

### 4.1 LevelRecalibrationEngine.swift

```swift
import Foundation

@Observable
final class LevelRecalibrationEngine {
    
    private let modelContext: Any // Your SwiftData ModelContext
    
    struct RecalibrationSignal {
        let category: String
        let signalType: SignalType
        let value: Double           // The metric value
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
    /// Call this after every quiz, drag-drop, scene describe, or "too easy" tap.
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
        
        // Evaluate whether to change level
        return evaluateForLevelChange(categoryLevel)
    }
    
    /// Evaluate all signals and decide if level should change
    private func evaluateForLevelChange(_ categoryLevel: CategoryLevel) -> CEFRLevel? {
        let currentLevel = categoryLevel.currentLevel
        var levelUpScore: Double = 0
        var levelDownScore: Double = 0
        
        // Signal 1: Quiz scores
        if categoryLevel.recentQuizScores.count >= 3 {
            let avg = categoryLevel.recentQuizScores.suffix(5).reduce(0, +) 
                / Double(min(categoryLevel.recentQuizScores.count, 5))
            if avg >= 0.90 { levelUpScore += 2.0 }      // Consistently acing quizzes
            else if avg >= 0.80 { levelUpScore += 1.0 }  // Doing well
            else if avg <= 0.50 { levelDownScore += 2.0 } // Struggling
            else if avg <= 0.60 { levelDownScore += 1.0 }
        }
        
        // Signal 2: Drag-drop accuracy
        if categoryLevel.recentDragDropAccuracy.count >= 3 {
            let avg = categoryLevel.recentDragDropAccuracy.suffix(5).reduce(0, +)
                / Double(min(categoryLevel.recentDragDropAccuracy.count, 5))
            if avg >= 0.85 { levelUpScore += 1.5 }       // Getting most right first try
            else if avg <= 0.40 { levelDownScore += 1.5 }
        }
        
        // Signal 3: Scene describe band scores
        if categoryLevel.recentDescribeBands.count >= 2 {
            let avg = categoryLevel.recentDescribeBands.suffix(3).reduce(0, +)
                / Double(min(categoryLevel.recentDescribeBands.count, 3))
            if avg >= 7.0 { levelUpScore += 2.0 }        // Band 7+ = confident speaker
            else if avg <= 4.0 { levelDownScore += 1.5 }
        }
        
        // Signal 4: "Too Easy" taps (strong signal)
        if categoryLevel.tooEasyCount >= 2 {
            levelUpScore += 3.0  // User explicitly says it's too easy — listen to them!
            categoryLevel.tooEasyCount = 0 // Reset after acting on it
        }
        
        // Signal 5: Words marked as known (moderate signal)
        if categoryLevel.wordsMarkedAsKnown >= 10 {
            levelUpScore += 1.0
            categoryLevel.wordsMarkedAsKnown = 0 // Reset after acting
        }
        
        // Decision thresholds
        let levelUpThreshold: Double = 4.0
        let levelDownThreshold: Double = 3.0
        
        if levelUpScore >= levelUpThreshold && currentLevel != .C2 {
            let newLevel = currentLevel.nextLevel
            categoryLevel.currentLevel = newLevel
            categoryLevel.confidenceScore = min(1.0, categoryLevel.confidenceScore + 0.1)
            // Reset rolling windows after level change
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
        
        return nil // No change
    }
}
```

### 4.2 "Too Easy" Button + "Mark as Known" — UI Integration

Add these to the existing learning flow views:

```swift
// Add to ExploreSceneView.swift (Step 1) — persistent floating button
struct TooEasyButton: View {
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up.circle.fill")
                Text("Too Easy")
            }
            .font(.subheadline.bold())
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.orange.opacity(0.15))
            .foregroundStyle(.orange)
            .clipShape(Capsule())
        }
    }
}

// Add to WordDetailPopup.swift — per-word "I already know this"
struct MarkAsKnownButton: View {
    let word: String
    let onMark: (String) -> Void
    
    var body: some View {
        Button {
            onMark(word)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle")
                Text("I know this")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}
```

**When "Too Easy" is tapped:**
1. Record signal via `LevelRecalibrationEngine.processSignal()`
2. Show brief confirmation: "Got it! We'll make it harder."
3. If this is the 2nd tap in this session → immediately regenerate remaining words at next level
4. Future sessions in this category will start at the higher level

**When "Mark as Known" is tapped on a specific word:**
1. Add word to `KnownWord` database (never shown again)
2. Replace that word in the current session with a harder one (if possible)
3. Record signal via `LevelRecalibrationEngine.processSignal()`

---

## 5. Integration Points with Existing App

### 5.1 Modify the session start flow

```
BEFORE (current):
  User taps scene → load words → start learning

AFTER (new):
  User taps scene 
  → ScenePreFilterView (5-word quick check, ~5 seconds)
  → If shouldRegenerate: call AI with adjusted level + exclusions
  → If not: proceed with current words, but swap out marked-known words
  → Start learning with calibrated content
```

### 5.2 After every quiz (QuizView completion)

```swift
// At the end of QuizView, after calculating score:
let signal = LevelRecalibrationEngine.RecalibrationSignal(
    category: scene.category,
    signalType: .quizScore,
    value: quizScore, // 0.0-1.0
    timestamp: Date()
)
if let newLevel = recalibrationEngine.processSignal(signal, categoryLevel: categoryLevel) {
    // Show a brief toast: "Level up! Food & Cooking → C1"
}
```

### 5.3 After every drag-drop (DragDropTestView completion)

```swift
let firstTryRate = Double(correctOnFirstTry) / Double(totalWords)
let signal = LevelRecalibrationEngine.RecalibrationSignal(
    category: scene.category,
    signalType: .dragDropAccuracy,
    value: firstTryRate,
    timestamp: Date()
)
recalibrationEngine.processSignal(signal, categoryLevel: categoryLevel)
```

### 5.4 After every scene describe evaluation

```swift
let signal = LevelRecalibrationEngine.RecalibrationSignal(
    category: scene.category,
    signalType: .sceneDescribeBand,
    value: evaluationResult.overallBand,
    timestamp: Date()
)
recalibrationEngine.processSignal(signal, categoryLevel: categoryLevel)
```

### 5.5 Show current levels on Profile screen

```swift
// In ProfileView.swift, add a "My Levels" section:
Section("My Vocabulary Levels") {
    ForEach(categoryLevels) { cl in
        HStack {
            Text(cl.category.displayName)
            Spacer()
            Text(cl.currentLevel.rawValue)
                .font(.headline)
                .foregroundStyle(colorForLevel(cl.currentLevel))
            Text(cl.currentLevel.displayName)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
```

---

## 6. Supabase Schema Updates

```sql
-- Per-category vocabulary levels
CREATE TABLE category_levels (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id),
    category TEXT NOT NULL,
    current_level TEXT NOT NULL DEFAULT 'B2',
    confidence_score FLOAT DEFAULT 0.5,
    recent_quiz_scores FLOAT[] DEFAULT '{}',
    recent_dragdrop_accuracy FLOAT[] DEFAULT '{}',
    recent_describe_bands FLOAT[] DEFAULT '{}',
    too_easy_count INT DEFAULT 0,
    words_marked_known INT DEFAULT 0,
    last_updated TIMESTAMP DEFAULT NOW(),
    UNIQUE(user_id, category)
);

-- Words the user has marked as already known (exclusion list)
CREATE TABLE known_words (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id),
    word TEXT NOT NULL,
    category TEXT NOT NULL,
    date_marked TIMESTAMP DEFAULT NOW(),
    UNIQUE(user_id, word, category)
);

-- Placement test results (historical)
CREATE TABLE placement_test_results (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id),
    category_levels JSONB NOT NULL,
    total_questions INT,
    total_correct INT,
    duration_seconds FLOAT,
    created_at TIMESTAMP DEFAULT NOW()
);
```

---

## 7. Bundled Assets to Create

| File | Description | Size estimate |
|------|-------------|---------------|
| `cefr_words.json` | CEFR-tagged word database (from GitHub dataset) | ~3MB |
| `placement_questions.json` | Pre-generated placement test questions | ~200KB |
| `basic_exclusion_lists.json` | Per-category lists of common words to always exclude at C1+ | ~50KB |

### basic_exclusion_lists.json structure

```json
{
  "food_cooking": {
    "always_exclude_at_C1": [
      "fish", "meat", "cook", "eat", "food", "drink", "water", "rice", "bread",
      "chicken", "egg", "milk", "sugar", "salt", "oil", "butter", "cheese",
      "fruit", "vegetable", "apple", "banana", "potato", "tomato", "onion",
      "plate", "bowl", "cup", "glass", "spoon", "fork", "knife", "pan", "pot",
      "boil", "fry", "bake", "grill", "cut", "mix", "stir", "pour", "taste",
      "hot", "cold", "fresh", "delicious", "hungry", "thirsty", "kitchen",
      "restaurant", "menu", "order", "breakfast", "lunch", "dinner"
    ]
  },
  "sports": {
    "always_exclude_at_C1": [
      "ball", "game", "play", "team", "win", "lose", "score", "run", "kick",
      "goal", "player", "match", "sport", "field", "court", "swim", "race",
      "fast", "strong", "champion", "coach", "train", "exercise", "gym"
    ]
  },
  "home_diy": {
    "always_exclude_at_C1": [
      "house", "room", "door", "window", "wall", "floor", "roof", "garden",
      "bed", "chair", "table", "lamp", "clean", "wash", "fix", "build",
      "paint", "move", "open", "close", "lock", "key", "light", "dark"
    ]
  }
}
```

---

## 8. Testing Checklist

### Placement Test
- [ ] Test adapts difficulty: 3 correct in a row → questions get harder
- [ ] Test adapts difficulty: 2 wrong in a row → questions get easier
- [ ] Each category gets 8-15 questions before moving on
- [ ] Results show separate level per category
- [ ] Results are saved to SwiftData and synced to Supabase
- [ ] Can retake placement test from Settings

### Pre-Scene Filter
- [ ] 5 sample words shown before each scene
- [ ] Marking 4-5 as known triggers level up + regeneration
- [ ] Marking 0-1 as known triggers level down check
- [ ] Regenerated words are genuinely harder
- [ ] Known words are excluded from regenerated list

### AI Prompt Quality
- [ ] At C1 level: NO basic A1-B1 words appear in generated content
- [ ] At C1 level: words like "julienne", "deglaze", "aquaculture" appear
- [ ] Exclusion list works: words marked as known never reappear
- [ ] Australian English variants used where applicable

### Continuous Recalibration
- [ ] Quiz score ≥90% for 5 consecutive quizzes → level bumps up
- [ ] Scene describe band ≥7.0 for 3 sessions → level bumps up
- [ ] "Too Easy" tapped twice → immediate level bump
- [ ] "Mark as Known" on 10+ words → level bump signal recorded
- [ ] Level changes persist across sessions
- [ ] Level changes sync to Supabase

### "Too Easy" / "Mark as Known" UX
- [ ] "Too Easy" button visible during Explore, Drag-Drop, and Quiz
- [ ] "Mark as Known" available on every word detail popup
- [ ] Confirmation shown after tapping either
- [ ] Marked-known words never appear again in any scene

---

## 9. Migration Notes

If users have already taken the old placement test:
1. On first launch after this update, show a brief message: "We've improved how Koda calibrates difficulty. Would you like to retake the placement test for better results?"
2. Offer: [Retake Test] or [Keep Current Level]
3. If they keep current level, map their single global level to all categories
4. The continuous recalibration system will naturally adjust from there

If users have existing scene progress:
- Don't regenerate already-completed scenes
- New calibration only applies to future scenes
- Notebook entries are unaffected
