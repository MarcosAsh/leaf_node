import SwiftUI

struct ResultView: View {
    let result: ClassificationResult
    let image: UIImage?
    @ObservedObject var database: DatabaseService
    @ObservedObject var historyManager: HistoryManager

    @State private var plantCare: PlantCare?
    @State private var diseaseDetail: DiseaseDetail?
    @State private var showSavedToast = false
    @State private var headerScale: CGFloat = 0.8
    @State private var headerOpacity: Double = 0

    // Vibrant leaf green
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header with animation
                VStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(result.isHealthy ? leafGreen.opacity(0.15) : .orange.opacity(0.15))
                            .frame(width: 100, height: 100)

                        Image(systemName: result.isHealthy ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.system(size: 52))
                            .foregroundStyle(result.isHealthy ? leafGreen : .orange)
                    }
                    .scaleEffect(headerScale)
                    .opacity(headerOpacity)

                    Text(result.plantName ?? result.modelLabel)
                        .font(.title)
                        .bold()
                        .opacity(headerOpacity)

                    if !result.isHealthy, let disease = result.diseaseName {
                        Text(disease)
                            .font(.title3)
                            .foregroundStyle(.orange)
                            .opacity(headerOpacity)
                    } else {
                        Text("Healthy")
                            .font(.title3)
                            .foregroundStyle(leafGreen)
                            .opacity(headerOpacity)
                    }

                    ConfidenceBadge(confidence: result.confidence)
                        .opacity(headerOpacity)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical)
                .onAppear {
                    withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                        headerScale = 1.0
                        headerOpacity = 1.0
                    }
                }

                // Disease info
                if let detail = diseaseDetail {
                    if !detail.symptoms.isEmpty {
                        CareCard(title: "Symptoms", icon: "eye", color: .orange) {
                            ForEach(detail.symptoms, id: \.self) { symptom in
                                Label(symptom, systemImage: "circle.fill")
                                    .font(.subheadline)
                                    .labelStyle(BulletLabelStyle())
                            }
                        }
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                    }

                    if let immediate = detail.treatments["immediate"], !immediate.isEmpty {
                        CareCard(title: "Immediate Actions", icon: "bolt.fill", color: .red) {
                            ForEach(immediate, id: \.self) { action in
                                Label(action, systemImage: "circle.fill")
                                    .font(.subheadline)
                                    .labelStyle(BulletLabelStyle())
                            }
                        }
                    }

                    if let organic = detail.treatments["organic"], !organic.isEmpty {
                        CareCard(title: "Organic Treatment", icon: "leaf.fill", color: leafGreen) {
                            ForEach(organic, id: \.self) { treatment in
                                Label(treatment, systemImage: "circle.fill")
                                    .font(.subheadline)
                                    .labelStyle(BulletLabelStyle())
                            }
                        }
                    }

                    if !detail.prevention.isEmpty {
                        CareCard(title: "Prevention", icon: "shield.fill", color: .blue) {
                            ForEach(detail.prevention, id: \.self) { method in
                                Label(method, systemImage: "circle.fill")
                                    .font(.subheadline)
                                    .labelStyle(BulletLabelStyle())
                            }
                        }
                    }
                }

                // Plant care summary
                if let care = plantCare {
                    if let watering = care.watering {
                        CareCard(title: "Watering", icon: "drop.fill", color: .blue) {
                            Text(watering.frequency)
                                .font(.subheadline)
                            Text(watering.method)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let light = care.light {
                        CareCard(title: "Light", icon: "sun.max.fill", color: .yellow) {
                            Text(light.ideal)
                                .font(.subheadline)
                            if let min = light.hoursMin, let max = light.hoursMax {
                                Text("\(min)-\(max) hours daily")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                // Top predictions
                if result.topPredictions.count > 1 {
                    CareCard(title: "Other Possibilities", icon: "list.bullet", color: .gray) {
                        ForEach(result.topPredictions.dropFirst().prefix(4), id: \.label) { pred in
                            HStack {
                                Text(formatLabel(pred.label))
                                    .font(.subheadline)
                                Spacer()
                                Text("\(Int(pred.confidence * 100))%")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                // Link to full plant detail
                if let plantId = result.plantId {
                    NavigationLink {
                        PlantDetailView(plantId: plantId, database: database)
                    } label: {
                        HStack {
                            Text("View Full Care Guide")
                            Image(systemName: "arrow.right")
                        }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(leafGreen.gradient)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .shadow(color: leafGreen.opacity(0.3), radius: 8, y: 4)
                    }
                    .padding(.horizontal)
                }
            }
            .padding()
        }
        .navigationTitle("Results")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            loadDetails()
            saveToHistory()
        }
        .overlay(alignment: .top) {
            if showSavedToast {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                    Text("Saved to History")
                }
                .font(.subheadline)
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(leafGreen.gradient)
                .clipShape(Capsule())
                .shadow(radius: 4)
                .transition(.move(edge: .top).combined(with: .opacity))
                .padding(.top, 8)
            }
        }
    }

    private func loadDetails() {
        if let plantId = result.plantId {
            plantCare = database.getPlantCare(plantId: plantId)
        }
        if let diseaseId = result.diseaseId {
            diseaseDetail = database.getDiseaseTreatment(diseaseId: diseaseId)
        }
    }

    private func saveToHistory() {
        let entry = DiagnosisEntry(result: result, image: image)
        historyManager.addEntry(entry)

        withAnimation(.spring(response: 0.5)) {
            showSavedToast = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation {
                showSavedToast = false
            }
        }
    }

    private func formatLabel(_ label: String) -> String {
        label.replacingOccurrences(of: "___", with: " - ")
            .replacingOccurrences(of: "_", with: " ")
    }
}

struct BulletLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .top, spacing: 8) {
            configuration.icon
                .font(.system(size: 6))
                .padding(.top, 6)
            configuration.title
        }
    }
}
