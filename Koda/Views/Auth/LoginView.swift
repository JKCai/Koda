import SwiftUI

struct LoginView: View {
    @Environment(AuthService.self) private var auth

    @State private var email    = ""
    @State private var password = ""
    @State private var isLoading = false

    var body: some View {
        VStack(spacing: 20) {

            // Fields
            VStack(spacing: 14) {
                AuthTextField(
                    placeholder: "Email address",
                    text: $email,
                    keyboardType: .emailAddress,
                    isSecure: false
                )

                AuthTextField(
                    placeholder: "Password",
                    text: $password,
                    keyboardType: .default,
                    isSecure: true
                )
            }
            .padding(.horizontal, 24)

            // Error message
            if let error = auth.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
            }

            // Log In button
            Button(action: submit) {
                ZStack {
                    if isLoading {
                        ProgressView().tint(.white)
                    } else {
                        Text("Log In")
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
            .disabled(isLoading || email.isEmpty || password.isEmpty)
            .opacity(email.isEmpty || password.isEmpty ? 0.55 : 1)
            .padding(.horizontal, 24)
            .padding(.top, 4)

            // Divider
            HStack(spacing: 12) {
                Rectangle().fill(Color(.systemGray5)).frame(height: 1)
                Text("or").font(.caption).foregroundStyle(.tertiary)
                Rectangle().fill(Color(.systemGray5)).frame(height: 1)
            }
            .padding(.horizontal, 28)

            // Google
            GoogleSignInButton(isLoading: isLoading)
                .padding(.horizontal, 24)
        }
    }

    private func submit() {
        Task {
            isLoading = true
            await auth.signIn(email: email, password: password)
            isLoading = false
        }
    }
}
