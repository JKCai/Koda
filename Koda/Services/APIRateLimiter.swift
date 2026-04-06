import Foundation

/// Hard-cap enforcer for daily API quotas.
/// Resets at midnight local time.
@Observable
final class APIRateLimiter {
    // Hard caps (below free-tier limits to leave a safety buffer)
    static let dailyChatLimit  = 180   // ChatAnywhere free tier: 200
    static let dailyImageLimit = 1400  // Gemini Flash free tier: 1,500

    private(set) var chatCallsToday: Int = 0
    private(set) var imageCallsToday: Int = 0
    private var resetDate: Date = Calendar.current.startOfDay(for: Date())

    // UserDefaults keys for persistence across launches
    private let kChatCalls  = "rateLimiter.chatCallsToday"
    private let kImageCalls = "rateLimiter.imageCallsToday"
    private let kResetDate  = "rateLimiter.resetDate"

    init() {
        restore()
        resetIfNewDay()
    }

    // MARK: - Public API

    var canMakeChatCall: Bool {
        resetIfNewDay()
        return chatCallsToday < Self.dailyChatLimit
    }

    var canMakeImageCall: Bool {
        resetIfNewDay()
        return imageCallsToday < Self.dailyImageLimit
    }

    var remainingChatCalls: Int  { max(0, Self.dailyChatLimit  - chatCallsToday) }
    var remainingImageCalls: Int { max(0, Self.dailyImageLimit - imageCallsToday) }

    /// Call this every time a chat API request is made.
    func recordChatCall() {
        resetIfNewDay()
        chatCallsToday += 1
        persist()
    }

    /// Call this every time an image generation request is made.
    func recordImageCall() {
        resetIfNewDay()
        imageCallsToday += 1
        persist()
    }

    var rateLimitStatusText: String {
        "Chat: \(chatCallsToday)/\(Self.dailyChatLimit)  •  Images: \(imageCallsToday)/\(Self.dailyImageLimit)"
    }

    var chatLimitReachedMessage: String {
        """
        You've reached today's learning limit!
        New content will be available tomorrow.
        Tip: Review your Notebook — it doesn't use API calls!
        """
    }

    // MARK: - Private helpers

    @discardableResult
    private func resetIfNewDay() -> Bool {
        let todayStart = Calendar.current.startOfDay(for: Date())
        guard todayStart > resetDate else { return false }
        chatCallsToday  = 0
        imageCallsToday = 0
        resetDate = todayStart
        persist()
        return true
    }

    private func persist() {
        UserDefaults.standard.set(chatCallsToday,  forKey: kChatCalls)
        UserDefaults.standard.set(imageCallsToday, forKey: kImageCalls)
        UserDefaults.standard.set(resetDate,       forKey: kResetDate)
    }

    private func restore() {
        chatCallsToday  = UserDefaults.standard.integer(forKey: kChatCalls)
        imageCallsToday = UserDefaults.standard.integer(forKey: kImageCalls)
        resetDate = (UserDefaults.standard.object(forKey: kResetDate) as? Date)
            ?? Calendar.current.startOfDay(for: Date())
    }
}

// MARK: - Rate limit error

enum RateLimitError: LocalizedError {
    case chatLimitReached
    case imageLimitReached

    var errorDescription: String? {
        switch self {
        case .chatLimitReached:
            return "Daily content generation limit reached. Review your Notebook while you wait!"
        case .imageLimitReached:
            return "Daily image generation limit reached. Existing scenes are still available."
        }
    }
}
