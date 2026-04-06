# Koda — Scene Describe Feature: Implementation Instructions for Claude Code

## Overview

This document provides step-by-step instructions for implementing the **Scene Describe** feature in the Koda iOS app. This is a new feature to be added to the existing codebase. **Do not modify existing features** — this is additive only.

### What this feature does
After learning vocabulary from a visual scene, users can **record themselves describing the scene image in English** (up to 60 seconds), trying to use as many vocabulary words as possible. The app then:
1. Transcribes their speech on-device (free)
2. Sends the transcript + scene word list to AI for IELTS-style evaluation (1 API call)
3. Displays a detailed score card with feedback
4. Generates an AI "model answer" that users can listen to via text-to-speech

### Monetization rules
- **Free users**: 3 AI-scored reviews per day
- **Self-recording practice** (record + listen to yourself): unlimited, no API call
- **Koda Pro subscribers**: unlimited AI-scored reviews
- Counter resets at midnight local time

---

## 1. New Files to Create

Create the following files in the existing project structure:

```
Koda/
├── Models/
│   └── SceneDescribeSession.swift          # Data model for a describe session
├── Views/
│   └── Learning/
│       ├── SceneDescribeView.swift          # Main feature view
│       ├── RecordingView.swift              # Recording UI with waveform + timer
│       ├── SceneDescribeResultView.swift    # Score card + feedback display
│       └── ModelAnswerView.swift            # AI example answer with TTS playback
├── Services/
│   ├── AudioRecorderService.swift           # AVAudioRecorder wrapper
│   ├── SpeechTranscriptionService.swift     # SFSpeechRecognizer wrapper
│   └── SceneDescribeEvaluator.swift         # AI evaluation logic + rate limiting
└── Components/
    ├── IELTSScoreCard.swift                 # Reusable score card component
    ├── WaveformView.swift                   # Audio waveform visualizer
    └── AIReviewLimitBanner.swift            # Paywall prompt when limit reached
```

---

## 2. Data Model

### SceneDescribeSession.swift

```swift
import Foundation
import SwiftData

@Model
final class SceneDescribeSession {
    var id: UUID
    var sceneId: UUID
    var sceneName: String
    var date: Date
    
    // Recording
    var audioFileURL: String?           // Local file path to the recording
    var durationSeconds: Double         // Actual recording duration (max 60)
    
    // Transcription
    var transcript: String?             // On-device speech-to-text result
    var transcriptionConfidence: Double? // Average confidence from SFSpeechRecognizer
    
    // AI Evaluation
    var isEvaluated: Bool
    var vocabularyCoverageScore: Double?    // 0-9 IELTS band
    var fluencyCoherenceScore: Double?      // 0-9
    var grammaticalRangeScore: Double?      // 0-9
    var pronunciationScore: Double?         // 0-9
    var overallBandScore: Double?           // Average of 4 criteria
    
    // Feedback
    var wordsUsedCorrectly: [String]?       // Words from scene that user used
    var wordsMissed: [String]?              // Words from scene that user didn't use
    var grammarCorrections: [String]?       // Specific grammar feedback
    var improvementTips: [String]?          // 3 actionable tips
    var modelAnswer: String?                // AI-generated band 8 example description
    
    // Metadata
    var targetWords: [String]               // The scene's vocabulary word list
    var attemptNumber: Int                  // 1st, 2nd, 3rd attempt on this scene
    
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
```

### Add to existing UserProfile or UserSubscription model

Add these fields to track daily AI review usage. If these models already exist, add the properties; if not, create a lightweight tracker:

```swift
// Add to existing user state management
@Model
final class AIReviewTracker {
    var id: UUID
    var dailyAIReviewsUsed: Int         // Resets at midnight
    var lastResetDate: Date             // Track when counter was last reset
    var totalAIReviewsAllTime: Int      // Lifetime counter for stats
    
    static let freeLimit = 3            // Free users: 3 AI reviews per day
    
    init() {
        self.id = UUID()
        self.dailyAIReviewsUsed = 0
        self.lastResetDate = Calendar.current.startOfDay(for: Date())
        self.totalAIReviewsAllTime = 0
    }
    
    /// Check if user can make an AI review (respects daily limit for free users)
    func canReview(isProSubscriber: Bool) -> Bool {
        resetIfNewDay()
        if isProSubscriber { return true }
        return dailyAIReviewsUsed < Self.freeLimit
    }
    
    /// Remaining free reviews today
    func remainingReviews(isProSubscriber: Bool) -> Int {
        resetIfNewDay()
        if isProSubscriber { return .max }
        return max(0, Self.freeLimit - dailyAIReviewsUsed)
    }
    
    /// Increment the counter after a successful AI review
    func recordReview() {
        resetIfNewDay()
        dailyAIReviewsUsed += 1
        totalAIReviewsAllTime += 1
    }
    
    private func resetIfNewDay() {
        let today = Calendar.current.startOfDay(for: Date())
        if lastResetDate < today {
            dailyAIReviewsUsed = 0
            lastResetDate = today
        }
    }
}
```

