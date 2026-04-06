import Speech
import AVFoundation

@Observable
final class SpeechTranscriptionService {

    var transcriptionResult: String = ""
    var confidence: Double = 0
    var isTranscribing: Bool = false
    var error: String?

    func requestAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    func transcribe(audioURL: URL) async throws -> TranscriptionResult {
        isTranscribing = true
        error = nil
        defer { isTranscribing = false }

        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-AU")) else {
            guard let fallback = SFSpeechRecognizer(locale: Locale(identifier: "en-US")) else {
                throw TranscriptionError.recognizerUnavailable
            }
            return try await performTranscription(recognizer: fallback, audioURL: audioURL)
        }

        if recognizer.supportsOnDeviceRecognition {
            return try await performTranscription(recognizer: recognizer, audioURL: audioURL, onDevice: true)
        } else {
            return try await performTranscription(recognizer: recognizer, audioURL: audioURL, onDevice: false)
        }
    }

    private func performTranscription(
        recognizer: SFSpeechRecognizer,
        audioURL: URL,
        onDevice: Bool = false
    ) async throws -> TranscriptionResult {
        let request = SFSpeechURLRecognitionRequest(url: audioURL)
        request.requiresOnDeviceRecognition = onDevice
        request.shouldReportPartialResults = false

        return try await withCheckedThrowingContinuation { continuation in
            var hasResumed = false
            recognizer.recognitionTask(with: request) { [weak self] result, error in
                guard !hasResumed else { return }

                if let error = error {
                    hasResumed = true
                    continuation.resume(throwing: TranscriptionError.recognitionFailed(error.localizedDescription))
                    return
                }

                guard let result = result, result.isFinal else { return }
                hasResumed = true

                let transcript = result.bestTranscription.formattedString
                let segments = result.bestTranscription.segments
                let avgConfidence = segments.isEmpty ? 0.0 :
                    segments.reduce(0.0) { $0 + Double($1.confidence) } / Double(segments.count)

                let wordConfidences = segments.map { segment in
                    WordConfidence(
                        word: segment.substring,
                        confidence: Double(segment.confidence),
                        duration: segment.duration
                    )
                }

                self?.transcriptionResult = transcript
                self?.confidence = avgConfidence

                continuation.resume(returning: TranscriptionResult(
                    transcript: transcript,
                    averageConfidence: avgConfidence,
                    wordConfidences: wordConfidences
                ))
            }
        }
    }

    struct TranscriptionResult {
        let transcript: String
        let averageConfidence: Double
        let wordConfidences: [WordConfidence]
    }

    struct WordConfidence {
        let word: String
        let confidence: Double
        let duration: TimeInterval
    }

    enum TranscriptionError: LocalizedError {
        case recognizerUnavailable
        case notAuthorized
        case recognitionFailed(String)

        var errorDescription: String? {
            switch self {
            case .recognizerUnavailable:
                return "Speech recognition is not available on this device."
            case .notAuthorized:
                return "Speech recognition permission is required."
            case .recognitionFailed(let reason):
                return "Transcription failed: \(reason)"
            }
        }
    }
}
