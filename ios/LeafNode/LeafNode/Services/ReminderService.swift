import Foundation
import UserNotifications
import SwiftUI

// MARK: - Notification Manager

@MainActor
class NotificationManager: ObservableObject {
    static let shared = NotificationManager()

    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined
    @Published private(set) var isAuthorized: Bool = false

    private let notificationCenter = UNUserNotificationCenter.current()

    private init() {
        Task {
            await checkAuthorizationStatus()
        }
    }

    // MARK: - Authorization

    func requestAuthorization() async -> Bool {
        do {
            let granted = try await notificationCenter.requestAuthorization(
                options: [.alert, .sound, .badge]
            )
            await checkAuthorizationStatus()
            return granted
        } catch {
            print("Notification authorization error: \(error.localizedDescription)")
            return false
        }
    }

    func checkAuthorizationStatus() async {
        let settings = await notificationCenter.notificationSettings()
        authorizationStatus = settings.authorizationStatus
        isAuthorized = settings.authorizationStatus == .authorized
    }

    func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Schedule Reminders

    func scheduleReminder(_ reminder: CareReminder) async {
        guard isAuthorized else {
            print("Notifications not authorized")
            return
        }

        // Remove existing notification for this reminder
        await cancelReminder(reminder)

        guard reminder.isEnabled else { return }

        let content = createNotificationContent(for: reminder)
        let trigger = createTrigger(for: reminder)

        let request = UNNotificationRequest(
            identifier: reminder.notificationIdentifier,
            content: content,
            trigger: trigger
        )

        do {
            try await notificationCenter.add(request)
            print("Scheduled notification for \(reminder.title)")
        } catch {
            print("Failed to schedule notification: \(error.localizedDescription)")
        }
    }

    func scheduleWateringReminder(
        plantId: String,
        plantName: String,
        frequency: ReminderFrequency,
        startDate: Date = Date()
    ) async -> CareReminder {
        let reminder = CareReminder(
            plantId: plantId,
            plantName: plantName,
            type: .water,
            frequency: frequency,
            nextDue: startDate
        )
        await scheduleReminder(reminder)
        return reminder
    }

    func scheduleFertilizingReminder(
        plantId: String,
        plantName: String,
        frequency: ReminderFrequency = .monthly,
        startDate: Date = Date()
    ) async -> CareReminder {
        let reminder = CareReminder(
            plantId: plantId,
            plantName: plantName,
            type: .fertilize,
            frequency: frequency,
            nextDue: startDate
        )
        await scheduleReminder(reminder)
        return reminder
    }

    func scheduleRepottingReminder(
        plantId: String,
        plantName: String,
        frequency: ReminderFrequency = .yearly,
        startDate: Date = Date()
    ) async -> CareReminder {
        let reminder = CareReminder(
            plantId: plantId,
            plantName: plantName,
            type: .repot,
            frequency: frequency,
            nextDue: startDate
        )
        await scheduleReminder(reminder)
        return reminder
    }

    func scheduleCustomReminder(
        plantId: String,
        plantName: String,
        title: String,
        frequency: ReminderFrequency,
        startDate: Date = Date(),
        notes: String? = nil
    ) async -> CareReminder {
        let reminder = CareReminder(
            plantId: plantId,
            plantName: plantName,
            type: .custom,
            frequency: frequency,
            nextDue: startDate,
            customTitle: title,
            notes: notes
        )
        await scheduleReminder(reminder)
        return reminder
    }

    // MARK: - Update Reminders

    func updateReminder(_ reminder: CareReminder) async {
        await scheduleReminder(reminder)
    }

    func rescheduleAfterCompletion(_ reminder: CareReminder) async -> CareReminder {
        var updated = reminder
        updated.nextDue = reminder.nextDueAfterCompletion()
        await scheduleReminder(updated)
        return updated
    }

    // MARK: - Cancel Reminders

    func cancelReminder(_ reminder: CareReminder) async {
        notificationCenter.removePendingNotificationRequests(
            withIdentifiers: [reminder.notificationIdentifier]
        )
    }

    func cancelAllReminders(for plantId: String, reminders: [CareReminder]) async {
        let identifiers = reminders
            .filter { $0.plantId == plantId }
            .map { $0.notificationIdentifier }
        notificationCenter.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func cancelAllReminders() async {
        notificationCenter.removeAllPendingNotificationRequests()
    }

    // MARK: - Pending Notifications

    func getPendingNotifications() async -> [UNNotificationRequest] {
        await notificationCenter.pendingNotificationRequests()
    }

    // MARK: - Private Helpers

    private func createNotificationContent(for reminder: CareReminder) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()

        content.title = reminder.title
        content.body = createNotificationBody(for: reminder)
        content.sound = .default
        content.badge = 1

        // Add category for actions
        content.categoryIdentifier = "CARE_REMINDER"

        // Add user info for handling
        content.userInfo = [
            "reminderId": reminder.id.uuidString,
            "plantId": reminder.plantId,
            "reminderType": reminder.type.rawValue
        ]

        return content
    }

