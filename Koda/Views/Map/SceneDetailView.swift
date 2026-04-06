import SwiftUI
import SwiftData

/// Full-screen scene detail — pushed via NavigationStack (not a sheet).
/// Shows scene info, units list, and handles content generation + navigation to learning sessions.
/// On first entry to a world that has a placement category, shows a per-category placement test.
struct SceneDetailView: View {
    let scene: KodaScene
    let themeColor: Color
    let worldName: String

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var categoryLevels: [CategoryLevel]

    @State private var pipeline = ContentPipeline()
    @State private var activeUnit: LearningUnit? = nil
    @State private var generatingUnitId: UUID? = nil
    @State private var describeUnit: LearningUnit? = nil
    @State private var showPlacementTest = false
    @State private var placementEngine = PlacementTestEngine()
    @State private var showPlacementIntro = true  // Show intro before starting test

    /// The category ID for this world, if a placement test is available.
    private var worldCategoryId: String? {
        PlacementTestEngine.categoryId(for: worldName)
    }

    /// Whether this world's category has been calibrated.
    private var isCategoryCalibrated: Bool {
        guard let catId = worldCategoryId else { return true }  // No test needed
        return categoryLevels.contains { $0.category == catId }
    }

    private var sortedUnits: [LearningUnit] {
        scene.units.sorted { $0.order < $1.order }
    }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(spacing: 0) {
                    sceneImageView
                    infoSection
                        .padding(.top, 16)
                    Divider()
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                    unitsSection
                    failedStatusView
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                }
                .padding(.bottom, 32)
            }
            .background(Color(.systemGroupedBackground))

            if pipeline.state.isGenerating {
                generatingOverlay
            }
        }
        .navigationTitle(scene.name)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(false)
        .navigationDestination(item: $activeUnit) { unit in
            SessionContainerView(unit: unit, scene: scene, themeColor: themeColor)
        }
        .navigationDestination(item: $describeUnit) { unit in
            SceneDescribeView(unit: unit, scene: scene, themeColor: themeColor)
        }
        .sheet(isPresented: $showPlacementTest) {
            categoryPlacementSheet
        }
        .onAppear {
            // Auto-show placement test on first visit to an uncalibrated world
            if !isCategoryCalibrated && !showPlacementTest {
                let engine = PlacementTestEngine()
                if let catId = worldCategoryId {
                    engine.startSingleCategory(catId)
                }
                placementEngine = engine
                showPlacementTest = true
            }
        }
    }

    // MARK: - Scene header

    private var sceneImageView: some View {
        ZStack {
            LinearGradient(
                colors: [themeColor.opacity(0.3), themeColor.opacity(0.08)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            VStack(spacing: 8) {
                Image(systemName: scene.sceneType.systemImage)
                    .font(.system(size: 40))
                    .foregroundStyle(themeColor)
                Text(scene.sceneDescription)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
        }
        .frame(height: 160)
    }

    // MARK: - Info

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(scene.name)
                        .font(.title2.bold())
                    Text(scene.sceneDescription)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            HStack(spacing: 16) {
                Label("\(scene.totalWords) words", systemImage: "text.book.closed")
                Label("\(scene.units.count) day\(scene.units.count == 1 ? "" : "s")", systemImage: "calendar")
                Label(scene.sceneType.displayName, systemImage: scene.sceneType.systemImage)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
    }

    // MARK: - Units

    private var allCompleted: Bool {
        !sortedUnits.isEmpty && sortedUnits.allSatisfy { $0.isCompleted }
    }

    private var unitsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Learning Units")
                    .font(.headline)
                Spacer()
                Text("\(sortedUnits.filter(\.isCompleted).count)/\(sortedUnits.count) done")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)

            ForEach(sortedUnits) { unit in
                UnitRow(
                    unit: unit,
                    scene: scene,
                    themeColor: themeColor,
                    isGenerating: generatingUnitId == unit.id,
                    onGenerate: { generateOrPlacement(unit) },
                    onStart: { startOrPlacement(unit) },
                    onDescribe: { describeUnit = unit }
                )
            }

            // Add more days button
            Button {
                addMoreDays()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                    Text("Add 5 more days")
                }
                .font(.subheadline.bold())
                .foregroundStyle(themeColor)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(themeColor.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)

            // Next scene button (when all units completed)
            if allCompleted {
                Button {
                    dismiss()
                } label: {
                    HStack(spacing: 8) {
                        Text("Next Scene")
                        Image(systemName: "arrow.right.circle.fill")
                    }
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(themeColor)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 20)
            }
        }
    }

    // MARK: - Pipeline status

    @ViewBuilder
    private var failedStatusView: some View {
        if case .failed(let message) = pipeline.state {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
            .padding(16)
            .background(Color.orange.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    // MARK: - Generating overlay

    private var generatingOverlay: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                // Progress indicator
                VStack(spacing: 16) {
                    if case .generating(let step, _) = pipeline.state {
                        ProgressView()
                            .scaleEffect(1.5)
                            .tint(themeColor)
                        Text(step)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("This can take up to 1 minute")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }

                // What to expect
                VStack(spacing: 20) {
                    Text("Here's what's coming up")
                        .font(.title3.bold())

                    VStack(alignment: .leading, spacing: 16) {
                        stepRow(
                            number: 1,
                            icon: "photo.fill",
                            title: "Explore the Scene",
                            description: "A labelled image with vocabulary. Tap each word to hear pronunciation and see its meaning."
                        )
                        stepRow(
                            number: 2,
                            icon: "hand.draw.fill",
                            title: "Word Match",
                            description: "Match English words to their Chinese translations by dragging and dropping."
                        )
                        stepRow(
                            number: 3,
                            icon: "keyboard.fill",
                            title: "Fill in the Blank",
                            description: "Type the correct word to complete each sentence."
                        )
                        stepRow(
                            number: 4,
                            icon: "mic.fill",
                            title: "Describe the Scene",
                            description: "Record yourself describing the image using the words you learned. Get AI feedback on your speaking."
                        )
                        stepRow(
                            number: 5,
                            icon: "star.fill",
                            title: "Summary",
                            description: "See your score and earn stars based on your performance."
                        )
                    }
                    .padding(.horizontal, 8)
                }
                .padding(24)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 20)

                Spacer()

                // Progress bar at bottom
                if case .generating(_, let progress) = pipeline.state {
                    ProgressView(value: progress)
                        .tint(themeColor)
                        .padding(.horizontal, 40)
                        .padding(.bottom, 32)
                }
            }
        }
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.3), value: pipeline.state.isGenerating)
    }

    private func stepRow(number: Int, icon: String, title: String, description: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle()
                    .fill(themeColor.opacity(0.12))
                    .frame(width: 40, height: 40)
                Image(systemName: icon)
                    .font(.subheadline)
                    .foregroundStyle(themeColor)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.bold())
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Placement test sheet

    private var categoryPlacementSheet: some View {
        NavigationStack {
            if showPlacementIntro {
                placementIntroView
            } else {
                PlacementTestView(engine: placementEngine, categoryId: worldCategoryId) {
                    savePlacementResult()
                    showPlacementTest = false
                    showPlacementIntro = true  // Reset for next time
                }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Skip") {
                            skipPlacement()
                        }
                        .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var placementIntroView: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer()

                Image(systemName: "graduationcap.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.orange)

                VStack(spacing: 12) {
                    Text("Quick Vocabulary Check")
                        .font(.title2.bold())

                    let categoryName = PlacementTestEngine.categories
                        .first(where: { $0.id == worldCategoryId })?.name ?? worldName

                    Text("Before we create your personalised lessons for **\(categoryName)**, we need to understand your current vocabulary level.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    Text("Answer a few quick questions so we can pick words that are challenging but not too easy for you.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 32)

                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "clock")
                            .foregroundStyle(.orange)
                        Text("Takes about 2 minutes")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                            .foregroundStyle(.orange)
                        Text("Words tailored to your level")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                VStack(spacing: 12) {
                    Button {
                        withAnimation { showPlacementIntro = false }
                    } label: {
                        Text("Start")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.orange)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    Button {
                        skipPlacement()
                    } label: {
                        Text("Skip for now")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 32)
            }
        }
    }

    private func skipPlacement() {
        if let catId = worldCategoryId {
            let catLevel = CategoryLevel(category: catId, level: .B2)
            catLevel.confidenceScore = 0.3
            modelContext.insert(catLevel)
            try? modelContext.save()
        }
        showPlacementTest = false
        showPlacementIntro = true  // Reset for next time
    }

    private func savePlacementResult() {
        guard let catId = worldCategoryId else { return }
        let level = placementEngine.categoryResults[catId] ?? placementEngine.overallCEFRLevel

        let catLevel = CategoryLevel(category: catId, level: level)
        catLevel.confidenceScore = 0.7
        modelContext.insert(catLevel)

        // Update profile's vocabulary level for backward compatibility
        let descriptor = FetchDescriptor<UserProfile>()
        if let profile = try? modelContext.fetch(descriptor).first {
            profile.vocabularyLevel = level.vocabularyLevelValue
        }

        // Save test result
        let resultMap = placementEngine.categoryResults.mapValues { $0.rawValue }
        let testResult = PlacementTestResult(
            categoryLevels: resultMap,
            totalQuestions: placementEngine.totalQuestionsAnswered,
            totalCorrect: placementEngine.totalCorrect,
            duration: 0
        )
        modelContext.insert(testResult)
        try? modelContext.save()
    }

    // MARK: - Actions

    private func startOrPlacement(_ unit: LearningUnit) {
        activeUnit = unit
    }

    private func generateOrPlacement(_ unit: LearningUnit) {
        generate(unit)
    }

    private func addMoreDays() {
        let currentMax = sortedUnits.last?.order ?? 0
        for i in 1...5 {
            let newOrder = currentMax + i
            let unit = LearningUnit(order: newOrder, dayLabel: "Day \(newOrder)")
            scene.units.append(unit)
        }
        try? modelContext.save()
    }

    private func generate(_ unit: LearningUnit) {
        generatingUnitId = unit.id
        Task {
            await pipeline.generate(for: unit, scene: scene, context: modelContext, worldName: worldName)
            generatingUnitId = nil
            if case .ready = pipeline.state {
                activeUnit = unit
            }
        }
    }
}

