import Foundation
import UIKit

// MARK: - Treatment Status

enum TreatmentStatus: String, Codable, CaseIterable {
    case ongoing = "Ongoing"
    case resolved = "Resolved"
    case worsened = "Worsened"

    var icon: String {
        switch self {
        case .ongoing: return "clock.arrow.circlepath"
        case .resolved: return "checkmark.circle.fill"
        case .worsened: return "exclamationmark.triangle.fill"
        }
    }

    var color: String {
        switch self {
        case .ongoing: return "blue"
        case .resolved: return "green"
        case .worsened: return "red"
        }
    }
}

// MARK: - Treatment Type

enum TreatmentType: String, Codable, CaseIterable {
    case organic = "Organic"
    case chemical = "Chemical"
    case other = "Other"

    var icon: String {
        switch self {
        case .organic: return "leaf.fill"
        case .chemical: return "flask.fill"
        case .other: return "wrench.and.screwdriver.fill"
        }
    }
}

// MARK: - Treatment Entry

struct TreatmentEntry: Identifiable, Codable {
    let id: UUID
    let date: Date
    let type: TreatmentType
    let description: String
    let photoData: Data?

    init(id: UUID = UUID(), date: Date = Date(), type: TreatmentType, description: String, photoData: Data? = nil) {
        self.id = id
        self.date = date
        self.type = type
        self.description = description
        self.photoData = photoData
    }

    var photo: UIImage? {
        guard let data = photoData else { return nil }
        return UIImage(data: data)
    }
}

// MARK: - Dated Photo

struct DatedPhoto: Identifiable, Codable {
    let id: UUID
    let date: Date
    let photoData: Data
    let caption: String?

    init(id: UUID = UUID(), date: Date = Date(), photoData: Data, caption: String? = nil) {
        self.id = id
        self.date = date
        self.photoData = photoData
        self.caption = caption
    }

    var photo: UIImage? {
        return UIImage(data: photoData)
    }
}

// MARK: - Treatment Log

struct TreatmentLog: Identifiable, Codable {
    let id: UUID
    let myPlantId: UUID
    let diseaseId: String
    let diseaseName: String
    let startDate: Date
    var treatments: [TreatmentEntry]
    var photos: [DatedPhoto]
    var status: TreatmentStatus
    var notes: String

    init(
        id: UUID = UUID(),
        myPlantId: UUID,
        diseaseId: String,
        diseaseName: String,
        startDate: Date = Date(),
        treatments: [TreatmentEntry] = [],
        photos: [DatedPhoto] = [],
        status: TreatmentStatus = .ongoing,
        notes: String = ""
    ) {
        self.id = id
        self.myPlantId = myPlantId
        self.diseaseId = diseaseId
        self.diseaseName = diseaseName
        self.startDate = startDate
        self.treatments = treatments
        self.photos = photos
        self.status = status
        self.notes = notes
    }

    var latestPhoto: DatedPhoto? {
        photos.sorted { $0.date > $1.date }.first
    }

    var firstPhoto: DatedPhoto? {
        photos.sorted { $0.date < $1.date }.first
    }

    var daysSinceStart: Int {
        Calendar.current.dateComponents([.day], from: startDate, to: Date()).day ?? 0
    }

    var treatmentCount: Int {
        treatments.count
    }
}

// MARK: - Treatment Manager

class TreatmentManager: ObservableObject {
    @Published var treatmentLogs: [TreatmentLog] = []

    private let saveKey = "treatment_logs"

    init() {
        loadTreatments()
    }

    // MARK: - CRUD Operations

    func addTreatmentLog(_ log: TreatmentLog) {
        treatmentLogs.insert(log, at: 0)
        saveTreatments()
    }

    func updateTreatmentLog(_ log: TreatmentLog) {
        if let index = treatmentLogs.firstIndex(where: { $0.id == log.id }) {
            treatmentLogs[index] = log
            saveTreatments()
        }
    }

    func deleteTreatmentLog(_ log: TreatmentLog) {
        treatmentLogs.removeAll { $0.id == log.id }
        saveTreatments()
    }

    func addTreatmentEntry(to logId: UUID, entry: TreatmentEntry) {
        if let index = treatmentLogs.firstIndex(where: { $0.id == logId }) {
            treatmentLogs[index].treatments.append(entry)
            saveTreatments()
        }
    }

    func addPhoto(to logId: UUID, photo: DatedPhoto) {
        if let index = treatmentLogs.firstIndex(where: { $0.id == logId }) {
            treatmentLogs[index].photos.append(photo)
            saveTreatments()
        }
    }

