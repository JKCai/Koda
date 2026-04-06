import Foundation
import SwiftData

/// Orchestrates word-list generation, image generation, and caching for a learning unit.
/// Call `generate(for:scene:context:)` when the user is about to start a unit.
///
/// All ModelContext access is confined to @MainActor. Only network calls run in the background.
@Observable @MainActor
final class ContentPipeline {

    enum PipelineState: Equatable {
        case idle
        case generating(step: String, progress: Double)
        case ready
        case failed(String)

        var isGenerating: Bool {
            if case .generating = self { return true }
            return false
        }
    }

    private(set) var state: PipelineState = .idle

    private let generator: ContentGenerator
    private let cache = CacheManager.shared

    init() {
        let rateLimiter = APIRateLimiter()
        let api = APIService(rateLimiter: rateLimiter)
        self.generator = ContentGenerator(api: api)
    }

    // MARK: - Main entry point

    /// Generates words + image 1 for the given unit.
    /// Image 2 is deferred — call `generateImage2(for:scene:context:)` separately.
    /// Safe to retry: skips whichever steps already succeeded.
    func generate(for unit: LearningUnit, scene: KodaScene, context: ModelContext, worldName: String = "") async {
        guard unit.words.isEmpty || unit.imageData == nil else {
            state = .ready
            return
        }

        do {
            // Step 1: Word generation — skip if words already exist
            if unit.words.isEmpty {
                state = .generating(step: "Generating vocabulary…", progress: 0.25)

                // Read data from models on main actor
                let existingWords = scene.units
                    .flatMap { $0.words }
                    .map { $0.english }

                // Look up per-category CEFR level from placement test, fall back to profile global level
                let level: Int
                if let catId = PlacementTestEngine.categoryId(for: worldName) {
                    let catDescriptor = FetchDescriptor<CategoryLevel>()
                    let catLevels = (try? context.fetch(catDescriptor)) ?? []
                    if let catLevel = catLevels.first(where: { $0.category == catId }) {
                        level = catLevel.currentLevel.vocabularyLevelValue
                    } else {
                        let profileDescriptor = FetchDescriptor<UserProfile>()
                        level = (try? context.fetch(profileDescriptor).first?.vocabularyLevel) ?? 5
                    }
                } else {
                    let profileDescriptor = FetchDescriptor<UserProfile>()
                    level = (try? context.fetch(profileDescriptor).first?.vocabularyLevel) ?? 5
                }

                let knownDescriptor = FetchDescriptor<KnownWord>()
                let knownWordList = (try? context.fetch(knownDescriptor))?.map(\.word) ?? []

                let sceneName = scene.name
                let sceneDesc = scene.sceneDescription
                let gen = generator

                // Network call — runs on cooperative pool, no ModelContext access
                let words = try await gen.generateWords(
                    sceneName: sceneName,
                    sceneDescription: sceneDesc,
                    wordCount: 16,
                    existingWords: existingWords,
                    vocabularyLevel: level,
                    knownWords: knownWordList
                )

                // Back on MainActor — safe to touch context
                for word in words {
                    context.insert(word)
                    unit.words.append(word)
                }
                try context.save()
            }

            // Step 2: Assign image groups and generate image 1 only
            let allWords = Array(unit.words)
            let midpoint = allWords.count / 2
            for (index, word) in allWords.enumerated() {
                word.imageGroup = index < midpoint ? 1 : 2
            }
            try context.save()

            if unit.imageData == nil {
                state = .generating(step: "Generating image…", progress: 0.5)

                let sceneName = scene.name
                let gen = generator
                let unitIdStr = unit.id.uuidString

                let firstHalfData: [(english: String, mandarin: String, ipa: String)] =
                    allWords.filter { $0.imageGroup == 1 }.prefix(8).map {
                        (english: $0.english, mandarin: $0.mandarin, ipa: $0.ipa)
                    }

                // Network call — no ModelContext access
                let imageData = try await gen.generateSceneImage(sceneName: sceneName, words: firstHalfData)

                // Back on MainActor — safe to write to models
                unit.imageData = imageData
                cache.cacheImage(imageData, for: unitIdStr)
                try context.save()
            }

            state = .generating(step: "Finalising…", progress: 0.95)
            try await Task.sleep(for: .milliseconds(300))
            state = .ready

        } catch let error as RateLimitError {
            state = .failed(error.localizedDescription ?? "Daily limit reached. Try again tomorrow.")
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    // MARK: - Image 2 (background, called during learning)

    /// Generates image 2 for a unit that already has words and image 1.
    /// Runs silently — does not update `state` so it won't interrupt the learning UI.
    func generateImage2(for unit: LearningUnit, scene: KodaScene, context: ModelContext) async {
        guard unit.imageData2 == nil, !unit.words.isEmpty else { return }

        do {
            let allWords = Array(unit.words)
            let sceneName = scene.name
            let gen = generator
            let unitIdStr = unit.id.uuidString

            let secondHalfData: [(english: String, mandarin: String, ipa: String)] =
                allWords.filter { $0.imageGroup == 2 }.prefix(8).map {
                    (english: $0.english, mandarin: $0.mandarin, ipa: $0.ipa)
                }

            guard !secondHalfData.isEmpty else { return }

            let imageData = try await gen.generateSceneImage(sceneName: sceneName, words: secondHalfData)

            unit.imageData2 = imageData
            cache.cacheImage(imageData, for: unitIdStr + "_2")
            try context.save()
        } catch {
            // Silent failure — image 2 can be retried later
            KodaLogger.logEvent(category: "Pipeline", event: "image2_failed", severity: .warning,
                                metadata: ["error": error.localizedDescription])
        }
    }

    // MARK: - Pre-fetch (background, fire-and-forget)

    func prefetchNext(after unit: LearningUnit, in scene: KodaScene, context: ModelContext, worldName: String = "") {
        let sorted = scene.units.sorted { $0.order < $1.order }
        guard
            let currentIndex = sorted.firstIndex(where: { $0.id == unit.id }),
            currentIndex + 1 < sorted.count
        else { return }

        let nextUnit = sorted[currentIndex + 1]
        guard nextUnit.words.isEmpty else { return }

        // Stay on MainActor — the generate() method handles suspension points correctly
        Task {
            let bg = ContentPipeline()
            await bg.generate(for: nextUnit, scene: scene, context: context, worldName: worldName)
        }
    }

    func reset() { state = .idle }
}
