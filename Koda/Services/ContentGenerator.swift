import Foundation

/// Generates word lists and scene images via AI APIs.
/// All output is JSON-parsed and stored to SwiftData.
final class ContentGenerator {
    private let api: APIService

    init(api: APIService) {
        self.api = api
    }

    // MARK: - Word list generation

    /// Generate ~20 words for a scene unit and return them as `Word` objects.
    func generateWords(
        sceneName: String,
        sceneDescription: String,
        wordCount: Int = 20,
        existingWords: [String] = [],
        vocabularyLevel: Int = 5,
        knownWords: [String] = []
    ) async throws -> [Word] {
        let allExclusions = Set(existingWords + knownWords)
        let exclusion = allExclusions.isEmpty ? "" : "Exclude these already-covered/known words: \(allExclusions.sorted().joined(separator: ", "))."

        let cefrLevel = CEFRLevel.from(vocabularyLevel: vocabularyLevel)
        let levelGuide: String = {
            switch cefrLevel {
            case .A1, .A2:
                return """
                Target CEFR A2–B1 level. Use words a beginner-to-elementary learner needs to know. \
                Focus on practical everyday vocabulary that is slightly beyond basic level.
                """
            case .B1:
                return """
                Target CEFR B1–B2 level. Use words an intermediate learner might not know, \
                but avoid truly basic words (no "fish", "water", "big", "run", "eat", etc.). \
                Focus on useful but slightly challenging vocabulary.
                """
            case .B2:
                return """
                Target CEFR B2–C1 level. The learner is advanced — they already know common words like \
                "ocean", "fishing", "market", "fresh", "cook", etc. Do NOT include any word a 10-year-old native speaker would know. \
                Use moderately advanced vocabulary that a competent adult encounters but may not actively use \
                (e.g. for a fish market: 'brine', 'fillet', 'marinade', 'sustainability', 'crustacean', 'aquaculture').
                """
            case .C1:
                return """
                Target CEFR C1–C2 level. The learner is highly proficient — they know all common and moderately advanced words. \
                Do NOT include any word that appears in a typical ESL textbook. \
                Do NOT include ANY words from the A1-B1 frequency range (top 3,500 most common English words). \
                Do NOT include words like: fish, cook, buy, sell, eat, make, food, water, ice, hot, cold, \
                big, small, good, bad, nice, clean, put, take, give, get, see, look, come, go, have, use, \
                need, want, like, try, cut, mix, add, pour, open, close, wash, dry, taste, smell. \
                Use advanced, nuanced, low-frequency vocabulary that even proficient non-native speakers often miss \
                (e.g. for a fish market: 'blanch', 'deglaze', 'briny', 'piscine', 'roe', 'offal'). \
                Focus EXCLUSIVELY on C1-C2 vocabulary: technical terms, domain-specific jargon, \
                advanced descriptors, and words that even fluent non-native speakers often don't know.
                """
            case .C2:
                return """
                Target CEFR C2+ level. The learner has near-native proficiency. \
                Use only sophisticated, low-frequency vocabulary — domain-specific technical terms, \
                literary/formal register words, and precise distinctions that even educated native speakers \
                might not use daily (e.g. 'julienne', 'bain-marie', 'umami', 'piscatorial', 'ceviche'). \
                Absolutely NO common words. Every word should make the user think "oh, I didn't know that word".
                """
            }
        }()

        // Sanitise scene inputs before including in AI prompt
        let safeName = InputSanitiser.sanitise(sceneName, maxLength: 200)
        let safeDescription = InputSanitiser.sanitise(sceneDescription, maxLength: 500)

        let systemPrompt = """
        You are an expert English vocabulary teacher specialising in helping advanced Mandarin speakers \
        fill everyday vocabulary gaps. You produce structured JSON only — no explanations, no markdown fences.
        """

        let userMessage = """
        Generate exactly \(wordCount) English vocabulary words for a learning scene.

        Scene: \(safeName)
        Description: \(safeDescription)
        \(exclusion)

        Difficulty: \(levelGuide)

        IMPORTANT RULES:
        - Every word MUST be unique — no duplicates, no morphological variants of the same word \
        (e.g. do NOT include both "fish" and "fishing", or both "scale" and "scales", or both "fillet" and "filleting").
        - Do NOT include the scene name itself as a word (e.g. if scene is "Fish Market", do not include "fish" or "market").

        For each word return a JSON object with these fields:
        - english: the word (string)
        - ipa: IPA pronunciation in /slashes/ (string)
        - partOfSpeech: one of: noun, verb, adjective, adverb, phrase, idiom, slang, other
        - definition: clear English definition (string)
        - mandarin: simplified Chinese translation (string)
        - pinyin: pinyin with tone marks (string)
        - exampleDaily: natural everyday Australian sentence (string)
        - exampleDailyZh: Mandarin translation of exampleDaily (string)
        - exampleWork: sentence in PM/tech workplace context (string)
        - exampleWorkZh: Mandarin translation of exampleWork (string)
        - positionX: float 0.0–1.0, horizontal position on a typical scene image
        - positionY: float 0.0–1.0, vertical position on a typical scene image
        - rootHighlight: the root morpheme if applicable, else null (string or null)
        - wordPrefix: prefix with meaning if applicable, else null (string or null)
        - wordSuffix: suffix with meaning if applicable, else null (string or null)
        - wordFamily: array of 3–5 related words sharing the same root, or empty array

        Return a JSON array of \(wordCount) objects. No other text.
        """

        let raw = try await api.chatCompletion(systemPrompt: systemPrompt, userMessage: userMessage)
        KodaLogger.logEvent(category: "Learning", event: "words_generated",
                            metadata: ["scene": safeName, "count": "\(wordCount)"])
        return try parseWordList(raw)
    }

