import Foundation

// MARK: - Reminder Type

enum ReminderType: String, Codable, CaseIterable, Identifiable {
    case water = "water"
    case fertilize = "fertilize"
    case repot = "repot"
    case custom = "custom"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .water: return "Water"
        case .fertilize: return "Fertilize"
        case .repot: return "Repot"
        case .custom: return "Custom"
        }
    }

    var icon: String {
        switch self {
        case .water: return "drop.fill"
        case .fertilize: return "leaf.arrow.triangle.circlepath"
        case .repot: return "arrow.up.bin"
        case .custom: return "bell.fill"
        }
    }

    var defaultFrequencyDays: Int {
        switch self {
        case .water: return 7
        case .fertilize: return 30
        case .repot: return 365
        case .custom: return 7
        }
    }
}

// MARK: - Reminder Frequency

enum ReminderFrequency: Codable, Equatable, Hashable {
    case daily
    case everyOtherDay
    case weekly
    case biweekly
    case monthly
    case quarterly
    case yearly
    case custom(days: Int)

    var displayName: String {
        switch self {
        case .daily: return "Daily"
        case .everyOtherDay: return "Every 2 Days"
        case .weekly: return "Weekly"
        case .biweekly: return "Every 2 Weeks"
        case .monthly: return "Monthly"
        case .quarterly: return "Every 3 Months"
        case .yearly: return "Yearly"
        case .custom(let days): return "Every \(days) Days"
        }
    }

    var days: Int {
        switch self {
        case .daily: return 1
        case .everyOtherDay: return 2
        case .weekly: return 7
        case .biweekly: return 14
        case .monthly: return 30
        case .quarterly: return 90
        case .yearly: return 365
        case .custom(let days): return days
        }
    }

    static var presets: [ReminderFrequency] {
        [.daily, .everyOtherDay, .weekly, .biweekly, .monthly, .quarterly, .yearly]
    }
}

// MARK: - Care Reminder

struct CareReminder: Identifiable, Codable, Equatable {
    let id: UUID
    let plantId: String
    let plantName: String
    var type: ReminderType
    var frequency: ReminderFrequency
    var nextDue: Date
    var isEnabled: Bool
    var customTitle: String?
    var notes: String?
    let createdAt: Date

    init(
        id: UUID = UUID(),
        plantId: String,
        plantName: String,
        type: ReminderType,
        frequency: ReminderFrequency,
        nextDue: Date = Date(),
        isEnabled: Bool = true,
        customTitle: String? = nil,
        notes: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.plantId = plantId
        self.plantName = plantName
        self.type = type
        self.frequency = frequency
        self.nextDue = nextDue
        self.isEnabled = isEnabled
        self.customTitle = customTitle
        self.notes = notes
        self.createdAt = createdAt
    }

    var title: String {
        customTitle ?? "\(type.displayName) \(plantName)"
    }

    var notificationIdentifier: String {
        "\(id.uuidString)-\(type.rawValue)"
    }

    var isOverdue: Bool {
        nextDue < Date()
    }

    var isDueToday: Bool {
        Calendar.current.isDateInToday(nextDue)
    }

    var isDueTomorrow: Bool {
        Calendar.current.isDateInTomorrow(nextDue)
    }

    var dueDescription: String {
        if isOverdue {
            let days = Calendar.current.dateComponents([.day], from: nextDue, to: Date()).day ?? 0
            if days == 0 {
                return "Due earlier today"
            } else if days == 1 {
                return "Overdue by 1 day"
            } else {
                return "Overdue by \(days) days"
            }
        } else if isDueToday {
            return "Due today"
        } else if isDueTomorrow {
            return "Due tomorrow"
        } else {
            let days = Calendar.current.dateComponents([.day], from: Date(), to: nextDue).day ?? 0
            if days < 7 {
                return "Due in \(days) days"
            } else {
                let formatter = DateFormatter()
                formatter.dateStyle = .medium
                return "Due \(formatter.string(from: nextDue))"
            }
        }
    }

    func nextDueAfterCompletion() -> Date {
        Calendar.current.date(byAdding: .day, value: frequency.days, to: Date()) ?? Date()
    }
}

// MARK: - Reminder Manager

@MainActor
class ReminderManager: ObservableObject {
    @Published var reminders: [CareReminder] = []

    private let storageKey = "care_reminders"

    init() {
        loadReminders()
    }

    var upcomingReminders: [CareReminder] {
        reminders
            .filter { $0.isEnabled }
            .sorted { $0.nextDue < $1.nextDue }
    }

    var overdueReminders: [CareReminder] {
        reminders.filter { $0.isEnabled && $0.isOverdue }
    }

    var todayReminders: [CareReminder] {
        reminders.filter { $0.isEnabled && $0.isDueToday }
    }

    func addReminder(_ reminder: CareReminder) {
        reminders.append(reminder)
        saveReminders()
    }

    func updateReminder(_ reminder: CareReminder) {
        if let index = reminders.firstIndex(where: { $0.id == reminder.id }) {
            reminders[index] = reminder
            saveReminders()
        }
    }

    func deleteReminder(_ reminder: CareReminder) {
        reminders.removeAll { $0.id == reminder.id }
        saveReminders()
    }

    func deleteReminder(at offsets: IndexSet) {
        reminders.remove(atOffsets: offsets)
        saveReminders()
    }

    func markCompleted(_ reminder: CareReminder) {
        if var updated = reminders.first(where: { $0.id == reminder.id }) {
            updated.nextDue = updated.nextDueAfterCompletion()
            updateReminder(updated)
        }
    }

    func toggleEnabled(_ reminder: CareReminder) {
        if var updated = reminders.first(where: { $0.id == reminder.id }) {
            updated.isEnabled.toggle()
            updateReminder(updated)
        }
    }

    func reminders(for plantId: String) -> [CareReminder] {
        reminders.filter { $0.plantId == plantId }
    }

    private func loadReminders() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([CareReminder].self, from: data) else {
            return
        }
        reminders = decoded
    }

    private func saveReminders() {
        if let encoded = try? JSONEncoder().encode(reminders) {
            UserDefaults.standard.set(encoded, forKey: storageKey)
        }
    }
}