---

## 3. Services

### 3.1 AudioRecorderService.swift

Handles recording audio to a local file. Uses AVAudioRecorder.

```swift
import AVFoundation
import Combine

@Observable
final class AudioRecorderService {
    
    enum RecordingState {
        case idle
        case recording
        case paused
        case finished(URL)
        case error(String)
    }
    
    var state: RecordingState = .idle
    var currentTime: TimeInterval = 0       // Elapsed seconds
    var averagePower: Float = 0             // For waveform visualization (-160 to 0 dB)
    
    static let maxDuration: TimeInterval = 60  // 60 second cap
    
    private var audioRecorder: AVAudioRecorder?
    private var timer: Timer?
    private var audioSession: AVAudioSession { AVAudioSession.sharedInstance() }
    
    /// Start recording. Returns the file URL where audio will be saved.
    func startRecording() async throws -> URL {
        // Request microphone permission
        let permitted = await audioSession.requestRecordPermission()
        guard permitted else {
            state = .error("Microphone access denied. Enable it in Settings.")
            throw RecordingError.microphonePermissionDenied
        }
        
        // Configure audio session
        try audioSession.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try audioSession.setActive(true)
        
        // Create file URL in temporary directory
        let fileName = "koda_describe_\(UUID().uuidString).m4a"
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        
        // Recording settings optimized for speech
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 16000,             // 16kHz is sufficient for speech
            AVNumberOfChannelsKey: 1,            // Mono
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]
        
        audioRecorder = try AVAudioRecorder(url: fileURL, settings: settings)
        audioRecorder?.isMeteringEnabled = true  // Enable metering for waveform
        audioRecorder?.record(forDuration: Self.maxDuration)
        
        state = .recording
        currentTime = 0
        
        // Start a timer to update elapsed time and power level
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self, let recorder = self.audioRecorder, recorder.isRecording else { return }
            self.currentTime = recorder.currentTime
            recorder.updateMeters()
            self.averagePower = recorder.averagePower(forChannel: 0)
            
            // Auto-stop at 60 seconds
            if recorder.currentTime >= Self.maxDuration {
                self.stopRecording()
            }
        }
        
        return fileURL
    }
    
    /// Stop recording and return the audio file URL
    func stopRecording() {
        timer?.invalidate()
        timer = nil
        
        guard let recorder = audioRecorder else { return }
        let url = recorder.url
        recorder.stop()
        
        state = .finished(url)
        
        // Deactivate audio session
        try? audioSession.setActive(false, options: .notifyOthersOnDeactivation)
    }
    
    /// Play back a recorded audio file (for self-review)
    func playAudio(url: URL) {
        // Use AVAudioPlayer for playback
        // Implementation: create AVAudioPlayer, play, handle completion
    }
    
    /// Clean up temporary audio files
    func cleanupOldRecordings() {
        let tempDir = FileManager.default.temporaryDirectory
        if let files = try? FileManager.default.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil) {
            for file in files where file.lastPathComponent.hasPrefix("koda_describe_") {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }
    
    enum RecordingError: LocalizedError {
        case microphonePermissionDenied
        case recordingFailed(String)
        
        var errorDescription: String? {
            switch self {
            case .microphonePermissionDenied:
                return "Microphone access is required to record your description."
            case .recordingFailed(let reason):
                return "Recording failed: \(reason)"
            }
        }
    }
}
```

### 3.2 SpeechTranscriptionService.swift

Converts recorded audio to text using Apple's on-device speech recognition. **No API call needed — completely free.**

