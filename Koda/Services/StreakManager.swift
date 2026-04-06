import Foundation
import SwiftData

/// Handles streak counting, freeze usage, and midnight rollover.
final class StreakManager {

    // MARK: - Record daily activity

    /// Call once per day when the user completes at least one learning unit.
    /// Returns the updated streak count.
    @discardableResult
    func recordActivity(profile: UserProfile, session: DailySession) -> Int {
        let today = Calendar.current.startOfDay(for: Date())

        guard let last = profile.lastActivityDate else {
            // First ever activity
            profile.currentStreak    = 1
            profile.longestStreak    = 1
            profile.lastActivityDate = today
            return 1
        }

        let lastDay = Calendar.current.startOfDay(for: last)

        if Calendar.current.isDateInToday(lastDay) {
            // Already recorded today — no change
            return profile.currentStreak
        }

        let daysBetween = Calendar.current.dateComponents([.day], from: lastDay, to: today).day ?? 0

        if daysBetween == 1 {
            // Consecutive day — extend streak
            profile.currentStreak   += 1
        } else if daysBetween > 1 {
            // Missed day(s) — try to use a streak freeze
            let freezesNeeded = daysBetween - 1
            if profile.streakFreezes >= freezesNeeded {
                profile.streakFreezes -= freezesNeeded
                profile.currentStreak += 1  // Freeze bridged the gap
            } else {
                // Streak broken
                profile.currentStreak = 1
            }
        }

        profile.longestStreak    = max(profile.longestStreak, profile.currentStreak)
        profile.lastActivityDate = today
        return profile.currentStreak
    }

    // MARK: - Streak status

    struct StreakStatus {
        let isActiveToday: Bool
        let currentStreak: Int
        let longestStreak: Int
        let availableFreezes: Int
        let willLoseStreakTomorrow: Bool
    }

    func streakStatus(for profile: UserProfile) -> StreakStatus {
        let today = Calendar.current.startOfDay(for: Date())
        let last  = profile.lastActivityDate.map { Calendar.current.startOfDay(for: $0) }
        let isActiveToday = last.map { Calendar.current.isDate($0, inSameDayAs: today) } ?? false
        let daysSince     = last.map { Calendar.current.dateComponents([.day], from: $0, to: today).day ?? 0 } ?? 99

        return StreakStatus(
            isActiveToday:        isActiveToday,
            currentStreak:        profile.currentStreak,
            longestStreak:        profile.longestStreak,
            availableFreezes:     profile.streakFreezes,
            willLoseStreakTomorrow: !isActiveToday && daysSince >= 1 && profile.streakFreezes == 0
        )
    }
}
