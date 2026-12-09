import Foundation
import UIKit
import UserNotifications
import PPLCore

/// Reminder preferences, stored in UserDefaults (DESIGN 5).
enum ReminderPrefs {
    static let enabledKey = "reminderEnabled"
    static let minutesKey = "reminderMinutes"
    static let restDayKey = "restDay"
    static let defaultMinutes = 16 * 60

    static var enabled: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
    }

    static var minutes: Int {
        UserDefaults.standard.object(forKey: minutesKey) as? Int ?? defaultMinutes
    }

    /// The day marked as a rest day from the notification, as yyyy-MM-dd.
    static var isRestDayToday: Bool {
        UserDefaults.standard.string(forKey: restDayKey) == dayString(.now)
    }

    static func markRestDayToday() {
        UserDefaults.standard.set(dayString(.now), forKey: restDayKey)
    }

    static func dayString(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
}

/// Keeps a week of daily reminders scheduled, each naming the next workout.
/// Rescheduled whenever program state changes or the app becomes active, so
/// the content and today's skip stay current.
@MainActor
enum ReminderScheduler {
    static let category = "WORKOUT_REMINDER"
    static let restDayAction = "REST_DAY"
    private static let prefix = "reminder-"

    static func registerCategory() {
        let restDay = UNNotificationAction(identifier: restDayAction, title: "Rest day today")
        let category = UNNotificationCategory(identifier: category, actions: [restDay], intentIdentifiers: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    static func reschedule(store: AppStore) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })

        guard ReminderPrefs.enabled else { return }
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }

        let skipToday = store.liftedToday() || store.savedWorkout() != nil || ReminderPrefs.isRestDayToday
        let body = Reminder.message(for: store.nextPlan, unit: store.settings.unit)
        for date in Reminder.fireDates(from: .now, minutesAfterMidnight: ReminderPrefs.minutes, skipToday: skipToday) {
            let content = UNMutableNotificationContent()
            content.title = "Time to lift"
            content.body = body
            content.sound = .default
            content.categoryIdentifier = category
            let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let request = UNNotificationRequest(
                identifier: prefix + ReminderPrefs.dayString(date), content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
            try? await center.add(request)
        }
    }

    /// The next scheduled reminder, for showing in Settings.
    static func nextReminder() async -> Date? {
        await UNUserNotificationCenter.current().pendingNotificationRequests()
            .filter { $0.identifier.hasPrefix(prefix) }
            .compactMap { ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() }
            .min()
    }

    @discardableResult
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }
}

/// Handles notification taps and actions, and how notifications show while
/// the app is open.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        MainActor.assumeIsolated { ReminderScheduler.registerCategory() }
        return true
    }

    // These use completion handlers, not the async versions: an async handler
    // finishes on a background thread, and UIKit then crashes redrawing the app
    // when a notification is tapped. iOS calls these on the main thread.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if response.actionIdentifier == "REST_DAY" {
            ReminderPrefs.markRestDayToday()
        }
        completionHandler()
    }

    /// The rest timer has its own in-app chime, so only the workout reminder
    /// shows while the app is open.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler(notification.request.content.categoryIdentifier == "WORKOUT_REMINDER" ? [.banner, .sound] : [])
    }
}
