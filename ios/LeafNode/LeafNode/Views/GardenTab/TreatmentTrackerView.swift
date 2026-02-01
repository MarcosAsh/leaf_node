import SwiftUI

struct TreatmentTrackerView: View {
    @StateObject private var treatmentManager = TreatmentManager()
    @State private var selectedTab = 0
    @State private var showingNewTreatment = false

    // Vibrant leaf green
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Segmented control for active/past
                Picker("Treatment Status", selection: $selectedTab) {
                    Text("Active").tag(0)
                    Text("History").tag(1)
                }
                .pickerStyle(.segmented)
                .padding()

                // Content
                if selectedTab == 0 {
                    activeTreatmentsView
                } else {
                    pastTreatmentsView
                }
            }
            .navigationTitle("Treatment Tracker")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingNewTreatment = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(leafGreen)
                    }
                }
            }
            .sheet(isPresented: $showingNewTreatment) {
                NewTreatmentLogView(treatmentManager: treatmentManager)
            }
        }
    }

    // MARK: - Active Treatments

    private var activeTreatmentsView: some View {
        Group {
            if treatmentManager.activeTreatments.isEmpty {
                emptyStateView(
                    icon: "checkmark.seal.fill",
                    title: "No Active Treatments",
                    message: "Your plants are looking healthy! Start tracking a new treatment when needed."
                )
            } else {
                List {
                    ForEach(treatmentManager.activeTreatments) { log in
                        NavigationLink {
                            TreatmentDetailView(treatmentLog: log, treatmentManager: treatmentManager)
                        } label: {
                            TreatmentLogRow(log: log)
                        }
                    }
                    .onDelete { indexSet in
                        deleteTreatments(from: treatmentManager.activeTreatments, at: indexSet)
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
    }

    // MARK: - Past Treatments

    private var pastTreatmentsView: some View {
        Group {
            if treatmentManager.pastTreatments.isEmpty {
                emptyStateView(
                    icon: "clock.arrow.circlepath",
                    title: "No Treatment History",
                    message: "Completed treatments will appear here for your reference."
                )
            } else {
                List {
                    // Group by status
                    let resolved = treatmentManager.pastTreatments.filter { $0.status == .resolved }
                    let worsened = treatmentManager.pastTreatments.filter { $0.status == .worsened }

                    if !resolved.isEmpty {
                        Section("Resolved") {
                            ForEach(resolved) { log in
                                NavigationLink {
                                    TreatmentDetailView(treatmentLog: log, treatmentManager: treatmentManager)
                                } label: {
                                    TreatmentLogRow(log: log)
                                }
                            }
                            .onDelete { indexSet in
                                deleteTreatments(from: resolved, at: indexSet)
                            }
                        }
                    }

                    if !worsened.isEmpty {
                        Section("Needs Attention") {
                            ForEach(worsened) { log in
                                NavigationLink {
                                    TreatmentDetailView(treatmentLog: log, treatmentManager: treatmentManager)
                                } label: {
                                    TreatmentLogRow(log: log)
                                }
                            }
                            .onDelete { indexSet in
                                deleteTreatments(from: worsened, at: indexSet)
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
    }

    // MARK: - Empty State

    private func emptyStateView(icon: String, title: String, message: String) -> some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: icon)
                .font(.system(size: 60))
                .foregroundStyle(leafGreen.opacity(0.5))

            Text(title)
                .font(.title2)
                .fontWeight(.semibold)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()
        }
    }

    // MARK: - Helper

    private func deleteTreatments(from list: [TreatmentLog], at indexSet: IndexSet) {
        for index in indexSet {
            let log = list[index]
            treatmentManager.deleteTreatmentLog(log)
        }
    }
}

// MARK: - Treatment Log Row

struct TreatmentLogRow: View {
    let log: TreatmentLog

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        HStack(spacing: 12) {
            // Status indicator
            statusIcon
                .frame(width: 44, height: 44)
                .background(statusColor.opacity(0.15))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(log.diseaseName)
                    .font(.headline)

                HStack(spacing: 8) {
                    Label("\(log.daysSinceStart) days", systemImage: "calendar")
                    Label("\(log.treatmentCount) treatments", systemImage: "pills.fill")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            // Status badge
            Text(log.status.rawValue)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(statusColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(statusColor.opacity(0.15))
                .clipShape(Capsule())
        }
        .padding(.vertical, 4)
    }

    private var statusIcon: some View {
        Image(systemName: log.status.icon)
            .font(.title3)
            .foregroundStyle(statusColor)
    }

    private var statusColor: Color {
        switch log.status {
        case .ongoing:
            return .blue
        case .resolved:
            return leafGreen
        case .worsened:
            return .red
        }
    }
}

// MARK: - New Treatment Log View

struct NewTreatmentLogView: View {
    @ObservedObject var treatmentManager: TreatmentManager
    @Environment(\.dismiss) private var dismiss

    @State private var diseaseName = ""
    @State private var diseaseId = ""
    @State private var notes = ""
    @State private var startDate = Date()

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        NavigationStack {
            Form {
                Section("Disease Information") {
                    TextField("Disease Name", text: $diseaseName)
                    TextField("Disease ID (optional)", text: $diseaseId)
                    DatePicker("Start Date", selection: $startDate, displayedComponents: .date)
                }

                Section("Notes") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 100)
                }
            }
            .navigationTitle("New Treatment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        createTreatment()
                    }
                    .disabled(diseaseName.isEmpty)
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func createTreatment() {
        let log = TreatmentLog(
            myPlantId: UUID(),
            diseaseId: diseaseId.isEmpty ? diseaseName.lowercased().replacingOccurrences(of: " ", with: "_") : diseaseId,
            diseaseName: diseaseName,
            startDate: startDate,
            notes: notes
        )
        treatmentManager.addTreatmentLog(log)
        dismiss()
    }
}

// MARK: - Preview

#Preview {
    TreatmentTrackerView()
}