// MARK: - Unit row

private struct UnitRow: View {
    let unit: LearningUnit
    let scene: KodaScene
    let themeColor: Color
    let isGenerating: Bool      // This specific unit is generating
    let onGenerate: () -> Void
    let onStart: () -> Void
    let onDescribe: () -> Void

    private var isFullyReady: Bool {
        !unit.words.isEmpty && unit.imageData != nil
    }

    private var statusLabel: String {
        if unit.words.isEmpty {
            return "Tap Generate to load content"
        } else if unit.imageData == nil {
            return "Image missing — tap Retry"
        } else {
            return "\(unit.words.count) words ready"
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(unit.isCompleted ? themeColor.opacity(0.15) : Color(.systemGray5))
                    .frame(width: 44, height: 44)
                Image(systemName: unit.isCompleted ? "checkmark" : "play.fill")
                    .font(.subheadline.bold())
                    .foregroundStyle(unit.isCompleted ? themeColor : .secondary)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(unit.dayLabel)
                    .font(.subheadline.bold())
                HStack(spacing: 8) {
                    Text(statusLabel)
                        .font(.caption)
                        .foregroundStyle(unit.imageData == nil && !unit.words.isEmpty ? .orange : .secondary)
                    if unit.isCompleted {
                        StarRating(stars: unit.stars, size: 11)
                    }
                }
            }

            Spacer()

            if isFullyReady {
                HStack(spacing: 6) {
                    Button(action: onStart) {
                        Label("Start", systemImage: "play.fill")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(themeColor)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    if unit.isCompleted {
                        Button(action: onDescribe) {
                            Image(systemName: "mic.fill")
                                .font(.caption.bold())
                                .foregroundStyle(.white)
                                .frame(width: 30, height: 30)
                                .background(.orange)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                let label = unit.words.isEmpty ? "Generate" : "Retry image"
                let icon  = unit.words.isEmpty ? "sparkles"  : "arrow.clockwise"
                Button(action: onGenerate) {
                    Label(isGenerating ? "Loading…" : label, systemImage: icon)
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(isGenerating ? Color.gray : (unit.words.isEmpty ? themeColor : .orange))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isGenerating)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }
}

// MARK: - SceneType display helpers

extension SceneType {
    var displayName: String {
        switch self {
        case .standard:           return "Visual"
        case .slang:              return "Slang"
        case .nameMatch:          return "Match"
        case .logoMatch:          return "Logos"
        case .abstractDefinition: return "Roots"
        }
    }

    var systemImage: String {
        switch self {
        case .standard:           return "photo"
        case .slang:              return "bubble.left.and.bubble.right"
        case .nameMatch:          return "person.2"
        case .logoMatch:          return "car"
        case .abstractDefinition: return "leaf"
        }
    }
}
