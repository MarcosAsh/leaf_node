import SwiftUI

struct PlantDetailView: View {
    let plantId: String
    @ObservedObject var database: DatabaseService
    @State private var care: PlantCare?

    // Vibrant leaf green
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        ScrollView {
            if let care = care {
                VStack(alignment: .leading, spacing: 20) {
                    // Header
                    VStack(spacing: 4) {
                        Text(care.plant.commonName)
                            .font(.largeTitle)
                            .bold()
                        Text(care.plant.scientificName)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .italic()
                        HStack {
                            Label(care.plant.category, systemImage: "tag")
                            Label(care.plant.difficulty, systemImage: "speedometer")
                        }
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()

                    // Watering
                    if let w = care.watering {
                        CareCard(title: "Watering", icon: "drop.fill", color: .blue) {
                            InfoRow(label: "Frequency", value: w.frequency)
                            InfoRow(label: "Amount", value: w.amount)
                            Text(w.method)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)

                            if !w.signsUnderwatered.isEmpty {
                                Text("Signs of underwatering:")
                                    .font(.caption)
                                    .bold()
                                    .padding(.top, 4)
                                ForEach(w.signsUnderwatered, id: \.self) { sign in
                                    Text("  \u{2022} \(sign)")
                                        .font(.caption)
                                }
                            }

                            if !w.signsOverwatered.isEmpty {
                                Text("Signs of overwatering:")
                                    .font(.caption)
                                    .bold()
                                    .padding(.top, 4)
                                ForEach(w.signsOverwatered, id: \.self) { sign in
                                    Text("  \u{2022} \(sign)")
                                        .font(.caption)
                                }
                            }
                        }
                    }

                    // Light
                    if let l = care.light {
                        CareCard(title: "Light", icon: "sun.max.fill", color: .yellow) {
                            InfoRow(label: "Ideal", value: l.ideal)
                            if let min = l.hoursMin, let max = l.hoursMax {
                                InfoRow(label: "Hours", value: "\(min)-\(max) hours/day")
                            }
                            if let placement = l.indoorPlacement {
                                InfoRow(label: "Indoor", value: placement)
                            }
                            if let notes = l.notes {
                                Text(notes)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    // Temperature
                    if let t = care.temperature {
                        CareCard(title: "Temperature", icon: "thermometer.medium", color: .red) {
                            if let min = t.idealMinC, let max = t.idealMaxC {
                                InfoRow(label: "Ideal", value: "\(Int(min))-\(Int(max))°C")
                            }
                            if let min = t.absoluteMinC, let max = t.absoluteMaxC {
                                InfoRow(label: "Tolerance", value: "\(Int(min))-\(Int(max))°C")
                            }
                            InfoRow(label: "Frost hardy", value: t.frostHardy ? "Yes" : "No")
                            if let notes = t.notes {
                                Text(notes)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    // Soil
                    if let s = care.soil {
                        CareCard(title: "Soil", icon: "mountain.2.fill", color: .brown) {
                            InfoRow(label: "Type", value: s.soilType)
                            if let min = s.phMin, let max = s.phMax {
                                InfoRow(label: "pH", value: String(format: "%.1f - %.1f", min, max))
                            }
                            if !s.amendments.isEmpty {
                                InfoRow(label: "Amendments", value: s.amendments.joined(separator: ", "))
                            }
                        }
                    }

                    // Fertilizer
                    if let f = care.fertilizer {
                        CareCard(title: "Fertilizer", icon: "leaf.arrow.triangle.circlepath", color: leafGreen) {
                            InfoRow(label: "Frequency", value: f.frequency)
                            InfoRow(label: "Type", value: f.type)
                            if let npk = f.npkRatio {
                                InfoRow(label: "NPK", value: npk)
                            }
                            if let notes = f.notes {
                                Text(notes)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    // Seasonal Care
                    if !care.seasonalCare.isEmpty {
                        CareCard(title: "Seasonal Care", icon: "calendar", color: .purple) {
                            ForEach(care.seasonalCare) { sc in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sc.season.capitalized)
                                        .font(.subheadline)
                                        .bold()
                                    Text(sc.instructions)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }

                    // Tips
                    if !care.tips.isEmpty {
                        CareCard(title: "Tips", icon: "lightbulb.fill", color: .yellow) {
                            ForEach(care.tips, id: \.self) { tip in
                                HStack(alignment: .top, spacing: 8) {
                                    Text("\u{2022}")
                                    Text(tip)
                                        .font(.subheadline)
                                }
                            }
                        }
                    }
                }
                .padding()
            } else {
                ProgressView()
                    .padding(.top, 100)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            care = database.getPlantCare(plantId: plantId)
        }
    }
}

struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline)
        }
    }
}
