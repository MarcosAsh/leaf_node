import Foundation
import SwiftUI

// MARK: - Plant Location Enum

enum PlantLocation: String, Codable, CaseIterable {
    case indoor = "Indoor"
    case outdoor = "Outdoor"
    case greenhouse = "Greenhouse"

    var icon: String {
        switch self {
        case .indoor: return "house.fill"
        case .outdoor: return "sun.max.fill"
        case .greenhouse: return "building.fill"
        }
    }
}

// MARK: - Health Status Enum

enum HealthStatus: String, Codable, CaseIterable {
    case thriving = "Thriving"
    case healthy = "Healthy"
    case needsAttention = "Needs Attention"
    case struggling = "Struggling"

    var color: Color {
        switch self {
        case .thriving: return Color(red: 0.2, green: 0.65, blue: 0.4)
        case .healthy: return .green
        case .needsAttention: return .orange
        case .struggling: return .red
        }
    }

    var icon: String {
        switch self {
        case .thriving: return "star.fill"
        case .healthy: return "checkmark.circle.fill"
        case .needsAttention: return "exclamationmark.triangle.fill"
        case .struggling: return "xmark.circle.fill"
        }
    }
}

// MARK: - Plant Photo

struct PlantPhoto: Identifiable, Codable {
    let id: UUID
    let date: Date
    let imageData: Data
    var note: String

    init(id: UUID = UUID(), date: Date = Date(), imageData: Data, note: String = "") {
        self.id = id
        self.date = date
        self.imageData = imageData
        self.note = note
    }
}

// MARK: - My Plant

struct MyPlant: Identifiable, Codable {
    let id: UUID
    var nickname: String
    var plantId: String?  // Reference to database plant (optional for custom plants)
    var plantName: String  // Display name (from database or custom)
    let dateAdded: Date
    var photos: [PlantPhoto]
    var healthStatus: HealthStatus
    var notes: String
    var lastWatered: Date?
    var lastFertilized: Date?
    var location: PlantLocation

    init(
        id: UUID = UUID(),
        nickname: String,
        plantId: String? = nil,
        plantName: String,
        dateAdded: Date = Date(),
        photos: [PlantPhoto] = [],
        healthStatus: HealthStatus = .healthy,
        notes: String = "",
        lastWatered: Date? = nil,
        lastFertilized: Date? = nil,
        location: PlantLocation = .indoor
    ) {
        self.id = id
        self.nickname = nickname
        self.plantId = plantId
        self.plantName = plantName
        self.dateAdded = dateAdded
        self.photos = photos
        self.healthStatus = healthStatus
        self.notes = notes
        self.lastWatered = lastWatered
        self.lastFertilized = lastFertilized
        self.location = location
    }

    // Computed property for thumbnail
    var thumbnailImage: UIImage? {
        guard let firstPhoto = photos.first else { return nil }
        return UIImage(data: firstPhoto.imageData)
    }

    // Days since last watered
    var daysSinceWatered: Int? {
        guard let lastWatered = lastWatered else { return nil }
        return Calendar.current.dateComponents([.day], from: lastWatered, to: Date()).day
    }

    // Days since last fertilized
    var daysSinceFertilized: Int? {
        guard let lastFertilized = lastFertilized else { return nil }
        return Calendar.current.dateComponents([.day], from: lastFertilized, to: Date()).day
    }
}

// MARK: - My Garden Manager

class MyGardenManager: ObservableObject {
    @Published var plants: [MyPlant] = []

    private let saveKey = "MyGardenPlants"
    private let fileManager = FileManager.default

    init() {
        loadPlants()
    }

    // MARK: - File Storage Path

    private var gardenDataURL: URL {
        let documentsPath = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documentsPath.appendingPathComponent("my_garden_data.json")
    }

    // MARK: - CRUD Operations

    func addPlant(_ plant: MyPlant) {
        plants.append(plant)
        savePlants()
    }

    func removePlant(_ plant: MyPlant) {
        plants.removeAll { $0.id == plant.id }
        savePlants()
    }

    func removePlant(at offsets: IndexSet) {
        plants.remove(atOffsets: offsets)
        savePlants()
    }

