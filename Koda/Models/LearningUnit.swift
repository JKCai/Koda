import Foundation
import SwiftData

/// A single day's learning unit within a scene (~20 words).
@Model
final class LearningUnit {
    var id: UUID
    var order: Int          // Position within the parent scene
    var dayLabel: String    // e.g. "Day 1", "Day 2"
    var isCompleted: Bool
    var stars: Int          // 0–3
    var completedAt: Date?

    /// AI-generated labeled scene images for this unit's vocabulary (split across two images).
    var imageData: Data?
    var imageData2: Data?

    @Relationship(deleteRule: .cascade)
    var words: [Word]

    // Supabase sync
    var supabaseId: String?

    init(
        id: UUID = UUID(),
        order: Int,
        dayLabel: String,
        isCompleted: Bool = false
    ) {
        self.id = id
        self.order = order
        self.dayLabel = dayLabel
        self.isCompleted = isCompleted
        self.stars = 0
        self.words = []
    }

    /// Percentage of words learned at first attempt (used for star calculation).
    func starRating(firstAttemptCorrect: Int, total: Int) -> Int {
        guard total > 0 else { return 0 }
        let ratio = Double(firstAttemptCorrect) / Double(total)
        switch ratio {
        case 0.9...:  return 3
        case 0.7...:  return 2
        case 0.5...:  return 1
        default:       return 0
        }
    }
}
