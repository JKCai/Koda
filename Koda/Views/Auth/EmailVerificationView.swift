import SwiftUI

struct EmailVerificationView: View {
    let email: String
    @Environment(AuthService.self) private var auth
    @State private var didResend    = false
    @State private var isResending  = false
    @State private var appeared     = false

    var body: some View {
        ZStack {
            // Background matching auth coordinator
            LinearGradient(
                colors: [Color.brandGreen, Color.brandGreenHero],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                // Icon
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.15))
                        .frame(width: 110, height: 110)
                    Image(systemName: "envelope.badge.fill")
                        .font(.system(size: 50))
                        .foregroundStyle(.white)
                }
                .scaleEffect(appeared ? 1 : 0.6)
                .opacity(appeared ? 1 : 0)

                // Copy
                VStack(spacing: 10) {
                    Text("Check your inbox")
                        .font(.title2.bold())
                        .foregroundStyle(.white)

                    Text("We sent a link to\n**\(email)**\n\nTap the link to verify, then come back to log in.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 36)
                }
                .padding(.top, 28)
                .opacity(appeared ? 1 : 0)

                Spacer()

                // Card
                VStack(spacing: 16) {
                    if didResend {
                        Label("Email resent successfully", systemImage: "checkmark.circle.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(Color.brandGreenDark)
                            .padding(.vertical, 16)
                    } else {
                        Button(action: resend) {
                            Group {
                                if isResending {
                                    ProgressView().tint(.white)
                                } else {
                                    Text("Resend verification email")
                                        .font(.headline)
                                        .foregroundStyle(.white)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(
                                LinearGradient(colors: [Color.brandGreen, Color.brandGreenDark],
                                               startPoint: .leading, endPoint: .trailing)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .disabled(isResending)
                    }

                    Button {
                        Task { await auth.signOut() }
                    } label: {
                        Text("Back to Login")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                    .buttonStyle(.plain)
                }
                .padding(24)
                .background(Color(.systemGroupedBackground))
                .clipShape(UnevenRoundedRectangle(
                    topLeadingRadius: 32, topTrailingRadius: 32,
                    style: .continuous
                ))
                .shadow(color: .black.opacity(0.12), radius: 24, y: -4)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.75).delay(0.1)) {
                appeared = true
            }
        }
    }

    private func resend() {
        Task {
            isResending = true
            await auth.resendVerification(email: email)
            isResending = false
            withAnimation { didResend = true }
        }
    }
}
