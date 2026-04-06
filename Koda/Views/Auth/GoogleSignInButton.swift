import SwiftUI

/// Reusable "Continue with Google" button used in both login and sign-up flows.
struct GoogleSignInButton: View {
    @Environment(AuthService.self) private var auth
    let isLoading: Bool

    var body: some View {
        Button {
            Task { await auth.signInWithGoogle() }
        } label: {
            HStack(spacing: 10) {
                // Google "G" mark approximated with SF Symbols fallback
                ZStack {
                    Circle().fill(.white).frame(width: 22, height: 22)
                    Text("G")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(red: 0.26, green: 0.52, blue: 0.96))
                }

                Text("Continue with Google")
                    .font(.subheadline.bold())
                    .foregroundStyle(Color(.label))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color(.systemGray4), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
        }
        .disabled(isLoading)
        .buttonStyle(.plain)
    }
}
