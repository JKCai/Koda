import SwiftUI

/// Simple waveform visualizer driven by audio power level.
struct WaveformView: View {
    let power: Float    // -160 to 0 dB from AVAudioRecorder
    let color: Color

    @State private var bars: [CGFloat] = Array(repeating: 0.05, count: 30)

    private var normalizedPower: CGFloat {
        // Convert dB range (-160...0) to 0...1
        let minDb: Float = -60
        let clampedPower = max(minDb, min(power, 0))
        return CGFloat((clampedPower - minDb) / (0 - minDb))
    }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<bars.count, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2)
                    .fill(color.opacity(0.6 + Double(bars[index]) * 0.4))
                    .frame(width: 4, height: max(4, bars[index] * 60))
            }
        }
        .onChange(of: power) {
            withAnimation(.easeOut(duration: 0.1)) {
                // Shift bars left and add new value
                bars.removeFirst()
                let jitter = CGFloat.random(in: -0.1...0.1)
                bars.append(max(0.05, normalizedPower + jitter))
            }
        }
    }
}
