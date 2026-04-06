import Foundation
import Supabase

/// Manages authentication state via Supabase Auth.
/// Handles email/password signup+login and Google OAuth.
@Observable
final class AuthService {

    enum AuthState: Equatable {
        case loading
        case signedOut
        case pendingVerification(email: String)
        case signedIn
    }

    private(set) var state: AuthState = .loading
    private(set) var errorMessage: String?
    private(set) var currentUserEmail: String?

    private let client = SupabaseManager.shared

    init() {
        Task { await restoreSession() }
        listenToAuthChanges()
    }

    // MARK: - Email sign-up

    func signUp(email: String, password: String, displayName: String) async {
        errorMessage = nil
        do {
            try await client.auth.signUp(
                email: email,
                password: password,
                data: ["display_name": .string(displayName)],
                redirectTo: URL(string: "com.au.koda://auth-callback")
            )
            state = .pendingVerification(email: email)
        } catch {
            errorMessage = error.localizedDescription
            KodaLogger.logEvent(category: "Security", event: "auth_failed", severity: .warning, metadata: [
                "method": "email_signup",
                "error": error.localizedDescription
            ])
        }
    }

    // MARK: - Email sign-in

    func signIn(email: String, password: String) async {
        errorMessage = nil
        do {
            try await client.auth.signIn(email: email, password: password)
            // state updated via auth listener
        } catch {
            errorMessage = error.localizedDescription
            KodaLogger.logEvent(category: "Security", event: "auth_failed", severity: .warning, metadata: [
                "method": "email_signin",
                "error": error.localizedDescription
            ])
        }
    }

    // MARK: - Google OAuth
    // Opens a browser-based Google sign-in via Supabase OAuth.
    // Requires Google provider to be enabled in Supabase dashboard.
    // See setup instructions in AuthCoordinatorView.swift.

    func signInWithGoogle() async {
        errorMessage = nil
        do {
            try await client.auth.signInWithOAuth(
                provider: .google,
                redirectTo: URL(string: "com.au.koda://auth-callback")
            )
            // Session established; auth listener updates state
        } catch {
            errorMessage = error.localizedDescription
            KodaLogger.logEvent(category: "Security", event: "auth_failed", severity: .warning, metadata: [
                "method": "google_oauth",
                "error": error.localizedDescription
            ])
        }
    }

    // MARK: - Sign out

    func signOut() async {
        do {
            try await client.auth.signOut()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Resend verification email

    func resendVerification(email: String) async {
        do {
            try await client.auth.resend(email: email, type: .signup)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Handle OAuth deep link callback
    // Called from KodaApp's onOpenURL when the OAuth redirect returns.

    func handleOAuthCallback(url: URL) async {
        do {
            try await client.auth.session(from: url)
        } catch {
            errorMessage = error.localizedDescription
            KodaLogger.logEvent(category: "Security", event: "auth_failed", severity: .warning, metadata: [
                "method": "oauth_callback",
                "error": error.localizedDescription
            ])
        }
    }

    // MARK: - Private

    private func restoreSession() async {
        do {
            let session = try await client.auth.session
            currentUserEmail = session.user.email
            state = .signedIn
        } catch {
            state = .signedOut
        }
    }

    private func listenToAuthChanges() {
        Task {
            for await (event, session) in await client.auth.authStateChanges {
                await MainActor.run {
                    switch event {
                    case .signedIn:
                        currentUserEmail = session?.user.email
                        state = .signedIn
                    case .signedOut:
                        currentUserEmail = nil
                        state = .signedOut
                    default:
                        break
                    }
                }
            }
        }
    }
}
