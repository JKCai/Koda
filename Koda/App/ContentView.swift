import SwiftUI
import SwiftData
import AVFoundation
import Speech
import UserNotifications

struct ContentView: View {
    @Environment(AppState.self) private var appState
    @Environment(AuthService.self) private var auth
    @Environment(SyncService.self) private var sync
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]

    var body: some View {
        ZStack {
            // Fills entire screen including safe-area edges so no black bleed-through
            Color(.systemBackground).ignoresSafeArea()

            switch auth.state {
            case .loading:
                ProgressView("Loading…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .signedOut:
                AuthCoordinatorView()

            case .pendingVerification(let email):
                EmailVerificationView(email: email)

            case .signedIn:
                if profiles.isEmpty {
                    OnboardingCoordinatorView()
                } else {
                    MainTabView()
                        .onAppear { linkProfileToAccount() }
                        .task { await requestPermissions() }
                }
            }
        }
    }

    /// Request all runtime permissions early so toggles appear in Settings.
    private func requestPermissions() async {
        // Microphone
        _ = await AVAudioApplication.requestRecordPermission()

        // Speech Recognition
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            SFSpeechRecognizer.requestAuthorization { _ in
                continuation.resume()
            }
        }

        // Notifications
        _ = try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])
    }

    /// Links the local UserProfile to the signed-in Supabase account and
    /// does an initial sync so progress follows the user across devices.
    private func linkProfileToAccount() {
        guard let profile = profiles.first,
              let userId = sync.currentUserId,
              profile.supabaseUserId != userId
        else { return }

        profile.supabaseUserId = userId
        try? modelContext.save()

        Task { await sync.upsertProfile(profile) }
    }
}
