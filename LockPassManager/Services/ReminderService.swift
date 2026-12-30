import Foundation
import UserNotifications

public protocol ReminderScheduling: Sendable {
    func requestAuthorizationIfNeeded() async -> Bool
    func syncReminders(for devices: [ManagedDevice]) async
    func cancelReminders(for deviceID: UUID) async
}

public final class LocalReminderService: ReminderScheduling, @unchecked Sendable {
    private static let periodicPrefix = "lockpass.periodic."
    private static let urgentPrefix = "lockpass.urgent."

    public init() {}

    public func requestAuthorizationIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    public func syncReminders(for devices: [ManagedDevice]) async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            return
        }

        for device in devices {
            await syncReminders(for: device, center: center)
        }
    }

    public func cancelReminders(for deviceID: UUID) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [
            Self.periodicPrefix + deviceID.uuidString,
            Self.urgentPrefix + deviceID.uuidString
        ])
    }

    private func syncReminders(for device: ManagedDevice, center: UNUserNotificationCenter) async {
        let periodicID = Self.periodicPrefix + device.id.uuidString
        let urgentID = Self.urgentPrefix + device.id.uuidString
        center.removePendingNotificationRequests(withIdentifiers: [periodicID, urgentID])

        let now = Date()

        // 1. Periodic scheduled rotation reminder
        if device.reminderIntervalDays > 0, let scheduledDate = device.nextScheduledRotationDate {
            let fireDate = scheduledDate > now ? scheduledDate : now.addingTimeInterval(3600)
            let content = UNMutableNotificationContent()
            content.title = L10n.tr("reminder.periodic.title_fmt", device.name)
            content.body = L10n.tr("reminder.periodic.body_fmt", device.reminderIntervalDays, L10n.tr("app.name"))
            content.sound = .default

            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: periodicID, content: content, trigger: trigger)
            try? await center.add(request)
        }

        // 2. Urgent reminder (e.g., "刚给孩子用过 -> 今晚提醒换密")
        if let urgentDate = device.urgentReminderDate, urgentDate > now {
            let content = UNMutableNotificationContent()
            content.title = L10n.tr("reminder.urgent.title_fmt", device.name)
            content.body = device.urgentRotationNote ?? L10n.tr("reminder.urgent.default_body")
            content.sound = .default

            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: urgentDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: urgentID, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }
}

public final class NoopReminderService: ReminderScheduling, @unchecked Sendable {
    public init() {}
    public func requestAuthorizationIfNeeded() async -> Bool { true }
    public func syncReminders(for devices: [ManagedDevice]) async {}
    public func cancelReminders(for deviceID: UUID) async {}
}
