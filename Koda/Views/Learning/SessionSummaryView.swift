import SwiftUI
import SwiftData

/// Final screen shown after a quiz — star rating, score, and stats.
struct SessionSummaryView: View {
    let unit: LearningUnit
    let scene: KodaScene
    let themeColor: Color
    let correctCount: Int
    let onDone: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(SyncService.self) private var sync
    @Query private var profiles: [UserProfile]

    @State private var starsAnimated = false
    @State private var appeared = false
    @State private var showDescribe = false

    private var totalWords: Int { unit.words.count }
    private var score: Double { totalWords > 0 ? Double(correctCount) / Double(totalWords) : 0 }
    private var stars: Int { unit.starRating(firstAttemptCorrect: correctCount, total: totalWords) }
    private var incorrectCount: Int { totalWords - correctCount }

    var body: some View {
        ZStack {
        Color(.systemBackground).ignoresSafeArea()
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 28) {
                // Stars
                HStack(spacing: 12) {
                    ForEach(1...3, id: \.self) { i in
                        Image(systemName: i <= stars ? "star.fill" : "star")
                            .font(.system(size: 52))
                            .foregroundStyle(i <= stars ? .yellow : Color(.systemGray4))
                            .scaleEffect(starsAnimated && i <= stars ? 1 : 0.4)
                            .opacity(starsAnimated ? 1 : 0)
                            .animation(
                                .spring(response: 0.5, dampingFraction: 0.6)
                                .delay(Double(i) * 0.15),
                                value: starsAnimated
                            )
                    }
                }

                // Score text
                VStack(spacing: 8) {
                    Text(scoreHeadline)
                        .font(.title.bold())
                        .multilineTextAlignment(.center)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 16)

                    Text("\(correctCount) of \(totalWords) correct")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .opacity(appeared ? 1 : 0)
                }
                .animation(.easeOut(duration: 0.4).delay(0.5), value: appeared)

                // Stats row
                HStack(spacing: 0) {
                    SummaryStatCell(value: "\(correctCount)", label: "Correct", color: .green)
                    Divider().frame(height: 40)
                    SummaryStatCell(value: "\(incorrectCount)", label: "To review", color: incorrectCount > 0 ? .orange : .secondary)
                    Divider().frame(height: 40)
                    SummaryStatCell(value: "\(Int(score * 100))%", label: "Score", color: themeColor)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .opacity(appeared ? 1 : 0)
                .animation(.easeOut(duration: 0.4).delay(0.6), value: appeared)

                // Notebook note
                if incorrectCount > 0 {
                    HStack(spacing: 8) {
                        Image(systemName: "book.closed.fill").foregroundStyle(.orange)
                        Text("\(incorrectCount) word\(incorrectCount == 1 ? "" : "s") added to your Notebook for review.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .opacity(appeared ? 1 : 0)
                    .animation(.easeOut.delay(0.7), value: appeared)
                }
            }
            .padding(.horizontal, 28)

            Spacer()

            // Buttons
            VStack(spacing: 10) {
                // Describe Scene — featured CTA with gradient accent
                if unit.imageData != nil {
                    Button {
                        saveProgress()
                        showDescribe = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "mic.fill")
                                .font(.body)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Describe this Scene")
                                    .font(.subheadline.bold())
                                Text("Practice speaking with AI feedback")
                                    .font(.caption2)
                                    .opacity(0.85)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.bold())
                                .opacity(0.7)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 14)
                        .background(
                            LinearGradient(
                                colors: [.orange, .orange.opacity(0.85)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .opacity(appeared ? 1 : 0)
                    .animation(.easeOut.delay(0.8), value: appeared)
                }

                // Done button — secondary style
                Button(action: {
                    saveProgress()
                    onDone()
                }) {
                    Text("Back to Map")
                        .font(.subheadline.bold())
                        .foregroundStyle(themeColor)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(themeColor.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .opacity(appeared ? 1 : 0)
                .animation(.easeOut.delay(0.9), value: appeared)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 48)
        }
        } // ZStack
        .navigationTitle("Session Complete!")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showDescribe) {
            SceneDescribeView(unit: unit, scene: scene, themeColor: themeColor)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { starsAnimated = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { appeared = true }
        }
    }

    // MARK: - Helpers

    private var scoreHeadline: String {
        switch stars {
        case 3: return "Perfect!"
        case 2: return "Great work!"
        case 1: return "Good start!"
        default: return "Keep practising!"
        }
    }

    private func saveProgress() {
        // Update unit stars
        unit.stars = stars
        unit.isCompleted = true
        unit.completedAt = Date()

        // Update profile stats
        if let profile = profiles.first {
            profile.totalWordsLearned += totalWords
            profile.totalSessionsCompleted += 1

            // Record streak activity
            let sm = StreakManager()
            let session = DailySession()
            session.wordsLearned = totalWords
            modelContext.insert(session)
            sm.recordActivity(profile: profile, session: session)

            // Sync to Supabase if signed in
            Task { await sync.upsertProfile(profile) }
        }

        try? modelContext.save()
    }
}

private struct SummaryStatCell: View {
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value).font(.title2.bold()).foregroundStyle(color)
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
