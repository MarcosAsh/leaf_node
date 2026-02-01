import SwiftUI

struct DiagnoseView: View {
    @ObservedObject var database: DatabaseService
    @ObservedObject var historyManager: HistoryManager
    @StateObject private var classifier = PlantClassifier()

    @State private var selectedImage: UIImage?
    @State private var classificationResult: ClassificationResult?
    @State private var showingPhotoPicker = false
    @State private var showingCamera = false
    @State private var isClassifying = false
    @State private var showResult = false
    @State private var pulseAnimation = false

    // Vibrant leaf green
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                if let image = selectedImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 300)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
                        .padding(.horizontal)
                        .transition(.scale.combined(with: .opacity))
                } else {
                    VStack(spacing: 20) {
                        ZStack {
                            // Outer pulsing ring
                            Circle()
                                .stroke(leafGreen.opacity(0.3), lineWidth: 3)
                                .frame(width: 160, height: 160)
                                .scaleEffect(pulseAnimation ? 1.2 : 1.0)
                                .opacity(pulseAnimation ? 0 : 0.8)

                            // Middle pulsing ring
                            Circle()
                                .stroke(leafGreen.opacity(0.4), lineWidth: 2)
                                .frame(width: 140, height: 140)
                                .scaleEffect(pulseAnimation ? 1.15 : 1.0)
                                .opacity(pulseAnimation ? 0.2 : 0.6)

                            // Inner fill
                            Circle()
                                .fill(leafGreen.opacity(0.12))
                                .frame(width: 130, height: 130)

                            Image(systemName: "leaf.circle.fill")
                                .font(.system(size: 80))
                                .foregroundStyle(leafGreen)
                        }
                        .onAppear {
                            withAnimation(.easeOut(duration: 2.0).repeatForever(autoreverses: false)) {
                                pulseAnimation = true
                            }
                        }

                        Text("Take a photo of your plant")
                            .font(.title2)
                            .fontWeight(.semibold)

                        Text("We'll identify the species and detect any diseases")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 40)
                    }
                    .transition(.opacity)
                }

                if isClassifying {
                    HStack(spacing: 12) {
                        ProgressView()
                            .tint(leafGreen)
                        Text("Analyzing...")
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .transition(.scale.combined(with: .opacity))
                }

                Spacer()

                if !classifier.modelsAvailable {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text("ML model not found")
                            .font(.caption)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.orange.opacity(0.15))
                    .clipShape(Capsule())
                }

                // Action buttons
                VStack(spacing: 12) {
                    Button {
                        showingCamera = true
                    } label: {
                        Label("Take Photo", systemImage: "camera.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(leafGreen.gradient)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .shadow(color: leafGreen.opacity(0.3), radius: 8, y: 4)
                    }

                    Button {
                        showingPhotoPicker = true
                    } label: {
                        Label("Choose from Library", systemImage: "photo.on.rectangle")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(leafGreen.opacity(0.12))
                            .foregroundStyle(leafGreen)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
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
                    ResultView(result: result, image: selectedImage, database: database, historyManager: historyManager)
                }
            }
            .onChange(of: selectedImage) { newImage in
                guard let image = newImage else { return }
                withAnimation {
                    classifyImage(image)
                }
            }
        }
    }

    private func classifyImage(_ image: UIImage) {
        isClassifying = true
        classifier.classify(image: image) { result in
            withAnimation {
                isClassifying = false
            }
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
