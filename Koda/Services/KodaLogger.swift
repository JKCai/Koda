import OSLog
import Foundation
import UIKit

/// Centralised logging for all Koda operations.
/// Uses Apple's unified logging (os.log) for on-device logs
/// and queues structured events for Supabase upload.
final class KodaLogger {

    private static let subsystem = "com.au.koda"

    // Log categories
    static let api = Logger(subsystem: subsystem, category: "API")
    static let auth = Logger(subsystem: subsystem, category: "Auth")
    static let subscription = Logger(subsystem: subsystem, category: "Subscription")
    static let learning = Logger(subsystem: subsystem, category: "Learning")
    static let sync = Logger(subsystem: subsystem, category: "Sync")
    static let performance = Logger(subsystem: subsystem, category: "Performance")
    static let security = Logger(subsystem: subsystem, category: "Security")

    // MARK: - Structured Event Logging

    enum EventSeverity: String {
        case info, warning, error, critical
    }

    /// Log a structured event locally and queue for Supabase upload.
    static func logEvent(
        category: String,
        event: String,
        severity: EventSeverity = .info,
        metadata: [String: String] = [:]
    ) {
        // 1. Log locally via os.log (always works, even offline)
        let logger = Logger(subsystem: subsystem, category: category)
        let desc = metadata.isEmpty ? "" : " \(metadata.description)"
        switch severity {
        case .info:     logger.info("[\(event)]\(desc)")
        case .warning:  logger.warning("[\(event)]\(desc)")
        case .error:    logger.error("[\(event)]\(desc)")
        case .critical: logger.critical("[\(event)]\(desc)")
        }

        // 2. Queue for Supabase upload (batched, non-blocking)
        let record = EventRecord(
            timestamp: Date(),
            category: category,
            event: event,
            severity: severity.rawValue,
            metadata: metadata,
            appVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown",
            iosVersion: UIDevice.current.systemVersion,
            deviceModel: UIDevice.current.model
        )
        Task { await EventQueue.shared.enqueue(record) }
    }
}

// MARK: - Batched Event Queue

/// Batched event queue — flushes every 60 seconds or when 20 events accumulate.
actor EventQueue {
    static let shared = EventQueue()

    private var queue: [EventRecord] = []
    private let maxBatchSize = 20
    private var flushTask: Task<Void, Never>?

    init() {
        startPeriodicFlush()
    }

    func enqueue(_ event: EventRecord) {
        queue.append(event)
        if queue.count >= maxBatchSize {
            Task { await flush() }
        }
    }

    func flush() async {
        guard !queue.isEmpty else { return }
        let batch = queue
        queue = []

        do {
            try await SupabaseEventUploader.upload(batch)
        } catch {
            // Re-queue failed events (max 3 retries)
            let retriable = batch.filter { $0.retryCount < 3 }.map {
                var e = $0
                e.retryCount += 1
                return e
            }
            queue.append(contentsOf: retriable)
        }
    }

    private func startPeriodicFlush() {
        flushTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                await flush()
            }
        }
    }
}

// MARK: - Event Record

struct EventRecord: Codable {
    let timestamp: Date
    let category: String
    let event: String
    let severity: String
    let metadata: [String: String]
    let appVersion: String
    let iosVersion: String
    let deviceModel: String
    var retryCount: Int = 0
}

// MARK: - Supabase Uploader

/// Uploads event batches to the Supabase `app_events` table.
/// Falls back silently if Supabase is unavailable (events are re-queued).
enum SupabaseEventUploader {
    static func upload(_ events: [EventRecord]) async throws {
        let baseURL = SupabaseManager.supabaseURL
        let anonKey = SupabaseManager.supabaseAnonKey
        guard !baseURL.isEmpty, !anonKey.isEmpty else { return }

        let url = URL(string: "\(baseURL)/rest/v1/app_events")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(anonKey)", forHTTPHeaderField: "Authorization")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("return=minimal", forHTTPHeaderField: "Prefer")
        request.timeoutInterval = 10

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        let rows = events.map { e -> [String: Any] in
            [
                "timestamp": ISO8601DateFormatter().string(from: e.timestamp),
                "category": e.category,
                "event": e.event,
                "severity": e.severity,
                "metadata": e.metadata,
                "app_version": e.appVersion,
                "ios_version": e.iosVersion,
                "device_model": e.deviceModel
            ]
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: rows)

        let (_, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
    }
}
