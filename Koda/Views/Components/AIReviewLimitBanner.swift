import SwiftUI

/// Paywall prompt shown when free user hits daily AI review limit.
struct AIReviewLimitBanner: View {
    let onUpgrade: () -> Void
    let onKeepPracticing: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "sparkles")
                .font(.largeTitle)
                .foregroundStyle(.orange)

            Text("You've used all 3 AI reviews today!")
                .font(.headline)
                .multilineTextAlignment(.center)

            Text("You can still record and practice — or upgrade to Koda Pro for unlimited AI feedback.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                Button("Keep Practicing") {
                    onKeepPracticing()
                }
                .buttonStyle(.bordered)

                Button("Upgrade to Pro") {
                    onUpgrade()
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
            }
        }
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
