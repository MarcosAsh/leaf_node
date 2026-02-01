import SwiftUI

struct PlantMindMapView: View {
    @ObservedObject var database: DatabaseService
    @State private var plants: [Plant] = []
    @State private var selectedPlant: Plant?

    // Color palette - vibrant leaf green with pastel background
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)
    private let pastelBackground = Color(red: 0.97, green: 0.97, blue: 0.95)

    // Layout constants
    private let categoryRadius: CGFloat = 140
    private let plantRadius: CGFloat = 90

    var body: some View {
        ZStack {
            pastelBackground
                .ignoresSafeArea()

            ScrollView([.horizontal, .vertical], showsIndicators: false) {
                ZStack {
                    let size: CGFloat = 800
                    let center = CGPoint(x: size / 2, y: size / 2)

                    // Draw all connection lines first
                    ForEach(Array(groupedPlants.keys.sorted().enumerated()), id: \.element) { catIndex, category in
                        let catAngle = angleFor(index: catIndex, total: groupedPlants.count)
                        let catPos = positionFor(angle: catAngle, radius: categoryRadius, center: center)

                        // Line from center to category
                        Path { path in
                            path.move(to: center)
                            path.addLine(to: catPos)
                        }
                        .stroke(leafGreen.opacity(0.3), lineWidth: 2)

                        // Lines from category to each plant
                        let categoryPlants = groupedPlants[category] ?? []
                        ForEach(Array(categoryPlants.enumerated()), id: \.element.id) { plantIndex, plant in
                            let plantAngle = plantAngleFor(
                                plantIndex: plantIndex,
                                totalPlants: categoryPlants.count,
                                categoryAngle: catAngle
                            )
                            let plantPos = positionFor(angle: plantAngle, radius: plantRadius, center: catPos)

                            Path { path in
                                path.move(to: catPos)
                                path.addLine(to: plantPos)
                            }
                            .stroke(pastelColor(for: category).opacity(0.4), lineWidth: 1.5)
                        }
                    }

                    // Center node
                    CenterNodePastel(color: leafGreen)
                        .position(center)

                    // Category and plant nodes
                    ForEach(Array(groupedPlants.keys.sorted().enumerated()), id: \.element) { catIndex, category in
                        let catAngle = angleFor(index: catIndex, total: groupedPlants.count)
                        let catPos = positionFor(angle: catAngle, radius: categoryRadius, center: center)

                        // Category node
                        CategoryNodePastel(
                            name: normalizeCategory(category),
                            count: groupedPlants[category]?.count ?? 0,
                            color: pastelColor(for: category)
                        )
                        .position(catPos)

                        // Plant nodes
                        let categoryPlants = groupedPlants[category] ?? []
                        ForEach(Array(categoryPlants.enumerated()), id: \.element.id) { plantIndex, plant in
                            let plantAngle = plantAngleFor(
                                plantIndex: plantIndex,
                                totalPlants: categoryPlants.count,
                                categoryAngle: catAngle
                            )
                            let plantPos = positionFor(angle: plantAngle, radius: plantRadius, center: catPos)

                            PlantNodePastel(
                                plant: plant,
                                color: pastelColor(for: category),
                                isSelected: selectedPlant?.id == plant.id
                            )
                            .position(plantPos)
                            .onTapGesture {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    if selectedPlant?.id == plant.id {
                                        selectedPlant = nil
                                    } else {
                                        selectedPlant = plant
                                    }
                                }
                            }
                        }
                    }
                }
                .frame(width: 800, height: 800)
            }

            // Plant detail card
            if let plant = selectedPlant {
                VStack {
                    Spacer()
                    PlantDetailCardPastel(plant: plant, database: database, accentColor: leafGreen) {
                        withAnimation {
                            selectedPlant = nil
                        }
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .navigationTitle("Plant Mind Map")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            plants = database.getAllPlants()
        }
    }

    // MARK: - Computed Properties

    private var groupedPlants: [String: [Plant]] {
        Dictionary(grouping: plants, by: { $0.category })
    }

    // MARK: - Layout Helpers

    private func angleFor(index: Int, total: Int) -> Double {
        guard total > 0 else { return 0 }
        let startAngle = -Double.pi / 2
        return startAngle + (2 * .pi / Double(total)) * Double(index)
    }

    private func plantAngleFor(plantIndex: Int, totalPlants: Int, categoryAngle: Double) -> Double {
        guard totalPlants > 0 else { return categoryAngle }

        let spreadAngle: Double = min(Double.pi * 0.7, Double(totalPlants) * 0.25)
        let startAngle = categoryAngle - spreadAngle / 2

        if totalPlants == 1 {
            return categoryAngle
        }

        return startAngle + (spreadAngle / Double(totalPlants - 1)) * Double(plantIndex)
    }

    private func positionFor(angle: Double, radius: CGFloat, center: CGPoint) -> CGPoint {
        CGPoint(
            x: center.x + radius * CGFloat(Foundation.cos(angle)),
            y: center.y + radius * CGFloat(Foundation.sin(angle))
        )
    }

    // Pastel color palette
    private func pastelColor(for category: String) -> Color {
        switch category.lowercased() {
        case let c where c.contains("fruit"):
            return Color(red: 0.9, green: 0.6, blue: 0.6) // Pastel coral/salmon
        case let c where c.contains("vegetable"):
            return Color(red: 0.9, green: 0.75, blue: 0.55) // Pastel peach
        case let c where c.contains("grain"), let c where c.contains("cereal"):
            return Color(red: 0.9, green: 0.85, blue: 0.6) // Pastel yellow
        case let c where c.contains("herb"):
            return Color(red: 0.65, green: 0.8, blue: 0.75) // Pastel mint
        case let c where c.contains("flower"), let c where c.contains("ornamental"):
            return Color(red: 0.85, green: 0.7, blue: 0.8) // Pastel lavender
        default:
            return leafGreen.opacity(0.7)
        }
    }

    private func normalizeCategory(_ category: String) -> String {
        category
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .split(separator: " ")
            .map { $0.capitalized }
            .joined(separator: " ")
    }
}

// MARK: - Pastel Node Components

struct CenterNodePastel: View {
    let color: Color

    var body: some View {
        ZStack {
            Circle()
                .fill(color)
                .frame(width: 70, height: 70)
                .shadow(color: color.opacity(0.3), radius: 8, y: 2)

            VStack(spacing: 2) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(.white)
                Text("Plants")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
    }
}

struct CategoryNodePastel: View {
    let name: String
    let count: Int
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .fill(color)
                    .frame(width: 50, height: 50)
                    .shadow(color: color.opacity(0.3), radius: 4, y: 2)

                Text("\(count)")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
            }

            Text(name)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Color(white: 0.3))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 65)
        }
    }
}

