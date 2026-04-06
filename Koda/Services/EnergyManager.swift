import Foundation
import SwiftData

/// Manages the energy system: spending, regeneration, and free-tier caps.
/// 1 energy = 1 learning unit or review session.
/// Free tier: max 5, +1 every 4 hours.
/// Pro tier: effectively unlimited (999).
@Observable
final class EnergyManager {
    static let regenInterval: TimeInterval = 4 * 60 * 60  // 4 hours in seconds
    static let freeMaxEnergy = 5
    static let proMaxEnergy  = 999

    private(set) var currentEnergy: Int = 0
    private(set) var maxEnergy: Int = 5
    private var lastRegenDate: Date = Date()

    var nextRegenDate: Date {
        lastRegenDate.addingTimeInterval(Self.regenInterval)
    }

    var isFull: Bool { currentEnergy >= maxEnergy }

    var timeUntilNextRegenText: String {
        let remaining = nextRegenDate.timeIntervalSince(Date())
        guard remaining > 0 else { return "Regenerating…" }
        let hours   = Int(remaining) / 3600
        let minutes = (Int(remaining) % 3600) / 60
        if hours > 0 { return "\(hours)h \(minutes)m" }
        return "\(minutes)m"
    }

    // MARK: - Sync with UserProfile

    func sync(from profile: UserProfile) {
        currentEnergy = profile.energy
        maxEnergy     = profile.maxEnergy
        lastRegenDate = profile.lastEnergyRegenDate
        applyRegen(to: profile)
    }

    // MARK: - Spend

    /// Returns false if the user doesn't have enough energy.
    /// Promo-redeemed users always succeed without spending.
    @discardableResult
    func spendEnergy(amount: Int = 1, profile: UserProfile) -> Bool {
        if profile.promoCodeRedeemed != nil { return true }
        applyRegen(to: profile)
        guard currentEnergy >= amount else { return false }
        currentEnergy   -= amount
        profile.energy   = currentEnergy
        return true
    }

    // MARK: - Add (IAP or admin)

    func addEnergy(_ amount: Int, profile: UserProfile) {
        currentEnergy = min(currentEnergy + amount, maxEnergy)
        profile.energy = currentEnergy
    }

    // MARK: - Regen loop

    /// Apply any pending energy regeneration based on elapsed time.
    @discardableResult
    func applyRegen(to profile: UserProfile) -> Int {
        guard currentEnergy < maxEnergy else {
            lastRegenDate = Date()
            profile.lastEnergyRegenDate = lastRegenDate
            return 0
        }

        let elapsed    = Date().timeIntervalSince(lastRegenDate)
        let intervals  = Int(elapsed / Self.regenInterval)
        guard intervals > 0 else { return 0 }

        let gained     = min(intervals, maxEnergy - currentEnergy)
        currentEnergy += gained
        lastRegenDate  = lastRegenDate.addingTimeInterval(
            Double(intervals) * Self.regenInterval
        )
        profile.energy          = currentEnergy
        profile.lastEnergyRegenDate = lastRegenDate
        return gained
    }

    // MARK: - Pro upgrade

    func upgradeToProEnergy(profile: UserProfile) {
        maxEnergy     = Self.proMaxEnergy
        currentEnergy = Self.proMaxEnergy
        profile.maxEnergy = maxEnergy
        profile.energy    = currentEnergy
    }
}
