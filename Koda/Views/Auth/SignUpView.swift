import SwiftUI

struct SignUpView: View {
    @Environment(AuthService.self) private var auth

    @State private var displayName      = ""
    @State private var email            = ""
    @State private var password         = ""
    @State private var confirmPassword  = ""
    @State private var isLoading        = false

    private var passwordMismatch: Bool {
        !confirmPassword.isEmpty && confirmPassword != password
    }

    private var isFormValid: Bool {
        !displayName.isEmpty
            && !email.isEmpty
            && password.count >= 6
            && password == confirmPassword
    }

    var body: some View {
        VStack(spacing: 20) {

            // Fields
            VStack(spacing: 14) {
                AuthTextField(
                    placeholder: "Your name",
                    text: $displayName,
                    keyboardType: .default,
                    isSecure: false
                )

                AuthTextField(
                    placeholder: "Email address",
                    text: $email,
                    keyboardType: .emailAddress,
                    isSecure: false
                )

                AuthTextField(
                    placeholder: "Password (min 6 characters)",
                    text: $password,
                    keyboardType: .default,
                    isSecure: true
                )

                AuthTextField(
                    placeholder: "Confirm password",
                    text: $confirmPassword,
                    keyboardType: .default,
                    isSecure: true
                )

                if passwordMismatch {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.caption)
                        Text("Passwords don't match")
                            .font(.caption)
                    }
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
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

            // Create Account button
            Button(action: submit) {
                ZStack {
                    if isLoading {
                        ProgressView().tint(.white)
                    } else {
                        Text("Create Account")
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
            .disabled(isLoading || !isFormValid)
            .opacity(!isFormValid ? 0.55 : 1)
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

            Text("By continuing you agree to our Terms of Service.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
        }
    }

    private func submit() {
        Task {
            isLoading = true
            await auth.signUp(email: email, password: password, displayName: displayName)
            isLoading = false
        }
    }
}
