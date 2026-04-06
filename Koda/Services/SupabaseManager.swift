import Foundation
import Supabase

/// Shared Supabase client used by AuthService and SyncService.
/// URL and key loaded from Info.plist (set via Build Settings user-defined variables).
enum SupabaseManager {

    static let supabaseURL: String = {
        guard let url = Bundle.main.infoDictionary?["SUPABASE_URL"] as? String, !url.isEmpty else {
            KodaLogger.security.error("SUPABASE_URL not configured in Info.plist. See README for setup.")
            return ""
        }
        return url
    }()

    static let supabaseAnonKey: String = {
        guard let key = Bundle.main.infoDictionary?["SUPABASE_ANON_KEY"] as? String, !key.isEmpty else {
            KodaLogger.security.error("SUPABASE_ANON_KEY not configured in Info.plist. See README for setup.")
            return ""
        }
        return key
    }()

    static let shared = SupabaseClient(
        supabaseURL: URL(string: supabaseURL.isEmpty ? "https://placeholder.supabase.co" : supabaseURL)!,
        supabaseKey: supabaseAnonKey.isEmpty ? "placeholder" : supabaseAnonKey,
        options: SupabaseClientOptions(
            auth: SupabaseClientOptions.AuthOptions(
                emitLocalSessionAsInitialSession: true
            )
        )
    )
}
