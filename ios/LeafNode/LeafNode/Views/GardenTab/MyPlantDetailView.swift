import SwiftUI
import PhotosUI

struct MyPlantDetailView: View {
    @State var plant: MyPlant
    @ObservedObject var gardenManager: MyGardenManager
    @ObservedObject var database: DatabaseService

    @State private var showingEditSheet = false
    @State private var showingPhotoSheet = false
    @State private var showingCareInfo = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showingDeleteConfirmation = false

    @Environment(\.dismiss) private var dismiss

    // Vibrant leaf green
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header with main photo
                headerSection

                // Quick actions
                quickActionsSection

                // Care schedule
                careScheduleSection

                // Photo timeline
                photoTimelineSection

                // Notes section
                notesSection

                // Care info link (if from database)
                if plant.plantId != nil {
                    careInfoButton
                }

                // Delete button
                deleteButton
            }
            .padding()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") {
                    showingEditSheet = true
                }
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            EditPlantSheet(plant: $plant, gardenManager: gardenManager)
        }
        .sheet(isPresented: $showingPhotoSheet) {
            AddPhotoSheet(plant: $plant, gardenManager: gardenManager)
        }
        .sheet(isPresented: $showingCareInfo) {
            if let plantId = plant.plantId {
                NavigationStack {
                    PlantDetailView(plantId: plantId, database: database)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Done") {
                                    showingCareInfo = false
                                }
                            }
                        }
                }
            }
        }
        .confirmationDialog("Delete Plant", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                gardenManager.removePlant(plant)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to remove \(plant.nickname) from your garden? This action cannot be undone.")
        }
        .onChange(of: selectedPhotoItem) { newValue in
            if let newValue {
                Task {
                    await loadPhoto(from: newValue)
                }
            }
        }
    }

    // MARK: - Header Section

    private var headerSection: some View {
        VStack(spacing: 16) {
            // Main photo or placeholder
            ZStack {
                if let image = plant.thumbnailImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    LinearGradient(
                        colors: [leafGreen.opacity(0.3), leafGreen.opacity(0.1)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 60))
                        .foregroundStyle(leafGreen)
                }
            }
            .frame(height: 200)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(alignment: .bottomTrailing) {
                // Health status badge
                HStack(spacing: 6) {
                    Image(systemName: plant.healthStatus.icon)
                    Text(plant.healthStatus.rawValue)
                        .font(.caption)
                        .fontWeight(.semibold)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(plant.healthStatus.color)
                .clipShape(Capsule())
                .padding(12)
            }

            // Plant names
            VStack(spacing: 4) {
                Text(plant.nickname)
                    .font(.title)
                    .bold()

                Text(plant.plantName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                HStack(spacing: 16) {
                    Label(plant.location.rawValue, systemImage: plant.location.icon)
                    Label(plantAge, systemImage: "calendar")
                }
                .font(.caption)
                .foregroundStyle(.tertiary)
            }
        }
    }

    private var plantAge: String {
        let days = Calendar.current.dateComponents([.day], from: plant.dateAdded, to: Date()).day ?? 0
        if days == 0 {
            return "Added today"
        } else if days == 1 {
            return "1 day old"
        } else if days < 30 {
            return "\(days) days old"
        } else if days < 365 {
            let months = days / 30
            return "\(months) month\(months == 1 ? "" : "s") old"
        } else {
            let years = days / 365
            return "\(years) year\(years == 1 ? "" : "s") old"
        }
    }

    // MARK: - Quick Actions

    private var quickActionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quick Actions")
                .font(.headline)

            HStack(spacing: 12) {
                QuickActionButton(
                    title: "Water",
                    icon: "drop.fill",
                    color: .blue
                ) {
                    withAnimation {
                        gardenManager.waterPlant(plant)
                        plant.lastWatered = Date()
                    }
                }

                QuickActionButton(
                    title: "Fertilize",
                    icon: "leaf.arrow.triangle.circlepath",
                    color: leafGreen
                ) {
                    withAnimation {
                        gardenManager.fertilizePlant(plant)
                        plant.lastFertilized = Date()
                    }
                }

                QuickActionButton(
                    title: "Add Photo",
                    icon: "camera.fill",
                    color: .purple
                ) {
                    showingPhotoSheet = true
                }
            }
        }
    }

    // MARK: - Care Schedule

    private var careScheduleSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Care Schedule")
                .font(.headline)

            HStack(spacing: 16) {
                CareStatusCard(
                    title: "Last Watered",
                    icon: "drop.fill",
                    color: .blue,
                    value: formatCareDate(plant.lastWatered),
                    subtitle: plant.daysSinceWatered.map { "\($0) days ago" }
                )

                CareStatusCard(
                    title: "Last Fertilized",
                    icon: "leaf.arrow.triangle.circlepath",
                    color: leafGreen,
                    value: formatCareDate(plant.lastFertilized),
                    subtitle: plant.daysSinceFertilized.map { "\($0) days ago" }
                )
            }
        }
    }

    private func formatCareDate(_ date: Date?) -> String {
        guard let date = date else { return "Not recorded" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }

    // MARK: - Photo Timeline

    private var photoTimelineSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Photo Timeline")
                    .font(.headline)

                Spacer()

                Text("\(plant.photos.count) photos")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if plant.photos.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 40))
                        .foregroundStyle(.secondary)

                    Text("No photos yet")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Button {
                        showingPhotoSheet = true
                    } label: {
                        Text("Add First Photo")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundStyle(leafGreen)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(plant.photos.sorted { $0.date > $1.date }) { photo in
                            PhotoTimelineCard(photo: photo)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Notes Section

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Notes")
                .font(.headline)

            if plant.notes.isEmpty {
                Text("No notes yet. Tap Edit to add notes about your plant.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                Text(plant.notes)
                    .font(.subheadline)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    // MARK: - Care Info Button

    private var careInfoButton: some View {
        Button {
            showingCareInfo = true
        } label: {
            HStack {
                Image(systemName: "book.fill")
                Text("View Care Guide")
                Spacer()
                Image(systemName: "chevron.right")
            }
            .font(.headline)
            .foregroundStyle(.white)
            .padding()
            .background(leafGreen)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    // MARK: - Delete Button

    private var deleteButton: some View {
        Button(role: .destructive) {
            showingDeleteConfirmation = true
        } label: {
            HStack {
                Image(systemName: "trash")
                Text("Remove from Garden")
            }
            .font(.subheadline)
            .foregroundStyle(.red)
            .padding()
            .frame(maxWidth: .infinity)
            .background(Color.red.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .padding(.top, 8)
    }

    // MARK: - Photo Loading

    private func loadPhoto(from item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }

        await MainActor.run {
            gardenManager.addPhoto(to: plant, imageData: data)
            let photo = PlantPhoto(imageData: data)
            plant.photos.append(photo)
            selectedPhotoItem = nil
        }
    }
}

// MARK: - Quick Action Button

struct QuickActionButton: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)

                Text(title)
                    .font(.caption)
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(color.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Care Status Card

struct CareStatusCard: View {
    let title: String
    let icon: String
    let color: Color
    let value: String
    let subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(color)
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
                .lineLimit(1)

            if let subtitle = subtitle {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Photo Timeline Card

struct PhotoTimelineCard: View {
    let photo: PlantPhoto

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let image = UIImage(data: photo.imageData) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 120, height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            Text(formatDate(photo.date))
                .font(.caption2)
                .foregroundStyle(.secondary)

            if !photo.note.isEmpty {
                Text(photo.note)
                    .font(.caption2)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .frame(width: 120, alignment: .leading)
            }
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy"
        return formatter.string(from: date)
    }
}

// MARK: - Edit Plant Sheet

struct EditPlantSheet: View {
    @Binding var plant: MyPlant
    @ObservedObject var gardenManager: MyGardenManager

    @Environment(\.dismiss) private var dismiss

    @State private var nickname: String = ""
    @State private var notes: String = ""
    @State private var location: PlantLocation = .indoor
    @State private var healthStatus: HealthStatus = .healthy

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        NavigationStack {
            Form {
                Section("Plant Info") {
                    TextField("Nickname", text: $nickname)

                    Picker("Location", selection: $location) {
                        ForEach(PlantLocation.allCases, id: \.self) { loc in
                            Label(loc.rawValue, systemImage: loc.icon)
                                .tag(loc)
                        }
                    }

                    Picker("Health Status", selection: $healthStatus) {
                        ForEach(HealthStatus.allCases, id: \.self) { status in
                            Label(status.rawValue, systemImage: status.icon)
                                .tag(status)
                        }
                    }
                }

                Section("Notes") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 100)
                }
            }
            .navigationTitle("Edit Plant")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        plant.nickname = nickname
                        plant.notes = notes
                        plant.location = location
                        plant.healthStatus = healthStatus
                        gardenManager.updatePlant(plant)
                        dismiss()
                    }
                    .disabled(nickname.isEmpty)
                }
            }
            .onAppear {
                nickname = plant.nickname
                notes = plant.notes
                location = plant.location
                healthStatus = plant.healthStatus
            }
        }
    }
}

// MARK: - Add Photo Sheet

struct AddPhotoSheet: View {
    @Binding var plant: MyPlant
    @ObservedObject var gardenManager: MyGardenManager

    @Environment(\.dismiss) private var dismiss

    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImageData: Data?
    @State private var photoNote: String = ""

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                // Photo preview or picker
                ZStack {
                    if let data = selectedImageData, let image = UIImage(data: data) {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(height: 250)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    } else {
                        PhotosPicker(selection: $selectedItem, matching: .images) {
                            VStack(spacing: 16) {
                                Image(systemName: "photo.badge.plus")
                                    .font(.system(size: 50))
                                    .foregroundStyle(leafGreen)

                                Text("Select Photo")
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                            }
                            .frame(height: 250)
                            .frame(maxWidth: .infinity)
                            .background(Color(.systemGray6))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                    }
                }
                .padding(.horizontal)

                if selectedImageData != nil {
                    // Photo note
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Note (optional)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        TextField("Add a note about this photo...", text: $photoNote, axis: .vertical)
                            .textFieldStyle(.roundedBorder)
                            .lineLimit(3...6)
                    }
                    .padding(.horizontal)

                    // Change photo button
                    PhotosPicker(selection: $selectedItem, matching: .images) {
                        Text("Change Photo")
                            .font(.subheadline)
                            .foregroundStyle(leafGreen)
                    }
                }

                Spacer()
            }
            .padding(.top)
            .navigationTitle("Add Photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let data = selectedImageData {
                            gardenManager.addPhoto(to: plant, imageData: data, note: photoNote)
                            let photo = PlantPhoto(imageData: data, note: photoNote)
                            plant.photos.append(photo)
                        }
                        dismiss()
                    }
                    .disabled(selectedImageData == nil)
                }
            }
            .onChange(of: selectedItem) { newValue in
                if let newValue {
                    Task {
                        if let data = try? await newValue.loadTransferable(type: Data.self) {
                            await MainActor.run {
                                selectedImageData = data
                            }
                        }
                    }
                }
            }
        }
    }
}
