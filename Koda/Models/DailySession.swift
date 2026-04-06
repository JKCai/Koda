import Foundation
import SwiftData

/// Records activity for a single calendar day.
@Model
final class DailySession {
    var id: UUID
    var date: Date              // Normalised to midnight (start of day)
    var wordsLearned: Int
    var wordsReviewed: Int
    var totalMinutes: Int
    var energyUsed: Int
    var completedUnitIds: [UUID]

    // Supabase sync
    var supabaseId: String?

    init(date: Date = Date()) {
        self.id = UUID()
        self.date = Calendar.current.startOfDay(for: date)
        self.wordsLearned = 0
        self.wordsReviewed = 0
        self.totalMinutes = 0
        self.energyUsed = 0
        self.completedUnitIds = []
    }

    var hasActivity: Bool { wordsLearned > 0 || wordsReviewed > 0 }
}
