import SwiftUI

/// Root auth view. Switches between login and sign-up.
///
/// GOOGLE SIGN-IN SETUP (one-time, do before testing Google login):
/// 1. Go to Supabase dashboard → Authentication → Providers → Google → Enable
/// 2. In Google Cloud Console (console.cloud.google.com):
///    a. Create OAuth 2.0 Web Application client ID
///    b. Paste Client ID + Secret into Supabase Google provider settings
///    c. Add redirect URL: com.au.koda://auth-callback
/// 3. In project.yml (already done): URL scheme com.au.koda is registered
struct AuthCoordinatorView: View {
    @Environment(AuthService.self) private var auth

    enum Tab { case signUp, login }
    @State private var tab: Tab = .signUp
    @State private var cardAppeared = false

    var body: some View {
        ZStack(alignment: .bottom) {

            // ── Hero background ──────────────────────────────────────
            LinearGradient(
                colors: [Color.brandGreen, Color.brandGreenHero],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Subtle bokeh circles
            Circle().fill(.white.opacity(0.06)).frame(width: 260).offset(x: -100, y: -220)
            Circle().fill(.white.opacity(0.04)).frame(width: 180).offset(x: 140, y: -300)

            // ── Hero content ─────────────────────────────────────────
            VStack(spacing: 0) {
                Spacer(minLength: 56)

                // Koala icon
                Image("BrandIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 100, height: 100)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .shadow(color: .black.opacity(0.3), radius: 24, y: 12)

                Text("Koda")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.top, 18)

                Text("English vocabulary, scene by scene")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(.top, 6)

                Spacer(minLength: 300)
            }

            // ── Form card ─────────────────────────────────────────────
            VStack(spacing: 0) {

                // Tab switcher
                HStack(spacing: 0) {
                    AuthTabButton(title: "Sign Up",   selected: tab == .signUp) { tab = .signUp }
                    AuthTabButton(title: "Log In",    selected: tab == .login)  { tab = .login  }
                }
                .padding(.horizontal, 24)
                .padding(.top, 28)
                .padding(.bottom, 8)

                Divider().padding(.horizontal, 24)

                // Form body
                Group {
                    if tab == .signUp {
                        SignUpView()
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal:   .move(edge: .leading ).combined(with: .opacity)
                            ))
                    } else {
                        LoginView()
                            .transition(.asymmetric(
                                insertion: .move(edge: .leading ).combined(with: .opacity),
                                removal:   .move(edge: .trailing).combined(with: .opacity)
                            ))
                    }
                }
                .padding(.top, 20)
                .padding(.bottom, 8)

                // Bottom safe-area buffer
                Color.clear.frame(height: 16)
            }
            .background(
                Color(.systemGroupedBackground)
                    .clipShape(UnevenRoundedRectangle(
                        topLeadingRadius: 32, topTrailingRadius: 32,
                        style: .continuous
                    ))
            )
            .shadow(color: .black.opacity(0.14), radius: 32, y: -6)
            .offset(y: cardAppeared ? 0 : 500)
            .animation(.spring(response: 0.55, dampingFraction: 0.82).delay(0.05), value: cardAppeared)
        }
        .ignoresSafeArea(edges: .bottom)
        .animation(.easeInOut(duration: 0.28), value: tab)
        .onAppear { cardAppeared = true }
    }
}

private struct AuthTabButton: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Text(title)
                    .font(.subheadline.weight(selected ? .bold : .regular))
                    .foregroundStyle(selected ? Color.brandGreenDark : .secondary)

                Capsule()
                    .fill(selected ? Color.brandGreen : Color.clear)
                    .frame(height: 2.5)
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 2)
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.2), value: selected)
    }
}
