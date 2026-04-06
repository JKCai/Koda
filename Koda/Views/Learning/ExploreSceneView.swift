import SwiftUI
import SwiftData
import AVFoundation

/// Step 2 — Visual scene exploration.
/// Shows AI-generated labeled images directly.
/// Words are grouped by their `imageGroup` field (set during generation).
/// Tapping a word auto-switches to its image and plays pronunciation.
/// All words must be tapped before "Continue" unlocks.
struct ExploreSceneView: View {
    let unit: LearningUnit
    let scene: KodaScene
    let themeColor: Color
    let knownWordIds: Set<UUID>
    let onReady: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var tts = TTSService()
    @State private var selectedWordId: UUID?
    @State private var seenWordIds: Set<UUID> = []
    @State private var currentPage = 0
    @State private var showTooEasyConfirm = false

    // Zoom & pan
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    private var words: [Word] { unit.words }
    private var selectedWord: Word? { words.first { $0.id == selectedWordId } }
    private var hasImage: Bool {
        if let data = unit.imageData { return !data.isEmpty } else { return false }
    }
    private var hasImage2: Bool {
        if let data = unit.imageData2 { return !data.isEmpty } else { return false }
    }
    /// Words the user can currently interact with (image 2 words only if image 2 is loaded).
    private var availableWords: [Word] {
        hasImage2 ? words : words.filter { $0.imageGroup == 1 }
    }
    private var allSeen: Bool { hasImage && seenWordIds.count >= availableWords.count }

    private var images: [UIImage] {
        var result: [UIImage] = []
        if let d = unit.imageData, let img = UIImage(data: d) { result.append(img) }
        if let d = unit.imageData2, let img = UIImage(data: d) { result.append(img) }
        return result
    }

    /// Words grouped by their imageGroup field.
    private var image1Words: [Word] { words.filter { $0.imageGroup == 1 } }
    private var image2Words: [Word] { words.filter { $0.imageGroup == 2 } }

