import SwiftUI

/// Flame badge showing the user's current streak.
struct StreakBadge: View {
    let streak: Int
    var isActive: Bool = true

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .foregroundStyle(isActive ? .orange : .gray)
            Text("\(streak)")
                .font(.headline.bold())
                .foregroundStyle(isActive ? .primary : .secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(isActive ? Color.orange.opacity(0.15) : Color(.systemGray5))
        )
    }
}

#Preview {
    HStack {
        StreakBadge(streak: 14)
        StreakBadge(streak: 0, isActive: false)
    }
    .padding()
}
