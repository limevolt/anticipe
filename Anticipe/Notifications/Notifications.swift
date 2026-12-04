import Foundation
import UserNotifications
import BackgroundTasks
import AnticipeEngine

/// Buttons under a notification.
enum NotificationAction {
    static let done = "done"
    static let inOneHour = "inOneHour"
    static let tomorrow = "tomorrow"
    static let seen = "seen"
}

/// Which buttons a notification gets.
enum NotificationCategory {
    /// A Normal task: Done, Tomorrow.
    static let task = "task"
    /// An Urgent or Alarm task: Done, In 1 hour.
    static let urgentTask = "task.urgent"
    /// The evening recap: Seen.
    static let brief = "brief"
    /// The day itself (leave work, drop-off, leg to decide): no button, a tap opens the app.
    static let day = "day"
}

/// Turns the engine's reminders into iPhone notifications. Everything is computed and scheduled
/// on the phone; nothing is sent anywhere.
@MainActor
enum Notifications {
    private static var center: UNUserNotificationCenter { .current() }

    /// Called once at launch: the buttons, and who handles taps.
    static func setUp() {
        center.delegate = NotificationRouter.shared
        let done = UNNotificationAction(identifier: NotificationAction.done, title: String(localized: "Done"), options: [])
        let tomorrow = UNNotificationAction(identifier: NotificationAction.tomorrow, title: String(localized: "Tomorrow"), options: [])
        let hour = UNNotificationAction(identifier: NotificationAction.inOneHour, title: String(localized: "In 1 hour"), options: [])
        let seen = UNNotificationAction(identifier: NotificationAction.seen, title: String(localized: "Seen"), options: [])
        center.setNotificationCategories([
            UNNotificationCategory(identifier: NotificationCategory.task, actions: [done, tomorrow], intentIdentifiers: []),
            UNNotificationCategory(identifier: NotificationCategory.urgentTask, actions: [done, hour], intentIdentifiers: []),
            UNNotificationCategory(identifier: NotificationCategory.brief, actions: [seen], intentIdentifiers: []),
            UNNotificationCategory(identifier: NotificationCategory.day, actions: [], intentIdentifiers: []),
        ])
    }

    /// Asks once; afterwards the answer lives in the iPhone settings.
    static func isAllowed() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        case .authorized, .provisional, .ephemeral:
            return true
        default:
            return false
        }
    }

    /// Replaces every pending notification with the ones worked out now.
    static func schedule(_ requests: [UNNotificationRequest]) async {
        guard await isAllowed() else { return }
        center.removeAllPendingNotificationRequests()
        for request in requests {
            // A newer read of the calendar takes over.
            if Task.isCancelled { return }
            try? await center.add(request)
        }
    }

    /// Clears what is still on screen for a task once it is done.
    /// Nothing stays scheduled when calendar access is gone.
    static func removeAll() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    static func clearDelivered(taskID: String) async {
        let delivered = await center.deliveredNotifications()
        let ids = delivered
            .filter { $0.request.content.userInfo["taskID"] as? String == taskID }
            .map(\.request.identifier)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    static func request(for reminder: Reminder, content: UNMutableNotificationContent) -> UNNotificationRequest {
        let components = DateComponents(
            calendar: .current,
            year: reminder.fire.date.year,
            month: reminder.fire.date.month,
            day: reminder.fire.date.day,
            hour: reminder.fire.time.hour,
            minute: reminder.fire.time.minute
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger)
    }
}

/// Taps and buttons on a notification, even when the app was closed.
final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = NotificationRouter()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let action = response.actionIdentifier
        var info: [String: String] = [:]
        for (key, value) in response.notification.request.content.userInfo {
            if let key = key as? String, let value = value as? String { info[key] = value }
        }
        // Returns once the notifications are rescheduled, so iOS does not suspend the app halfway.
        await AppModel.shared.handleNotification(action: action, info: info)
    }
}

/// Re-reads the calendar now and then while the app is closed, so the notifications follow
/// the changes made in the Calendar. iOS decides when (usually a few times a day).
enum BackgroundRefresh {
    static let identifier = "com.limevolt.anticipe.refresh"

    private struct Box<Value>: @unchecked Sendable { let value: Value }

    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: .main) { task in
            let box = Box(value: task)
            let work = Task { @MainActor in
                // Completes only once the notifications are replaced, so iOS never suspends
                // the app halfway through.
                await AppModel.shared.refreshNow()
                submit()
                box.value.setTaskCompleted(success: !Task.isCancelled)
            }
            // Time is running out: stop what can stop; the work above still reports completion.
            task.expirationHandler = { work.cancel() }
        }
    }

    static func submit() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 3 * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }
}

extension Moment {
    /// This minute, in the iPhone's time zone.
    static func now(calendar: Calendar = .current) -> Moment {
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: Date())
        return Moment(
            LocalDate(parts.year ?? 1970, parts.month ?? 1, parts.day ?? 1),
            TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
        )
    }
}
