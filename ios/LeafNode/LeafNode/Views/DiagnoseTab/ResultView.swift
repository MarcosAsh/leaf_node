import SwiftUI

struct ResultView: View {
    let result: ClassificationResult
    @ObservedObject var database: DatabaseService

    @State private var plantCare: PlantCare?
    @State private var diseaseDetail: DiseaseDetail?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                VStack(spacing: 8) {
                    Image(systemName: result.isHealthy ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(result.isHealthy ? .green : .orange)

                    Text(result.plantName ?? result.modelLabel)
                        .font(.title)
                        .bold()

                    if !result.isHealthy, let disease = result.diseaseName {
                        Text(disease)
                            .font(.title3)
                            .foregroundStyle(.orange)
                    } else {
                        Text("Healthy")
                            .font(.title3)
                            .foregroundStyle(.green)
                    }

                    ConfidenceBadge(confidence: result.confidence)
                }
                .frame(maxWidth: .infinity)
                .padding()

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
                        CareCard(title: "Organic Treatment", icon: "leaf.fill", color: .green) {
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
                        Text("View Full Care Guide")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(.green)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .padding(.horizontal)
                }
            }
            .padding()
        }
        .navigationTitle("Results")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { loadDetails() }
    }

    private func loadDetails() {
        if let plantId = result.plantId {
            plantCare = database.getPlantCare(plantId: plantId)
        }
        if let diseaseId = result.diseaseId {
            diseaseDetail = database.getDiseaseTreatment(diseaseId: diseaseId)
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
