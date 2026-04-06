import SwiftUI
import SwiftData
import AVFoundation

/// Main Scene Describe feature view.
/// Flow: Record → Transcribe → (optional) AI Evaluate → Results
struct SceneDescribeView: View {
    let unit: LearningUnit
    let scene: KodaScene
    let themeColor: Color
    var onDone: (() -> Void)? = nil

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var trackers: [AIReviewTracker]

    @State private var phase: Phase = .ready
    @State private var recorder = AudioRecorderService()
    @State private var transcriber = SpeechTranscriptionService()
    @State private var transcript = ""
    @State private var wordConfidences: [SpeechTranscriptionService.WordConfidence] = []
    @State private var audioURL: URL?
    @State private var evaluationResult: SceneDescribeEvaluator.EvaluationResult?
    @State private var errorMessage: String?
    @State private var tts = TTSService()
    @State private var showLimitBanner = false
    @State private var showFullScreenImage = false

    enum Phase {
        case ready
        case recording
        case transcribing
        case transcribed    // User sees transcript, can choose AI review or retry
        case reviewing
        case evaluated
        case error
    }

    private var targetWords: [String] {
        unit.words.map(\.english)
    }

    private var reviewTracker: AIReviewTracker {
        if let existing = trackers.first { return existing }
        let new = AIReviewTracker()
        modelContext.insert(new)
        try? modelContext.save()
        return new
    }

    private var remainingReviews: Int {
        reviewTracker.remainingReviews(isProSubscriber: false)
    }

    // MARK: - Scene image

