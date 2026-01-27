import CoreML
import Vision
import UIKit

class PlantClassifier: ObservableObject {
    @Published var isModelLoaded = false

    private var diseaseModel: VNCoreMLModel?

    init() {
        loadModels()
    }

    private func loadModels() {
        // Disease classifier
        if let modelURL = Bundle.main.url(forResource: "DiseaseClassifier", withExtension: "mlmodelc") {
            do {
                let mlModel = try MLModel(contentsOf: modelURL)
                diseaseModel = try VNCoreMLModel(for: mlModel)
                isModelLoaded = true
            } catch {
                print("Failed to load DiseaseClassifier: \(error)")
            }
        }
    }

    var modelsAvailable: Bool {
        diseaseModel != nil
    }

    func classify(image: UIImage, completion: @escaping (ClassificationResult?) -> Void) {
        guard let cgImage = image.cgImage, let model = diseaseModel else {
            completion(nil)
            return
        }

        let request = VNCoreMLRequest(model: model) { request, error in
            guard let results = request.results as? [VNClassificationObservation],
                  let top = results.first else {
                DispatchQueue.main.async { completion(nil) }
                return
            }

            let topPredictions = results.prefix(5).map { obs in
                Prediction(label: obs.identifier, confidence: obs.confidence)
            }

            let result = ClassificationResult(
                modelLabel: top.identifier,
                confidence: top.confidence,
                plantId: nil,
                plantName: nil,
                diseaseId: nil,
                diseaseName: nil,
                isHealthy: top.identifier.contains("healthy"),
                diseaseType: nil,
                topPredictions: Array(topPredictions)
            )

            DispatchQueue.main.async { completion(result) }
        }

        request.imageCropAndScaleOption = .centerCrop

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try handler.perform([request])
            } catch {
                print("Classification failed: \(error)")
                DispatchQueue.main.async { completion(nil) }
            }
        }
    }
}
