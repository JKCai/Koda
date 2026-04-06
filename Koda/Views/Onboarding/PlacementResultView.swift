import SwiftUI

struct PlacementResultView: View {
    let engine: PlacementTestEngine
    @Binding var selectedDailyGoal: Int
    let onContinue: () -> Void

    @State private var appeared = false

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 28) {
                    // Level badge
                    levelBadge
                        .scaleEffect(appeared ? 1 : 0.6)
                        .opacity(appeared ? 1 : 0)

                    // Stats
                    statsRow
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 20)

                    // Per-category levels
                    if !engine.categoryResults.isEmpty {
                        categoryLevelsCard
                            .opacity(appeared ? 1 : 0)
                            .offset(y: appeared ? 0 : 20)
                    }

                    Divider()

                    // Daily goal picker
                    goalPicker
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 20)

                    // Worlds unlocked note
                    worldsUnlockedNote
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 20)

                    // CTA
                    Button(action: onContinue) {
                        Text("Let's go!")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.orange)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .padding(.top, 8)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 20)
                }
                .padding(.horizontal, 28)
                .padding(.top, 48)
                .padding(.bottom, 48)
            }
            .onAppear {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.7).delay(0.1)) {
                    appeared = true
                }
            }
        }
    }

    // MARK: - Level badge

    private var levelBadge: some View {
        VStack(spacing: 12) {
            Image(systemName: engine.levelIcon)
                .font(.system(size: 56, weight: .medium))
                .foregroundStyle(.orange)

            Text("Your Level")
                .font(.title3)
                .foregroundStyle(.secondary)

            Text(engine.levelDescription)
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(.orange)

            Text(engine.overallCEFRLevel.rawValue)
                .font(.title2.bold())
                .foregroundStyle(.orange.opacity(0.7))

            Text(engine.resultLevel.subtitleText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
        }
    }

    // MARK: - Stats row

    private var statsRow: some View {
        HStack(spacing: 0) {
            StatPill(label: "Questions", value: "\(engine.totalQuestionsAnswered)")
            Divider().frame(height: 36)
            StatPill(label: "Correct", value: "\(engine.totalCorrect)")
            Divider().frame(height: 36)
            StatPill(label: "Score", value: "\(Int(Double(engine.totalCorrect) / Double(max(1, engine.totalQuestionsAnswered)) * 100))%")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Per-category levels

    private var categoryLevelsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your Levels by Category")
                .font(.headline)

            ForEach(PlacementTestEngine.categories, id: \.id) { cat in
                if let level = engine.categoryResults[cat.id] {
                    HStack(spacing: 10) {
                        Text(cat.emoji)
                            .font(.title3)
                        Text(cat.name)
                            .font(.subheadline)
                        Spacer()
                        Text(level.rawValue)
                            .font(.headline.bold())
                            .foregroundStyle(colorForLevel(level))
                        Text(level.displayName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func colorForLevel(_ level: CEFRLevel) -> Color {
        switch level {
        case .A1, .A2: return .blue
        case .B1, .B2: return .green
        case .C1: return .orange
        case .C2: return .purple
        }
    }

    // MARK: - Daily goal picker

    private var goalPicker: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Daily goal")
                .font(.headline)

            HStack(spacing: 12) {
                GoalOption(
                    words: 10,
                    label: "Light",
                    sublabel: "~5 min/day",
                    isSelected: selectedDailyGoal == 10
                ) { selectedDailyGoal = 10 }

                GoalOption(
                    words: 20,
                    label: "Standard",
                    sublabel: "~10 min/day",
                    isSelected: selectedDailyGoal == 20
                ) { selectedDailyGoal = 20 }
            }

            Text("You can change this anytime in Settings.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Worlds unlocked note

    private var worldsUnlockedNote: some View {
        let count = engine.resultLevel.unlockedWorldOrders.count
        return HStack(spacing: 10) {
            Image(systemName: "lock.open.fill")
                .foregroundStyle(.orange)
            Text("\(count) world\(count == 1 ? "" : "s") unlocked based on your level")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Supporting views

private struct StatPill: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value).font(.title3.bold())
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct GoalOption: View {
    let words: Int
    let label: String
    let sublabel: String
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                Text("\(words)")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(isSelected ? .orange : .primary)
                Text("words/day")
                    .font(.caption.bold())
                    .foregroundStyle(isSelected ? .orange : .secondary)
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(sublabel)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(isSelected ? Color.orange.opacity(0.1) : Color(.systemGray6))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? Color.orange : Color.clear, lineWidth: 2)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.15), value: isSelected)
    }
}
