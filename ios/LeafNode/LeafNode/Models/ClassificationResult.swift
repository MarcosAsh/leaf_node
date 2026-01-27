import Foundation

struct ClassificationResult {
    let modelLabel: String
    let confidence: Float
    let plantId: String?
    let plantName: String?
    let diseaseId: String?
    let diseaseName: String?
    let isHealthy: Bool
    let diseaseType: String?
    let topPredictions: [Prediction]
}

struct Prediction {
    let label: String
    let confidence: Float
}
