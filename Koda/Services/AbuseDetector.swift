import Foundation

/// Detects and prevents abuse patterns that could run up API costs.
final class AbuseDetector {

    static let shared = AbuseDetector()

    private var recentCallTimestamps: [Date] = []
    private let lock = NSLock()

    /// Record an API call timestamp. Returns true if the user should be blocked.
    func recordCallAndCheckAbuse() -> Bool {
        lock.lock()
        defer { lock.unlock() }

        let now = Date()
        recentCallTimestamps.append(now)

        // Keep only calls from the last 5 minutes
        let fiveMinutesAgo = now.addingTimeInterval(-300)
        recentCallTimestamps.removeAll { $0 < fiveMinutesAgo }

        // More than 50 API calls in 5 minutes is suspicious
        if recentCallTimestamps.count > 50 {
            KodaLogger.logEvent(
                category: "Security",
                event: "suspicious_activity",
                severity: .critical,
                metadata: [
                    "calls_in_5min": "\(recentCallTimestamps.count)"
                ]
            )
            return true
        }
        return false
    }
}
