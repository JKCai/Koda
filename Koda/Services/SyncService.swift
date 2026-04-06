import Foundation
import Supabase

/// Syncs local SwiftData records to/from Supabase.
/// Operates on a background Task — never blocks the UI.
@Observable
final class SyncService {

    private let client: SupabaseClient
    private(set) var isSyncing = false
    private(set) var lastSyncError: String?

    init() {
        self.client = SupabaseManager.shared
    }

    // MARK: - Auth

    func signInAnonymously() async throws {
        try await client.auth.signInAnonymously()
    }

    var currentUserId: String? {
        client.auth.currentUser?.id.uuidString
    }

    // MARK: - Profile sync

    func upsertProfile(_ profile: UserProfile) async {
        guard let userId = currentUserId else { return }
        isSyncing = true
        defer { isSyncing = false }

        do {
            let dto = ProfileDTO(from: profile, userId: userId)
            try await client
                .from("user_profiles")
                .upsert(dto)
                .execute()
            lastSyncError = nil
        } catch {
            lastSyncError = error.localizedDescription
            KodaLogger.logEvent(category: "Sync", event: "sync_failed", severity: .error, metadata: [
                "table": "user_profiles",
                "error": error.localizedDescription
            ])
        }
    }

    // MARK: - Notebook sync

    func upsertNotebookEntry(_ entry: NotebookEntry) async {
        isSyncing = true
        defer { isSyncing = false }
        do {
            let dto = NotebookEntryDTO(from: entry)
            try await client
                .from("notebook_entries")
                .upsert(dto)
                .execute()
        } catch {
            lastSyncError = error.localizedDescription
            KodaLogger.logEvent(category: "Sync", event: "sync_failed", severity: .error, metadata: [
                "table": "notebook_entries",
                "error": error.localizedDescription
            ])
        }
    }

    func fetchNotebookEntries(userId: String) async throws -> [NotebookEntryDTO] {
        try await client
            .from("notebook_entries")
            .select()
            .eq("user_id", value: userId)
            .execute()
            .value
    }
}

// MARK: - DTOs (must match Supabase table column names)

struct ProfileDTO: Codable {
    let id: String
    let displayName: String
    let currentStreak: Int
    let longestStreak: Int
    let totalWordsLearned: Int
    let subscriptionTier: String
    let energy: Int
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case displayName    = "display_name"
        case currentStreak  = "current_streak"
        case longestStreak  = "longest_streak"
        case totalWordsLearned = "total_words_learned"
        case subscriptionTier  = "subscription_tier"
        case energy
        case updatedAt      = "updated_at"
    }

    init(from profile: UserProfile, userId: String) {
        id               = userId
        displayName      = profile.displayName
        currentStreak    = profile.currentStreak
        longestStreak    = profile.longestStreak
        totalWordsLearned = profile.totalWordsLearned
        subscriptionTier = profile.subscriptionTierRaw
        energy           = profile.energy
        updatedAt        = ISO8601DateFormatter().string(from: Date())
    }
}

struct NotebookEntryDTO: Codable {
    let id: String
    let wordId: String
    let wordEnglish: String
    let wordMandarin: String
    let leitnerBox: Int
    let nextReviewDate: String
    let correctCount: Int
    let incorrectCount: Int
    let addedAt: String
    let addedReason: String

    enum CodingKeys: String, CodingKey {
        case id
        case wordId         = "word_id"
        case wordEnglish    = "word_english"
        case wordMandarin   = "word_mandarin"
        case leitnerBox     = "leitner_box"
        case nextReviewDate = "next_review_date"
        case correctCount   = "correct_count"
        case incorrectCount = "incorrect_count"
        case addedAt        = "added_at"
        case addedReason    = "added_reason"
    }

    init(from entry: NotebookEntry) {
        let fmt = ISO8601DateFormatter()
        id              = entry.id.uuidString
        wordId          = entry.wordId.uuidString
        wordEnglish     = entry.wordEnglish
        wordMandarin    = entry.wordMandarin
        leitnerBox      = entry.leitnerBox
        nextReviewDate  = fmt.string(from: entry.nextReviewDate)
        correctCount    = entry.correctCount
        incorrectCount  = entry.incorrectCount
        addedAt         = fmt.string(from: entry.addedAt)
        addedReason     = entry.addedReasonRaw
    }
}