    func updateStatus(for logId: UUID, status: TreatmentStatus) {
        if let index = treatmentLogs.firstIndex(where: { $0.id == logId }) {
            treatmentLogs[index].status = status
            saveTreatments()
        }
    }

    func updateNotes(for logId: UUID, notes: String) {
        if let index = treatmentLogs.firstIndex(where: { $0.id == logId }) {
            treatmentLogs[index].notes = notes
            saveTreatments()
        }
    }

    // MARK: - Filtering

    var activeTreatments: [TreatmentLog] {
        treatmentLogs.filter { $0.status == .ongoing }
    }

    var pastTreatments: [TreatmentLog] {
        treatmentLogs.filter { $0.status != .ongoing }
    }

    func treatmentsForPlant(_ plantId: UUID) -> [TreatmentLog] {
        treatmentLogs.filter { $0.myPlantId == plantId }
    }

    // MARK: - Persistence

    private func saveTreatments() {
        if let encoded = try? JSONEncoder().encode(treatmentLogs) {
            UserDefaults.standard.set(encoded, forKey: saveKey)
        }
    }

    private func loadTreatments() {
        if let data = UserDefaults.standard.data(forKey: saveKey),
           let decoded = try? JSONDecoder().decode([TreatmentLog].self, from: data) {
            treatmentLogs = decoded
        }
    }

    // MARK: - Sample Data

    func loadSampleData() {
        let calendar = Calendar.current
        let now = Date()

        // Sample treatment log 1 - Ongoing tomato blight treatment
        let tomatoLog = TreatmentLog(
            myPlantId: UUID(),
            diseaseId: "tomato_early_blight",
            diseaseName: "Early Blight",
            startDate: calendar.date(byAdding: .day, value: -14, to: now)!,
            treatments: [
                TreatmentEntry(
                    date: calendar.date(byAdding: .day, value: -14, to: now)!,
                    type: .organic,
                    description: "Removed affected leaves and applied neem oil spray"
                ),
                TreatmentEntry(
                    date: calendar.date(byAdding: .day, value: -10, to: now)!,
                    type: .organic,
                    description: "Second application of neem oil. Added mulch around base."
                ),
                TreatmentEntry(
                    date: calendar.date(byAdding: .day, value: -5, to: now)!,
                    type: .chemical,
                    description: "Applied copper-based fungicide as preventative"
                )
            ],
            photos: [],
            status: .ongoing,
            notes: "Caught early, monitoring closely. Plant seems to be responding well to treatment."
        )

        // Sample treatment log 2 - Resolved apple scab
        let appleLog = TreatmentLog(
            myPlantId: UUID(),
            diseaseId: "apple_scab",
            diseaseName: "Apple Scab",
            startDate: calendar.date(byAdding: .day, value: -45, to: now)!,
            treatments: [
                TreatmentEntry(
                    date: calendar.date(byAdding: .day, value: -45, to: now)!,
                    type: .chemical,
                    description: "Applied sulfur-based fungicide spray"
                ),
                TreatmentEntry(
                    date: calendar.date(byAdding: .day, value: -38, to: now)!,
                    type: .other,
                    description: "Improved air circulation by pruning nearby branches"
                ),
                TreatmentEntry(
                    date: calendar.date(byAdding: .day, value: -30, to: now)!,
                    type: .chemical,
                    description: "Second fungicide application"
                ),
                TreatmentEntry(
                    date: calendar.date(byAdding: .day, value: -20, to: now)!,
                    type: .organic,
                    description: "Switched to organic copper spray for maintenance"
                )
            ],
            photos: [],
            status: .resolved,
            notes: "Successfully treated! New growth is healthy. Will continue preventative measures next season."
        )

        // Sample treatment log 3 - Worsened powdery mildew
        let roseLog = TreatmentLog(
            myPlantId: UUID(),
            diseaseId: "powdery_mildew",
            diseaseName: "Powdery Mildew",
            startDate: calendar.date(byAdding: .day, value: -21, to: now)!,
            treatments: [
                TreatmentEntry(
                    date: calendar.date(byAdding: .day, value: -21, to: now)!,
                    type: .organic,
                    description: "Sprayed with baking soda solution"
                ),
                TreatmentEntry(
                    date: calendar.date(byAdding: .day, value: -14, to: now)!,
                    type: .organic,
                    description: "Applied milk spray treatment"
                )
            ],
            photos: [],
            status: .worsened,
            notes: "Organic treatments not effective. Disease has spread to neighboring plants. Need to try stronger fungicide."
        )

        treatmentLogs = [tomatoLog, appleLog, roseLog]
        saveTreatments()
    }
}
