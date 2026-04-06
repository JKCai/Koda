import Foundation
import SwiftData

/// Represents a learning scene within a World.
/// Named `KodaScene` to avoid collision with SwiftUI's `Scene` protocol.
@Model
final class KodaScene {
    var id: UUID
    var name: String
    var sceneDescription: String
    var order: Int
    var sceneTypeRaw: String   // Backed by SceneType enum
    var isUnlocked: Bool
    var stars: Int             // 0–3 based on quiz performance

    /// URL string pointing to AI-generated scene image (remote).
    var imageURLString: String?
    /// Locally cached image data.
    var imageData: Data?

    @Relationship(deleteRule: .cascade)
    var units: [LearningUnit]

    // Supabase sync
    var supabaseId: String?
    var lastSyncedAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        sceneDescription: String,
        order: Int,
        sceneType: SceneType = .standard,
        isUnlocked: Bool = false
    ) {
        self.id = id
        self.name = name
        self.sceneDescription = sceneDescription
        self.order = order
        self.sceneTypeRaw = sceneType.rawValue
        self.isUnlocked = isUnlocked
        self.stars = 0
        self.units = []
    }

    var sceneType: SceneType {
        get { SceneType(rawValue: sceneTypeRaw) ?? .standard }
        set { sceneTypeRaw = newValue.rawValue }
    }

    var isCompleted: Bool {
        !units.isEmpty && units.allSatisfy { $0.isCompleted }
    }

    var totalWords: Int {
        units.reduce(0) { $0 + $1.words.count }
    }
}

extension KodaScene: Hashable {
    static func == (lhs: KodaScene, rhs: KodaScene) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

enum SceneType: String, Codable, CaseIterable {
    /// Standard visual scene with word bubbles + drag-drop + quiz.
    case standard
    /// Australian slang game with appropriateness meter.
    case slang
    /// Face/character → actor name matching (movies, sports).
    case nameMatch
    /// Logo → brand name matching (cars).
    case logoMatch
    /// Abstract / definition-based (no scene image required).
    case abstractDefinition
}
