import SwiftUI
import SwiftData

/// A view that wraps the placement test for a single-category level challenge.
/// Shows CEFR progression, runs the adaptive test, and updates the CategoryLevel on completion.
struct LevelChallengeView: View {
    let categoryId: String
    let categoryName: String
    let currentLevel: CEFRLevel
    let onComplete: (CEFRLevel) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var testResults: [PlacementTestResult]

    @State private var engine = PlacementTestEngine()
    @State private var hasStarted = false

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            VStack(spacing: 0) {
                // Header
                challengeHeader
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 12)

                // CEFR level track
                cefrLevelTrack
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)

                Divider()

                // Test content
                if hasStarted {
                    PlacementTestView(engine: engine, categoryId: categoryId) {
                        handleTestComplete()
                    }
                } else {
                    startPrompt
                }
            }
        }
        .interactiveDismissDisabled(hasStarted && engine.phase == .testing)
    }

    // MARK: - Challenge Header

    private var challengeHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Challenge")
                    .font(.caption.bold())
                    .foregroundStyle(.orange)
                    .textCase(.uppercase)
                    .tracking(0.5)
                Text(categoryName)
                    .font(.title2.bold())
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - CEFR Level Track

    private var cefrLevelTrack: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Current Level")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 4) {
                ForEach(CEFRLevel.allCases, id: \.self) { level in
                    cefrLevelSegment(level)
                }
            }
            .frame(height: 36)
        }
    }

    private func cefrLevelSegment(_ level: CEFRLevel) -> some View {
        let isCurrent = level == currentLevel
        let isBelow = level < currentLevel

        return VStack(spacing: 3) {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(
                    isCurrent
                        ? Color.orange
                        : isBelow
                            ? Color.orange.opacity(0.35)
                            : Color(.systemGray5)
                )
                .frame(height: isCurrent ? 28 : 20)
                .overlay {
                    if isCurrent {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.white)
                    }
                }

            Text(level.rawValue)
                .font(.system(size: 10, weight: isCurrent ? .bold : .regular, design: .rounded))
                .foregroundStyle(isCurrent ? .orange : .secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Start Prompt

    private var startPrompt: some View {
        VStack(spacing: 24) {
            Spacer()

            VStack(spacing: 12) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(.orange)

                Text("Ready to challenge your level?")
                    .font(.title3.bold())
                    .multilineTextAlignment(.center)

                Text("Answer adaptive questions to see if your \(categoryName) vocabulary has improved. Different questions will be preferred each time.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)

                HStack(spacing: 6) {
                    Text("Current:")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(currentLevel.rawValue)
                        .font(.headline.bold())
                        .foregroundStyle(colorForLevel(currentLevel))
                    Text(currentLevel.displayName)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 4)
            }

            Button {
                startChallenge()
            } label: {
                Text("Start Challenge")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.orange)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .padding(.horizontal, 24)

            Spacer()
        }
    }

    // MARK: - Logic

    private func startChallenge() {
        // Find previous test results for this category to get excluded prompts
        let previousPrompts = previousQuestionPrompts()
        if !previousPrompts.isEmpty {
            engine.setExcludedQuestionPrompts(previousPrompts)
        }

        hasStarted = true
        // PlacementTestView will start the engine via onAppear
    }

    private func previousQuestionPrompts() -> Set<String> {
        // Find the most recent PlacementTestResult that includes this category
        let relevant = testResults
            .filter { $0.categoryLevels.keys.contains(categoryId) }
            .sorted { $0.date > $1.date }

        // Gather prompts from the most recent test
        guard let latest = relevant.first else { return [] }
        return Set(latest.questionPrompts)
    }

    private func handleTestComplete() {
        guard let newLevel = engine.categoryResults[categoryId] else { return }

        // Save PlacementTestResult with used question prompts
        let result = PlacementTestResult(
            categoryLevels: [categoryId: newLevel.rawValue],
            totalQuestions: engine.totalQuestionsAnswered,
            totalCorrect: engine.totalCorrect,
            duration: 0,
            questionPrompts: engine.usedQuestionPromptsList
        )
        modelContext.insert(result)
        try? modelContext.save()

        onComplete(newLevel)
        dismiss()
    }

    private func colorForLevel(_ level: CEFRLevel) -> Color {
        switch level {
        case .A1, .A2: return .blue
        case .B1, .B2: return .green
        case .C1: return .orange
        case .C2: return .purple
        }
    }
}
