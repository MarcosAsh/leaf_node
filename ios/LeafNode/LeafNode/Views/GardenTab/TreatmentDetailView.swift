import SwiftUI
import PhotosUI

struct TreatmentDetailView: View {
    @State var treatmentLog: TreatmentLog
    @ObservedObject var treatmentManager: TreatmentManager
    @Environment(\.dismiss) private var dismiss

    @State private var showingAddEntry = false
    @State private var showingAddPhoto = false
    @State private var showingStatusSheet = false
    @State private var showingPhotoComparison = false
    @State private var editingNotes = false
    @State private var notesText = ""

    // Vibrant leaf green
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Disease Info Header
                diseaseHeader

                // Quick Stats
                statsSection

                // Photo Comparison (if photos available)
                if treatmentLog.photos.count >= 2 {
                    photoComparisonSection
                }

                // Treatment Timeline
                timelineSection

                // Photos Gallery
                photosSection

                // Notes Section
                notesSection

                // Action Buttons
                actionButtons
            }
            .padding()
        }
        .navigationTitle("Treatment Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showingStatusSheet = true
                    } label: {
                        Label("Update Status", systemImage: "arrow.triangle.2.circlepath")
                    }

                    Button(role: .destructive) {
                        treatmentManager.deleteTreatmentLog(treatmentLog)
                        dismiss()
                    } label: {
                        Label("Delete Treatment", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showingAddEntry) {
            AddTreatmentEntryView(treatmentLog: $treatmentLog, treatmentManager: treatmentManager)
        }
        .sheet(isPresented: $showingAddPhoto) {
            AddPhotoView(treatmentLog: $treatmentLog, treatmentManager: treatmentManager)
        }
        .sheet(isPresented: $showingStatusSheet) {
            StatusUpdateSheet(treatmentLog: $treatmentLog, treatmentManager: treatmentManager)
        }
        .sheet(isPresented: $showingPhotoComparison) {
            if let first = treatmentLog.firstPhoto, let latest = treatmentLog.latestPhoto {
                NavigationStack {
                    PhotoComparisonView(
                        beforePhoto: first,
                        afterPhoto: latest
                    )
                    .navigationTitle("Progress Comparison")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") {
                                showingPhotoComparison = false
                            }
                        }
                    }
                }
            }
        }
        .onAppear {
            notesText = treatmentLog.notes
        }
    }

    // MARK: - Disease Header

    private var diseaseHeader: some View {
        VStack(spacing: 12) {
            // Status Icon
            Image(systemName: treatmentLog.status.icon)
                .font(.system(size: 50))
                .foregroundStyle(statusColor)

            // Disease Name
            Text(treatmentLog.diseaseName)
                .font(.title)
                .fontWeight(.bold)

            // Status Badge
            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(treatmentLog.status.rawValue)
                    .font(.subheadline)
                    .fontWeight(.medium)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(statusColor.opacity(0.15))
            .clipShape(Capsule())

            // Start Date
            Text("Started \(formatDate(treatmentLog.startDate))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Stats Section

    private var statsSection: some View {
        HStack(spacing: 16) {
            StatBox(
                value: "\(treatmentLog.daysSinceStart)",
                label: "Days",
                icon: "calendar",
                color: .blue
            )

            StatBox(
                value: "\(treatmentLog.treatmentCount)",
                label: "Treatments",
                icon: "pills.fill",
                color: .purple
            )

            StatBox(
                value: "\(treatmentLog.photos.count)",
                label: "Photos",
                icon: "photo.fill",
                color: .orange
            )
        }
    }

    // MARK: - Photo Comparison Section

    private var photoComparisonSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Progress", systemImage: "photo.on.rectangle.angled")
                    .font(.headline)
                Spacer()
                Button("Compare") {
                    showingPhotoComparison = true
                }
                .font(.subheadline)
                .foregroundStyle(leafGreen)
            }

            if let first = treatmentLog.firstPhoto?.photo, let latest = treatmentLog.latestPhoto?.photo {
                HStack(spacing: 12) {
                    VStack(spacing: 4) {
                        Image(uiImage: first)
                            .resizable()
                            .scaledToFill()
                            .frame(height: 100)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        Text("Before")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Image(systemName: "arrow.right")
                        .foregroundStyle(.secondary)

                    VStack(spacing: 4) {
                        Image(uiImage: latest)
                            .resizable()
                            .scaledToFill()
                            .frame(height: 100)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        Text("Latest")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Timeline Section

    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Treatment Timeline", systemImage: "timeline.selection")
                    .font(.headline)
                Spacer()
                Button {
                    showingAddEntry = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(leafGreen)
                }
            }

            if treatmentLog.treatments.isEmpty {
                Text("No treatments recorded yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(treatmentLog.treatments.sorted { $0.date > $1.date }.enumerated()), id: \.element.id) { index, entry in
                        TimelineEntryRow(
                            entry: entry,
                            isLast: index == treatmentLog.treatments.count - 1
                        )
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Photos Section

    private var photosSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Photos", systemImage: "photo.stack")
                    .font(.headline)
                Spacer()
                Button {
                    showingAddPhoto = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(leafGreen)
                }
            }

            if treatmentLog.photos.isEmpty {
                Text("No photos added yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(treatmentLog.photos.sorted { $0.date > $1.date }) { photo in
                            PhotoThumbnail(photo: photo)
                        }
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Notes Section

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Notes", systemImage: "note.text")
                    .font(.headline)
                Spacer()
                Button(editingNotes ? "Done" : "Edit") {
                    if editingNotes {
                        treatmentLog.notes = notesText
                        treatmentManager.updateNotes(for: treatmentLog.id, notes: notesText)
                    }
                    editingNotes.toggle()
                }
                .font(.subheadline)
                .foregroundStyle(leafGreen)
            }

            if editingNotes {
                TextEditor(text: $notesText)
                    .frame(minHeight: 100)
                    .padding(8)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                Text(treatmentLog.notes.isEmpty ? "No notes added" : treatmentLog.notes)
                    .font(.subheadline)
                    .foregroundStyle(treatmentLog.notes.isEmpty ? .secondary : .primary)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: 12) {
            if treatmentLog.status == .ongoing {
                Button {
                    showingStatusSheet = true
                } label: {
                    Label("Mark as Resolved", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(leafGreen)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }

            Button {
                showingAddEntry = true
            } label: {
                Label("Add Treatment Entry", systemImage: "plus.circle")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(.systemGray5))
                    .foregroundStyle(.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    // MARK: - Helpers

    private var statusColor: Color {
        switch treatmentLog.status {
        case .ongoing: return .blue
        case .resolved: return leafGreen
        case .worsened: return .red
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
}

// MARK: - Stat Box

struct StatBox: View {
    let value: String
    let label: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)

            Text(value)
                .font(.title2)
                .fontWeight(.bold)

            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Timeline Entry Row

struct TimelineEntryRow: View {
    let entry: TreatmentEntry
    let isLast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Timeline indicator
            VStack(spacing: 0) {
                Circle()
                    .fill(typeColor)
                    .frame(width: 12, height: 12)

                if !isLast {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.3))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }

            // Content
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Image(systemName: entry.type.icon)
                        .font(.caption)
                        .foregroundStyle(typeColor)

                    Text(entry.type.rawValue)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(typeColor)

                    Spacer()

                    Text(formatDate(entry.date))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Text(entry.description)
                    .font(.subheadline)

                if let photo = entry.photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 80, height: 60)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .padding(.top, 4)
                }
            }
            .padding(.bottom, 16)
        }
    }

    private var typeColor: Color {
        switch entry.type {
        case .organic: return Color(red: 0.2, green: 0.65, blue: 0.4)
        case .chemical: return .purple
        case .other: return .orange
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - Photo Thumbnail

struct PhotoThumbnail: View {
    let photo: DatedPhoto

    var body: some View {
        VStack(spacing: 4) {
            if let image = photo.photo {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 80, height: 80)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            Text(formatDate(photo.date))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - Add Treatment Entry View

struct AddTreatmentEntryView: View {
    @Binding var treatmentLog: TreatmentLog
    @ObservedObject var treatmentManager: TreatmentManager
    @Environment(\.dismiss) private var dismiss

    @State private var treatmentType: TreatmentType = .organic
    @State private var description = ""
    @State private var date = Date()
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImageData: Data?

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        NavigationStack {
            Form {
                Section("Treatment Type") {
                    Picker("Type", selection: $treatmentType) {
                        ForEach(TreatmentType.allCases, id: \.self) { type in
                            Label(type.rawValue, systemImage: type.icon)
                                .tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Details") {
                    DatePicker("Date", selection: $date, displayedComponents: .date)

                    TextField("Description", text: $description, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section("Photo (Optional)") {
                    PhotosPicker(selection: $selectedItem, matching: .images) {
                        if let data = selectedImageData, let image = UIImage(data: data) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(height: 150)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        } else {
                            Label("Add Photo", systemImage: "photo.badge.plus")
                        }
                    }
                    .onChange(of: selectedItem) { newItem in
                        Task {
                            if let data = try? await newItem?.loadTransferable(type: Data.self) {
                                selectedImageData = data
                            }
                        }
                    }
                }
            }
            .navigationTitle("Add Treatment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        addEntry()
                    }
                    .disabled(description.isEmpty)
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func addEntry() {
        let entry = TreatmentEntry(
            date: date,
            type: treatmentType,
            description: description,
            photoData: selectedImageData
        )
        treatmentManager.addTreatmentEntry(to: treatmentLog.id, entry: entry)
        treatmentLog.treatments.append(entry)
        dismiss()
    }
}

// MARK: - Add Photo View

struct AddPhotoView: View {
    @Binding var treatmentLog: TreatmentLog
    @ObservedObject var treatmentManager: TreatmentManager
    @Environment(\.dismiss) private var dismiss

    @State private var date = Date()
    @State private var caption = ""
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImageData: Data?

    var body: some View {
        NavigationStack {
            Form {
                Section("Photo") {
                    PhotosPicker(selection: $selectedItem, matching: .images) {
                        if let data = selectedImageData, let image = UIImage(data: data) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(height: 200)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        } else {
                            VStack(spacing: 12) {
                                Image(systemName: "photo.badge.plus")
                                    .font(.largeTitle)
                                    .foregroundStyle(.secondary)
                                Text("Tap to select photo")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 150)
                        }
                    }
                    .onChange(of: selectedItem) { newItem in
                        Task {
                            if let data = try? await newItem?.loadTransferable(type: Data.self) {
                                selectedImageData = data
                            }
                        }
                    }
                }

                Section("Details") {
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Caption (optional)", text: $caption)
                }
            }
            .navigationTitle("Add Photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        addPhoto()
                    }
                    .disabled(selectedImageData == nil)
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func addPhoto() {
        guard let data = selectedImageData else { return }

        let photo = DatedPhoto(
            date: date,
            photoData: data,
            caption: caption.isEmpty ? nil : caption
        )
        treatmentManager.addPhoto(to: treatmentLog.id, photo: photo)
        treatmentLog.photos.append(photo)
        dismiss()
    }
}

// MARK: - Status Update Sheet

struct StatusUpdateSheet: View {
    @Binding var treatmentLog: TreatmentLog
    @ObservedObject var treatmentManager: TreatmentManager
    @Environment(\.dismiss) private var dismiss

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        NavigationStack {
            List {
                ForEach(TreatmentStatus.allCases, id: \.self) { status in
                    Button {
                        treatmentLog.status = status
                        treatmentManager.updateStatus(for: treatmentLog.id, status: status)
                        dismiss()
                    } label: {
                        HStack {
                            Image(systemName: status.icon)
                                .foregroundStyle(colorForStatus(status))
                                .frame(width: 30)

                            Text(status.rawValue)
                                .foregroundStyle(.primary)

                            Spacer()

                            if treatmentLog.status == status {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(leafGreen)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Update Status")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func colorForStatus(_ status: TreatmentStatus) -> Color {
        switch status {
        case .ongoing: return .blue
        case .resolved: return leafGreen
        case .worsened: return .red
        }
    }
}

// MARK: - Preview

#Preview {
    let manager = TreatmentManager()
    manager.loadSampleData()

    return NavigationStack {
        TreatmentDetailView(
            treatmentLog: manager.treatmentLogs.first!,
            treatmentManager: manager
        )
    }
}