    func updatePlant(_ plant: MyPlant) {
        if let index = plants.firstIndex(where: { $0.id == plant.id }) {
            plants[index] = plant
            savePlants()
        }
    }

    // MARK: - Quick Actions

    func waterPlant(_ plant: MyPlant) {
        var updatedPlant = plant
        updatedPlant.lastWatered = Date()
        updatePlant(updatedPlant)
    }

    func fertilizePlant(_ plant: MyPlant) {
        var updatedPlant = plant
        updatedPlant.lastFertilized = Date()
        updatePlant(updatedPlant)
    }

    func addPhoto(to plant: MyPlant, imageData: Data, note: String = "") {
        var updatedPlant = plant
        let photo = PlantPhoto(imageData: imageData, note: note)
        updatedPlant.photos.append(photo)
        updatePlant(updatedPlant)
    }

    func updateHealthStatus(for plant: MyPlant, status: HealthStatus) {
        var updatedPlant = plant
        updatedPlant.healthStatus = status
        updatePlant(updatedPlant)
    }

    // MARK: - Persistence

    private func savePlants() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(plants)
            try data.write(to: gardenDataURL, options: [.atomic, .completeFileProtection])

            // Update widget data
            updateWidgetData()
        } catch {
            print("Failed to save garden data: \(error)")
        }
    }

    private func loadPlants() {
        guard fileManager.fileExists(atPath: gardenDataURL.path) else {
            plants = []
            return
        }

        do {
            let data = try Data(contentsOf: gardenDataURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            plants = try decoder.decode([MyPlant].self, from: data)
        } catch {
            print("Failed to load garden data: \(error)")
            plants = []
        }
    }

    // MARK: - Queries

    func plantsNeedingWater(days: Int = 7) -> [MyPlant] {
        plants.filter { plant in
            guard let daysSince = plant.daysSinceWatered else { return true }
            return daysSince >= days
        }
    }

    func plantsNeedingFertilizer(days: Int = 30) -> [MyPlant] {
        plants.filter { plant in
            guard let daysSince = plant.daysSinceFertilized else { return true }
            return daysSince >= days
        }
    }

    func plantsByLocation(_ location: PlantLocation) -> [MyPlant] {
        plants.filter { $0.location == location }
    }

    func plantsByHealth(_ status: HealthStatus) -> [MyPlant] {
        plants.filter { $0.healthStatus == status }
    }

    // MARK: - Widget Data Export

    func updateWidgetData() {
        // Create watering reminders for widget
        let wateringReminders: [[String: Any]] = plants.compactMap { plant in
            // Default watering frequency: 7 days
            let wateringFrequency = 7
            let lastWatered = plant.lastWatered ?? plant.dateAdded
            let nextWatering = Calendar.current.date(byAdding: .day, value: wateringFrequency, to: lastWatered) ?? Date()
            let isOverdue = nextWatering < Date()

            return [
                "id": plant.id.uuidString,
                "plantName": plant.nickname.isEmpty ? plant.plantName : plant.nickname,
                "nextWatering": nextWatering.timeIntervalSince1970,
                "isOverdue": isOverdue
            ]
        }.sorted { ($0["nextWatering"] as? TimeInterval ?? 0) < ($1["nextWatering"] as? TimeInterval ?? 0) }

        // Convert to the format expected by widget
        struct WidgetReminder: Codable {
            let id: UUID
            let plantName: String
            let nextWatering: Date
            let isOverdue: Bool
        }

        let reminders: [WidgetReminder] = wateringReminders.compactMap { dict in
            guard let idString = dict["id"] as? String,
                  let id = UUID(uuidString: idString),
                  let plantName = dict["plantName"] as? String,
                  let nextWateringInterval = dict["nextWatering"] as? TimeInterval,
                  let isOverdue = dict["isOverdue"] as? Bool else {
                return nil
            }
            return WidgetReminder(
                id: id,
                plantName: plantName,
                nextWatering: Date(timeIntervalSince1970: nextWateringInterval),
                isOverdue: isOverdue
            )
        }

        // Save to shared UserDefaults for widget
        if let sharedDefaults = UserDefaults(suiteName: "group.com.leafnode.app"),
           let data = try? JSONEncoder().encode(reminders) {
            sharedDefaults.set(data, forKey: "watering_widget_data")
        }
    }
}
