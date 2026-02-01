import SwiftUI

// MARK: - Main Reminders View

struct RemindersView: View {
    @StateObject private var reminderService = ReminderService()
    var database: DatabaseService

    @State private var showAddReminder = false
    @State private var selectedFilter: ReminderFilter = .all

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    enum ReminderFilter: String, CaseIterable {
        case all = "All"
        case today = "Today"
        case overdue = "Overdue"
        case water = "Water"
        case fertilize = "Fertilize"
    }

    var filteredReminders: [CareReminder] {
        let reminders = reminderService.upcomingReminders
        switch selectedFilter {
        case .all:
            return reminders
        case .today:
            return reminders.filter { $0.isDueToday }
        case .overdue:
            return reminders.filter { $0.isOverdue }
        case .water:
            return reminders.filter { $0.type == .water }
        case .fertilize:
            return reminders.filter { $0.type == .fertilize }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if reminderService.reminders.isEmpty {
                    emptyStateView
                } else {
                    reminderListView
                }
            }
            .navigationTitle("Reminders")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddReminder = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddReminder) {
                AddReminderView(
                    reminderService: reminderService,
                    database: database
                )
            }
        }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "bell.slash")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("No Reminders")
                .font(.title2)
                .fontWeight(.semibold)
            Text("Add reminders to keep track of when to water, fertilize, and repot your plants.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button {
                showAddReminder = true
            } label: {
                Text("Add Reminder")
            }
            .buttonStyle(.borderedProminent)
            .tint(leafGreen)
            Spacer()
        }
    }

    // MARK: - Reminder List

    private var reminderListView: some View {
        List {
            // Filter Picker
            Section {
                Picker("Filter", selection: $selectedFilter) {
                    ForEach(ReminderFilter.allCases, id: \.self) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            // Overdue Section
            if selectedFilter == .all || selectedFilter == .overdue {
                let overdueReminders = filteredReminders.filter { $0.isOverdue }
                if !overdueReminders.isEmpty {
                    Section {
                        ForEach(overdueReminders) { reminder in
                            ReminderRow(
                                reminder: reminder,
                                reminderService: reminderService
                            )
                        }
                    } header: {
                        Label("Overdue", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }
            }

            // Today Section
            if selectedFilter == .all || selectedFilter == .today {
                let todayReminders = filteredReminders.filter { $0.isDueToday && !$0.isOverdue }
                if !todayReminders.isEmpty {
                    Section {
                        ForEach(todayReminders) { reminder in
                            ReminderRow(
                                reminder: reminder,
                                reminderService: reminderService
                            )
                        }
                    } header: {
                        Label("Today", systemImage: "sun.max.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }

            // Upcoming Section
            if selectedFilter != .overdue && selectedFilter != .today {
                let upcomingReminders = filteredReminders.filter { !$0.isOverdue && !$0.isDueToday }
                if !upcomingReminders.isEmpty {
                    Section {
                        ForEach(upcomingReminders) { reminder in
                            ReminderRow(
                                reminder: reminder,
                                reminderService: reminderService
                            )
                        }
                    } header: {
                        Label("Upcoming", systemImage: "calendar")
                            .foregroundStyle(leafGreen)
                    }
                }
            }

            // Show empty state for filtered view
            if filteredReminders.isEmpty {
                Section {
                    VStack(spacing: 12) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 40))
                            .foregroundStyle(.secondary)
                        Text("No Matching Reminders")
                            .font(.headline)
                        Text("Try changing the filter to see more reminders.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 32)
                }
                .listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped)
    }
}

// MARK: - Reminder Row

struct ReminderRow: View {
    let reminder: CareReminder
    @ObservedObject var reminderService: ReminderService

    @State private var showEditSheet = false

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        HStack(spacing: 12) {
            // Type Icon
            Image(systemName: reminder.type.icon)
                .font(.title2)
                .foregroundStyle(iconColor)
                .frame(width: 36, height: 36)
                .background(iconColor.opacity(0.15))
                .clipShape(Circle())

            // Content
            VStack(alignment: .leading, spacing: 4) {
                Text(reminder.title)
                    .font(.headline)

                HStack(spacing: 6) {
                    Text(reminder.dueDescription)
                        .font(.caption)
                        .foregroundStyle(dueColor)

                    Text("  \(reminder.frequency.displayName)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                if let notes = reminder.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            // Toggle
            Toggle("", isOn: Binding(
                get: { reminder.isEnabled },
                set: { _ in
                    Task {
                        await reminderService.toggleEnabled(reminder)
                    }
                }
            ))
            .labelsHidden()
            .tint(leafGreen)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                Task {
                    await reminderService.deleteReminder(reminder)
                }
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                Task {
                    await reminderService.markCompleted(reminder)
                }
            } label: {
                Label("Done", systemImage: "checkmark")
            }
            .tint(leafGreen)
        }
        .onTapGesture {
            showEditSheet = true
        }
        .sheet(isPresented: $showEditSheet) {
            EditReminderView(
                reminder: reminder,
                reminderService: reminderService
            )
        }
    }

    private var iconColor: Color {
        switch reminder.type {
        case .water: return .blue
        case .fertilize: return leafGreen
        case .repot: return .brown
        case .custom: return .purple
        }
    }

    private var dueColor: Color {
        if reminder.isOverdue {
            return .red
        } else if reminder.isDueToday {
            return .orange
        }
        return .secondary
    }
}

// MARK: - Add Reminder View

struct AddReminderView: View {
    @ObservedObject var reminderService: ReminderService
    @ObservedObject var database: DatabaseService
    @Environment(\.dismiss) private var dismiss

    @State private var selectedPlant: Plant?
    @State private var plants: [Plant] = []
    @State private var searchText = ""
    @State private var selectedType: ReminderType = .water
    @State private var selectedFrequency: ReminderFrequency = .weekly
    @State private var customDays: Int = 7
    @State private var useCustomFrequency = false
    @State private var nextDue: Date = Date()
    @State private var customTitle = ""
    @State private var notes = ""

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var filteredPlants: [Plant] {
        if searchText.isEmpty {
            return plants
        }
        return plants.filter {
            $0.commonName.localizedCaseInsensitiveContains(searchText) ||
            $0.scientificName.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                // Plant Selection
                Section {
                    if let plant = selectedPlant {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(plant.commonName)
                                    .font(.headline)
                                Text(plant.scientificName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .italic()
                            }
                            Spacer()
                            Button("Change") {
                                selectedPlant = nil
                            }
                            .font(.caption)
                        }
                    } else {
                        NavigationLink {
                            PlantSelectionView(
                                plants: filteredPlants,
                                searchText: $searchText,
                                selectedPlant: $selectedPlant
                            )
                        } label: {
                            Text("Select Plant")
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Label("Plant", systemImage: "leaf")
                }

                // Reminder Type
                Section {
                    Picker("Type", selection: $selectedType) {
                        ForEach(ReminderType.allCases) { type in
                            Label(type.displayName, systemImage: type.icon)
                                .tag(type)
                        }
                    }
                    .onChange(of: selectedType) { newType in
                        // Update default frequency based on type
                        switch newType {
                        case .water:
                            selectedFrequency = .weekly
                        case .fertilize:
                            selectedFrequency = .monthly
                        case .repot:
                            selectedFrequency = .yearly
                        case .custom:
                            selectedFrequency = .weekly
                        }
                    }

                    if selectedType == .custom {
                        TextField("Custom Title", text: $customTitle)
                    }
                } header: {
                    Label("Type", systemImage: "tag")
                }

                // Frequency
                Section {
                    Toggle("Custom Frequency", isOn: $useCustomFrequency)

                    if useCustomFrequency {
                        Stepper("Every \(customDays) days", value: $customDays, in: 1...365)
                    } else {
                        Picker("Frequency", selection: $selectedFrequency) {
                            ForEach(ReminderFrequency.presets, id: \.self) { freq in
                                Text(freq.displayName).tag(freq)
                            }
                        }
                    }
                } header: {
                    Label("Frequency", systemImage: "repeat")
                }

                // Start Date
                Section {
                    DatePicker(
                        "First Reminder",
                        selection: $nextDue,
                        in: Date()...,
                        displayedComponents: .date
                    )
                } header: {
                    Label("Start Date", systemImage: "calendar")
                }

                // Notes
                Section {
                    TextField("Notes (optional)", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                } header: {
                    Label("Notes", systemImage: "note.text")
                }
            }
            .navigationTitle("Add Reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        addReminder()
                    }
                    .disabled(selectedPlant == nil)
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                plants = database.getAllPlants()
            }
        }
    }

    private func addReminder() {
        guard let plant = selectedPlant else { return }

        let frequency: ReminderFrequency = useCustomFrequency
            ? .custom(days: customDays)
            : selectedFrequency

        Task {
            await reminderService.addReminder(
                plantId: plant.id,
                plantName: plant.commonName,
                type: selectedType,
                frequency: frequency,
                nextDue: nextDue,
                customTitle: selectedType == .custom ? customTitle : nil,
                notes: notes.isEmpty ? nil : notes
            )
            dismiss()
        }
    }
}

// MARK: - Plant Selection View

struct PlantSelectionView: View {
    let plants: [Plant]
    @Binding var searchText: String
    @Binding var selectedPlant: Plant?
    @Environment(\.dismiss) private var dismiss

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        List(plants) { plant in
            Button {
                selectedPlant = plant
                dismiss()
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(plant.commonName)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(plant.scientificName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .italic()
                }
                .padding(.vertical, 4)
            }
        }
        .navigationTitle("Select Plant")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "Search plants...")
    }
}

// MARK: - Edit Reminder View

struct EditReminderView: View {
    let reminder: CareReminder
    @ObservedObject var reminderService: ReminderService
    @Environment(\.dismiss) private var dismiss

    @State private var selectedFrequency: ReminderFrequency
    @State private var customDays: Int
    @State private var useCustomFrequency: Bool
    @State private var nextDue: Date
    @State private var customTitle: String
    @State private var notes: String
    @State private var isEnabled: Bool
    @State private var showDeleteConfirmation = false

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    init(reminder: CareReminder, reminderService: ReminderService) {
        self.reminder = reminder
        self.reminderService = reminderService

        // Initialize state based on frequency type
        switch reminder.frequency {
        case .custom(let days):
            _useCustomFrequency = State(initialValue: true)
            _customDays = State(initialValue: days)
            _selectedFrequency = State(initialValue: .weekly)
        default:
            _useCustomFrequency = State(initialValue: false)
            _customDays = State(initialValue: 7)
            _selectedFrequency = State(initialValue: reminder.frequency)
        }

        _nextDue = State(initialValue: reminder.nextDue)
        _customTitle = State(initialValue: reminder.customTitle ?? "")
        _notes = State(initialValue: reminder.notes ?? "")
        _isEnabled = State(initialValue: reminder.isEnabled)
    }

    var body: some View {
        NavigationStack {
            Form {
                // Plant Info (Read-only)
                Section {
                    HStack {
                        Image(systemName: reminder.type.icon)
                            .foregroundStyle(iconColor)
                        VStack(alignment: .leading) {
                            Text(reminder.plantName)
                                .font(.headline)
                            Text(reminder.type.displayName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Label("Reminder", systemImage: "bell")
                }

                // Enable/Disable
                Section {
                    Toggle("Enabled", isOn: $isEnabled)
                        .tint(leafGreen)
                }

                // Custom Title (for custom type)
                if reminder.type == .custom {
                    Section {
                        TextField("Title", text: $customTitle)
                    } header: {
                        Label("Title", systemImage: "textformat")
                    }
                }

                // Frequency
                Section {
                    Toggle("Custom Frequency", isOn: $useCustomFrequency)

                    if useCustomFrequency {
                        Stepper("Every \(customDays) days", value: $customDays, in: 1...365)
                    } else {
                        Picker("Frequency", selection: $selectedFrequency) {
                            ForEach(ReminderFrequency.presets, id: \.self) { freq in
                                Text(freq.displayName).tag(freq)
                            }
                        }
                    }
                } header: {
                    Label("Frequency", systemImage: "repeat")
                }

                // Next Due Date
                Section {
                    DatePicker(
                        "Next Due",
                        selection: $nextDue,
                        displayedComponents: .date
                    )
                } header: {
                    Label("Schedule", systemImage: "calendar")
                }

                // Notes
                Section {
                    TextField("Notes", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                } header: {
                    Label("Notes", systemImage: "note.text")
                }

                // Delete
                Section {
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Label("Delete Reminder", systemImage: "trash")
                    }
                }
            }
            .navigationTitle("Edit Reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveChanges()
                    }
                    .fontWeight(.semibold)
                }
            }
            .confirmationDialog(
                "Delete Reminder",
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    Task {
                        await reminderService.deleteReminder(reminder)
                        dismiss()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Are you sure you want to delete this reminder?")
            }
        }
    }

    private var iconColor: Color {
        switch reminder.type {
        case .water: return .blue
        case .fertilize: return leafGreen
        case .repot: return .brown
        case .custom: return .purple
        }
    }

    private func saveChanges() {
        let frequency: ReminderFrequency = useCustomFrequency
            ? .custom(days: customDays)
            : selectedFrequency

        var updated = reminder
        updated.frequency = frequency
        updated.nextDue = nextDue
        updated.customTitle = reminder.type == .custom ? customTitle : nil
        updated.notes = notes.isEmpty ? nil : notes
        updated.isEnabled = isEnabled

        Task {
            await reminderService.updateReminder(updated)
            dismiss()
        }
    }
}

// MARK: - Preview

#Preview {
    RemindersView(database: DatabaseService())
}
