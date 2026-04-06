import Foundation
import SwiftData

/// Manages the Leitner 5-box spaced repetition system for the Notebook.
final class SpacedRepetitionEngine {

    // MARK: - Due words

    /// Returns all notebook entries due for review today, sorted by box (lower boxes first).
    func dueEntries(from entries: [NotebookEntry]) -> [NotebookEntry] {
        entries
            .filter { $0.isDueForReview }
            .sorted { $0.leitnerBox < $1.leitnerBox }
    }

    /// Returns entries due specifically for the weekly mastery check (box 5).
    func masteredEntriesDueForCheck(from entries: [NotebookEntry]) -> [NotebookEntry] {
        entries.filter { $0.leitnerBox == 5 && $0.isDueForReview }
    }

    // MARK: - Record review result

    func record(entry: NotebookEntry, correct: Bool) {
        entry.recordReview(correct: correct)
    }

    // MARK: - Add to notebook

    /// Insert a new notebook entry if the word isn't already tracked.
    func addToNotebook(
        word: Word,
        reason: AddedReason,
        existingEntries: [NotebookEntry],
        context: ModelContext
    ) {
        let alreadyExists = existingEntries.contains { $0.wordId == word.id }
        guard !alreadyExists else { return }

        let entry = NotebookEntry(
            wordId: word.id,
            wordEnglish: word.english,
            wordMandarin: word.mandarin,
            wordIPA: word.ipa,
            addedReason: reason
        )
        context.insert(entry)
    }

    // MARK: - Stats

    struct NotebookStats {
        let totalEntries: Int
        let dueToday: Int
        let masteredCount: Int
        let boxDistribution: [Int: Int]  // box number → count
    }

    func stats(from entries: [NotebookEntry]) -> NotebookStats {
        var dist = [Int: Int]()
        for entry in entries {
            dist[entry.leitnerBox, default: 0] += 1
        }
        return NotebookStats(
            totalEntries:    entries.count,
            dueToday:        dueEntries(from: entries).count,
            masteredCount:   dist[5, default: 0],
            boxDistribution: dist
        )
    }
}