```swift
import Speech
import AVFoundation

@Observable
final class SpeechTranscriptionService {
    
    var transcriptionResult: String = ""
    var confidence: Double = 0
    var isTranscribing: Bool = false
    var error: String?
    
    /// Request speech recognition authorization
    func requestAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }
    
    /// Transcribe a recorded audio file (offline, on-device)
    func transcribe(audioURL: URL) async throws -> TranscriptionResult {
        isTranscribing = true
        error = nil
        
        defer { isTranscribing = false }
        
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-AU")) else {
            // Fallback to generic English if Australian English not available
            guard let fallback = SFSpeechRecognizer(locale: Locale(identifier: "en-US")) else {
                throw TranscriptionError.recognizerUnavailable
            }
            return try await performTranscription(recognizer: fallback, audioURL: audioURL)
        }
        
        // Prefer on-device recognition (no network needed)
        if recognizer.supportsOnDeviceRecognition {
            return try await performTranscription(recognizer: recognizer, audioURL: audioURL, onDevice: true)
        } else {
            return try await performTranscription(recognizer: recognizer, audioURL: audioURL, onDevice: false)
        }
    }
    
    private func performTranscription(
        recognizer: SFSpeechRecognizer,
        audioURL: URL,
        onDevice: Bool = false
    ) async throws -> TranscriptionResult {
        
        let request = SFSpeechURLRecognitionRequest(url: audioURL)
        request.requiresOnDeviceRecognition = onDevice
        request.shouldReportPartialResults = false  // We want final result only
        
        return try await withCheckedThrowingContinuation { continuation in
            recognizer.recognitionTask(with: request) { result, error in
                if let error = error {
                    continuation.resume(throwing: TranscriptionError.recognitionFailed(error.localizedDescription))
                    return
                }
                
                guard let result = result, result.isFinal else { return }
                
                let transcript = result.bestTranscription.formattedString
                
                // Calculate average confidence across all segments
                let segments = result.bestTranscription.segments
                let avgConfidence = segments.isEmpty ? 0.0 :
                    segments.reduce(0.0) { $0 + Double($1.confidence) } / Double(segments.count)
                
                // Extract per-word confidence for pronunciation hints
                let wordConfidences = segments.map { segment in
                    WordConfidence(
                        word: segment.substring,
                        confidence: Double(segment.confidence),
                        duration: segment.duration
                    )
                }
                
                self.transcriptionResult = transcript
                self.confidence = avgConfidence
                
                continuation.resume(returning: TranscriptionResult(
                    transcript: transcript,
                    averageConfidence: avgConfidence,
                    wordConfidences: wordConfidences
                ))
            }
        }
    }
    
    struct TranscriptionResult {
        let transcript: String
        let averageConfidence: Double       // 0.0 to 1.0
        let wordConfidences: [WordConfidence]
    }
    
    struct WordConfidence {
        let word: String
        let confidence: Double              // 0.0 to 1.0
        let duration: TimeInterval          // How long the word took to say
    }
    
    enum TranscriptionError: LocalizedError {
        case recognizerUnavailable
        case notAuthorized
        case recognitionFailed(String)
        
        var errorDescription: String? {
            switch self {
            case .recognizerUnavailable:
                return "Speech recognition is not available on this device."
            case .notAuthorized:
                return "Speech recognition permission is required."
            case .recognitionFailed(let reason):
                return "Transcription failed: \(reason)"
            }
        }
    }
}
```

### 3.3 SceneDescribeEvaluator.swift

Sends the transcript to the AI for IELTS-style evaluation. **This is the only part that costs an API call.** Enforces the daily rate limit.