    private var sceneImages: [UIImage] {
        [unit.imageData, unit.imageData2]
            .compactMap { $0 }
            .compactMap { UIImage(data: $0) }
    }

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            if phase == .recording {
                // Recording mode: image fills screen, controls at bottom
                recordingFullScreenLayout
            } else {
                ScrollView {
                    VStack(spacing: 20) {
                        sceneImageSection

                        instructionSection

                        switch phase {
                        case .ready:
                            readySection
                        case .recording:
                            EmptyView() // handled above
                        case .transcribing:
                            loadingSection(text: "Transcribing your speech...")
                        case .transcribed:
                            transcribedSection
                        case .reviewing:
                            loadingSection(text: "AI is reviewing your description...")
                        case .evaluated:
                            evaluatedSection
                        case .error:
                            errorSection
                        }
                    }
                    .padding()
                    .padding(.bottom, 40)
                }
            }
        }
        .navigationTitle("Describe the Scene")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 4) {
                    Image(systemName: "sparkles")
                        .font(.caption2)
                    Text("\(remainingReviews)/\(AIReviewTracker.freeLimit)")
                        .font(.caption.bold())
                }
                .foregroundStyle(.orange)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.orange.opacity(0.12))
                .clipShape(Capsule())
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .fullScreenCover(isPresented: $showFullScreenImage) {
            let imgs = [unit.imageData, unit.imageData2]
                .compactMap { $0 }
                .compactMap { UIImage(data: $0) }
            if !imgs.isEmpty {
                FullScreenImageView(
                    images: imgs,
                    initialPage: 0,
                    words: unit.words,
                    themeColor: themeColor,
                    onDismiss: { showFullScreenImage = false }
                )
            }
        }
        .onDisappear {
            recorder.stopPlayback()
            tts.stop()
        }
    }

    // MARK: - Scene Image

    @ViewBuilder
    private var sceneImageSection: some View {
        let imgs = sceneImages
        if imgs.count > 1 {
            TabView {
                ForEach(Array(imgs.enumerated()), id: \.offset) { _, img in
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .clipped()
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .frame(height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .onTapGesture {
                if phase != .recording { showFullScreenImage = true }
            }
        } else if let image = imgs.first {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 200)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .onTapGesture {
                    if phase != .recording { showFullScreenImage = true }
                }
        } else {
            RoundedRectangle(cornerRadius: 16)
                .fill(themeColor.opacity(0.08))
                .frame(height: 200)
                .overlay(
                    VStack(spacing: 8) {
                        Image(systemName: "photo")
                            .font(.system(size: 36))
                            .foregroundStyle(themeColor.opacity(0.3))
                        Text("No image available")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                )
        }
    }

    // MARK: - Instruction

    private var instructionSection: some View {
        VStack(spacing: 6) {
            Text("Describe what you see in the image")
                .font(.headline)
            Text("Try to use as many vocabulary words as possible (\(targetWords.count) words)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Ready

    private var readySection: some View {
        VStack(spacing: 16) {
            // Word chips preview
            wordChipsPreview

            // Record button
            Button {
                Task { await startRecording() }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "mic.fill")
                        .font(.title2)
                    Text("Start Recording")
                        .font(.headline)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(themeColor)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }

            Text("Up to 60 seconds")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }

    // MARK: - Recording (full screen layout)

    private var recordingFullScreenLayout: some View {
        VStack(spacing: 0) {
            // Images fill available space — swipeable if two
            let imgs = sceneImages
            if imgs.count > 1 {
                TabView {
                    ForEach(Array(imgs.enumerated()), id: \.offset) { _, img in
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .clipped()
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
            } else if let image = imgs.first {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            }

            // Compact recording controls pinned at bottom
            VStack(spacing: 12) {
                // Timer + waveform row
                HStack(spacing: 16) {
                    // Recording indicator
                    Circle()
                        .fill(.red)
                        .frame(width: 10, height: 10)
                        .opacity(recorder.currentTime.truncatingRemainder(dividingBy: 1.0) < 0.5 ? 1 : 0.3)
                        .animation(.easeInOut(duration: 0.5).repeatForever(), value: recorder.currentTime)

                    Text(timeString(recorder.currentTime))
                        .font(.system(size: 22, weight: .medium, design: .monospaced))
                        .foregroundStyle(.primary)

                    Spacer()

                    // Mini waveform
                    WaveformView(power: recorder.averagePower, color: themeColor)
                        .frame(width: 100, height: 30)
                }

                // Progress bar
                ProgressView(value: recorder.currentTime, total: AudioRecorderService.maxDuration)
                    .tint(themeColor)

                // Stop button
                Button {
                    stopRecording()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "stop.fill")
                            .font(.subheadline)
                        Text("Stop Recording")
                            .font(.subheadline.bold())
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(.red)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(Color(.systemBackground))
        }
    }

    // MARK: - Transcribed

    private var transcribedSection: some View {
        VStack(spacing: 16) {
            // Transcript display
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "text.quote")
                        .foregroundStyle(themeColor)
                    Text("Your Description")
                        .font(.subheadline.bold())
                    Spacer()
                }

                Text(transcript)
                    .font(.body)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            // Playback button
            if let url = audioURL {
                Button {
                    if recorder.isPlaying {
                        recorder.stopPlayback()
                    } else {
                        recorder.playAudio(url: url)
                    }
                } label: {
                    Label(
                        recorder.isPlaying ? "Stop Playback" : "Play Recording",
                        systemImage: recorder.isPlaying ? "stop.circle.fill" : "play.circle.fill"
                    )
                    .font(.subheadline.bold())
                    .foregroundStyle(themeColor)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(themeColor.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }

            // Action buttons
            HStack(spacing: 12) {
                // Try Again
                Button {
                    retryRecording()
                } label: {
                    Label("Try Again", systemImage: "arrow.counterclockwise")
                        .font(.subheadline.bold())
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                // Get AI Review
                Button {
                    Task { await requestAIReview() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                        Text("Get AI Review")
                    }
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(remainingReviews > 0 ? themeColor : Color.gray)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(remainingReviews <= 0)
            }

            if remainingReviews <= 0 {
                AIReviewLimitBanner(
                    onUpgrade: { /* future Pro upgrade */ },
                    onKeepPracticing: { retryRecording() }
                )
            }
        }
    }

    // MARK: - Evaluated

    @ViewBuilder
    private var evaluatedSection: some View {
        if let result = evaluationResult {
            VStack(spacing: 20) {
                IELTSScoreCard(result: result, themeColor: themeColor)

                // Model answer
                ModelAnswerView(
                    modelAnswer: result.modelAnswer,
                    tts: tts
                )

                // Action buttons
                HStack(spacing: 12) {
                    Button {
                        retryRecording()
                    } label: {
                        Label("Try Again", systemImage: "arrow.counterclockwise")
                            .font(.subheadline.bold())
                            .foregroundStyle(themeColor)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(themeColor.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    Button {
                        if let onDone { onDone() } else { dismiss() }
                    } label: {
                        Text(onDone != nil ? "Continue" : "Done")
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(themeColor)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }
    }

    // MARK: - Loading

    private func loadingSection(text: String) -> some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    // MARK: - Error

    private var errorSection: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundStyle(.orange)

            Text(errorMessage ?? "Something went wrong")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button {
                retryRecording()
            } label: {
                Label("Try Again", systemImage: "arrow.counterclockwise")
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(themeColor)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(.vertical, 20)
    }

    // MARK: - Word chips

    private var wordChipsPreview: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Target Words")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            FlowLayout(spacing: 6) {
                ForEach(targetWords, id: \.self) { word in
                    Text(word)
                        .font(.caption)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(themeColor.opacity(0.1))
                        .foregroundStyle(themeColor)
                        .clipShape(Capsule())
                }
            }
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Actions

    private func startRecording() async {
        do {
            let url = try await recorder.startRecording()
            audioURL = url
            phase = .recording
        } catch {
            errorMessage = error.localizedDescription
            phase = .error
        }
    }

    private func stopRecording() {
        recorder.stopRecording()
        phase = .transcribing

        Task {
            // Wait for the audio file to finalize on disk
            try? await Task.sleep(for: .milliseconds(500))

            do {
                let authorized = await transcriber.requestAuthorization()
                guard authorized else {
                    errorMessage = "Speech recognition permission is required."
                    phase = .error
                    return
                }

                guard let url = audioURL else {
                    errorMessage = "No audio recording found."
                    phase = .error
                    return
                }

                let result = try await transcriber.transcribe(audioURL: url)
                transcript = result.transcript
                wordConfidences = result.wordConfidences

                if transcript.isEmpty {
                    errorMessage = "No speech detected. Please speak clearly and try again."
                    phase = .error
                    return
                }

                phase = .transcribed
            } catch {
                errorMessage = "Transcription failed: \(error.localizedDescription)"
                phase = .error
            }
        }
    }

    private func requestAIReview() async {
        let tracker = reviewTracker
        guard tracker.canReview(isProSubscriber: false) else {
            showLimitBanner = true
            return
        }

        phase = .reviewing

        let rateLimiter = APIRateLimiter()
        let apiService = APIService(rateLimiter: rateLimiter)
        let evaluator = SceneDescribeEvaluator(apiService: apiService, reviewTracker: tracker)

        do {
            let result = try await evaluator.evaluate(
                transcript: transcript,
                sceneName: scene.name,
                targetWords: targetWords,
                wordConfidences: wordConfidences,
                isProSubscriber: false
            )

            evaluationResult = result
            phase = .evaluated

            // Save session
            saveSession(result: result)

            // Add missed words to notebook
            addMissedWordsToNotebook(result.wordsMissed)

            try? modelContext.save()
        } catch let error as SceneDescribeEvaluator.EvaluationError {
            if case .dailyLimitReached = error {
                showLimitBanner = true
                phase = .transcribed
            } else {
                errorMessage = error.localizedDescription
                phase = .error
            }
        } catch {
            errorMessage = error.localizedDescription
            phase = .error
        }
    }

    private func retryRecording() {
        recorder.stopPlayback()
        transcript = ""
        wordConfidences = []
        audioURL = nil
        evaluationResult = nil
        errorMessage = nil
        phase = .ready
    }

    private func saveSession(result: SceneDescribeEvaluator.EvaluationResult) {
        let session = SceneDescribeSession(
            sceneId: scene.id,
            sceneName: scene.name,
            targetWords: targetWords
        )
        session.transcript = transcript
        session.durationSeconds = recorder.currentTime
        session.isEvaluated = true
        session.vocabularyCoverageScore = result.vocabularyCoverage
        session.fluencyCoherenceScore = result.fluencyCoherence
        session.grammaticalRangeScore = result.grammaticalRange
        session.pronunciationScore = result.pronunciation
        session.overallBandScore = result.overallBand
        session.wordsUsedCorrectly = result.wordsUsedCorrectly
        session.wordsMissed = result.wordsMissed
        session.grammarCorrections = result.grammarCorrections
        session.improvementTips = result.improvementTips
        session.modelAnswer = result.modelAnswer
        session.audioFileURL = audioURL?.absoluteString

        modelContext.insert(session)
    }

    private func addMissedWordsToNotebook(_ missedWords: [String]) {
        for wordString in missedWords {
            guard let word = unit.words.first(where: {
                $0.english.lowercased() == wordString.lowercased()
            }) else { continue }

            // Check if already in notebook
            let wordId = word.id
            let descriptor = FetchDescriptor<NotebookEntry>(
                predicate: #Predicate { $0.wordId == wordId }
            )
            let existing = (try? modelContext.fetch(descriptor)) ?? []
            guard existing.isEmpty else { continue }

            let entry = NotebookEntry(
                wordId: word.id,
                wordEnglish: word.english,
                wordMandarin: word.mandarin,
                wordIPA: word.ipa,
                addedReason: .sceneDescribeMissed
            )
            modelContext.insert(entry)
        }
    }

    private func timeString(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

// MARK: - Flow Layout (for word chips)

struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrangeSubviews(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrangeSubviews(proposal: proposal, subviews: subviews)
        for (index, position) in result.positions.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y), proposal: .unspecified)
        }
    }

    private func arrangeSubviews(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, positions: [CGPoint]) {
        let maxWidth = proposal.width ?? .infinity
        var positions: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxX: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
            maxX = max(maxX, x)
        }

        return (CGSize(width: maxX, height: y + rowHeight), positions)
    }
}