struct PlantNodePastel: View {
    let plant: Plant
    let color: Color
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 2) {
            Circle()
                .fill(isSelected ? color : color.opacity(0.6))
                .frame(width: isSelected ? 38 : 32, height: isSelected ? 38 : 32)
                .overlay {
                    Text(String(plant.commonName.prefix(2)).uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                }
                .shadow(color: color.opacity(0.25), radius: 3, y: 1)

            Text(plant.commonName)
                .font(.system(size: 8, weight: .medium))
                .foregroundStyle(Color(white: 0.4))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 50)
        }
        .scaleEffect(isSelected ? 1.05 : 1.0)
        .animation(.easeInOut(duration: 0.15), value: isSelected)
    }
}

struct PlantDetailCardPastel: View {
    let plant: Plant
    @ObservedObject var database: DatabaseService
    let accentColor: Color
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(plant.commonName)
                        .font(.headline)
                        .foregroundStyle(Color(white: 0.2))

                    Text(plant.scientificName)
                        .font(.subheadline)
                        .italic()
                        .foregroundStyle(Color(white: 0.5))
                }

                Spacer()

                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Color(white: 0.6))
                }
            }

            HStack(spacing: 12) {
                Label(normalizeText(plant.category), systemImage: "leaf")
                Label(normalizeText(plant.difficulty), systemImage: "speedometer")
            }
            .font(.caption)
            .foregroundStyle(Color(white: 0.5))

            NavigationLink {
                PlantDetailView(plantId: plant.id, database: database)
            } label: {
                Text("View Care Guide")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(accentColor)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding()
        .background(Color(red: 0.98, green: 0.98, blue: 0.96))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: Color.black.opacity(0.08), radius: 12, y: 4)
        .padding()
    }

    private func normalizeText(_ text: String) -> String {
        text
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .capitalized
    }
}
