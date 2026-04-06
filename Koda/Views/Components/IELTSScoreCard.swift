import SwiftUI

/// IELTS-style score card showing 4 criteria + overall band.
struct IELTSScoreCard: View {
    let result: SceneDescribeEvaluator.EvaluationResult
    let themeColor: Color

    var body: some View {
        VStack(spacing: 16) {
            // Overall band score
            overallScoreCircle

            // Four criteria
            HStack(spacing: 8) {
                ScorePill(label: "Vocabulary", score: result.vocabularyCoverage, color: .blue)
                ScorePill(label: "Fluency", score: result.fluencyCoherence, color: .green)
                ScorePill(label: "Grammar", score: result.grammaticalRange, color: .orange)
                ScorePill(label: "Pronunciation", score: result.pronunciation, color: .purple)
            }

            Divider()

            // Words used vs missed
            wordsSection

            // Grammar corrections
            if !result.grammarCorrections.isEmpty {
                Divider()
                correctionsSection
            }

            // Improvement tips
            if !result.improvementTips.isEmpty {
                Divider()
                tipsSection
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Overall Score

    private var overallScoreCircle: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .stroke(Color(.systemGray5), lineWidth: 6)
                    .frame(width: 80, height: 80)

                Circle()
                    .trim(from: 0, to: result.overallBand / 9.0)
                    .stroke(bandColor(result.overallBand), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .frame(width: 80, height: 80)
                    .rotationEffect(.degrees(-90))

                Text(String(format: "%.1f", result.overallBand))
                    .font(.title.bold())
                    .foregroundStyle(bandColor(result.overallBand))
            }

            Text("Overall Band")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Words Section

    private var wordsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !result.wordsUsedCorrectly.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .font(.caption)
                        Text("Words Used (\(result.wordsUsedCorrectly.count))")
                            .font(.caption.bold())
                    }
                    FlowLayout(spacing: 4) {
                        ForEach(result.wordsUsedCorrectly, id: \.self) { word in
                            Text(word)
                                .font(.caption2)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.green.opacity(0.15))
                                .foregroundStyle(.green)
                                .clipShape(Capsule())
                        }
                    }
                }
            }

            if !result.wordsMissed.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.red)
                            .font(.caption)
                        Text("Words Missed (\(result.wordsMissed.count))")
                            .font(.caption.bold())
                    }
                    FlowLayout(spacing: 4) {
                        ForEach(result.wordsMissed, id: \.self) { word in
                            Text(word)
                                .font(.caption2)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.red.opacity(0.15))
                                .foregroundStyle(.red)
                                .clipShape(Capsule())
                        }
                    }
                }
            }
        }
    }

    // MARK: - Corrections

    private var correctionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: "pencil.circle.fill")
                    .foregroundStyle(.orange)
                    .font(.caption)
                Text("Grammar Corrections")
                    .font(.caption.bold())
            }

            ForEach(result.grammarCorrections, id: \.self) { correction in
                Text(correction)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    // MARK: - Tips

    private var tipsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: "lightbulb.fill")
                    .foregroundStyle(.yellow)
                    .font(.caption)
                Text("Improvement Tips")
                    .font(.caption.bold())
            }

            ForEach(Array(result.improvementTips.enumerated()), id: \.offset) { index, tip in
                HStack(alignment: .top, spacing: 6) {
                    Text("\(index + 1).")
                        .font(.caption.bold())
                        .foregroundStyle(themeColor)
                    Text(tip)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Helpers

    private func bandColor(_ score: Double) -> Color {
        switch score {
        case 7.0...: return .green
        case 5.0..<7.0: return .orange
        default: return .red
        }
    }
}

// MARK: - Score Pill

private struct ScorePill: View {
    let label: String
    let score: Double
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(String(format: "%.1f", score))
                .font(.subheadline.bold())
                .foregroundStyle(color)
            Text(label)
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(color.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}
