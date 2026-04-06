import SwiftUI
import SwiftData

/// Manages the full onboarding flow as a step-based navigation stack.
/// Placement tests are now per-world (triggered on first entry), not during onboarding.
struct OnboardingCoordinatorView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var step: OnboardingStep = .welcome
    @State private var selectedDailyGoal: Int = 20
    @State private var isSavingProfile = false

    enum OnboardingStep {
        case welcome
        case goalPicker
        case proPrompt
    }

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            switch step {
            case .welcome:
                WelcomeView {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) { step = .goalPicker }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing),
                    removal: .move(edge: .leading)
                ))

            case .goalPicker:
                dailyGoalView
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing),
                        removal: .move(edge: .leading)
                    ))

            case .proPrompt:
                ProPromptView(isLoading: isSavingProfile) {
                    finishOnboarding()
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing),
                    removal: .move(edge: .leading)
                ))
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: step)
    }

    // MARK: - Daily goal picker (moved from PlacementResultView)

    private var dailyGoalView: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 28) {
                Spacer()

                Image(systemName: "target")
                    .font(.system(size: 56, weight: .medium))
                    .foregroundStyle(.orange)

                Text("Set your daily goal")
                    .font(.system(size: 28, weight: .bold, design: .rounded))

                Text("How many words do you want to learn each day?")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                HStack(spacing: 12) {
                    goalOption(words: 10, label: "Light", sublabel: "~5 min/day")
                    goalOption(words: 20, label: "Standard", sublabel: "~10 min/day")
                }
                .padding(.horizontal, 28)

                Text("You can change this anytime in Settings.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Button {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) { step = .proPrompt }
                } label: {
                    Text("Continue")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.orange)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 32)
            }
        }
    }

    private func goalOption(words: Int, label: String, sublabel: String) -> some View {
        let isSelected = selectedDailyGoal == words
        return Button { selectedDailyGoal = words } label: {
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

    // MARK: - Finish onboarding

    private func finishOnboarding() {
        isSavingProfile = true

        let profile = UserProfile()
        profile.dailyGoalWords = selectedDailyGoal

        // Default to B2 (advanced) — per-category levels will be set when entering each world
        profile.vocabularyLevel = CEFRLevel.B2.vocabularyLevelValue

        // Seed worlds from catalog — unlock first few worlds by default
        let defaultUnlocked = [1, 2, 3]  // First 3 worlds unlocked without test
        for spec in SceneCatalog.worlds {
            let world = World(
                name: spec.name,
                emoji: spec.emoji,
                themeDescription: spec.description,
                order: spec.order,
                isUnlocked: defaultUnlocked.contains(spec.order)
            )
            for sceneSpec in spec.scenes {
                let scene = KodaScene(
                    name: sceneSpec.name,
                    sceneDescription: sceneSpec.description,
                    order: sceneSpec.order,
                    sceneType: sceneSpec.type,
                    isUnlocked: sceneSpec.order == 1 && defaultUnlocked.contains(spec.order)
                )
                for day in 1...max(1, sceneSpec.dayCount) {
                    scene.units.append(LearningUnit(
                        order: day,
                        dayLabel: "Day \(day)"
                    ))
                }
                world.scenes.append(scene)
            }
            modelContext.insert(world)
        }

        modelContext.insert(profile)
        try? modelContext.save()

        // Supabase sync (fire and forget)
        Task {
            let sync = SyncService()
            try? await sync.signInAnonymously()
            await sync.upsertProfile(profile)
        }

        isSavingProfile = false
    }
}
