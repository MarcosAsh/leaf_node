import Foundation

struct Disease: Identifiable {
    let id: String
    let commonName: String
    let scientificName: String?
    let type: String
}

struct DiseaseDetail {
    let disease: Disease
    let symptoms: [String]
    let causes: [String]
    let treatments: [String: [String]]  // type -> descriptions
    let prevention: [String]
}
