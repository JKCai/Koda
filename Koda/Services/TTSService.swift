import AVFoundation

/// Text-to-speech wrapper using iOS's built-in AVSpeechSynthesizer.
/// Supports English (Australian accent preferred) and Mandarin.
@Observable
final class TTSService: NSObject {
    private var synthesizer = AVSpeechSynthesizer()
    private(set) var isSpeaking: Bool = false

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    // MARK: - Public API

    func speak(_ text: String, language: Language = .english) {
        guard !text.isEmpty else { return }

        // Stop any current speech first
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        // Reconfigure audio session before every utterance — another service
        // (e.g. microphone permission request) may have changed the category.
        activateAudioSession()

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = preferredVoice(for: language)
        utterance.rate  = language == .english ? 0.45 : 0.4
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        // Give the audio pipeline time to set up after stopping / session change
        utterance.preUtteranceDelay = 0.15

        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }

    // MARK: - Private helpers

    private func preferredVoice(for language: Language) -> AVSpeechSynthesisVoice? {
        switch language {
        case .english:
            // Try Australian English first, then US, then any English voice installed
            if let au = AVSpeechSynthesisVoice(language: "en-AU") { return au }
            if let us = AVSpeechSynthesisVoice(language: "en-US") { return us }
            // Last resort: pick any English voice from installed voices
            return AVSpeechSynthesisVoice.speechVoices()
                .first { $0.language.hasPrefix("en") }
        case .mandarin:
            if let cn = AVSpeechSynthesisVoice(language: "zh-CN") { return cn }
            return AVSpeechSynthesisVoice.speechVoices()
                .first { $0.language.hasPrefix("zh") }
        }
    }

    private func activateAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            // .playback overrides silent-mode switch so TTS is always audible
            try session.setCategory(
                .playback,
                mode: .spokenAudio,
                options: [.duckOthers]
            )
            try session.setActive(true, options: [])
        } catch {
            print("[TTSService] Audio session error: \(error.localizedDescription)")
        }
    }

    enum Language {
        case english, mandarin
    }
}

// MARK: - AVSpeechSynthesizerDelegate

extension TTSService: AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        isSpeaking = true
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        isSpeaking = false
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        isSpeaking = false
    }
}
