import SwiftUI
import SwiftData

/// Step 4 — Fill-in-the-blank typing test.
/// Shows a sentence with a missing word; user types the answer.
struct FillBlankTestView: View {
    let unit: LearningUnit
    let themeColor: Color
    let onFinished: (_ correctCount: Int) -> Void

    @Environment(\.modelContext) private var modelContext
    @FocusState private var isFieldFocused: Bool

    @State private var questions: [FillBlankQuestion] = []
    @State private var currentIndex = 0
    @State private var userInput = ""
    @State private var isRevealed = false
    @State private var correctCount = 0

    private var current: FillBlankQuestion? {
        questions.indices.contains(currentIndex) ? questions[currentIndex] : nil
    }
    private var progress: Double {
        questions.isEmpty ? 1 : Double(currentIndex) / Double(questions.count)
    }
    private var isCorrect: Bool {
        guard let q = current else { return false }
        return userInput.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() == q.answer.lowercased()
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 8) {
                ProgressView(value: progress)
                    .tint(themeColor)
                HStack {
                    Text("Type the missing word")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(currentIndex + 1)/\(questions.count)")
                        .font(.caption.bold())
                        .foregroundStyle(themeColor)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 8)

            if let q = current {
                ScrollView {
                    VStack(spacing: 20) {
                        // Sentence card
                        VStack(spacing: 12) {
                            Text(q.sentenceWithBlank)
                                .font(.body)
                                .lineSpacing(4)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 8)

                            // Hint
                            HStack(spacing: 6) {
                                Text(q.mandarin)
                                    .font(.subheadline.bold())
                                Text("·")
                                    .foregroundStyle(.tertiary)
                                Text(q.ipa)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(20)
                        .frame(maxWidth: .infinity)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))

                        // Text field
                        VStack(spacing: 8) {
                            TextField("Type the word…", text: $userInput)
                                .font(.title3.bold())
                                .multilineTextAlignment(.center)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding(14)
                                .background(Color(.systemGray6))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(
                                            isRevealed ? (isCorrect ? Color.green : Color.red) : Color(.systemGray4),
                                            lineWidth: isRevealed ? 2 : 1
                                        )
                                )
                                .focused($isFieldFocused)
                                .disabled(isRevealed)
                                .onSubmit { checkAnswer() }

                            if isRevealed && !isCorrect {
                                HStack(spacing: 6) {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.red)
                                    Text("Correct answer: **\(q.answer)**")
                                        .font(.subheadline)
                                }
                                .transition(.opacity)
                            }

                            if isRevealed && isCorrect {
                                HStack(spacing: 6) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.green)
                                    Text("Correct!")
                                        .font(.subheadline.bold())
                                        .foregroundStyle(.green)
                                }
                                .transition(.opacity)
                            }
                        }

                        // Action buttons
                        if !isRevealed {
                            HStack(spacing: 12) {
                                Button {
                                    checkAnswer()
                                } label: {
                                    Text("Check")
                                        .font(.headline)
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .background(userInput.isEmpty ? Color.gray : themeColor)
                                        .clipShape(RoundedRectangle(cornerRadius: 14))
                                }
                                .disabled(userInput.isEmpty)

                                Button {
                                    revealAnswer()
                                } label: {
                                    Text("Show")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 14)
                                        .background(Color(.systemGray6))
                                        .clipShape(RoundedRectangle(cornerRadius: 14))
                                }
                            }
                        } else {
                            Button(action: next) {
                                Text(currentIndex < questions.count - 1 ? "Next →" : "Finish")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(themeColor)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                }
            } else {
                Spacer()
            }
        }
        .background(Color(.systemBackground))
        .navigationTitle("Fill the Blank")
        .navigationBarTitleDisplayMode(.inline)
        .animation(.easeInOut(duration: 0.2), value: isRevealed)
        .onAppear {
            buildQuestions()
            isFieldFocused = true
        }
    }

    // MARK: - Logic

    private func checkAnswer() {
        guard !userInput.isEmpty else { return }
        isRevealed = true
        if isCorrect {
            correctCount += 1
        } else if let q = current, let word = unit.words.first(where: { $0.english.lowercased() == q.answer.lowercased() }) {
            addToNotebook(word: word)
        }
    }

    private func revealAnswer() {
        isRevealed = true
        if let q = current, let word = unit.words.first(where: { $0.english.lowercased() == q.answer.lowercased() }) {
            addToNotebook(word: word)
        }
    }

    private func next() {
        if currentIndex < questions.count - 1 {
            currentIndex += 1
            userInput = ""
            isRevealed = false
            isFieldFocused = true
        } else {
            onFinished(correctCount)
        }
    }

    private var availableWords: [Word] {
        if unit.imageData2 == nil {
            return unit.words.filter { $0.imageGroup == 1 }
        }
        return unit.words
    }

    private func buildQuestions() {
        questions = availableWords.shuffled().compactMap { word in
            // Use the daily example sentence, replace the word with a blank
            let sentence = word.exampleDaily
            guard !sentence.isEmpty else { return nil }

            let blank = sentence.replacingOccurrences(
                of: word.english,
                with: "______",
                options: .caseInsensitive
            )
            // Only use if replacement actually happened
            guard blank != sentence else {
                // Try matching just the lowercase word
                let pattern = "\\b\(NSRegularExpression.escapedPattern(for: word.english))\\b"
                if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) {
                    let range = NSRange(sentence.startIndex..., in: sentence)
                    let replaced = regex.stringByReplacingMatches(in: sentence, range: range, withTemplate: "______")
                    if replaced != sentence {
                        return FillBlankQuestion(
                            sentenceWithBlank: replaced,
                            answer: word.english,
                            mandarin: word.mandarin,
                            ipa: word.ipa
                        )
                    }
                }
                return nil
            }

            return FillBlankQuestion(
                sentenceWithBlank: blank,
                answer: word.english,
                mandarin: word.mandarin,
                ipa: word.ipa
            )
        }

        // Fallback: if no good sentences, use definitions
        if questions.count < 3 {
            questions = availableWords.shuffled().prefix(10).map { word in
                FillBlankQuestion(
                    sentenceWithBlank: "The word meaning \"\(word.definition)\" is ______",
                    answer: word.english,
                    mandarin: word.mandarin,
                    ipa: word.ipa
                )
            }
        }
    }

    private func addToNotebook(word: Word) {
        let entry = NotebookEntry(
            wordId: word.id,
            wordEnglish: word.english,
            wordMandarin: word.mandarin,
            addedReason: .dragDropError
        )
        modelContext.insert(entry)
        try? modelContext.save()
    }
}

// MARK: - Question model

private struct FillBlankQuestion {
    let sentenceWithBlank: String
    let answer: String
    let mandarin: String
    let ipa: String
}
