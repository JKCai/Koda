import Foundation
import SwiftData

@Model
final class World {
    var id: UUID
    var name: String
    var emoji: String
    var themeDescription: String
    var order: Int
    var isUnlocked: Bool
    var requiredProTier: Bool  // true = only unlocked for Pro users simultaneously

    @Relationship(deleteRule: .cascade)
    var scenes: [KodaScene]

    // Supabase sync
    var supabaseId: String?
    var lastSyncedAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        emoji: String,
        themeDescription: String,
        order: Int,
        isUnlocked: Bool = false,
        requiredProTier: Bool = false
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.themeDescription = themeDescription
        self.order = order
        self.isUnlocked = isUnlocked
        self.requiredProTier = requiredProTier
        self.scenes = []
    }

    var totalWords: Int {
        scenes.reduce(0) { $0 + $1.units.reduce(0) { $0 + $1.words.count } }
    }

    var completedScenes: Int {
        scenes.filter { $0.isCompleted }.count
    }
}
