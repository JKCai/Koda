import Foundation
import SwiftData

@Model
final class UserProfile {
    var id: UUID
    var displayName: String
    var profileImageData: Data?
    var createdAt: Date

    // MARK: - Streak
    var currentStreak: Int
    var longestStreak: Int
    var lastActivityDate: Date?
    var streakFreezes: Int        // Available freeze tokens

    // MARK: - Progress
    var totalWordsLearned: Int
    var totalSessionsCompleted: Int
    var dailyGoalWords: Int       // Configurable: 10 or 20
    var vocabularyLevel: Int      // 1–10, controls word difficulty in generation

    // MARK: - Subscription (embedded; see UserSubscription)
    var subscriptionTierRaw: String
    var energy: Int
    var maxEnergy: Int
    var lastEnergyRegenDate: Date
    var subscriptionExpirationDate: Date?
    var adsEnabled: Bool
    var offlineEnabled: Bool

    // MARK: - Settings
    var studyReminderTime: Date    // Time for daily notification
    var studyReminderEnabled: Bool
    var streakWarningEnabled: Bool

    // MARK: - Promo
    var promoCodeRedeemed: String?

    // MARK: - Supabase
    var supabaseUserId: String?
    var lastSyncedAt: Date?

    init(
        id: UUID = UUID(),
        displayName: String = "Learner"
    ) {
        self.id = id
        self.displayName = displayName
        self.createdAt = Date()
        self.currentStreak = 0
        self.longestStreak = 0
        self.streakFreezes = 2
        self.totalWordsLearned = 0
        self.totalSessionsCompleted = 0
        self.dailyGoalWords = 20
        self.vocabularyLevel = 5
        // Free tier defaults
        self.subscriptionTierRaw = SubscriptionTier.free.rawValue
        self.energy = 5
        self.maxEnergy = 5
        self.lastEnergyRegenDate = Date()
        self.adsEnabled = true
        self.offlineEnabled = false
        // Default study reminder at 8:00 AM
        var components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        components.hour = 8
        components.minute = 0
        self.studyReminderTime = Calendar.current.date(from: components) ?? Date()
        self.studyReminderEnabled = true
        self.streakWarningEnabled = true
    }

    var subscriptionTier: SubscriptionTier {
        get { SubscriptionTier(rawValue: subscriptionTierRaw) ?? .free }
        set {
            subscriptionTierRaw = newValue.rawValue
            // Update energy cap when tier changes
            switch newValue {
            case .free:
                maxEnergy = 5
                adsEnabled = true
                offlineEnabled = false
                streakFreezes = min(streakFreezes, 2)
            case .pro:
                maxEnergy = 999
                adsEnabled = false
                offlineEnabled = true
            }
        }
    }

    var isPro: Bool { subscriptionTier == .pro }
}

enum SubscriptionTier: String, Codable {
    case free
    case pro
}