    private func createNotificationBody(for reminder: CareReminder) -> String {
        switch reminder.type {
        case .water:
            return "Time to water your \(reminder.plantName)!"
        case .fertilize:
            return "Your \(reminder.plantName) needs fertilizing."
        case .repot:
            return "Consider repotting your \(reminder.plantName)."
        case .custom:
            if let notes = reminder.notes, !notes.isEmpty {
                return notes
            }
            return "Care reminder for \(reminder.plantName)"
        }
    }

    private func createTrigger(for reminder: CareReminder) -> UNNotificationTrigger {
        // Schedule for 9 AM on the due date
        var dateComponents = Calendar.current.dateComponents(
            [.year, .month, .day],
            from: reminder.nextDue
        )
        dateComponents.hour = 9
        dateComponents.minute = 0

        return UNCalendarNotificationTrigger(
            dateMatching: dateComponents,
            repeats: false
        )
    }

    // MARK: - Notification Categories

    func registerNotificationCategories() {
        let doneAction = UNNotificationAction(
            identifier: "MARK_DONE",
            title: "Mark Done",
            options: []
        )

        let snoozeAction = UNNotificationAction(
            identifier: "SNOOZE",
            title: "Remind Tomorrow",
            options: []
        )

        let category = UNNotificationCategory(
            identifier: "CARE_REMINDER",
            actions: [doneAction, snoozeAction],
            intentIdentifiers: [],
            options: []
        )

        notificationCenter.setNotificationCategories([category])
    }
}

// MARK: - Reminder Service

@MainActor
class ReminderService: ObservableObject {
    @Published var reminderManager: ReminderManager
    let notificationManager: NotificationManager

    init() {
        self.reminderManager = ReminderManager()
        self.notificationManager = NotificationManager.shared
        notificationManager.registerNotificationCategories()
    }

    var reminders: [CareReminder] {
        reminderManager.reminders
    }

    var upcomingReminders: [CareReminder] {
        reminderManager.upcomingReminders
    }

    var overdueReminders: [CareReminder] {
        reminderManager.overdueReminders
    }

    var todayReminders: [CareReminder] {
        reminderManager.todayReminders
    }

    // MARK: - CRUD Operations

    func addReminder(
        plantId: String,
        plantName: String,
        type: ReminderType,
        frequency: ReminderFrequency,
        nextDue: Date = Date(),
        customTitle: String? = nil,
        notes: String? = nil
    ) async {
        let reminder = CareReminder(
            plantId: plantId,
            plantName: plantName,
            type: type,
            frequency: frequency,
            nextDue: nextDue,
            customTitle: customTitle,
            notes: notes
        )

        reminderManager.addReminder(reminder)
        await notificationManager.scheduleReminder(reminder)
    }

    func updateReminder(_ reminder: CareReminder) async {
        reminderManager.updateReminder(reminder)
        await notificationManager.updateReminder(reminder)
    }

    func deleteReminder(_ reminder: CareReminder) async {
        await notificationManager.cancelReminder(reminder)
        reminderManager.deleteReminder(reminder)
    }

    func markCompleted(_ reminder: CareReminder) async {
        var updated = reminder
        updated.nextDue = reminder.nextDueAfterCompletion()
        reminderManager.updateReminder(updated)
        await notificationManager.scheduleReminder(updated)
    }

    func toggleEnabled(_ reminder: CareReminder) async {
        var updated = reminder
        updated.isEnabled.toggle()
        reminderManager.updateReminder(updated)

        if updated.isEnabled {
            await notificationManager.scheduleReminder(updated)
        } else {
            await notificationManager.cancelReminder(updated)
        }
    }

    func snoozeReminder(_ reminder: CareReminder, days: Int = 1) async {
        var updated = reminder
        updated.nextDue = Calendar.current.date(
            byAdding: .day,
            value: days,
            to: Date()
        ) ?? Date()
        reminderManager.updateReminder(updated)
        await notificationManager.scheduleReminder(updated)
    }

    // MARK: - Bulk Operations

    func rescheduleAllReminders() async {
        for reminder in reminderManager.reminders where reminder.isEnabled {
            await notificationManager.scheduleReminder(reminder)
        }
    }

    func deleteAllReminders(for plantId: String) async {
        let plantReminders = reminderManager.reminders(for: plantId)
        for reminder in plantReminders {
            await deleteReminder(reminder)
        }
    }

    // MARK: - Quick Add Methods

    func addWateringReminder(
        plantId: String,
        plantName: String,
        frequency: ReminderFrequency = .weekly
    ) async {
        await addReminder(
            plantId: plantId,
            plantName: plantName,
            type: .water,
            frequency: frequency
        )
    }

    func addFertilizingReminder(
        plantId: String,
        plantName: String,
        frequency: ReminderFrequency = .monthly
    ) async {
        await addReminder(
            plantId: plantId,
            plantName: plantName,
            type: .fertilize,
            frequency: frequency
        )
    }

    func addRepottingReminder(
        plantId: String,
        plantName: String,
        frequency: ReminderFrequency = .yearly
    ) async {
        await addReminder(
            plantId: plantId,
            plantName: plantName,
            type: .repot,
            frequency: frequency
        )
    }
}
