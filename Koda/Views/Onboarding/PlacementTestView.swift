import SwiftUI

struct PlacementTestView: View {
    @Bindable var engine: PlacementTestEngine
    var categoryId: String? = nil   // If set, runs single-category mode
    let onFinished: () -> Void

    @State private var selectedOption: String?
    @State private var typedAnswer = ""
    @State private var isRevealed = false
    @State private var isCorrect: Bool?
    @State private var cardOpacity: Double = 1
    @State private var displayedOptions: [String] = []  // Shuffled once per question
    @FocusState private var isTextFieldFocused: Bool
    @State private var tts = TTSService()

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            VStack(spacing: 0) {
                header
                    .padding(.top, 24)
                    .padding(.bottom, 8)

                if let question = engine.currentQuestion {
                    ScrollView {
                        questionView(question)
                            .opacity(cardOpacity)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 16)
                    }
                } else {
                    Spacer()
                }
            }
        }
        .onAppear {
            // Only start if not already started (engine may be pre-started by caller)
            if engine.phase == .idle {
                if let catId = categoryId {
                    engine.startSingleCategory(catId)
                } else {
                    engine.start()
                }
            }
            // Shuffle options for the first question
            if let q = engine.currentQuestion {
                displayedOptions = q.options.shuffled()
                tts.speak(q.prompt, language: .english)
            }
        }
        .onChange(of: engine.phase) { _, newPhase in
            if newPhase == .finished { onFinished() }
        }
        .onChange(of: engine.currentQuestion?.id) {
            if let q = engine.currentQuestion {
                // Shuffle options once for this question
                displayedOptions = q.options.shuffled()

                // Read the question aloud
                tts.speak(q.prompt, language: .english)
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Placement Test")
                        .font(.headline)
                    HStack(spacing: 6) {
                        Text(engine.currentCategoryEmoji)
                        Text(engine.currentCategoryName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text("\(engine.totalCorrect)/\(engine.totalQuestionsAnswered)")
                    .font(.subheadline.bold())
                    .foregroundStyle(.orange)
            }
            .padding(.horizontal, 24)

            ProgressView(value: engine.progress)
                .tint(.orange)
                .padding(.horizontal, 24)
        }
    }

    // MARK: - Question View

    private func questionView(_ question: PlacementQuestionBank.Question) -> some View {
        VStack(spacing: 20) {
            // Question prompt
            VStack(spacing: 8) {
                Text(question.prompt)
                    .font(.title3.bold())
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }
            .padding(20)
            .frame(maxWidth: .infinity)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))

            // Answer area
            switch question.type {
            case .multipleChoice, .wordToDefinition:
                multipleChoiceOptions(question)
            case .fillInBlank:
                fillInBlankInput(question)
            }

            // Explanation (shown after answer)
            if isRevealed {
                explanationCard(question)

                Button(action: advanceToNext) {
                    Text("Next")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.orange)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isRevealed)
    }

    // MARK: - Multiple Choice

    private func multipleChoiceOptions(_ question: PlacementQuestionBank.Question) -> some View {
        VStack(spacing: 8) {
            ForEach(displayedOptions, id: \.self) { option in
                Button {
                    guard !isRevealed else { return }
                    selectedOption = option
                    isRevealed = true
                    let correct = option == question.correctAnswer
                    isCorrect = correct
                } label: {
                    HStack(spacing: 10) {
                        Text(option)
                            .font(.subheadline)
                            .multilineTextAlignment(.leading)
                            .lineLimit(4)
                        Spacer()
                        if isRevealed {
                            if option == question.correctAnswer {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            } else if option == selectedOption {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.red)
                            }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(optionBackground(option, correct: question.correctAnswer))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(optionBorder(option, correct: question.correctAnswer), lineWidth: isRevealed ? 2 : 1)
                    )
                }
                .buttonStyle(.plain)
                .disabled(isRevealed)
            }
        }
    }

    private func optionBackground(_ option: String, correct: String) -> Color {
        guard isRevealed else { return Color(.systemBackground) }
        if option == correct { return Color.green.opacity(0.12) }
        if option == selectedOption { return Color.red.opacity(0.12) }
        return Color(.systemGray6)
    }

    private func optionBorder(_ option: String, correct: String) -> Color {
        guard isRevealed else { return Color(.systemGray4) }
        if option == correct { return .green }
        if option == selectedOption { return .red }
        return Color(.systemGray5)
    }

    // MARK: - Fill in Blank

    private func fillInBlankInput(_ question: PlacementQuestionBank.Question) -> some View {
        VStack(spacing: 12) {
            if !isRevealed {
                TextField("Type your answer...", text: $typedAnswer)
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
                    .onSubmit { checkFillInBlank(question) }

                Button {
                    checkFillInBlank(question)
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
            } else {
                // Show result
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
                            Text("Answer: \(question.correctAnswer)")
                                .font(.headline)

                            if !typedAnswer.isEmpty {
                                Text("You typed: \(typedAnswer)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .strikethrough()
                            }
                        }
                    }
                    Spacer()
                }
                .padding(14)
                .background((isCorrect == true ? Color.green : Color.red).opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private func checkFillInBlank(_ question: PlacementQuestionBank.Question) {
        isTextFieldFocused = false
        let correct = typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() == question.correctAnswer.lowercased()
        isCorrect = correct
        selectedOption = typedAnswer
        isRevealed = true
    }

    // MARK: - Explanation

    private func explanationCard(_ question: PlacementQuestionBank.Question) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "lightbulb.fill")
                    .foregroundStyle(.yellow)
                Text(question.explanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !question.explanationZh.isEmpty {
                Text(question.explanationZh)
                    .font(.caption)
                    .foregroundStyle(.secondary.opacity(0.8))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Navigation

    private func advanceToNext() {
        // Animate out
        withAnimation(.easeIn(duration: 0.15)) {
            cardOpacity = 0
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.17) {
            // Submit answer to engine
            if let question = engine.currentQuestion {
                if question.type == .fillInBlank {
                    engine.answer(selectedAnswer: typedAnswer)
                } else {
                    engine.answer(selectedAnswer: selectedOption ?? "__wrong__")
                }
            }

            // Reset state
            selectedOption = nil
            typedAnswer = ""
            isRevealed = false
            isCorrect = nil
            isTextFieldFocused = false

            // Animate in
            withAnimation(.easeOut(duration: 0.15)) {
                cardOpacity = 1
            }
        }
    }
}
