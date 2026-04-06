import SwiftUI

/// Step 2 — Multiple-choice quiz over the unit's words.
/// 4 options per question; wrong answers are added to the Notebook.
struct QuizView: View {
    let unit: LearningUnit
    let themeColor: Color
    let onFinished: (Int) -> Void   // passes number correct on first attempt

    @Environment(\.modelContext) private var modelContext
    @State private var questions: [QuizQuestion] = []
    @State private var currentIndex = 0
    @State private var selectedOption: String? = nil
    @State private var isRevealed = false
    @State private var firstAttemptCorrect = 0
    @State private var tts = TTSService()
    private let sre = SpacedRepetitionEngine()

    private var current: QuizQuestion? { questions.indices.contains(currentIndex) ? questions[currentIndex] : nil }
    private var progress: Double { questions.isEmpty ? 1 : Double(currentIndex) / Double(questions.count) }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 6) {
                ProgressView(value: progress)
                    .tint(themeColor)
                    .padding(.horizontal)

                HStack {
                    Text("Question \(currentIndex + 1) of \(questions.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(firstAttemptCorrect) correct")
                        .font(.caption.bold())
                        .foregroundStyle(themeColor)
                }
                .padding(.horizontal)
            }
            .padding(.top, 8)

            Spacer()

            if let q = current {
                VStack(spacing: 20) {
                    // Question
                    VStack(spacing: 10) {
                        Text("What does this mean?")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 10) {
                            Text(q.word)
                                .font(.system(size: 36, weight: .bold, design: .rounded))
                            Button { tts.speak(q.word) } label: {
                                Image(systemName: "speaker.wave.2")
                                    .foregroundStyle(themeColor)
                            }
                        }

                        if !q.ipa.isEmpty {
                            Text(q.ipa)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .shadow(color: .black.opacity(0.05), radius: 10, y: 4)

                    // Options
                    VStack(spacing: 10) {
                        ForEach(q.options, id: \.self) { option in
                            OptionButton(
                                text: option,
                                state: optionState(option, correct: q.correctAnswer),
                                themeColor: themeColor
                            ) {
                                guard !isRevealed else { return }
                                selectedOption = option
                                isRevealed = true
                                if option == q.correctAnswer {
                                    firstAttemptCorrect += 1
                                } else {
                                    // Add to notebook
                                    addToNotebook(wordId: q.wordId, english: q.word, mandarin: q.mandarin)
                                }
                            }
                        }
                    }

                    // Next button (shows after reveal)
                    if isRevealed {
                        Button(action: nextQuestion) {
                            Text(currentIndex < questions.count - 1 ? "Next →" : "See Results")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(themeColor)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 20)
                .animation(.easeInOut(duration: 0.2), value: isRevealed)
            }

            Spacer()
        }
        .navigationTitle("Quiz")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: buildQuestions)
    }

    // MARK: - Option state

    private func optionState(_ option: String, correct: String) -> OptionState {
        guard isRevealed else { return .normal }
        if option == correct { return .correct }
        if option == selectedOption { return .wrong }
        return .dimmed
    }

    // MARK: - Navigation

    private func nextQuestion() {
        if currentIndex < questions.count - 1 {
            currentIndex += 1
            selectedOption = nil
            isRevealed = false
        } else {
            onFinished(firstAttemptCorrect)
        }
    }

    // MARK: - Build questions

    private func buildQuestions() {
        let words = unit.words.shuffled()
        guard words.count >= 2 else { onFinished(0); return }

        questions = words.map { word in
            // Build 3 wrong options from other words
            let others = words.filter { $0.id != word.id }.shuffled().prefix(3)
            var options = others.map { $0.definition.isEmpty ? $0.mandarin : $0.definition }
            let correctAnswer = word.definition.isEmpty ? word.mandarin : word.definition
            options.append(correctAnswer)
            options.shuffle()

            return QuizQuestion(
                wordId: word.id,
                word: word.english,
                ipa: word.ipa,
                mandarin: word.mandarin,
                correctAnswer: correctAnswer,
                options: options
            )
        }
    }

    // MARK: - Notebook

    private func addToNotebook(wordId: UUID, english: String, mandarin: String) {
        let entry = NotebookEntry(
            wordId: wordId,
            wordEnglish: english,
            wordMandarin: mandarin,
            addedReason: .quizError
        )
        modelContext.insert(entry)
        try? modelContext.save()
    }
}

// MARK: - Question model

private struct QuizQuestion {
    let wordId: UUID
    let word: String
    let ipa: String
    let mandarin: String
    let correctAnswer: String
    let options: [String]
}

// MARK: - Option button

enum OptionState { case normal, correct, wrong, dimmed }

private struct OptionButton: View {
    let text: String
    let state: OptionState
    let themeColor: Color
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Text(text)
                    .font(.subheadline)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                Spacer()
                if state == .correct {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                } else if state == .wrong {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(borderColor, lineWidth: state == .normal ? 0 : 2)
            )
        }
        .buttonStyle(.plain)
        .disabled(state != .normal)
        .animation(.easeInOut(duration: 0.2), value: state)
    }

    private var backgroundColor: Color {
        switch state {
        case .normal:  return Color(.secondarySystemGroupedBackground)
        case .correct: return Color.green.opacity(0.1)
        case .wrong:   return Color.red.opacity(0.1)
        case .dimmed:  return Color(.systemGray6).opacity(0.5)
        }
    }

    private var borderColor: Color {
        switch state {
        case .correct: return .green
        case .wrong:   return .red
        default:       return .clear
        }
    }
}
