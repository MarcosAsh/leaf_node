import Foundation

struct Plant: Identifiable {
    let id: String
    let scientificName: String
    let commonName: String
    let category: String
    let difficulty: String
}

struct PlantCare {
    let plant: Plant
    let watering: WateringInfo?
    let light: LightInfo?
    let temperature: TemperatureInfo?
    let soil: SoilInfo?
    let fertilizer: FertilizerInfo?
    let seasonalCare: [SeasonalCare]
    let tips: [String]
}

struct WateringInfo {
    let frequency: String
    let amount: String
    let method: String
    let signsUnderwatered: [String]
    let signsOverwatered: [String]
}

struct LightInfo {
    let ideal: String
    let hoursMin: Int?
    let hoursMax: Int?
    let indoorPlacement: String?
    let notes: String?
}

struct TemperatureInfo {
    let idealMinC: Double?
    let idealMaxC: Double?
    let absoluteMinC: Double?
    let absoluteMaxC: Double?
    let frostHardy: Bool
    let notes: String?
}

struct SoilInfo {
    let soilType: String
    let phMin: Double?
    let phMax: Double?
    let amendments: [String]
    let notes: String?
}

struct FertilizerInfo {
    let frequency: String
    let type: String
    let npkRatio: String?
    let notes: String?
}

struct SeasonalCare: Identifiable {
    let id = UUID()
    let season: String
    let instructions: String
}