    /// Which image page a word belongs to (0-indexed for TabView).
    private func imagePageIndex(for word: Word) -> Int {
        let group = word.imageGroup
        return group <= 1 ? 0 : min(1, images.count - 1)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Image area
            if !images.isEmpty {
                imageArea
            } else {
                noImagePlaceholder
            }

            // Word bar at bottom — compact like full-screen viewer
            if !images.isEmpty {
                wordBar
            }
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle(scene.name)
        .navigationBarTitleDisplayMode(.inline)
        .animation(.spring(response: 0.35, dampingFraction: 0.82), value: selectedWordId)
        .overlay {
            if showTooEasyConfirm {
                VStack(spacing: 8) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title)
                        .foregroundStyle(.orange)
                    Text("Got it! We'll make it harder.")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                }
                .padding(20)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3), value: showTooEasyConfirm)
    }

    // MARK: - Image area

    private var imageArea: some View {
        Group {
            if images.count > 1 {
                TabView(selection: $currentPage) {
                    ForEach(Array(images.enumerated()), id: \.offset) { index, img in
                        zoomableImage(img)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .onChange(of: currentPage) {
                    withAnimation(.spring(response: 0.3)) {
                        scale = 1.0
                        lastScale = 1.0
                        offset = .zero
                        lastOffset = .zero
                    }
                }
            } else if let img = images.first {
                zoomableImage(img)
            }
        }
    }

    private func zoomableImage(_ image: UIImage) -> some View {
        GeometryReader { geo in
            let imageSize = imageFitSize(image: image, in: geo.size)

            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: imageSize.width, height: imageSize.height)
                .scaleEffect(scale)
                .offset(offset)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
                .gesture(
                    MagnifyGesture()
                        .onChanged { value in
                            scale = max(1.0, min(lastScale * value.magnification, 5.0))
                        }
                        .onEnded { _ in
                            lastScale = scale
                            if scale <= 1.0 {
                                withAnimation(.spring(response: 0.3)) {
                                    offset = .zero
                                    lastOffset = .zero
                                }
                            }
                        }
                )
                .simultaneousGesture(
                    DragGesture()
                        .onChanged { value in
                            guard scale > 1.0 else { return }
                            offset = CGSize(
                                width: lastOffset.width + value.translation.width,
                                height: lastOffset.height + value.translation.height
                            )
                        }
                        .onEnded { _ in
                            lastOffset = offset
                        }
                )
                .onTapGesture(count: 2) {
                    withAnimation(.spring(response: 0.3)) {
                        if scale > 1.0 {
                            scale = 1.0
                            lastScale = 1.0
                            offset = .zero
                            lastOffset = .zero
                        } else {
                            scale = 2.5
                            lastScale = 2.5
                        }
                    }
                }
        }
    }

    // MARK: - Word bar (compact)

    private var wordBar: some View {
        VStack(spacing: 0) {
            // Selected word detail — compact single-row layout
            if let word = selectedWord {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(word.english)
                                .font(.headline)
                                .foregroundStyle(.white)
                            Text(word.ipa)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        Text(word.mandarin)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.8))
                        Text(word.definition)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.5))
                            .lineLimit(1)
                    }

                    Spacer()

                    Button {
                        tts.speak(word.english, language: .english)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.callout)
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(themeColor)
                            .clipShape(Circle())
                    }

                    Button {
                        tts.speak(word.mandarin, language: .mandarin)
                    } label: {
                        Text("zh")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(themeColor.opacity(0.6))
                            .clipShape(Circle())
                    }

                    // Mark as Known
                    Button {
                        markWordAsKnown(word)
                    } label: {
                        Image(systemName: "checkmark.circle")
                            .font(.callout)
                            .foregroundStyle(.green)
                            .frame(width: 40, height: 40)
                            .background(.green.opacity(0.15))
                            .clipShape(Circle())
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // Progress + word chips
            HStack(spacing: 8) {
                // Progress counter
                Text("\(seenWordIds.count)/\(words.count)")
                    .font(.caption2.bold())
                    .foregroundStyle(themeColor)
                    .monospacedDigit()

                // Word chips grouped by image
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        if images.count > 1 {
                            imageLabel(1)
                        }
                        ForEach(image1Words) { word in
                            wordChip(word)
                        }

                        if !image2Words.isEmpty {
                            Divider()
                                .frame(height: 22)
                                .overlay(Color.white.opacity(0.2))
                                .padding(.horizontal, 2)
                            if hasImage2 {
                                imageLabel(2)
                                ForEach(image2Words) { word in
                                    wordChip(word)
                                }
                            } else {
                                ProgressView()
                                    .tint(.white.opacity(0.5))
                                    .scaleEffect(0.7)
                                Text("Loading…")
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.4))
                            }
                        }
                    }
                    .padding(.trailing, 16)
                }
            }
            .padding(.leading, 16)
            .padding(.vertical, 8)

            // Too Easy + Continue
            HStack(spacing: 8) {
                // "Too Easy" button — always visible
                Button {
                    tooEasyTapped()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.caption)
                        Text("Too Easy")
                            .font(.caption.bold())
                    }
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.orange.opacity(0.15))
                    .clipShape(Capsule())
                }

                Spacer()

                if allSeen {
                    Button(action: onReady) {
                        Text("Continue")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 24)
                            .frame(height: 44)
                            .background(themeColor)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
        .background(Color(.darkGray).opacity(0.95))
        .animation(.spring(response: 0.3), value: selectedWordId)
        .animation(.spring(response: 0.4), value: allSeen)
    }

    // MARK: - Image label badge

    private func imageLabel(_ number: Int) -> some View {
        Text("\(number)")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 20, height: 20)
            .background(number == 1 ? themeColor : themeColor.opacity(0.6))
            .clipShape(Circle())
    }

    // MARK: - Word chip

    private func wordChip(_ word: Word) -> some View {
        let isSeen = seenWordIds.contains(word.id)
        let isSelected = selectedWordId == word.id

        return Button {
            select(word)
        } label: {
            Text(word.english)
                .font(.caption.bold())
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    isSelected ? themeColor :
                    isSeen ? .white.opacity(0.2) :
                    .white.opacity(0.1)
                )
                .foregroundStyle(
                    isSelected ? .white :
                    isSeen ? .white :
                    .white.opacity(0.7)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isSelected ? Color.clear :
                            isSeen ? themeColor.opacity(0.4) :
                            .white.opacity(0.15),
                            lineWidth: 1
                        )
                )
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - No image error

    private var noImagePlaceholder: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 48))
                .foregroundStyle(.orange)
            VStack(spacing: 8) {
                Text("Image generation failed")
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                Text("The scene image is required to start learning.\nPlease go back and retry.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Helpers

    private func select(_ word: Word) {
        tts.stop()
        selectedWordId = word.id
        seenWordIds.insert(word.id)

        // Auto-switch to the image this word belongs to
        let targetPage = imagePageIndex(for: word)
        if currentPage != targetPage {
            withAnimation(.easeInOut(duration: 0.3)) {
                currentPage = targetPage
                scale = 1.0
                lastScale = 1.0
                offset = .zero
                lastOffset = .zero
            }
        }

        tts.speak(word.english, language: .english)
    }

    private func imageFitSize(image: UIImage, in containerSize: CGSize) -> CGSize {
        let imgW = image.size.width
        let imgH = image.size.height
        guard imgW > 0, imgH > 0 else { return containerSize }
        let widthRatio = containerSize.width / imgW
        let heightRatio = containerSize.height / imgH
        let ratio = min(widthRatio, heightRatio)
        return CGSize(width: imgW * ratio, height: imgH * ratio)
    }

    // MARK: - Level calibration actions

    private func markWordAsKnown(_ word: Word) {
        // Determine category from the world that contains this scene
        let category = sceneCategoryId()

        let known = KnownWord(word: word.english, category: category)
        modelContext.insert(known)

        // Record signal for recalibration
        let catLevel = LevelRecalibrationEngine.getOrCreateLevel(for: category, context: modelContext)
        let engine = LevelRecalibrationEngine()
        let signal = LevelRecalibrationEngine.RecalibrationSignal(
            category: category,
            signalType: .markAsKnown,
            value: 1.0,
            timestamp: Date()
        )
        _ = engine.processSignal(signal, categoryLevel: catLevel)
        try? modelContext.save()

        // Mark as seen so they can proceed
        seenWordIds.insert(word.id)
    }

    private func tooEasyTapped() {
        let category = sceneCategoryId()
        let catLevel = LevelRecalibrationEngine.getOrCreateLevel(for: category, context: modelContext)
        let engine = LevelRecalibrationEngine()
        let signal = LevelRecalibrationEngine.RecalibrationSignal(
            category: category,
            signalType: .tooEasyTapped,
            value: 1.0,
            timestamp: Date()
        )
        if let newLevel = engine.processSignal(signal, categoryLevel: catLevel) {
            // Update UserProfile for backward compatibility
            let descriptor = FetchDescriptor<UserProfile>()
            if let profile = try? modelContext.fetch(descriptor).first {
                profile.vocabularyLevel = newLevel.vocabularyLevelValue
            }
        }
        try? modelContext.save()

        showTooEasyConfirm = true
        // Auto-dismiss after 2 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            showTooEasyConfirm = false
        }
    }

    /// Derive the scene category from the world name
    private func sceneCategoryId() -> String {
        // Map world names to category IDs
        let worldName = scene.name.lowercased()
        for cat in PlacementTestEngine.categories {
            if worldName.contains(cat.name.lowercased().prefix(4)) {
                return cat.id
            }
        }
        return "general"
    }
}
