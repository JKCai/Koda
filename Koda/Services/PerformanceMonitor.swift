import Foundation
import MetricKit

/// Subscribes to MetricKit for Apple's built-in performance and crash diagnostics.
/// Call `startMonitoring()` once at app launch.
final class PerformanceMonitor: NSObject, MXMetricManagerSubscriber {

    static let shared = PerformanceMonitor()

    func startMonitoring() {
        MXMetricManager.shared.add(self)
    }

    // Called by iOS every ~24 hours with aggregated metrics
    func didReceive(_ payloads: [MXMetricPayload]) {
        for payload in payloads {
            if let peakMemory = payload.memoryMetrics?.peakMemoryUsage {
                KodaLogger.logEvent(
                    category: "Performance",
                    event: "memory_metrics",
                    metadata: ["peak_mb": "\(peakMemory.converted(to: .megabytes).value)"]
                )
            }
        }
    }

    // Called when a crash or diagnostic report is available
    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads {
            if let crashDiagnostics = payload.crashDiagnostics {
                for crash in crashDiagnostics {
                    KodaLogger.logEvent(
                        category: "Performance",
                        event: "crash_diagnostic",
                        severity: .critical,
                        metadata: [
                            "exception_type": "\(crash.exceptionType ?? 0)",
                            "signal": "\(crash.signal ?? 0)"
                        ]
                    )
                }
            }
        }
    }

    // MARK: - API Call Tracking

    /// Wrap an API call with performance measurement and logging.
    static func trackAPICall<T>(
        name: String,
        call: () async throws -> T
    ) async throws -> T {
        let startTime = CFAbsoluteTimeGetCurrent()

        do {
            let result = try await call()
            let duration = CFAbsoluteTimeGetCurrent() - startTime

            KodaLogger.logEvent(
                category: "API",
                event: "api_call_made",
                metadata: [
                    "name": name,
                    "duration_ms": "\(Int(duration * 1000))",
                    "status": "success"
                ]
            )

            if duration > 5.0 {
                KodaLogger.logEvent(
                    category: "Performance",
                    event: "slow_api_response",
                    severity: .warning,
                    metadata: ["name": name, "duration_ms": "\(Int(duration * 1000))"]
                )
            }

            return result
        } catch {
            let duration = CFAbsoluteTimeGetCurrent() - startTime

            KodaLogger.logEvent(
                category: "API",
                event: "api_call_failed",
                severity: .error,
                metadata: [
                    "name": name,
                    "duration_ms": "\(Int(duration * 1000))",
                    "error": error.localizedDescription
                ]
            )

            throw error
        }
    }
}
