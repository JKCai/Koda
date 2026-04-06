import SwiftUI
import SwiftData

/// Compact energy indicator shown in the navigation bar.
struct EnergyIndicatorView: View {
    @Query private var profiles: [UserProfile]

    private var profile: UserProfile? { profiles.first }

    var body: some View {
        if let profile {
            HStack(spacing: 4) {
                Image(systemName: "bolt.fill")
                    .foregroundStyle(.yellow)
                    .font(.caption.bold())
                Text((profile.isPro || profile.promoCodeRedeemed != nil) ? "∞" : "\(profile.energy)")
                    .font(.caption.bold())
                    .foregroundStyle(profile.energy == 0 ? .red : .primary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.regularMaterial)
            .clipShape(Capsule())
        }
    }
}