```swift
import Foundation

@Observable
final class SceneDescribeEvaluator {
    
    var isEvaluating: Bool = false
    var error: String?
    
    private let apiService: APIService          // Your existing ChatAnywhere API service
    private let reviewTracker: AIReviewTracker   // Daily limit tracker
    
    init(apiService: APIService, reviewTracker: AIReviewTracker) {
        self.apiService = apiService
        self.reviewTracker = reviewTracker
    }
    
    // MARK: - Check availability
    
    /// Returns remaining AI reviews for today (free users)
    func remainingReviews(isProSubscriber: Bool) -> Int {
        reviewTracker.remainingReviews(isProSubscriber: isProSubscriber)
    }
    
    /// Whether the user can perform an AI review right now
    func canReview(isProSubscriber: Bool) -> Bool {
        reviewTracker.canReview(isProSubscriber: isProSubscriber)
    }
    
    // MARK: - Evaluate
    
    /// Main evaluation function. Sends transcript to AI, returns structured feedback.
    /// Throws if rate limit exceeded or API fails.
    func evaluate(
        transcript: String,
        sceneName: String,
        targetWords: [String],
        wordConfidences: [SpeechTranscriptionService.WordConfidence],
        isProSubscriber: Bool
    ) async throws -> EvaluationResult {
        
        // 1. Check daily limit
        guard canReview(isProSubscriber: isProSubscriber) else {
            throw EvaluationError.dailyLimitReached(remaining: 0)
        }
        
        // 2. Check API rate limit (existing rate limiter in the app)
        // This should check against the app-wide ChatAnywhere daily limit (180 calls)
        guard apiService.rateLimiter.canMakeChatCall() else {
            throw EvaluationError.apiLimitReached
        }
        
        isEvaluating = true
        error = nil
        defer { isEvaluating = false }
        
        // 3. Build the evaluation prompt
        let prompt = buildEvaluationPrompt(
            transcript: transcript,
            sceneName: sceneName,
            targetWords: targetWords,
            wordConfidences: wordConfidences
        )
        
        // 4. Call ChatAnywhere API (gpt-4.1-nano)
        let response = try await apiService.chatCompletion(
            model: "gpt-4.1-nano",
            systemPrompt: evaluationSystemPrompt,
            userMessage: prompt,
            responseFormat: .json
        )
        
        // 5. Parse the JSON response
        let result = try parseEvaluationResponse(response)
        
        // 6. Record the usage (increment daily counter)
        reviewTracker.recordReview()
        
        return result
    }
    
    // MARK: - Generate model answer
    
    /// Generate an example "band 8" description. This is included in the evaluate() 
    /// response, but can also be called separately if needed.
    /// Uses AVSpeechSynthesizer for TTS (no API call).
    
    // MARK: - Private helpers
    
    private let evaluationSystemPrompt = """
    You are an expert English speaking assessor, modeled after IELTS speaking examiners.
    You evaluate descriptions of visual scenes by non-native English speakers.
    
    The speaker is an advanced English user (Mandarin native, 8+ years overseas, 
    professional fluency) who is learning everyday vocabulary. They live in Melbourne, 
    Australia and work in product management.
    
    You MUST respond in valid JSON only. No markdown, no preamble, no backticks.
    
    Scoring criteria (each 0.0 to 9.0, in 0.5 increments):
    
    1. vocabulary_coverage: How many target words from the scene did they use correctly 
       and naturally? Did they use them in proper context?
       - 7.0+: Used 80%+ of target words naturally
       - 5.0-6.5: Used 50-80% of target words
       - Below 5.0: Used fewer than 50%
    
    2. fluency_coherence: Does the description flow naturally? Are ideas connected 
       logically? Are discourse markers used (firstly, moreover, on the other hand)?
       - 7.0+: Speaks at length, natural flow, good connectors
       - 5.0-6.5: Some hesitation, basic connectors, mostly coherent
       - Below 5.0: Fragmented, disjointed
    
    3. grammatical_range: Variety of sentence structures? Mix of simple and complex? 
       Accuracy of tenses, articles, prepositions?
       - 7.0+: Complex structures used accurately
       - 5.0-6.5: Mix of simple/complex with some errors
       - Below 5.0: Mostly simple structures, frequent errors
    
    4. pronunciation_notes: Based on transcript anomalies (misrecognized words may 
       indicate pronunciation issues). Note any words that appear garbled or 
       consistently mistranscribed.
       - 7.0+: Clear, easily understood, good stress/intonation implied
       - 5.0-6.5: Generally clear, some mispronunciations
       - Below 5.0: Frequent mispronunciations affecting comprehension
    """
    
    private func buildEvaluationPrompt(
        transcript: String,
        sceneName: String,
        targetWords: [String],
        wordConfidences: [SpeechTranscriptionService.WordConfidence]
    ) -> String {
        
        // Flag low-confidence words as potential pronunciation issues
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
                "You said 'there is many fish' — should be 'there are many fish' (subject-verb agreement)",
                "You said 'I can see the fish what is...' — should be 'I can see the fish that is...' (relative pronoun)"
            ],
            "improvement_tips": [
                "Try using more descriptive adjectives: 'fresh', 'glistening', 'neatly arranged'",
                "Connect your ideas with discourse markers: 'In addition', 'Moving on to'",
                "Attempt more complex structures: 'What strikes me first is...' or 'The stall appears to be...'"
            ],
            "model_answer": "This vibrant fish market scene showcases a wide variety of seafood. In the foreground, I can see neatly arranged fillets of salmon alongside fresh prawns and scallops. The fishmonger behind the counter is weighing a piece of halibut on a scale, while nearby, trout and snapper are displayed on crushed ice. What catches my eye is the tempura station where golden battered seafood is being prepared, and the rich aroma of smoked fish fills the air."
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
        // Clean the response (strip markdown backticks if present)
        let cleaned = jsonString
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard let data = cleaned.data(using: .utf8) else {
            throw EvaluationError.invalidResponse
        }
        
        let decoded = try JSONDecoder().decode(EvaluationResult.self, from: data)
        return decoded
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
        case dailyLimitReached(remaining: Int)
        case apiLimitReached
        case invalidResponse
        case evaluationFailed(String)
        
        var errorDescription: String? {
            switch self {
            case .dailyLimitReached:
                return "You've used all 3 AI reviews for today."
            case .apiLimitReached:
                return "Daily API limit reached. Try again tomorrow."
            case .invalidResponse:
                return "Failed to parse AI evaluation response."
            case .evaluationFailed(let reason):
                return "Evaluation failed: \(reason)"
            }
        }
    }
}
```

