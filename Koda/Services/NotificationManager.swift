import Foundation
import UserNotifications

/// Schedules and manages all local push notifications.
final class NotificationManager {

    static let shared = NotificationManager()
    private let center = UNUserNotificationCenter.current()
    private init() {}

    // MARK: - Permission

    func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    // MARK: - Schedule notifications

    func scheduleDailyReminder(at time: Date, enabled: Bool) {
        center.removePendingNotificationRequests(withIdentifiers: [NotificationID.dailyReminder])
        guard enabled else { return }

        let components = Calendar.current.dateComponents([.hour, .minute], from: time)
        let trigger    = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)

        let content        = UNMutableNotificationContent()
        content.title      = "Time to learn with Koda!"
        content.body       = "Your daily vocabulary session is waiting. Keep the streak alive!"
        content.sound      = .default

        let request = UNNotificationRequest(
            identifier: NotificationID.dailyReminder,
            content: content,
            trigger: trigger
        )
        center.add(request)
    }

    func scheduleStreakWarning(enabled: Bool) {
        center.removePendingNotificationRequests(withIdentifiers: [NotificationID.streakWarning])
        guard enabled else { return }

        // 9:00 PM every day
        var components     = DateComponents()
        components.hour    = 21
        components.minute  = 0
        let trigger        = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)

        let content        = UNMutableNotificationContent()
        content.title      = "Don't break your streak!"
        content.body       = "You haven't studied today yet. A quick 10-minute session keeps the streak going!"
        content.sound      = .default

        let request = UNNotificationRequest(
            identifier: NotificationID.streakWarning,
            content: content,
            trigger: trigger
        )
        center.add(request)
    }

    func scheduleEnergyFullAlert(at date: Date) {
        center.removePendingNotificationRequests(withIdentifiers: [NotificationID.energyFull])

        let trigger    = UNTimeIntervalNotificationTrigger(
            timeInterval: max(1, date.timeIntervalSinceNow),
            repeats: false
        )
        let content        = UNMutableNotificationContent()
        content.title      = "Energy fully restored!"
        content.body       = "Your energy is back. Time to learn some new words!"
        content.sound      = .default

        let request = UNNotificationRequest(
            identifier: NotificationID.energyFull,
            content: content,
            trigger: trigger
        )
        center.add(request)
    }

    func scheduleWeeklyMasteryCheck() {
        center.removePendingNotificationRequests(withIdentifiers: [NotificationID.weeklyMastery])

        // Sundays at 10:00 AM
        var components     = DateComponents()
        components.weekday = 1  // Sunday
        components.hour    = 10
        components.minute  = 0
        let trigger        = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)

        let content        = UNMutableNotificationContent()
        content.title      = "Weekly Mastery Check"
        content.body       = "Time to see how well you've retained your mastered words!"
        content.sound      = .default

        let request = UNNotificationRequest(
            identifier: NotificationID.weeklyMastery,
            content: content,
            trigger: trigger
        )
        center.add(request)
    }

    func cancelAll() {
        center.removeAllPendingNotificationRequests()
    }

    // MARK: - Notification identifiers

    private enum NotificationID {
        static let dailyReminder = "koda.dailyReminder"
        static let streakWarning = "koda.streakWarning"
        static let energyFull    = "koda.energyFull"
        static let weeklyMastery = "koda.weeklyMastery"
    }
}
