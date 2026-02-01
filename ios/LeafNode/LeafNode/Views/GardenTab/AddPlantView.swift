import SwiftUI
import PhotosUI

struct AddPlantView: View {
    @ObservedObject var gardenManager: MyGardenManager
    @ObservedObject var database: DatabaseService

    @Environment(\.dismiss) private var dismiss

    @State private var addMode: AddMode = .fromDatabase
    @State private var searchText = ""
    @State private var allPlants: [Plant] = []

    // Form fields
    @State private var nickname = ""
    @State private var customPlantName = ""
    @State private var selectedPlant: Plant?
    @State private var location: PlantLocation = .indoor
    @State private var healthStatus: HealthStatus = .healthy
    @State private var notes = ""

    // Photo
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var photoData: Data?

    // Vibrant leaf green
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    enum AddMode: String, CaseIterable {
        case fromDatabase = "From Database"
        case custom = "Custom Plant"
    }

    var filteredPlants: [Plant] {
        if searchText.isEmpty {
            return allPlants
        }
        return database.searchPlants(query: searchText)
    }

    var canSave: Bool {
        if addMode == .fromDatabase {
            return selectedPlant != nil && !nickname.isEmpty
        } else {
            return !customPlantName.isEmpty && !nickname.isEmpty
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                // Mode selection
                Section {
                    Picker("Add Method", selection: $addMode) {
                        ForEach(AddMode.allCases, id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .padding(.vertical, 8)
                }

                // Plant selection or custom name
                if addMode == .fromDatabase {
                    plantSelectionSection
                } else {
                    customPlantSection
                }

                // Common fields
                plantDetailsSection

                // Photo section
                photoSection

                // Notes section
                notesSection
            }
            .navigationTitle("Add Plant")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        savePlant()
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                if allPlants.isEmpty {
                    allPlants = database.getAllPlants()
                }
            }
            .onChange(of: selectedPhotoItem) { newValue in
                if let newValue {
                    Task {
                        if let data = try? await newValue.loadTransferable(type: Data.self) {
                            await MainActor.run {
                                photoData = data
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Plant Selection (Database)

    private var plantSelectionSection: some View {
        Section {
            // Search field
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search plants...", text: $searchText)
            }

            // Plant list
            if filteredPlants.isEmpty && !searchText.isEmpty {
                HStack {
                    Spacer()
                    VStack(spacing: 8) {
                        Image(systemName: "leaf.fill")
                            .font(.title)
                            .foregroundStyle(.secondary)
                        Text("No plants found")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button("Add as custom plant") {
                            customPlantName = searchText
                            addMode = .custom
                        }
                        .font(.caption)
                        .foregroundStyle(leafGreen)
                    }
                    Spacer()
                }
                .padding(.vertical)
            } else {
                ForEach(filteredPlants.prefix(20)) { plant in
                    PlantSelectionRow(
                        plant: plant,
                        isSelected: selectedPlant?.id == plant.id,
                        leafGreen: leafGreen
                    ) {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedPlant = plant
                            if nickname.isEmpty {
                                nickname = plant.commonName
                            }
                        }
                    }
                }
            }

            if filteredPlants.count > 20 && searchText.isEmpty {
                Text("Showing first 20 plants. Search to find more.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Select Plant")
        } footer: {
            if let plant = selectedPlant {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(leafGreen)
                    Text("Selected: \(plant.commonName)")
                }
                .font(.caption)
            }
        }
    }

    // MARK: - Custom Plant Section

    private var customPlantSection: some View {
        Section("Plant Name") {
            TextField("e.g., Monstera, Fiddle Leaf Fig", text: $customPlantName)
        }
    }

    // MARK: - Plant Details

    private var plantDetailsSection: some View {
        Section("Plant Details") {
            TextField("Nickname for your plant", text: $nickname)
                .autocorrectionDisabled()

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
    }

    // MARK: - Photo Section

    private var photoSection: some View {
        Section {
            if let data = photoData, let image = UIImage(data: data) {
                HStack {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 80, height: 80)
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Photo added")
                            .font(.subheadline)

                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Text("Change photo")
                                .font(.caption)
                                .foregroundStyle(leafGreen)
                        }

                        Button {
                            photoData = nil
                            selectedPhotoItem = nil
                        } label: {
                            Text("Remove")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }

                    Spacer()
                }
            } else {
                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    HStack {
                        Image(systemName: "photo.badge.plus")
                            .font(.title2)
                            .foregroundStyle(leafGreen)

                        VStack(alignment: .leading) {
                            Text("Add Photo")
                                .font(.subheadline)
                            Text("Optional - You can add photos later")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()
                    }
                }
            }
        } header: {
            Text("Photo")
        }
    }

    // MARK: - Notes Section

    private var notesSection: some View {
        Section("Notes (Optional)") {
            TextEditor(text: $notes)
                .frame(minHeight: 80)
        }
    }

    // MARK: - Save

    private func savePlant() {
        var photos: [PlantPhoto] = []
        if let data = photoData {
            photos.append(PlantPhoto(imageData: data))
        }

        let plantName: String
        let plantId: String?

        if addMode == .fromDatabase, let selected = selectedPlant {
            plantName = selected.commonName
            plantId = selected.id
        } else {
            plantName = customPlantName
            plantId = nil
        }

        let newPlant = MyPlant(
            nickname: nickname,
            plantId: plantId,
            plantName: plantName,
            photos: photos,
            healthStatus: healthStatus,
            notes: notes,
            location: location
        )

        gardenManager.addPlant(newPlant)
        dismiss()
    }
}

// MARK: - Plant Selection Row

struct PlantSelectionRow: View {
    let plant: Plant
    let isSelected: Bool
    let leafGreen: Color
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(plant.commonName)
                        .font(.subheadline)
                        .fontWeight(isSelected ? .semibold : .regular)
                        .foregroundStyle(.primary)

                    Text(plant.scientificName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .italic()

                    HStack(spacing: 8) {
                        Label(plant.category, systemImage: "tag")
                        Label(plant.difficulty, systemImage: "speedometer")
                    }
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(leafGreen)
                        .font(.title3)
                } else {
                    Image(systemName: "circle")
                        .foregroundStyle(.secondary)
                        .font(.title3)
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(isSelected ? leafGreen.opacity(0.1) : Color.clear)
    }
}