---

## 4. Views

### 4.1 SceneDescribeView.swift — Main Feature View

This is the entry point. It orchestrates the full flow: record → transcribe → evaluate → show results.

```swift
import SwiftUI
import SwiftData

struct SceneDescribeView: View {
    
    let sceneId: UUID
    let sceneName: String
    let sceneImageURL: String?          // The scene image to describe
    let targetWords: [String]           // Vocabulary words for this scene
    
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel = SceneDescribeViewModel()
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    
                    // Scene image (the image user needs to describe)
                    sceneImageSection
                    
                    // Instructions
                    instructionSection
                    
                    // State-dependent content
                    switch viewModel.phase {
                    case .ready:
                        readyToRecordSection
                    case .recording:
                        recordingSection
                    case .transcribing:
                        transcribingSection
                    case .reviewing:
                        reviewingSection
                    case .evaluated(let result):
                        resultSection(result)
                    case .error(let message):
                        errorSection(message)
                    }
                }
                .padding()
            }
            .navigationTitle("Describe the Scene")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    aiReviewCounter
                }
            }
        }
        .onAppear {
            viewModel.setup(
                sceneId: sceneId,
                sceneName: sceneName,
                targetWords: targetWords
            )
        }
    }
    
    // MARK: - View sections (implement each as a @ViewBuilder computed property)
    
    // sceneImageSection: AsyncImage loading the scene image
    // instructionSection: Brief text explaining what to do
    // readyToRecordSection: Big record button + word count reminder
    // recordingSection: Waveform + timer + stop button
    // transcribingSection: Loading spinner "Transcribing your speech..."
    // reviewingSection: Loading spinner "AI is reviewing your description..."
    //                   OR paywall banner if limit reached
    // resultSection: Full score card + feedback + model answer
    // errorSection: Error message with retry button
    // aiReviewCounter: Shows "2/3 reviews left" badge in toolbar
}
```

### 4.2 SceneDescribeViewModel.swift

State management for the feature. Keep this as an `@Observable` class.

