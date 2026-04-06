import Foundation
import SwiftData

@Model
final class AIReviewTracker {
    var id: UUID
    var dailyAIReviewsUsed: Int
    var lastResetDate: Date
    var totalAIReviewsAllTime: Int

    static let freeLimit = 3

    init() {
        self.id = UUID()
        self.dailyAIReviewsUsed = 0
        self.lastResetDate = Calendar.current.startOfDay(for: Date())
        self.totalAIReviewsAllTime = 0
    }

    func canReview(isProSubscriber: Bool) -> Bool {
        resetIfNewDay()
        if isProSubscriber { return true }
        return dailyAIReviewsUsed < Self.freeLimit
    }

    func remainingReviews(isProSubscriber: Bool) -> Int {
        resetIfNewDay()
        if isProSubscriber { return .max }
        return max(0, Self.freeLimit - dailyAIReviewsUsed)
    }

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
