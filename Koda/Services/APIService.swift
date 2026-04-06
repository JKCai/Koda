import Foundation

/// Low-level HTTP client used by ContentGenerator.
/// Wraps ChatAnywhere (OpenAI-compatible) and Google AI Studio (Gemini).
final class APIService {

    // MARK: - Configuration

    struct Config {
        /// ChatAnywhere API key — loaded from Info.plist (set via Build Settings).
        static var chatAnywhereKey: String {
            Bundle.main.infoDictionary?["CHATANYWHERE_API_KEY"] as? String ?? ""
        }
        static let chatAnywhereBaseURL = "https://api.chatanywhere.org/v1"
        static let chatModel = "gpt-4o-mini"

        /// Vertex AI API key — loaded from Info.plist (set via Build Settings).
        static var vertexAPIKey: String {
            Bundle.main.infoDictionary?["GEMINI_API_KEY"] as? String ?? ""
        }
        static let imageModel = "gemini-3.1-flash-image-preview"
        static let vertexBaseURL = "https://aiplatform.googleapis.com/v1/publishers/google/models"
    }

    private let session: URLSession
    private let rateLimiter: APIRateLimiter

    init(rateLimiter: APIRateLimiter, session: URLSession = .shared) {
        self.rateLimiter = rateLimiter
        self.session = session
    }

    // MARK: - Chat (ChatAnywhere / OpenAI-compatible)

    func chatCompletion(systemPrompt: String, userMessage: String) async throws -> String {
        guard rateLimiter.canMakeChatCall else {
            KodaLogger.logEvent(category: "API", event: "rate_limit_hit", severity: .warning,
                                metadata: ["type": "chat"])
            throw RateLimitError.chatLimitReached
        }

        guard !Config.chatAnywhereKey.isEmpty else {
            KodaLogger.logEvent(category: "API", event: "api_call_failed", severity: .error,
                                metadata: ["name": "chat", "error": "API key not configured"])
            throw APIError.emptyResponse
        }

        if AbuseDetector.shared.recordCallAndCheckAbuse() {
            throw RateLimitError.chatLimitReached
        }

        guard await CostControlManager.shared.isAllowed else {
            KodaLogger.logEvent(category: "API", event: "budget_cap_reached", severity: .critical,
                                metadata: ["type": "chat"])
            throw RateLimitError.chatLimitReached
        }

        return try await PerformanceMonitor.trackAPICall(name: "chat_completion") {
            let url = URL(string: "\(Config.chatAnywhereBaseURL)/chat/completions")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(Config.chatAnywhereKey)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")

            let body: [String: Any] = [
                "model": Config.chatModel,
                "messages": [
                    ["role": "system", "content": systemPrompt],
                    ["role": "user",   "content": userMessage],
                ],
                "temperature": 0.7,
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (data, response) = try await self.session.data(for: request)
            try self.validateHTTPResponse(response, data: data)

            let decoded = try JSONDecoder().decode(OpenAIChatResponse.self, from: data)
            guard let content = decoded.choices.first?.message.content else {
                throw APIError.emptyResponse
            }

            self.rateLimiter.recordChatCall()
            await CostControlManager.shared.recordCost(CostControlManager.textCallCost)
            return content
        }
    }

    // MARK: - Image generation (Gemini Flash Image)

    func generateImage(prompt: String) async throws -> Data {
        guard rateLimiter.canMakeImageCall else {
            KodaLogger.logEvent(category: "API", event: "rate_limit_hit", severity: .warning,
                                metadata: ["type": "image"])
            throw RateLimitError.imageLimitReached
        }

        guard !Config.vertexAPIKey.isEmpty else {
            KodaLogger.logEvent(category: "API", event: "api_call_failed", severity: .error,
                                metadata: ["name": "image", "error": "API key not configured"])
            throw APIError.emptyResponse
        }

        if AbuseDetector.shared.recordCallAndCheckAbuse() {
            throw RateLimitError.imageLimitReached
        }

        guard await CostControlManager.shared.isAllowed else {
            KodaLogger.logEvent(category: "API", event: "budget_cap_reached", severity: .critical,
                                metadata: ["type": "image"])
            throw RateLimitError.imageLimitReached
        }

        return try await PerformanceMonitor.trackAPICall(name: "image_generation") {
            let urlString = "\(Config.vertexBaseURL)/\(Config.imageModel):generateContent?key=\(Config.vertexAPIKey)"
            let url = URL(string: urlString)!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.timeoutInterval = 120

            let body: [String: Any] = [
                "contents": [
                    [
                        "role": "user",
                        "parts": [
                            ["text": prompt]
                        ]
                    ]
                ],
                "generationConfig": [
                    "responseModalities": ["IMAGE"],
                ],
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (data, response) = try await self.session.data(for: request)
            try self.validateHTTPResponse(response, data: data)

            let decoded = try JSONDecoder().decode(GeminiImageResponse.self, from: data)
            guard
                let part = decoded.candidates.first?.content.parts.first(where: { $0.inlineData != nil }),
                let inlineData = part.inlineData,
                let imageData = Data(base64Encoded: inlineData.data)
            else {
                throw APIError.noImageInResponse(detail: "Gemini returned no image data.")
            }

            self.rateLimiter.recordImageCall()
            await CostControlManager.shared.recordCost(CostControlManager.imageCallCost)
            return imageData
        }
    }

    // MARK: - Helpers

    private func validateHTTPResponse(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "(empty)"
            throw APIError.httpError(statusCode: http.statusCode, body: body)
        }
    }
}

// MARK: - Response models

private struct OpenAIChatResponse: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable { let content: String }
        let message: Message
    }
    let choices: [Choice]
}

private struct GeminiImageResponse: Decodable {
    struct Candidate: Decodable {
        struct Content: Decodable {
            let parts: [Part]
        }
        let content: Content
    }
    struct Part: Decodable {
        let text: String?
        let inlineData: InlineData?
    }
    struct InlineData: Decodable {
        let mimeType: String
        let data: String
    }
    let candidates: [Candidate]
}

// MARK: - API errors

enum APIError: LocalizedError {
    case invalidResponse
    case httpError(statusCode: Int, body: String)
    case emptyResponse
    case noImageInResponse(detail: String)
    case decodingFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Received an invalid response from the server."
        case .httpError(let code, let body):
            return "Server error (HTTP \(code)): \(body)"
        case .emptyResponse:
            return "The AI returned an empty response. Please try again."
        case .noImageInResponse(let detail):
            return "Image generation returned no image data. \(detail)"
        case .decodingFailed(let detail):
            return "Failed to parse AI response: \(detail)"
        }
    }
}
