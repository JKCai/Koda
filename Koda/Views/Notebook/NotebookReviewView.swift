import SwiftUI
import SwiftData
import AVFoundation

/// Spaced repetition review session.
/// Flow per word: hear pronunciation → see mandarin/definition → spell the English word
/// Correct spelling advances Leitner box; incorrect resets to box 1.
struct NotebookReviewView: View {
    let entries: [NotebookEntry]

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var currentIndex = 0
    @State private var phase: CardPhase = .prompt
    @State private var typedAnswer = ""
    @State private var isCorrect: Bool?
    @State private var tts = TTSService()
    @State private var results: [ReviewResult] = []
    @State private var showSummary = false
    @FocusState private var isTextFieldFocused: Bool

    enum CardPhase {
        case prompt     // Show mandarin + definition, user types spelling
        case revealed   // Show result (correct/incorrect)
    }

    private var current: NotebookEntry? {
        entries.indices.contains(currentIndex) ? entries[currentIndex] : nil
    }

    private var progress: Double {
        entries.isEmpty ? 1 : Double(currentIndex) / Double(entries.count)
    }

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            if showSummary {
                summaryView
            } else if let entry = current {
                cardView(entry)
            }
        }
        .navigationTitle("Review (\(currentIndex + 1)/\(entries.count))")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.bold())
                }
                .tint(.secondary)
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            speakCurrentWord()
        }
    }

    // MARK: - Card View

    private func cardView(_ entry: NotebookEntry) -> some View {
        VStack(spacing: 0) {
            // Progress
            ProgressView(value: progress)
                .tint(.orange)
                .padding(.horizontal, 20)
                .padding(.top, 8)

            Spacer()

            VStack(spacing: 24) {
                // Prompt card: mandarin + definition + pronunciation
                VStack(spacing: 12) {
                    // Speaker button
                    Button {
                        tts.speak(entry.wordEnglish, language: .english)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.title)
                            .foregroundStyle(.orange)
                            .frame(width: 60, height: 60)
                            .background(Color.orange.opacity(0.12))
                            .clipShape(Circle())
                    }

                    Text("Spell this word")
                        .font(.caption)
                        .foregroundStyle(.tertiary)

                    // Mandarin
                    Text(entry.wordMandarin)
                        .font(.system(size: 32, weight: .bold))

                    // IPA hint
                    if !entry.wordIPA.isEmpty {
                        Text(entry.wordIPA)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    // Look up definition from Word model if available
                    if let word = lookupWord(entry) {
                        Text(word.definition)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .padding(.horizontal, 20)

                // Spelling input
                VStack(spacing: 12) {
                    if phase == .prompt {
                        TextField("Type the English word...", text: $typedAnswer)
                            .font(.title3)
                            .multilineTextAlignment(.center)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .padding(14)
                            .background(Color(.secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(Color(.systemGray4), lineWidth: 1)
                            )
                            .focused($isTextFieldFocused)
                            .onSubmit { checkAnswer(entry) }
                            .padding(.horizontal, 20)

                        Button {
                            checkAnswer(entry)
                        } label: {
                            Text("Check")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(typedAnswer.isEmpty ? Color.gray : Color.orange)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .disabled(typedAnswer.isEmpty)
                        .padding(.horizontal, 20)
                    } else {
                        // Revealed state
                        revealedView(entry)
                    }
                }
            }

            Spacer()
        }
    }

    // MARK: - Revealed View

    private func revealedView(_ entry: NotebookEntry) -> some View {
        VStack(spacing: 16) {
            // Result indicator
            HStack(spacing: 10) {
                Image(systemName: isCorrect == true ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(isCorrect == true ? .green : .red)

                VStack(alignment: .leading, spacing: 2) {
                    if isCorrect == true {
                        Text("Correct!")
                            .font(.headline)
                            .foregroundStyle(.green)
                    } else {
                        Text("The answer is:")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(entry.wordEnglish)
                            .font(.title3.bold())
                            .foregroundStyle(.primary)
                    }
                }
                Spacer()
            }
            .padding(16)
            .background(
                (isCorrect == true ? Color.green : Color.red).opacity(0.1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))

            // What you typed (if wrong)
            if isCorrect != true {
                HStack(spacing: 6) {
                    Text("You typed:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(typedAnswer)
                        .font(.caption.bold())
                        .strikethrough()
                        .foregroundStyle(.red)
                }
            }

            // Leitner box update info
            HStack(spacing: 6) {
                Image(systemName: "arrow.right")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                if isCorrect == true {
                    Text("Advanced to Box \(min(entry.leitnerBox, 5))")
                        .font(.caption)
                        .foregroundStyle(.green)
                } else {
                    Text("Reset to Box 1")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }

            // Next button
            Button {
                advance()
            } label: {
                Text(currentIndex < entries.count - 1 ? "Next Word" : "See Results")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.orange)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding(.horizontal, 20)
    }

    // MARK: - Summary

    private var summaryView: some View {
        VStack(spacing: 28) {
            Spacer()

            // Score icon
            let correctCount = results.filter(\.correct).count
            let total = results.count
            let ratio = total > 0 ? Double(correctCount) / Double(total) : 0

            Image(systemName: ratio >= 0.8 ? "star.fill" : ratio >= 0.5 ? "hand.thumbsup.fill" : "arrow.clockwise")
                .font(.system(size: 56))
                .foregroundStyle(ratio >= 0.8 ? .yellow : ratio >= 0.5 ? .green : .orange)

            VStack(spacing: 8) {
                Text(ratio >= 0.8 ? "Excellent!" : ratio >= 0.5 ? "Good effort!" : "Keep practising!")
                    .font(.title2.bold())

                Text("\(correctCount) of \(total) spelled correctly")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            // Stats
            HStack(spacing: 0) {
                VStack(spacing: 4) {
                    Text("\(correctCount)")
                        .font(.title2.bold())
                        .foregroundStyle(.green)
                    Text("Correct")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)

                Divider().frame(height: 40)

                VStack(spacing: 4) {
                    Text("\(total - correctCount)")
                        .font(.title2.bold())
                        .foregroundStyle(.red)
                    Text("Incorrect")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)

                Divider().frame(height: 40)

                VStack(spacing: 4) {
                    Text("\(Int(ratio * 100))%")
                        .font(.title2.bold())
                        .foregroundStyle(.orange)
                    Text("Score")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.vertical, 16)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, 28)

            // Incorrect words list
            let incorrectResults = results.filter { !$0.correct }
            if !incorrectResults.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Words to practice")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)

                    ForEach(incorrectResults, id: \.word) { result in
                        HStack(spacing: 8) {
                            Text(result.word)
                                .font(.subheadline.bold())
                            Text(result.mandarin)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("Box 1")
                                .font(.caption2.bold())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(.red)
                                .clipShape(Capsule())
                        }
                    }
                }
                .padding(16)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal, 28)
            }

            Spacer()

            Button {
                dismiss()
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.orange)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 48)
        }
    }

    // MARK: - Actions

    private func speakCurrentWord() {
        guard let entry = current else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            tts.speak(entry.wordEnglish, language: .english)
        }
    }

    private func checkAnswer(_ entry: NotebookEntry) {
        isTextFieldFocused = false
        let correct = typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() == entry.wordEnglish.lowercased()

        isCorrect = correct
        entry.recordReview(correct: correct)
        try? modelContext.save()

        results.append(ReviewResult(
            word: entry.wordEnglish,
            mandarin: entry.wordMandarin,
            correct: correct
        ))

        withAnimation(.easeInOut(duration: 0.2)) {
            phase = .revealed
        }
    }

    private func advance() {
        if currentIndex < entries.count - 1 {
            currentIndex += 1
            phase = .prompt
            typedAnswer = ""
            isCorrect = nil
            isTextFieldFocused = true
            speakCurrentWord()
        } else {
            withAnimation { showSummary = true }
        }
    }

    private func lookupWord(_ entry: NotebookEntry) -> Word? {
        // We don't have @Query filtered by ID here, but we can check
        // the entry's denormalized data — definition isn't stored on NotebookEntry
        // so return nil (mandarin is already shown)
        nil
    }
}

private struct ReviewResult {
    let word: String
    let mandarin: String
    let correct: Bool
}
