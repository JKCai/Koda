import SwiftUI
import SwiftData

/// Coordinates the learning flow for a single unit:
/// Explore → Word Match → Fill Blank → Summary
struct SessionContainerView: View {
    let unit: LearningUnit
    let scene: KodaScene
    let themeColor: Color

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var step: SessionStep = .explore
    @State private var matchCorrect = 0
    @State private var fillCorrect = 0
    @State private var image2Pipeline = ContentPipeline()

    enum SessionStep { case explore, wordMatch, fillBlank, describe, summary }

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            switch step {
            case .explore:
                ExploreSceneView(
                    unit: unit,
                    scene: scene,
                    themeColor: themeColor,
                    knownWordIds: []
                ) {
                    withAnimation { step = .wordMatch }
                }

            case .wordMatch:
                DragDropTestView(
                    unit: unit,
                    scene: scene,
                    themeColor: themeColor
                ) { correct in
                    matchCorrect = correct
                    recordDragDropSignal(correct: correct, total: unit.words.count)
                    withAnimation { step = .fillBlank }
                }

            case .fillBlank:
                FillBlankTestView(
                    unit: unit,
                    themeColor: themeColor
                ) { correct in
                    fillCorrect = correct
                    recordQuizSignal(correct: correct, total: unit.words.count)
                    withAnimation { step = .describe }
                }

            case .describe:
                SceneDescribeView(
                    unit: unit,
                    scene: scene,
                    themeColor: themeColor,
                    onDone: { withAnimation { step = .summary } }
                )

            case .summary:
                SessionSummaryView(
                    unit: unit,
                    scene: scene,
                    themeColor: themeColor,
                    correctCount: matchCorrect + fillCorrect,
                    onDone: { dismiss() }
                )
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .task {
            // Generate image 2 in background while user learns with image 1
            if unit.imageData2 == nil && unit.imageData != nil {
                await image2Pipeline.generateImage2(for: unit, scene: scene, context: modelContext)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    switch step {
                    case .explore:   dismiss()
                    case .wordMatch: withAnimation { step = .explore }
                    case .fillBlank: withAnimation { step = .wordMatch }
                    case .describe:  withAnimation { step = .fillBlank }
                    case .summary:   withAnimation { step = .describe }
                    }
                } label: {
                    Image(systemName: step == .explore ? "xmark" : "chevron.left")
                        .font(.body.bold())
                }
                .tint(.secondary)
            }
        }
    }

    // MARK: - Recalibration signals

    private func recordDragDropSignal(correct: Int, total: Int) {
        guard total > 0 else { return }
        let accuracy = Double(correct) / Double(total)
        let category = sceneCategoryId()
        let catLevel = LevelRecalibrationEngine.getOrCreateLevel(for: category, context: modelContext)
        let engine = LevelRecalibrationEngine()
        let signal = LevelRecalibrationEngine.RecalibrationSignal(
            category: category,
            signalType: .dragDropAccuracy,
            value: accuracy,
            timestamp: Date()
        )
        if let newLevel = engine.processSignal(signal, categoryLevel: catLevel) {
            updateProfileLevel(newLevel)
        }
        try? modelContext.save()
    }

    private func recordQuizSignal(correct: Int, total: Int) {
        guard total > 0 else { return }
        let score = Double(correct) / Double(total)
        let category = sceneCategoryId()
        let catLevel = LevelRecalibrationEngine.getOrCreateLevel(for: category, context: modelContext)
        let engine = LevelRecalibrationEngine()
        let signal = LevelRecalibrationEngine.RecalibrationSignal(
            category: category,
            signalType: .quizScore,
            value: score,
            timestamp: Date()
        )
        if let newLevel = engine.processSignal(signal, categoryLevel: catLevel) {
            updateProfileLevel(newLevel)
        }
        try? modelContext.save()
    }

    private func updateProfileLevel(_ newLevel: CEFRLevel) {
        let descriptor = FetchDescriptor<UserProfile>()
        if let profile = try? modelContext.fetch(descriptor).first {
            profile.vocabularyLevel = newLevel.vocabularyLevelValue
        }
    }

    private func sceneCategoryId() -> String {
        let sceneName = scene.name.lowercased()
        for cat in PlacementTestEngine.categories {
            if sceneName.contains(cat.name.lowercased().prefix(4)) {
                return cat.id
            }
        }
        return "general"
    }
}
