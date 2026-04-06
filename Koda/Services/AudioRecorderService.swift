import AVFoundation

@MainActor
@Observable
final class AudioRecorderService: NSObject {

    enum RecordingState {
        case idle
        case recording
        case finished(URL)
        case error(String)
    }

    var state: RecordingState = .idle
    var currentTime: TimeInterval = 0
    var averagePower: Float = 0

    static let maxDuration: TimeInterval = 60

    private var audioRecorder: AVAudioRecorder?
    private var displayLink: CADisplayLink?
    private var audioPlayer: AVAudioPlayer?
    private(set) var isPlaying = false

    // MARK: - Recording

    func startRecording() async throws -> URL {
        let session = AVAudioSession.sharedInstance()
        let permitted = await AVAudioApplication.requestRecordPermission()
        guard permitted else {
            state = .error("Microphone access denied. Enable it in Settings.")
            throw RecordingError.microphonePermissionDenied
        }

        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try session.setActive(true)

        let fileName = "koda_describe_\(UUID().uuidString).m4a"
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]

        audioRecorder = try AVAudioRecorder(url: fileURL, settings: settings)
        audioRecorder?.isMeteringEnabled = true
        audioRecorder?.delegate = self
        audioRecorder?.record(forDuration: Self.maxDuration)

        state = .recording
        currentTime = 0

        // Use CADisplayLink for smooth UI updates on the main run loop
        displayLink?.invalidate()
        let link = CADisplayLink(target: self, selector: #selector(updateMeters))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 10, maximum: 15)
        link.add(to: .main, forMode: .common)
        displayLink = link

        return fileURL
    }

    @objc private func updateMeters() {
        guard let recorder = audioRecorder, recorder.isRecording else { return }
        currentTime = recorder.currentTime
        recorder.updateMeters()
        averagePower = recorder.averagePower(forChannel: 0)

        if recorder.currentTime >= Self.maxDuration {
            stopRecording()
        }
    }

    func stopRecording() {
        displayLink?.invalidate()
        displayLink = nil

        guard let recorder = audioRecorder else { return }
        let url = recorder.url
        recorder.stop()
        audioRecorder = nil  // Release recorder to flush file

        state = .finished(url)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: - Playback

    func playAudio(url: URL) {
        stopPlayback()
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.delegate = self
            audioPlayer?.play()
            isPlaying = true
        } catch {
            isPlaying = false
        }
    }

    func stopPlayback() {
        audioPlayer?.stop()
        audioPlayer = nil
        isPlaying = false
    }

    // MARK: - Cleanup

    func cleanupOldRecordings() {
        let tempDir = FileManager.default.temporaryDirectory
        if let files = try? FileManager.default.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil) {
            for file in files where file.lastPathComponent.hasPrefix("koda_describe_") {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }

    enum RecordingError: LocalizedError {
        case microphonePermissionDenied
        case recordingFailed(String)

        var errorDescription: String? {
            switch self {
            case .microphonePermissionDenied:
                return "Microphone access is required to record your description."
            case .recordingFailed(let reason):
                return "Recording failed: \(reason)"
            }
        }
    }
}

extension AudioRecorderService: AVAudioRecorderDelegate {
    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor in
            if !flag {
                state = .error("Recording finished unexpectedly.")
            }
        }
    }
}

extension AudioRecorderService: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            isPlaying = false
        }
    }
}
