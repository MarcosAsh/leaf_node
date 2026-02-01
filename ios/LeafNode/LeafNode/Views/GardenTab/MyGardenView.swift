import SwiftUI

struct MyGardenView: View {
    @ObservedObject var gardenManager: MyGardenManager
    @ObservedObject var database: DatabaseService

    @State private var showingAddPlant = false
    @State private var searchText = ""
    @State private var selectedFilter: PlantFilter = .all
    @State private var viewMode: ViewMode = .grid

    // Vibrant leaf green
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    enum PlantFilter: String, CaseIterable {
        case all = "All"
        case indoor = "Indoor"
        case outdoor = "Outdoor"
        case greenhouse = "Greenhouse"
        case needsAttention = "Needs Care"
    }

    enum ViewMode {
        case grid
        case list
    }

    var filteredPlants: [MyPlant] {
        var result = gardenManager.plants

        // Apply search filter
        if !searchText.isEmpty {
            result = result.filter { plant in
                plant.nickname.localizedCaseInsensitiveContains(searchText) ||
                plant.plantName.localizedCaseInsensitiveContains(searchText)
            }
        }

        // Apply category filter
        switch selectedFilter {
        case .all:
            break
        case .indoor:
            result = result.filter { $0.location == .indoor }
        case .outdoor:
            result = result.filter { $0.location == .outdoor }
        case .greenhouse:
            result = result.filter { $0.location == .greenhouse }
        case .needsAttention:
            result = result.filter { $0.healthStatus == .needsAttention || $0.healthStatus == .struggling }
        }

        return result.sorted { $0.dateAdded > $1.dateAdded }
    }

    var body: some View {
        NavigationStack {
            Group {
                if gardenManager.plants.isEmpty {
                    emptyStateView
                } else {
                    plantCollectionView
                }
            }
            .navigationTitle("My Garden")
            .searchable(text: $searchText, prompt: "Search your plants...")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        NavigationLink {
                            PlantListView(database: database)
                        } label: {
                            Label("Plant Encyclopedia", systemImage: "books.vertical")
                        }

                        NavigationLink {
                            PlantMindMapView(database: database)
                        } label: {
                            Label("Disease Mind Map", systemImage: "brain.head.profile")
                        }

                        NavigationLink {
                            RemindersView(database: database)
                        } label: {
                            Label("Care Reminders", systemImage: "bell")
                        }

                        NavigationLink {
                            TreatmentTrackerView()
                        } label: {
                            Label("Treatment Tracker", systemImage: "heart.text.square")
                        }

                        NavigationLink {
                            WeatherDetailView()
                        } label: {
                            Label("Weather & Care", systemImage: "cloud.sun")
                        }

                        if !gardenManager.plants.isEmpty {
                            Divider()
                            Picker("View Mode", selection: $viewMode) {
                                Label("Grid", systemImage: "square.grid.2x2")
                                    .tag(ViewMode.grid)
                                Label("List", systemImage: "list.bullet")
                                    .tag(ViewMode.list)
                            }
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal")
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddPlant = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddPlant) {
                AddPlantView(gardenManager: gardenManager, database: database)
            }
        }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 24) {
            Image(systemName: "leaf.circle")
                .font(.system(size: 80))
                .foregroundStyle(leafGreen)

            VStack(spacing: 8) {
                Text("Your Garden is Empty")
                    .font(.title2)
                    .bold()

                Text("Add your first plant to start tracking its growth and care.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }

            Button {
                showingAddPlant = true
            } label: {
                Label("Add Your First Plant", systemImage: "plus.circle.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 14)
                    .background(leafGreen)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Plant Collection

    private var plantCollectionView: some View {
        VStack(spacing: 0) {
            // Filter pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(PlantFilter.allCases, id: \.self) { filter in
                        FilterPill(
                            title: filter.rawValue,
                            isSelected: selectedFilter == filter,
                            color: leafGreen
                        ) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selectedFilter = filter
                            }
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .background(Color(.systemBackground))

            Divider()

            if filteredPlants.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 40))
                        .foregroundStyle(.secondary)
                    Text("No plants found")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewMode == .grid {
                gridView
            } else {
                listView
            }
        }
    }

    // MARK: - Grid View

    private var gridView: some View {
        let columns = [
            GridItem(.flexible(), spacing: 16),
            GridItem(.flexible(), spacing: 16)
        ]

        return ScrollView {
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(filteredPlants) { plant in
                    NavigationLink {
                        MyPlantDetailView(plant: plant, gardenManager: gardenManager, database: database)
                    } label: {
                        PlantGridCell(plant: plant, leafGreen: leafGreen)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
        }
    }

    // MARK: - List View

    private var listView: some View {
        List {
            ForEach(filteredPlants) { plant in
                NavigationLink {
                    MyPlantDetailView(plant: plant, gardenManager: gardenManager, database: database)
                } label: {
                    PlantListRow(plant: plant, leafGreen: leafGreen)
                }
            }
            .onDelete { offsets in
                // Map filtered offsets to actual indices
                let plantsToDelete = offsets.map { filteredPlants[$0] }
                for plant in plantsToDelete {
                    gardenManager.removePlant(plant)
                }
            }
        }
        .listStyle(.plain)
    }
}

// MARK: - Filter Pill

struct FilterPill: View {
    let title: String
    let isSelected: Bool
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundStyle(isSelected ? .white : .primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(isSelected ? color : Color(.systemGray5))
                .clipShape(Capsule())
        }
    }
}

// MARK: - Plant Grid Cell

struct PlantGridCell: View {
    let plant: MyPlant
    let leafGreen: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Thumbnail
            ZStack {
                if let image = plant.thumbnailImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    Color(.systemGray5)
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(leafGreen.opacity(0.5))
                }
            }
            .frame(height: 140)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(alignment: .topTrailing) {
                // Health status indicator
                Image(systemName: plant.healthStatus.icon)
                    .font(.caption)
                    .foregroundStyle(.white)
                    .padding(6)
                    .background(plant.healthStatus.color)
                    .clipShape(Circle())
                    .padding(8)
            }

            // Plant info
            VStack(alignment: .leading, spacing: 2) {
                Text(plant.nickname)
                    .font(.headline)
                    .lineLimit(1)

                Text(plant.plantName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Image(systemName: plant.location.icon)
                    Text(plant.location.rawValue)
                }
                .font(.caption2)
                .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 4)
        }
        .padding(8)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 2)
    }
}

// MARK: - Plant List Row

struct PlantListRow: View {
    let plant: MyPlant
    let leafGreen: Color

    var body: some View {
        HStack(spacing: 12) {
            // Thumbnail
            ZStack {
                if let image = plant.thumbnailImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    Color(.systemGray5)
                    Image(systemName: "leaf.fill")
                        .font(.title2)
                        .foregroundStyle(leafGreen.opacity(0.5))
                }
            }
            .frame(width: 60, height: 60)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            // Info
            VStack(alignment: .leading, spacing: 4) {
                Text(plant.nickname)
                    .font(.headline)

                Text(plant.plantName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    Label(plant.location.rawValue, systemImage: plant.location.icon)

                    if let days = plant.daysSinceWatered {
                        Label("\(days)d ago", systemImage: "drop.fill")
                    }
                }
                .font(.caption)
                .foregroundStyle(.tertiary)
            }

            Spacer()

            // Health indicator
            Image(systemName: plant.healthStatus.icon)
                .foregroundStyle(plant.healthStatus.color)
        }
        .padding(.vertical, 4)
    }
}
