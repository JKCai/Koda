import SwiftUI

/// Displays the AI model answer with TTS playback.
struct ModelAnswerView: View {
    let modelAnswer: String
    let tts: TTSService

    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header
            Button {
                withAnimation { expanded.toggle() }
            } label: {
                HStack {
                    Image(systemName: "text.bubble.fill")
                        .foregroundStyle(.blue)
                    Text("Model Answer")
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            if expanded {
                Text(modelAnswer)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(12)
                    .background(Color(.tertiarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                Button {
                    if tts.isSpeaking {
                        tts.stop()
                    } else {
                        tts.speak(modelAnswer, language: .english)
                    }
                } label: {
                    Label(
                        tts.isSpeaking ? "Stop" : "Listen to Example",
                        systemImage: tts.isSpeaking ? "stop.circle.fill" : "speaker.wave.2.fill"
                    )
                    .font(.caption.bold())
                    .foregroundStyle(.blue)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.blue.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