```swift
import SwiftUI
import AVFoundation

@Observable
final class SceneDescribeViewModel {
    
    enum Phase {
        case ready
        case recording
        case transcribing
        case reviewing          // AI is evaluating
        case evaluated(SceneDescribeEvaluator.EvaluationResult)
        case error(String)
    }
    
    var phase: Phase = .ready
    var recordingTime: TimeInterval = 0
    var averagePower: Float = 0         // For waveform
    var transcript: String = ""
    
    // Dependencies — inject these or resolve from environment
    private let recorder = AudioRecorderService()
    private let transcriber = SpeechTranscriptionService()
    private var evaluator: SceneDescribeEvaluator!
    
    // Scene info
    private var sceneId: UUID!
    private var sceneName: String = ""
    private var targetWords: [String] = []
    private var audioURL: URL?
    
    func setup(sceneId: UUID, sceneName: String, targetWords: [String]) {
        self.sceneId = sceneId
        self.sceneName = sceneName
        self.targetWords = targetWords
        // Initialize evaluator with existing APIService and AIReviewTracker
        // self.evaluator = SceneDescribeEvaluator(apiService: ..., reviewTracker: ...)
    }
    
    // MARK: - Actions
    
    func startRecording() async {
        do {
            let url = try await recorder.startRecording()
            audioURL = url
            phase = .recording
            
            // Observe recorder updates
            // (Use a timer or Combine to sync recordingTime and averagePower)
        } catch {
            phase = .error(error.localizedDescription)
        }
    }
    
    func stopRecording() {
        recorder.stopRecording()
        phase = .transcribing
        
        Task {
            await transcribeAndEvaluate()
        }
    }
    
    /// Self-practice mode: just record and play back, no AI evaluation
    func stopRecordingForPractice() {
        recorder.stopRecording()
        // Stay in a "practice review" state where user can listen to themselves
        // No API call, no daily limit consumed
    }
    
    func requestAIReview(isProSubscriber: Bool) async {
        // Called when user has a transcript and wants AI feedback
        guard evaluator.canReview(isProSubscriber: isProSubscriber) else {
            phase = .error("dailyLimitReached")
            return
        }
        
        phase = .reviewing
        
        do {
            let result = try await evaluator.evaluate(
                transcript: transcript,
                sceneName: sceneName,
                targetWords: targetWords,
                wordConfidences: [],    // Pass from transcription result
                isProSubscriber: isProSubscriber
            )
            phase = .evaluated(result)
            
            // Add missed words to Notebook
            // (Call existing Notebook service to add words with box = 1)
            addMissedWordsToNotebook(result.wordsMissed)
            
        } catch let error as SceneDescribeEvaluator.EvaluationError {
            switch error {
            case .dailyLimitReached:
                // Show paywall
                phase = .error("dailyLimitReached")
            default:
                phase = .error(error.localizedDescription)
            }
        } catch {
            phase = .error(error.localizedDescription)
        }
    }
    
    func playModelAnswer(_ text: String) {
        // Use AVSpeechSynthesizer to read the model answer aloud
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-AU")
        utterance.rate = 0.48   // Slightly slower than default for clarity
        utterance.pitchMultiplier = 1.0
        
        let synthesizer = AVSpeechSynthesizer()
        synthesizer.speak(utterance)
    }
    
    func retryRecording() {
        phase = .ready
        transcript = ""
        audioURL = nil
    }
    
    // MARK: - Private
    
    private func transcribeAndEvaluate() async {
        do {
            // 1. Request speech recognition permission if needed
            let authorized = await transcriber.requestAuthorization()
            guard authorized else {
                phase = .error("Speech recognition permission is required.")
                return
            }
            
            // 2. Transcribe the audio file
            guard let url = audioURL else {
                phase = .error("No audio recording found.")
                return
            }
            
            let transcriptionResult = try await transcriber.transcribe(audioURL: url)
            transcript = transcriptionResult.transcript
            
            if transcript.isEmpty {
                phase = .error("No speech detected. Please try again.")
                return
            }
            
            // 3. Transition to a state where user sees their transcript
            //    and can choose: "Get AI Review" or "Practice Again"
            phase = .ready // Show transcript with action buttons
            
        } catch {
            phase = .error("Transcription failed: \(error.localizedDescription)")
        }
    }
    
    private func addMissedWordsToNotebook(_ missedWords: [String]) {
        // Call your existing NotebookEntry creation logic
        // Each missed word → Box 1, next_review_date = tomorrow
        // This integrates with the existing spaced repetition system
    }
}
```

### 4.3 IELTSScoreCard.swift — Reusable Score Card Component

```swift
import SwiftUI

struct IELTSScoreCard: View {
    let result: SceneDescribeEvaluator.EvaluationResult
    
    var body: some View {
        VStack(spacing: 16) {
            
            // Overall band score (large, prominent)
            overallScoreCircle
            
            // Four criteria scores
            HStack(spacing: 12) {
                ScorePill(label: "Vocabulary", score: result.vocabularyCoverage, color: .blue)
                ScorePill(label: "Fluency", score: result.fluencyCoherence, color: .green)
                ScorePill(label: "Grammar", score: result.grammaticalRange, color: .orange)
                ScorePill(label: "Pronunciation", score: result.pronunciation, color: .purple)
            }
            
            Divider()
            
            // Words used vs missed
            wordsSection
            
            Divider()
            
            // Grammar corrections
            if !result.grammarCorrections.isEmpty {
                correctionsSection
                Divider()
            }
            
            // Improvement tips
            tipsSection
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    
    // Implement sub-views: overallScoreCircle, ScorePill, wordsSection, 
    // correctionsSection, tipsSection
}

struct ScorePill: View {
    let label: String
    let score: Double
    let color: Color
    
    var body: some View {
        VStack(spacing: 4) {
            Text(String(format: "%.1f", score))
                .font(.title3.bold())
                .foregroundStyle(color)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
```

