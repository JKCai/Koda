import SwiftUI
import SwiftData

/// Step 3 — Tap-to-match word exercise.
/// Shows definitions as cards; user taps a word from the bank, then taps the matching definition.
/// Replaces drag-and-drop (unreliable on simulator/some devices).
struct DragDropTestView: View {
    let unit: LearningUnit
    let scene: KodaScene
    let themeColor: Color
    let onFinished: (_ firstAttemptCorrect: Int) -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var matchedWordIds: Set<UUID> = []
    @State private var selectedWordId: UUID?
    @State private var flashCorrect: UUID?
    @State private var flashWrong: UUID?
    @State private var firstAttemptCorrect = 0
    @State private var attemptedWordIds: Set<UUID> = []
    @State private var revealedHints: Set<UUID> = []
    @State private var shuffledWordIds: [UUID] = []

    private var words: [Word] {
        // Only test words the user has seen — image group 1 if image 2 isn't ready
        if unit.imageData2 == nil {
            return unit.words.filter { $0.imageGroup == 1 }
        }
        return unit.words
    }
    private var unmatchedWords: [Word] { words.filter { !matchedWordIds.contains($0.id) } }
    private var progress: Double {
        words.isEmpty ? 1 : Double(matchedWordIds.count) / Double(words.count)
    }

    /// Word bank in stable shuffled order, filtered to unmatched only.
    private var bankWords: [Word] {
        let unmatchedIds = Set(unmatchedWords.map(\.id))
        return shuffledWordIds
            .filter { unmatchedIds.contains($0) }
            .prefix(8)
            .compactMap { id in words.first { $0.id == id } }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 8) {
                ProgressView(value: progress)
                    .tint(themeColor)
                HStack {
                    Text("Match each word to its meaning")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(matchedWordIds.count)/\(words.count)")
                        .font(.caption.bold())
                        .foregroundStyle(themeColor)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 8)

            // Definition cards
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(unmatchedWords.prefix(5)) { word in
                        definitionCard(word)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
            }

            Divider()

            // Word bank
            VStack(alignment: .leading, spacing: 8) {
                Text("Tap a word, then tap its meaning above")
                    .font(.caption)
                    .foregroundStyle(.tertiary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(bankWords) { word in
                            wordChip(word)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Color(.secondarySystemGroupedBackground))

            // Skip button
            Button {
                skipRemaining()
            } label: {
                Text("Skip remaining")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 12)
        }
        .background(Color(.systemBackground))
        .navigationTitle("Word Match")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if shuffledWordIds.isEmpty {
                shuffledWordIds = words.map(\.id).shuffled()
            }
        }
        .onChange(of: matchedWordIds) { _, new in
            if new.count == words.count {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    onFinished(firstAttemptCorrect)
                }
            }
        }
    }

    // MARK: - Definition card

    private func definitionCard(_ word: Word) -> some View {
        let isFlashingCorrect = flashCorrect == word.id
        let isFlashingWrong = flashWrong == word.id

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(word.definition)
                    .font(.subheadline)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                if revealedHints.contains(word.id) {
                    Text(word.mandarin)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .transition(.opacity)
                }
            }
            Spacer()
            if isFlashingCorrect {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.title3)
            } else if isFlashingWrong {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.red)
                    .font(.title3)
            } else {
                HStack(spacing: 8) {
                    if !revealedHints.contains(word.id) {
                        Button {
                            withAnimation { _ = revealedHints.insert(word.id) }
                        } label: {
                            Image(systemName: "lightbulb")
                                .font(.caption)
                                .foregroundStyle(.orange)
                                .padding(6)
                                .background(Color.orange.opacity(0.1))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    if selectedWordId != nil {
                        Image(systemName: "arrow.left.circle")
                            .foregroundStyle(themeColor.opacity(0.5))
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground(correct: isFlashingCorrect, wrong: isFlashingWrong))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(cardBorder(correct: isFlashingCorrect, wrong: isFlashingWrong), lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            if selectedWordId != nil {
                handleDefinitionTap(word)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isFlashingCorrect)
        .animation(.easeInOut(duration: 0.2), value: isFlashingWrong)
    }

    // MARK: - Word chip

    private func wordChip(_ word: Word) -> some View {
        let isSelected = selectedWordId == word.id

        return Button {
            withAnimation(.spring(response: 0.25)) {
                selectedWordId = isSelected ? nil : word.id
            }
        } label: {
            Text(word.english)
                .font(.subheadline.bold())
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(isSelected ? themeColor : Color(.systemGray5))
                .foregroundStyle(isSelected ? .white : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Card styling helpers

    private func cardBackground(correct: Bool, wrong: Bool) -> Color {
        if correct { return Color.green.opacity(0.1) }
        if wrong { return Color.red.opacity(0.1) }
        return Color(.secondarySystemGroupedBackground)
    }

    private func cardBorder(correct: Bool, wrong: Bool) -> Color {
        if correct { return .green }
        if wrong { return .red }
        return Color(.systemGray5)
    }

    // MARK: - Logic

    private func handleDefinitionTap(_ targetWord: Word) {
        guard let selectedId = selectedWordId else { return }

        if selectedId == targetWord.id {
            // Correct match
            flashCorrect = targetWord.id
            if !attemptedWordIds.contains(selectedId) {
                firstAttemptCorrect += 1
            }
            targetWord.timesCorrectInDragDrop += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                withAnimation { matchedWordIds.insert(targetWord.id) }
                flashCorrect = nil
                selectedWordId = nil
            }
        } else {
            // Wrong match
            flashWrong = targetWord.id
            attemptedWordIds.insert(selectedId)
            if let draggedWord = words.first(where: { $0.id == selectedId }) {
                draggedWord.timesIncorrectInDragDrop += 1
                addToNotebook(word: draggedWord)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                flashWrong = nil
                selectedWordId = nil
            }
        }
        try? modelContext.save()
    }

    private func skipRemaining() {
        for word in unmatchedWords {
            addToNotebook(word: word)
        }
        try? modelContext.save()
        onFinished(firstAttemptCorrect)
    }

    private func addToNotebook(word: Word) {
        let entry = NotebookEntry(
            wordId: word.id,
            wordEnglish: word.english,
            wordMandarin: word.mandarin,
            addedReason: .dragDropError
        )
        modelContext.insert(entry)
    }
}
