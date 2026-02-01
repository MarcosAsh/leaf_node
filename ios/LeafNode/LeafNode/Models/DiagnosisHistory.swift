import Foundation
import UIKit

struct DiagnosisEntry: Identifiable, Codable {
    let id: UUID
    let date: Date
    let modelLabel: String
    let confidence: Float
    let plantName: String?
    let diseaseName: String?
    let isHealthy: Bool
    let imageData: Data?

    init(id: UUID = UUID(), date: Date = Date(), result: ClassificationResult, image: UIImage?) {
        self.id = id
        self.date = date
        self.modelLabel = result.modelLabel
        self.confidence = result.confidence
        self.plantName = result.plantName
        self.diseaseName = result.diseaseName
        self.isHealthy = result.isHealthy
        self.imageData = image?.jpegData(compressionQuality: 0.5)
    }

    // Direct initializer for sample data
    init(id: UUID = UUID(), date: Date = Date(), modelLabel: String, confidence: Float, plantName: String?, diseaseName: String?, isHealthy: Bool, imageData: Data? = nil) {
        self.id = id
        self.date = date
        self.modelLabel = modelLabel
        self.confidence = confidence
        self.plantName = plantName
        self.diseaseName = diseaseName
        self.isHealthy = isHealthy
        self.imageData = imageData
    }

    var image: UIImage? {
        guard let data = imageData else { return nil }
        return UIImage(data: data)
    }

    var displayName: String {
        plantName ?? modelLabel.replacingOccurrences(of: "___", with: " - ").replacingOccurrences(of: "_", with: " ")
    }
}

class HistoryManager: ObservableObject {
    @Published var entries: [DiagnosisEntry] = []

    private let saveKey = "diagnosis_history"
    private let maxEntries = 50

    init() {
        loadHistory()
    }

    func addEntry(_ entry: DiagnosisEntry) {
        entries.insert(entry, at: 0)
        if entries.count > maxEntries {
            entries = Array(entries.prefix(maxEntries))
        }
        saveHistory()
    }

    func deleteEntry(_ entry: DiagnosisEntry) {
        entries.removeAll { $0.id == entry.id }
        saveHistory()
    }

    func clearHistory() {
        entries.removeAll()
        saveHistory()
    }

    private func saveHistory() {
        if let encoded = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(encoded, forKey: saveKey)
        }
    }

    private func loadHistory() {
        if let data = UserDefaults.standard.data(forKey: saveKey),
           let decoded = try? JSONDecoder().decode([DiagnosisEntry].self, from: data) {
            entries = decoded
        }
    }

    /// Loads sample data for testing the app
    func loadSampleData() {
        let calendar = Calendar.current
        let now = Date()

        let sampleEntries: [DiagnosisEntry] = [
            // Today
            DiagnosisEntry(
                date: now,
                modelLabel: "Tomato___healthy",
                confidence: 0.94,
                plantName: "Tomato",
                diseaseName: nil,
                isHealthy: true
            ),
            DiagnosisEntry(
                date: calendar.date(byAdding: .hour, value: -2, to: now)!,
                modelLabel: "Apple___Apple_scab",
                confidence: 0.87,
                plantName: "Apple",
                diseaseName: "Apple Scab",
                isHealthy: false
            ),
            // Yesterday
            DiagnosisEntry(
                date: calendar.date(byAdding: .day, value: -1, to: now)!,
                modelLabel: "Grape___healthy",
                confidence: 0.91,
                plantName: "Grape",
                diseaseName: nil,
                isHealthy: true
            ),
            DiagnosisEntry(
                date: calendar.date(byAdding: .day, value: -1, to: now)!,
                modelLabel: "Tomato___Early_blight",
                confidence: 0.82,
                plantName: "Tomato",
                diseaseName: "Early Blight",
                isHealthy: false
            ),
            // 3 days ago
            DiagnosisEntry(
                date: calendar.date(byAdding: .day, value: -3, to: now)!,
                modelLabel: "Potato___Late_blight",
                confidence: 0.78,
                plantName: "Potato",
                diseaseName: "Late Blight",
                isHealthy: false
            ),
            DiagnosisEntry(
                date: calendar.date(byAdding: .day, value: -3, to: now)!,
                modelLabel: "Bell Pepper___healthy",
                confidence: 0.96,
                plantName: "Bell Pepper",
                diseaseName: nil,
                isHealthy: true
            ),
            // Last week
            DiagnosisEntry(
                date: calendar.date(byAdding: .day, value: -7, to: now)!,
                modelLabel: "Corn___healthy",
                confidence: 0.89,
                plantName: "Corn",
                diseaseName: nil,
                isHealthy: true
            ),
            DiagnosisEntry(
                date: calendar.date(byAdding: .day, value: -8, to: now)!,
                modelLabel: "Tomato___Septoria_leaf_spot",
                confidence: 0.73,
                plantName: "Tomato",
                diseaseName: "Septoria Leaf Spot",
                isHealthy: false
            ),
            // 2 weeks ago
            DiagnosisEntry(
                date: calendar.date(byAdding: .day, value: -14, to: now)!,
                modelLabel: "Strawberry___healthy",
                confidence: 0.92,
                plantName: "Strawberry",
                diseaseName: nil,
                isHealthy: true
            ),
            DiagnosisEntry(
                date: calendar.date(byAdding: .day, value: -15, to: now)!,
                modelLabel: "Apple___Cedar_apple_rust",
                confidence: 0.85,
                plantName: "Apple",
                diseaseName: "Cedar Apple Rust",
                isHealthy: false
            )
        ]

        entries = sampleEntries
        saveHistory()
    }
}
