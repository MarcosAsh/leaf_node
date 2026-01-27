import SwiftUI

struct DiagnoseView: View {
    @ObservedObject var database: DatabaseService
    @StateObject private var classifier = PlantClassifier()

    @State private var selectedImage: UIImage?
    @State private var classificationResult: ClassificationResult?
    @State private var showingPhotoPicker = false
    @State private var showingCamera = false
    @State private var isClassifying = false
    @State private var showResult = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                if let image = selectedImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 300)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .shadow(radius: 4)
                        .padding(.horizontal)
                } else {
                    VStack(spacing: 16) {
                        Image(systemName: "leaf.circle")
                            .font(.system(size: 80))
                            .foregroundStyle(.green.opacity(0.6))

                        Text("Take a photo of your plant's leaf")
                            .font(.title3)
                            .foregroundStyle(.secondary)

                        Text("We'll identify the plant and detect any diseases")
                            .font(.subheadline)
                            .foregroundStyle(.tertiary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 40)
                    }
                }

                if isClassifying {
                    ProgressView("Analyzing...")
                        .padding()
                }

                Spacer()

                if !classifier.modelsAvailable {
                    Text("No ML model found. Add DiseaseClassifier.mlmodel to the project.")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                HStack(spacing: 20) {
                    Button {
                        showingCamera = true
                    } label: {
                        Label("Camera", systemImage: "camera.fill")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(.green)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    Button {
                        showingPhotoPicker = true
                    } label: {
                        Label("Photos", systemImage: "photo.on.rectangle")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(.green.opacity(0.15))
                            .foregroundStyle(.green)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            .navigationTitle("Diagnose")
            .sheet(isPresented: $showingPhotoPicker) {
                PhotoPicker(selectedImage: $selectedImage)
            }
            .fullScreenCover(isPresented: $showingCamera) {
                CameraPicker(selectedImage: $selectedImage)
                    .ignoresSafeArea()
            }
            .navigationDestination(isPresented: $showResult) {
                if let result = classificationResult {
                    ResultView(result: result, database: database)
                }
            }
            .onChange(of: selectedImage) { newImage in
                guard let image = newImage else { return }
                classifyImage(image)
            }
        }
    }

    private func classifyImage(_ image: UIImage) {
        isClassifying = true
        classifier.classify(image: image) { result in
            isClassifying = false
            guard var result = result else { return }

            // Enrich with database info
            if let dbResult = database.getClassificationResult(modelLabel: result.modelLabel) {
                result = ClassificationResult(
                    modelLabel: result.modelLabel,
                    confidence: result.confidence,
                    plantId: dbResult.plantId,
                    plantName: dbResult.plantName,
                    diseaseId: dbResult.diseaseId,
                    diseaseName: dbResult.diseaseName,
                    isHealthy: dbResult.isHealthy,
                    diseaseType: dbResult.diseaseType,
                    topPredictions: result.topPredictions
                )
            }

            classificationResult = result
            showResult = true
        }
    }
}