### 4.4 AIReviewLimitBanner.swift — Paywall Prompt

```swift
import SwiftUI

struct AIReviewLimitBanner: View {
    let onUpgrade: () -> Void
    let onKeepPracticing: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "sparkles")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            
            Text("You've used all 3 AI reviews today!")
                .font(.headline)
                .multilineTextAlignment(.center)
            
            Text("You can still record and practice — or upgrade to Koda Pro for unlimited AI feedback.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            
            HStack(spacing: 12) {
                Button("Keep Practicing") {
                    onKeepPracticing()
                }
                .buttonStyle(.bordered)
                
                Button("Upgrade to Pro") {
                    onUpgrade()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
```

---

## 5. Integration Points with Existing App

### 5.1 Entry point — Add to learning flow

In the existing session summary or scene detail view, add a button to enter Scene Describe:

```swift
// In SessionSummaryView.swift or SceneDetailView.swift, add:
NavigationLink(destination: SceneDescribeView(
    sceneId: scene.id,
    sceneName: scene.name,
    sceneImageURL: scene.sceneImageUrl,
    targetWords: scene.units.flatMap { $0.words.map { $0.english } }
)) {
    Label("Describe this Scene", systemImage: "mic.fill")
}
```

### 5.2 Notebook integration — Missed words

When the AI evaluation returns `words_missed`, add them to the existing Notebook:

```swift
// In SceneDescribeViewModel.addMissedWordsToNotebook():
for wordString in missedWords {
    // Look up the full Word object from the scene's word list
    // Create a NotebookEntry with box = 1, next_review_date = tomorrow
    // Save to SwiftData context
    // Sync to Supabase if connected
}
```

### 5.3 Stats integration

Add scene describe stats to the existing profile/stats screen:

```swift
// Track in DailySession or a new property:
var sceneDescriptionsCompleted: Int
var bestOverallBand: Double
var averageOverallBand: Double
```

### 5.4 Energy system integration

Each Scene Describe attempt should cost **1 energy** (same as other learning units):

```swift
// Before allowing recording:
guard energyManager.hasEnergy(isProSubscriber: isProSubscriber) else {
    // Show energy depletion screen
    return
}
// After completing a session:
energyManager.consumeEnergy()
```

### 5.5 Supabase sync

Add a new table for scene describe sessions:

```sql
CREATE TABLE scene_describe_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id),
    scene_id UUID NOT NULL,
    scene_name TEXT NOT NULL,
    transcript TEXT,
    vocabulary_coverage FLOAT,
    fluency_coherence FLOAT,
    grammatical_range FLOAT,
    pronunciation FLOAT,
    overall_band FLOAT,
    words_used TEXT[],              -- Array of words used
    words_missed TEXT[],            -- Array of words missed
    model_answer TEXT,
    duration_seconds FLOAT,
    attempt_number INT DEFAULT 1,
    created_at TIMESTAMP DEFAULT NOW()
);

-- Track AI review usage
CREATE TABLE ai_review_usage (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id),
    usage_date DATE NOT NULL,
    reviews_used INT DEFAULT 0,
    UNIQUE(user_id, usage_date)
);
```

---

## 6. Info.plist Permissions Required

Add these keys to `Info.plist` if not already present:

```xml
<key>NSMicrophoneUsageDescription</key>
<string>Koda needs microphone access to record your scene descriptions for AI evaluation.</string>

<key>NSSpeechRecognitionUsageDescription</key>
<string>Koda uses speech recognition to transcribe your descriptions and provide feedback.</string>
```

---

## 7. User Flow — Step by Step

