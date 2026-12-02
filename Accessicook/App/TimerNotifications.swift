import Foundation
import UserNotifications

/// Local notifications for kitchen timers, so a stage that ends while Accessicook is in the
/// background or the iPhone is locked still makes a sound and shows a banner.
/// Each finished stage gets an alert at the end time and two reminders a minute apart,
/// until the cook starts the next stage or cancels.
final class TimerNotifications: NSObject, TimerAlerting, UNUserNotificationCenterDelegate {
    static let stageCategory = "ACCESSICOOK_STAGE_DONE"
    static let lastCategory = "ACCESSICOOK_ALL_DONE"
    static let startNextAction = "ACCESSICOOK_START_NEXT"
    static let addMinuteAction = "ACCESSICOOK_ADD_MINUTE"
    static let reminderCount = 2

    weak var center: KitchenTimerCenter?
    private var asked = false

    func install(center: KitchenTimerCenter) {
        self.center = center
        let notifications = UNUserNotificationCenter.current()
        notifications.delegate = self
        let startNext = UNNotificationAction(identifier: TimerNotifications.startNextAction,
                                             title: "Start next timer", options: [])
        let addMinute = UNNotificationAction(identifier: TimerNotifications.addMinuteAction,
                                             title: "Add 1 minute", options: [])
        notifications.setNotificationCategories([
            UNNotificationCategory(identifier: TimerNotifications.stageCategory,
                                   actions: [startNext, addMinute], intentIdentifiers: [], options: []),
            UNNotificationCategory(identifier: TimerNotifications.lastCategory,
                                   actions: [addMinute], intentIdentifiers: [], options: []),
        ])
    }

    /// Asks once, the first time a timer starts, so the permission prompt has context.
    func prepare() {
        guard !asked else { return }
        asked = true
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    func schedule(for run: KitchenTimerRun) {
        cancel(runID: run.id)
        guard run.phase == .running, let end = run.endDate, let stage = run.current else { return }
        let seconds = end.timeIntervalSinceNow
        guard seconds > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = "\(stage.title) finished"
        var body = run.title + "."
        if let next = run.next {
            body += " Next: \(next.spokenTitle)."
            if !next.prompt.isEmpty { body += " \(next.prompt)" }
            content.categoryIdentifier = TimerNotifications.stageCategory
        } else {
            body += " All timers are done."
            content.categoryIdentifier = TimerNotifications.lastCategory
        }
        content.body = body
        content.sound = .default
        content.interruptionLevel = .active
        content.threadIdentifier = run.id.uuidString
        content.userInfo = ["runID": run.id.uuidString]
        var requests: [UNNotificationRequest] = []
        for reminder in 0...TimerNotifications.reminderCount {
            let fire = seconds + Double(reminder * 60)
            let copy = content.mutableCopy() as! UNMutableNotificationContent
            if reminder > 0 {
                copy.title = "Reminder: \(stage.title) finished"
            }
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, fire), repeats: false)
            requests.append(UNNotificationRequest(identifier: TimerNotifications.identifier(run.id, reminder),
                                                  content: copy, trigger: trigger))
        }
        for request in requests {
            UNUserNotificationCenter.current().add(request) { _ in }
        }
    }

    func cancel(runID: UUID) {
        let ids = (0...TimerNotifications.reminderCount).map { TimerNotifications.identifier(runID, $0) }
        let notifications = UNUserNotificationCenter.current()
        notifications.removePendingNotificationRequests(withIdentifiers: ids)
        notifications.removeDeliveredNotifications(withIdentifiers: ids)
    }

    static func identifier(_ id: UUID, _ reminder: Int) -> String {
        "accessicook.timer.\(id.uuidString).\(reminder)"
    }

    // MARK: UNUserNotificationCenterDelegate

    /// While the app is open, the stage change is announced through VoiceOver, and the banner and sound still play.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        guard let text = info["runID"] as? String, let id = UUID(uuidString: text) else {
            completionHandler()
            return
        }
        let action = response.actionIdentifier
        DispatchQueue.main.async { [weak self] in
            if let timers = self?.center {
                timers.tick()
                switch action {
                case TimerNotifications.startNextAction:
                    timers.startNext(id)
                case TimerNotifications.addMinuteAction:
                    timers.addMinute(id)
                default:
                    break
                }
            }
            completionHandler()
        }
    }
}
