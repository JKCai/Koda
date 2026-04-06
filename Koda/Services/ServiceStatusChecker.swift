import Foundation

/// Checks the Supabase `service_status` table on app launch.
/// Shows a banner if the service is degraded or in outage.
@Observable @MainActor
final class ServiceStatusChecker {

    static let shared = ServiceStatusChecker()

    private(set) var statusMessage: String?
    private(set) var isOperational = true

    func check() async {
        let baseURL = SupabaseManager.supabaseURL
        let anonKey = SupabaseManager.supabaseAnonKey
        guard !baseURL.isEmpty, !anonKey.isEmpty else { return }

        guard let url = URL(string: "\(baseURL)/rest/v1/service_status?select=status,message&id=eq.1") else { return }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(anonKey)", forHTTPHeaderField: "Authorization")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 5

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            if let rows = try? JSONDecoder().decode([[String: String]].self, from: data),
               let row = rows.first {
                let status = row["status"] ?? "operational"
                if status != "operational" {
                    isOperational = false
                    statusMessage = row["message"]
                }
            }
        } catch {
            // Silently fail — don't block app launch for a status check
        }
    }
}
