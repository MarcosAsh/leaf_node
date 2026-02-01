import SwiftUI

struct HistoryView: View {
    @ObservedObject var historyManager: HistoryManager
    @ObservedObject var database: DatabaseService

    // Vibrant leaf green
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        NavigationStack {
            Group {
                if historyManager.entries.isEmpty {
                    emptyState
                } else {
                    historyList
                }
            }
            .navigationTitle("History")
            .toolbar {
                if !historyManager.entries.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button(role: .destructive) {
                                withAnimation {
                                    historyManager.clearHistory()
                                }
                            } label: {
                                Label("Clear All", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 60))
                .foregroundStyle(.secondary.opacity(0.5))

            Text("No Diagnosis History")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Your past plant diagnoses will appear here")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }

    private var historyList: some View {
        List {
            ForEach(groupedByDate, id: \.0) { date, entries in
                Section(header: Text(date)) {
                    ForEach(entries) { entry in
                        HistoryRow(entry: entry, database: database)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    withAnimation {
                                        historyManager.deleteEntry(entry)
                                    }
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var groupedByDate: [(String, [DiagnosisEntry])] {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium

        let grouped = Dictionary(grouping: historyManager.entries) { entry in
            formatter.string(from: entry.date)
        }

        return grouped.sorted { $0.value[0].date > $1.value[0].date }
    }
}

struct HistoryRow: View {
    let entry: DiagnosisEntry
    @ObservedObject var database: DatabaseService
    @State private var showDetail = false

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        Button {
            showDetail = true
        } label: {
            HStack(spacing: 12) {
                // Thumbnail
                if let image = entry.image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                } else {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.secondary.opacity(0.2))
                        .frame(width: 56, height: 56)
                        .overlay {
                            Image(systemName: "leaf")
                                .foregroundStyle(.secondary)
                        }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.displayName)
                        .font(.headline)
                        .foregroundStyle(.primary)

                    HStack(spacing: 6) {
                        Image(systemName: entry.isHealthy ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(entry.isHealthy ? leafGreen : .orange)

                        Text(entry.isHealthy ? "Healthy" : (entry.diseaseName ?? "Disease detected"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Text(formatTime(entry.date))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                Spacer()

                Text("\(Int(entry.confidence * 100))%")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(confidenceColor)
            }
            .padding(.vertical, 4)
        }
        .sheet(isPresented: $showDetail) {
            HistoryDetailView(entry: entry, database: database)
        }
    }

    private var confidenceColor: Color {
        if entry.confidence > 0.8 { return leafGreen }
        if entry.confidence > 0.5 { return .orange }
        return .red
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

struct HistoryDetailView: View {
    let entry: DiagnosisEntry
    @ObservedObject var database: DatabaseService
    @Environment(\.dismiss) private var dismiss

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Image
                    if let image = entry.image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 250)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .shadow(radius: 4)
                    }

                    // Status
                    VStack(spacing: 8) {
                        Image(systemName: entry.isHealthy ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.system(size: 48))
                            .foregroundStyle(entry.isHealthy ? leafGreen : .orange)

                        Text(entry.displayName)
                            .font(.title2)
                            .fontWeight(.bold)

                        if !entry.isHealthy, let disease = entry.diseaseName {
                            Text(disease)
                                .font(.subheadline)
                                .foregroundStyle(.orange)
                        }

                        Text("\(Int(entry.confidence * 100))% confidence")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    // Date info
                    HStack {
                        Image(systemName: "calendar")
                        Text(formatDate(entry.date))
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                .padding()
            }
            .navigationTitle("Diagnosis Detail")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