    // MARK: - Scene image generation

    /// Generate a labeled educational scene image with vocabulary baked in.
    func generateSceneImage(sceneName: String, words: [(english: String, mandarin: String, ipa: String)]) async throws -> Data {
        let safeName = InputSanitiser.sanitise(sceneName, maxLength: 200)

        // Deduplicate by lowercased English word
        var seen = Set<String>()
        var uniqueWords: [(english: String, mandarin: String, ipa: String)] = []
        for w in words.prefix(8) {
            let key = w.english.lowercased()
            if !seen.contains(key) {
                seen.insert(key)
                uniqueWords.append(w)
            }
        }

        var wordLines = ""
        for w in uniqueWords {
            wordLines += "  - \(w.english) / \(w.mandarin) [\(w.ipa)]\n"
        }

        let wordCount = uniqueWords.count
        let prompt = """
        Create a cheerful, colorful educational illustration poster for learning English vocabulary, \
        in the style of a children's picture dictionary or visual vocabulary guide.

        Scene: "\(safeName)"

        CRITICAL REQUIREMENT: The image MUST contain EXACTLY \(wordCount) labelled vocabulary words. \
        Every single word listed below MUST appear as a visible text label in the image. \
        Do NOT skip any word. Do NOT add extra words not in this list.

        Each label MUST show all 3 lines:
        1. The English word (large, bold, uppercase)
        2. The Chinese translation (中文) directly below
        3. IPA pronunciation in [brackets] below that

        Here are the \(wordCount) words — ALL must appear:
        \(wordLines)

        Style guidelines:
        - Draw the item/object for each word clearly, with a label pointing to it
        - Warm, vibrant cartoon/illustration style (like a children's educational poster)
        - Include a title banner at the top
        - Space the \(wordCount) labels evenly across the image so none overlap
        - Clear, large, readable text — legibility is the #1 priority
        - Portrait/vertical orientation optimized for mobile phone viewing
        - VERIFY: count the labels — there must be exactly \(wordCount)
        """
        return try await api.generateImage(prompt: prompt)
    }

    // MARK: - Private parsing

    private func parseWordList(_ json: String) throws -> [Word] {
        // Strip accidental markdown fences if present
        let cleaned = json
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let data = cleaned.data(using: .utf8) else {
            throw APIError.decodingFailed("Could not encode JSON string as UTF-8")
        }

        let dtos = try JSONDecoder().decode([WordDTO].self, from: data)

        // Deduplicate by lowercased English word
        var seen = Set<String>()
        var unique: [Word] = []
        for dto in dtos {
            let key = dto.english.lowercased()
            if !seen.contains(key) {
                seen.insert(key)
                unique.append(dto.toWord())
            }
        }
        return unique
    }
}

// MARK: - DTO

private struct WordDTO: Decodable {
    let english: String
    let ipa: String?
    let partOfSpeech: String?
    let definition: String
    let mandarin: String
    let pinyin: String?
    let exampleDaily: String?
    let exampleDailyZh: String?
    let exampleWork: String?
    let exampleWorkZh: String?
    let positionX: Double?
    let positionY: Double?
    let rootHighlight: String?
    let wordPrefix: String?
    let wordSuffix: String?
    let wordFamily: [String]?

    func toWord() -> Word {
        let pos = PartOfSpeech(rawValue: partOfSpeech ?? "") ?? .noun
        let w = Word(
            english:       english,
            ipa:           ipa ?? "",
            partOfSpeech:  pos,
            definition:    definition,
            mandarin:      mandarin,
            pinyin:        pinyin ?? "",
            exampleDaily:  exampleDaily ?? "",
            exampleDailyZh: exampleDailyZh ?? "",
            exampleWork:   exampleWork ?? "",
            exampleWorkZh: exampleWorkZh ?? "",
            positionX:     positionX ?? 0.5,
            positionY:     positionY ?? 0.5,
            wordFamily:    wordFamily ?? []
        )
        w.rootHighlight = rootHighlight
        w.wordPrefix    = wordPrefix
        w.wordSuffix    = wordSuffix
        return w
    }
}
