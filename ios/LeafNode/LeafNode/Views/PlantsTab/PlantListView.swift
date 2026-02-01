import SwiftUI

struct PlantListView: View {
    @ObservedObject var database: DatabaseService
    @State private var plants: [Plant] = []
    @State private var searchText = ""

    var filteredPlants: [Plant] {
        if searchText.isEmpty {
            return plants
        }
        return database.searchPlants(query: searchText)
    }

    var body: some View {
        NavigationStack {
            List(filteredPlants) { plant in
                NavigationLink {
                    PlantDetailView(plantId: plant.id, database: database)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(plant.commonName)
                            .font(.headline)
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
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Plants")
            .searchable(text: $searchText, prompt: "Search plants...")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        PlantMindMapView(database: database)
                    } label: {
                        Image(systemName: "circle.grid.cross")
                    }
                }
            }
            .onAppear {
                if plants.isEmpty {
                    plants = database.getAllPlants()
                }
            }
        }
    }
}
