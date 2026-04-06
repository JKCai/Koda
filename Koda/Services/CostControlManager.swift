import Foundation

/// Tracks daily and monthly API spend and enforces hard caps.
/// Costs are estimated per-call based on model pricing.
@Observable @MainActor
final class CostControlManager {
    static let shared = CostControlManager()

    private let defaults = UserDefaults.standard

    // Configurable caps
    let dailyCap: Double = 8.0     // $8/day
    let monthlyCap: Double = 120.0 // $120/month

    // Estimated per-call costs
    static let textCallCost: Double = 0.001   // ~$0.001 per gpt-4.1-nano call
    static let imageCallCost: Double = 0.039  // ~$0.039 per Gemini image call

    private(set) var dailySpend: Double = 0
    private(set) var monthlySpend: Double = 0
    private(set) var isCapped = false

    private var lastResetDay: Int = 0
    private var lastResetMonth: Int = 0

    private init() {
        loadFromDefaults()
        resetIfNeeded()
    }

    // MARK: - Public API

    /// Record a cost and check if budget is exceeded.
    /// Returns false if the call should be blocked.
    @discardableResult
    func recordCost(_ amount: Double) -> Bool {
        resetIfNeeded()
        dailySpend += amount
        monthlySpend += amount
        saveToDefaults()

        if dailySpend >= dailyCap {
            isCapped = true
            KodaLogger.logEvent(
                category: "API",
                event: "budget_cap_reached",
                severity: .critical,
                metadata: [
                    "daily_spend": String(format: "%.3f", dailySpend),
                    "daily_cap": String(format: "%.2f", dailyCap)
                ]
            )
            return false
        }

        if monthlySpend >= monthlyCap {
            isCapped = true
            KodaLogger.logEvent(
                category: "API",
                event: "budget_cap_reached",
                severity: .critical,
                metadata: [
                    "monthly_spend": String(format: "%.3f", monthlySpend),
                    "monthly_cap": String(format: "%.2f", monthlyCap)
                ]
            )
            return false
        }

        return true
    }

    /// Check if a new API call is allowed without recording cost.
    var isAllowed: Bool {
        resetIfNeeded()
        return !isCapped
    }

    // MARK: - Reset logic

    private func resetIfNeeded() {
        let cal = Calendar.current
        let now = Date()
        let day = cal.component(.day, from: now)
        let month = cal.component(.month, from: now)

        if day != lastResetDay {
            dailySpend = 0
            lastResetDay = day
            isCapped = false
        }

        if month != lastResetMonth {
            monthlySpend = 0
            lastResetMonth = month
            isCapped = false
        }

        saveToDefaults()
    }

    // MARK: - Persistence

    private func loadFromDefaults() {
        dailySpend = defaults.double(forKey: "costControl_dailySpend")
        monthlySpend = defaults.double(forKey: "costControl_monthlySpend")
        lastResetDay = defaults.integer(forKey: "costControl_lastResetDay")
        lastResetMonth = defaults.integer(forKey: "costControl_lastResetMonth")
        isCapped = defaults.bool(forKey: "costControl_isCapped")
    }

    private func saveToDefaults() {
        defaults.set(dailySpend, forKey: "costControl_dailySpend")
        defaults.set(monthlySpend, forKey: "costControl_monthlySpend")
        defaults.set(lastResetDay, forKey: "costControl_lastResetDay")
        defaults.set(lastResetMonth, forKey: "costControl_lastResetMonth")
        defaults.set(isCapped, forKey: "costControl_isCapped")
    }
}