```
1. User finishes a scene's learning flow (or revisits a completed scene)
2. User taps "Describe this Scene" button
3. App shows:
   - The scene image (same image from learning phase, without labels)
   - Target word count: "Try to use 20 vocabulary words!"
   - AI reviews remaining: "2/3 AI reviews left today"
   - [Record] button (large, prominent)
   - [Listen to Example First] button (optional — generates model answer TTS)

4. User taps [Record]:
   - Timer starts counting up (00:00 → 01:00)
   - Waveform visualization shows audio levels
   - User speaks for up to 60 seconds
   - User taps [Stop] when done (or auto-stops at 60s)

5. Transcription phase (1-3 seconds, on-device):
   - Loading spinner: "Transcribing your speech..."
   - Transcript appears on screen

6. User sees their transcript and chooses:
   - [Get AI Review] (costs 1 AI review) → proceeds to step 7
   - [Try Again] → goes back to step 4
   - [Just Practice] → user can replay their audio, no AI scoring

7. AI Evaluation phase (2-5 seconds, 1 API call):
   - Loading spinner: "AI is reviewing your description..."
   - If daily limit reached → show AIReviewLimitBanner paywall

8. Results screen:
   - IELTS-style score card (4 criteria + overall band)
   - Words used correctly (highlighted green) vs missed (highlighted red)
   - Grammar corrections with specific examples
   - 3 improvement tips
   - [Hear Example] button → TTS reads the model answer
   - [Try Again] to improve score
   - [Done] to return to scene

9. Missed words are automatically added to Notebook (Box 1)
10. Session is saved locally + synced to Supabase
```

---

## 8. Edge Cases to Handle

| Scenario | Handling |
|----------|----------|
| User records silence / no speech detected | Show "No speech detected. Speak clearly and try again." |
| Transcript is very short (<10 words) | Allow evaluation but AI will give low fluency score naturally |
| User's internet is offline | Transcription works (on-device). AI evaluation fails → show "AI review requires internet. Your recording is saved — you can get AI feedback when you're back online." |
| ChatAnywhere API returns error | Retry once. If still fails, show error with "Try again later" button. Do NOT decrement the daily AI review counter for failed attempts. |
| AI returns malformed JSON | Attempt to parse partial data. If fully unparsable, show "Evaluation failed" and don't count against daily limit. |
| User force-quits during recording | Audio file may be corrupted. On next launch, clean up temp files. |
| Speech recognizer doesn't support en-AU | Fall back to en-US. The AI prompt still evaluates for Australian English context. |
| User is on a very old iPhone (iPhone XS) | SFSpeechRecognizer works on iOS 17+. May need network-based recognition if on-device model isn't available. |
| Pro subscription expires mid-day | Immediate fallback to free limits. Don't revoke already-completed reviews. |

---

## 9. Testing Checklist

- [ ] Microphone permission request shows on first use
- [ ] Speech recognition permission request shows on first use
- [ ] Recording starts and timer counts up
- [ ] Recording auto-stops at 60 seconds
- [ ] Manual stop works before 60 seconds
- [ ] Waveform responds to audio input
- [ ] Transcription produces reasonable text for clear English speech
- [ ] AI evaluation returns valid JSON with all expected fields
- [ ] Score card displays all 4 criteria correctly
- [ ] Words used/missed lists are accurate
- [ ] Grammar corrections reference actual user speech
- [ ] Model answer plays via TTS
- [ ] Daily limit counter shows correct remaining count
- [ ] Limit enforced: 4th review blocked for free users
- [ ] Paywall banner appears when limit reached
- [ ] "Keep Practicing" still allows recording without AI review
- [ ] Pro subscribers bypass the daily limit
- [ ] Missed words are added to Notebook
- [ ] Session is saved to SwiftData
- [ ] Session syncs to Supabase
- [ ] Offline mode: recording + transcription work, AI review shows "needs internet"
- [ ] Failed API calls don't decrement the daily counter
- [ ] Back navigation doesn't lose state mid-flow
- [ ] Audio cleanup removes temp files when no longer needed
```

---

## 10. API Call Budget Impact

| Action | API Calls | Cost |
|--------|----------|------|
| Record audio | 0 | $0 (on-device) |
| Transcribe speech | 0 | $0 (SFSpeechRecognizer, on-device) |
| AI evaluation | 1 (gpt-4.1-nano via ChatAnywhere) | $0 (within free 200/day) |
| Model answer TTS | 0 | $0 (AVSpeechSynthesizer) |
| **Total per describe session** | **1** | **$0** |

At 3 free reviews/day for a single user, this feature adds 3 calls/day to the existing budget of ~60-80 calls/day, well within the 200/day ChatAnywhere limit.

If the app scales to N users, the daily API impact is: `existing_calls + (3 × N)`. At 30+ users, you'd need to consider ChatAnywhere's paid tier or implement server-side caching of similar scene evaluations.
