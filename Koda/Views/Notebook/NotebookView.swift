import SwiftUI
import SwiftData
import AVFoundation

/// Notebook with two clear sections:
/// - Vocabulary: all words you've been exposed to (browse/reference)
/// - Review: words needing spaced-repetition practice with spelling test
struct NotebookView: View {
    @Query(sort: \NotebookEntry.addedAt, order: .reverse) private var entries: [NotebookEntry]
    @Query private var allWords: [Word]
    @Environment(\.modelContext) private var modelContext

    @State private var selectedTab: NotebookTab = .vocabulary
    @State private var searchText = ""
    @State private var tts = TTSService()
    @State private var showReviewSession = false

    enum NotebookTab: String, CaseIterable {
        case vocabulary = "Vocabulary"
        case review = "Review"
    }

    // MARK: - Computed

    private var uniqueLearnedWords: [Word] {
        let notebookWordIds = Set(entries.map(\.wordId))
        let wordsWithStats = allWords.filter {
            $0.timesSeenInScene > 0 || $0.timesCorrectInDragDrop > 0 || notebookWordIds.contains($0.id)
        }
        var seen = Set<String>()
        return wordsWithStats.filter {
            let key = $0.english.lowercased()
            if seen.contains(key) { return false }
            seen.insert(key)
            return true
        }
    }

    private var searchedWords: [Word] {
        if searchText.isEmpty { return uniqueLearnedWords }
        let query = searchText.lowercased()
        return uniqueLearnedWords.filter {
            $0.english.lowercased().contains(query) ||
            $0.mandarin.contains(query)
        }
    }

    private var dueEntries: [NotebookEntry] {
        entries.filter { $0.isDueForReview }
    }

    private var masteredEntries: [NotebookEntry] {
        entries.filter { $0.leitnerBox >= 5 }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Tab picker
                Picker("", selection: $selectedTab) {
                    ForEach(NotebookTab.allCases, id: \.self) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)

                switch selectedTab {
                case .vocabulary:
                    vocabularyTab
                case .review:
                    reviewTab
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Notebook")
            .searchable(text: $searchText, prompt: "Search words...")
            .navigationDestination(isPresented: $showReviewSession) {
                NotebookReviewView(entries: dueEntries)
            }
        }
    }

    // MARK: - Vocabulary Tab

