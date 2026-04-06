import SwiftUI
import SwiftData
import AVFoundation

/// Pre-test shown before exploring a unit.
/// Tests prior knowledge — correct answers are passed to ExploreSceneView
/// as "knownWordIds" and shown with a badge during explore.
struct PreTestView: View {
    let unit: LearningUnit
    let themeColor: Color
    let onFinished: (_ knownWordIds: Set<UUID>) -> Void

    @Environment(\.modelContext) private var modelContext

    @State private var questions: [PreTestQuestion] = []
    @State private var currentIndex = 0
    @State private var selectedOption: String?
    @State private var isRevealed = false
    @State private var knownWordIds: Set<UUID> = []
    @State private var tts = TTSService()

    private var current: PreTestQuestion? {
        questions.indices.contains(currentIndex) ? questions[currentIndex] : nil
    }
    private var progress: Double {
        questions.isEmpty ? 1 : Double(currentIndex) / Double(questions.count)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 8) {
                ProgressView(value: progress)
                    .tint(themeColor)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Quick Check")
                            .font(.headline)
                        Text("Do you already know these words?")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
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
                    VStack(spacing: 16) {
                        // Word card (tap to hear pronunciation)
                        Button {
                            tts.speak(q.word, language: .english)
                        } label: {
                            VStack(spacing: 8) {
                                HStack(spacing: 8) {
                                    Text(q.word)
                                        .font(.system(size: 34, weight: .bold, design: .rounded))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.5)
                                    Image(systemName: "speaker.wave.2.fill")
                                        .font(.title3)
                                        .foregroundStyle(themeColor.opacity(0.6))
                                }
                                if !q.ipa.isEmpty {
                                    Text(q.ipa)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                Text("What does this mean?")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(20)
                            .frame(maxWidth: .infinity)
                            .background(Color(.secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                        .buttonStyle(.plain)

                        // Options
                        VStack(spacing: 8) {
                            ForEach(q.options, id: \.self) { option in
                                PreOptionButton(
                                    text: option,
                                    state: optionState(option, correct: q.correctAnswer),
                                    themeColor: themeColor
                                ) {
                                    guard !isRevealed else { return }
                                    selectedOption = option
                                    isRevealed = true
                                    if option == q.correctAnswer {
                                        knownWordIds.insert(q.wordId)
                                    }
                                }
                            }
                        }

                        if isRevealed {
                            Button(action: next) {
                                Text(currentIndex < questions.count - 1 ? "Next →" : "Start Learning")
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
                    .padding(.vertical, 12)
                }
                .animation(.easeInOut(duration: 0.2), value: isRevealed)
            } else {
                Spacer()
            }
        }
        .background(Color(.systemBackground))
        .navigationTitle("Pre-Test")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            buildQuestions()
            // Speak first word — longer delay to let view render and audio pipeline settle
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                if let q = current {
                    tts.speak(q.word, language: .english)
                }
            }
        }
        .onChange(of: currentIndex) {
            speakCurrentWord()
        }
    }

    // MARK: - Option state

    private func optionState(_ option: String, correct: String) -> PreOptionState {
        guard isRevealed else { return .normal }
        if option == correct { return .correct }
        if option == selectedOption { return .wrong }
        return .dimmed
    }

    // MARK: - TTS

    private func speakCurrentWord() {
        guard let q = current else { return }
        // Small delay so the UI transition settles before speaking
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            tts.speak(q.word, language: .english)
        }
    }

    // MARK: - Navigation

    private func next() {
        if currentIndex < questions.count - 1 {
            currentIndex += 1
            selectedOption = nil
            isRevealed = false
        } else {
            adjustVocabularyLevel()
            onFinished(knownWordIds)
        }
    }

    /// Adjusts UserProfile.vocabularyLevel based on pre-test accuracy.
    /// High accuracy → bump up (words too easy). Low accuracy → bump down.
    private func adjustVocabularyLevel() {
        guard !questions.isEmpty else { return }
        let accuracy = Double(knownWordIds.count) / Double(questions.count)

        let descriptor = FetchDescriptor<UserProfile>()
        guard let profile = try? modelContext.fetch(descriptor).first else { return }

        let current = profile.vocabularyLevel
        if accuracy >= 0.8 {
            // User knows most words → increase difficulty
            profile.vocabularyLevel = min(current + 2, 10)
        } else if accuracy >= 0.6 {
            profile.vocabularyLevel = min(current + 1, 10)
        } else if accuracy <= 0.2 {
            profile.vocabularyLevel = max(current - 2, 1)
        } else if accuracy <= 0.4 {
            profile.vocabularyLevel = max(current - 1, 1)
        }
        // 0.4–0.6 accuracy = level stays the same (good fit)
        try? modelContext.save()
    }

    // MARK: - Build questions

    private func buildQuestions() {
        let words = unit.words.shuffled()
        guard words.count >= 2 else { onFinished([]); return }

        questions = words.map { word in
            let others = words.filter { $0.id != word.id }.shuffled().prefix(3)
            var options = others.map { $0.definition.isEmpty ? $0.mandarin : $0.definition }
            let correct = word.definition.isEmpty ? word.mandarin : word.definition
            options.append(correct)
            options.shuffle()
            return PreTestQuestion(
                wordId: word.id,
                word: word.english,
                ipa: word.ipa,
                correctAnswer: correct,
                options: options
            )
        }
    }
}

// MARK: - Local types

private struct PreTestQuestion {
    let wordId: UUID
    let word: String
    let ipa: String
    let correctAnswer: String
    let options: [String]
}

enum PreOptionState { case normal, correct, wrong, dimmed }

private struct PreOptionButton: View {
    let text: String
    let state: PreOptionState
    let themeColor: Color
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                Text(text)
                    .font(.subheadline)
                    .multilineTextAlignment(.leading)
                    .lineLimit(4)
                Spacer()
                if state == .correct {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                } else if state == .wrong {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(borderColor, lineWidth: state == .normal ? 1 : 2)
            )
        }
        .buttonStyle(.plain)
        .disabled(state != .normal)
        .animation(.easeInOut(duration: 0.2), value: state)
    }

    private var backgroundColor: Color {
        switch state {
        case .normal:  return Color(.systemBackground)
        case .correct: return Color.green.opacity(0.12)
        case .wrong:   return Color.red.opacity(0.12)
        case .dimmed:  return Color(.systemGray6)
        }
    }

    private var borderColor: Color {
        switch state {
        case .normal:  return Color(.systemGray4)
        case .correct: return .green
        case .wrong:   return .red
        case .dimmed:  return Color(.systemGray5)
        }
    }
}