    private var vocabularyTab: some View {
        Group {
            if searchedWords.isEmpty {
                emptyState(
                    icon: "book.closed",
                    title: "No words yet",
                    subtitle: "Words you learn will appear here.\nStart a lesson to build your vocabulary!"
                )
            } else {
                List {
                    Section {
                        ForEach(searchedWords) { word in
                            vocabularyRow(word)
                        }
                    } header: {
                        Text("\(searchedWords.count) words")
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
    }

    private func vocabularyRow(_ word: Word) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(word.english)
                        .font(.subheadline.bold())
                    Text(word.ipa)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(word.partOfSpeech.rawValue)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(.orange)
                        .clipShape(Capsule())
                }
                Text(word.mandarin)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(word.definition)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 6) {
                Button {
                    tts.speak(word.english, language: .english)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .frame(width: 32, height: 32)
                        .background(Color.orange.opacity(0.1))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)

                Button {
                    tts.speak(word.mandarin, language: .mandarin)
                } label: {
                    Text("zh")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.orange)
                        .frame(width: 32, height: 32)
                        .background(Color.orange.opacity(0.1))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Review Tab

    private var reviewTab: some View {
        VStack(spacing: 0) {
            // Stats bar
            HStack(spacing: 0) {
                reviewStatTile(
                    value: "\(dueEntries.count)",
                    label: "Due Now",
                    icon: "clock.arrow.circlepath",
                    color: .orange
                )
                reviewStatTile(
                    value: "\(entries.count - masteredEntries.count - dueEntries.count)",
                    label: "In Progress",
                    icon: "arrow.triangle.2.circlepath",
                    color: .blue
                )
                reviewStatTile(
                    value: "\(masteredEntries.count)",
                    label: "Mastered",
                    icon: "star.fill",
                    color: .green
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            if entries.isEmpty {
                emptyState(
                    icon: "checkmark.circle",
                    title: "Nothing to review",
                    subtitle: "Words you get wrong in quizzes will appear here for spaced repetition practice."
                )
            } else {
                // Start Review CTA
                if !dueEntries.isEmpty {
                    Button {
                        showReviewSession = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "pencil.line")
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Start Review")
                                    .font(.headline)
                                Text("\(dueEntries.count) word\(dueEntries.count == 1 ? "" : "s") due — spell & advance")
                                    .font(.caption)
                                    .opacity(0.85)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.bold())
                                .opacity(0.7)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 14)
                        .background(
                            LinearGradient(
                                colors: [.orange, .orange.opacity(0.85)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
                }

                // Review word list
                reviewWordList
            }
        }
    }

    private var reviewWordList: some View {
        let searchedEntries: [NotebookEntry] = {
            if searchText.isEmpty { return entries }
            let query = searchText.lowercased()
            return entries.filter {
                $0.wordEnglish.lowercased().contains(query) ||
                $0.wordMandarin.contains(query)
            }
        }()

        return List {
            if !searchedEntries.filter(\.isDueForReview).isEmpty {
                Section {
                    ForEach(searchedEntries.filter(\.isDueForReview)) { entry in
                        reviewRow(entry)
                    }
                } header: {
                    Text("Due for Review")
                }
            }

            let upcoming = searchedEntries.filter { !$0.isDueForReview && $0.leitnerBox < 5 }
            if !upcoming.isEmpty {
                Section {
                    ForEach(upcoming) { entry in
                        reviewRow(entry)
                    }
                } header: {
                    Text("Upcoming")
                }
            }

            let mastered = searchedEntries.filter { $0.leitnerBox >= 5 }
            if !mastered.isEmpty {
                Section {
                    ForEach(mastered) { entry in
                        reviewRow(entry)
                    }
                } header: {
                    Text("Mastered")
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func reviewRow(_ entry: NotebookEntry) -> some View {
        HStack(spacing: 12) {
            leitnerBadge(box: entry.leitnerBox)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(entry.wordEnglish)
                        .font(.subheadline.bold())
                    if !entry.wordIPA.isEmpty {
                        Text(entry.wordIPA)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(entry.wordMandarin)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if entry.leitnerBox >= 5 {
                    Text("Mastered")
                        .font(.caption2)
                        .foregroundStyle(.green)
                } else if entry.isDueForReview {
                    Text("Due for review")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                } else {
                    Text("Next: \(entry.nextReviewDate, style: .relative)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer()

            Button {
                tts.speak(entry.wordEnglish, language: .english)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.callout)
                    .foregroundStyle(.orange)
                    .frame(width: 36, height: 36)
                    .background(Color.orange.opacity(0.1))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }

    // MARK: - Shared components

    private func reviewStatTile(value: String, label: String, icon: String, color: Color) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption2)
                    .foregroundStyle(color)
                Text(value)
                    .font(.title3.bold())
            }
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func leitnerBadge(box: Int) -> some View {
        let color: Color = switch box {
        case 1: .red
        case 2: .orange
        case 3: .yellow
        case 4: .blue
        default: .green
        }

        return VStack(spacing: 2) {
            Text("\(box)")
                .font(.caption2.bold())
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(color)
                .clipShape(RoundedRectangle(cornerRadius: 6))
            Text("Box")
                .font(.system(size: 8))
                .foregroundStyle(.tertiary)
        }
    }

    private func emptyState(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: icon)
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            VStack(spacing: 6) {
                Text(title)
                    .font(.title3.bold())
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(32)
    }
}
