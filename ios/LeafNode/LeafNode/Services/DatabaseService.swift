import Foundation
import SQLite3

class DatabaseService: ObservableObject {
    private var db: OpaquePointer?

    init() {
        openDatabase()
    }

    deinit {
        sqlite3_close(db)
    }

    private func openDatabase() {
        guard let dbPath = Bundle.main.path(forResource: "plantcare", ofType: "sqlite") else {
            print("Database file not found in bundle")
            return
        }

        // Copy to documents directory (bundle is read-only, and we need write for WAL mode)
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let destURL = documentsPath.appendingPathComponent("plantcare.sqlite")
        let destPath = destURL.path

        // Always copy fresh from bundle to get latest data
        if FileManager.default.fileExists(atPath: destPath) {
            try? FileManager.default.removeItem(at: destURL)
            // Also remove WAL and SHM files if they exist
            try? FileManager.default.removeItem(at: documentsPath.appendingPathComponent("plantcare.sqlite-wal"))
            try? FileManager.default.removeItem(at: documentsPath.appendingPathComponent("plantcare.sqlite-shm"))
        }

        do {
            try FileManager.default.copyItem(atPath: dbPath, toPath: destPath)
        } catch {
            print("Failed to copy database: \(error)")
            return
        }

        // Open with read-write access to allow WAL mode
        if sqlite3_open_v2(destPath, &db, SQLITE_OPEN_READWRITE, nil) != SQLITE_OK {
            print("Failed to open database: \(String(cString: sqlite3_errmsg(db)))")
            db = nil
        }
    }

    // MARK: - Plants

    func getAllPlants() -> [Plant] {
        let query = """
            SELECT p.id, p.scientific_name, COALESCE(pn.name, p.scientific_name) AS common_name,
                   p.category, p.difficulty
            FROM plants p
            LEFT JOIN plant_names pn ON p.id = pn.plant_id AND pn.is_primary = 1 AND pn.language = 'en'
            ORDER BY common_name
            """
        return executeQuery(query) { stmt in
            Plant(
                id: columnText(stmt, 0),
                scientificName: columnText(stmt, 1),
                commonName: columnText(stmt, 2),
                category: columnText(stmt, 3),
                difficulty: columnText(stmt, 4)
            )
        }
    }

    func searchPlants(query: String) -> [Plant] {
        let sql = """
            SELECT p.id, p.scientific_name, pn.name AS common_name, p.category, p.difficulty
            FROM plant_names pn
            JOIN plants p ON pn.plant_id = p.id
            WHERE pn.language = 'en' AND pn.name LIKE ?
            ORDER BY pn.is_primary DESC
            """
        return executeQuery(sql, params: ["%\(query)%"]) { stmt in
            Plant(
                id: columnText(stmt, 0),
                scientificName: columnText(stmt, 1),
                commonName: columnText(stmt, 2),
                category: columnText(stmt, 3),
                difficulty: columnText(stmt, 4)
            )
        }
    }

    func getPlantCare(plantId: String) -> PlantCare? {
        let plants = executeQuery(
            """
            SELECT p.id, p.scientific_name, COALESCE(pn.name, p.scientific_name), p.category, p.difficulty
            FROM plants p
            LEFT JOIN plant_names pn ON p.id = pn.plant_id AND pn.is_primary = 1 AND pn.language = 'en'
            WHERE p.id = ?
            """,
            params: [plantId]
        ) { stmt in
            Plant(
                id: columnText(stmt, 0),
                scientificName: columnText(stmt, 1),
                commonName: columnText(stmt, 2),
                category: columnText(stmt, 3),
                difficulty: columnText(stmt, 4)
            )
        }

        guard let plant = plants.first else { return nil }

        let watering = executeQuery(
            "SELECT frequency, amount, method, signs_underwatered, signs_overwatered FROM watering_info WHERE plant_id = ?",
            params: [plantId]
        ) { stmt in
            WateringInfo(
                frequency: columnText(stmt, 0),
                amount: columnText(stmt, 1),
                method: columnText(stmt, 2),
                signsUnderwatered: parseJSONArray(columnText(stmt, 3)),
                signsOverwatered: parseJSONArray(columnText(stmt, 4))
            )
        }.first

        let light = executeQuery(
            "SELECT ideal, hours_min, hours_max, indoor_placement, notes FROM light_info WHERE plant_id = ?",
            params: [plantId]
        ) { stmt in
            LightInfo(
                ideal: columnText(stmt, 0),
                hoursMin: columnInt(stmt, 1),
                hoursMax: columnInt(stmt, 2),
                indoorPlacement: columnOptionalText(stmt, 3),
                notes: columnOptionalText(stmt, 4)
            )
        }.first

        let temperature = executeQuery(
            "SELECT ideal_min_c, ideal_max_c, absolute_min_c, absolute_max_c, frost_hardy, notes FROM temperature_info WHERE plant_id = ?",
            params: [plantId]
        ) { stmt in
            TemperatureInfo(
                idealMinC: columnOptionalDouble(stmt, 0),
                idealMaxC: columnOptionalDouble(stmt, 1),
                absoluteMinC: columnOptionalDouble(stmt, 2),
                absoluteMaxC: columnOptionalDouble(stmt, 3),
                frostHardy: sqlite3_column_int(stmt, 4) != 0,
                notes: columnOptionalText(stmt, 5)
            )
        }.first

        let soil = executeQuery(
            "SELECT soil_type, ph_min, ph_max, amendments, notes FROM soil_info WHERE plant_id = ?",
            params: [plantId]
        ) { stmt in
            SoilInfo(
                soilType: columnText(stmt, 0),
                phMin: columnOptionalDouble(stmt, 1),
                phMax: columnOptionalDouble(stmt, 2),
                amendments: parseJSONArray(columnText(stmt, 3)),
                notes: columnOptionalText(stmt, 4)
            )
        }.first

        let fertilizer = executeQuery(
            "SELECT frequency, type, npk_ratio, notes FROM fertilizer_info WHERE plant_id = ?",
            params: [plantId]
        ) { stmt in
            FertilizerInfo(
                frequency: columnText(stmt, 0),
                type: columnText(stmt, 1),
                npkRatio: columnOptionalText(stmt, 2),
                notes: columnOptionalText(stmt, 3)
            )
        }.first

        let seasonalCare = executeQuery(
            "SELECT season, care_instructions FROM seasonal_care WHERE plant_id = ? ORDER BY CASE season WHEN 'spring' THEN 1 WHEN 'summer' THEN 2 WHEN 'fall' THEN 3 WHEN 'winter' THEN 4 END",
            params: [plantId]
        ) { stmt in
            SeasonalCare(season: columnText(stmt, 0), instructions: columnText(stmt, 1))
        }

        let tips = executeQuery(
            "SELECT tip FROM plant_tips WHERE plant_id = ? ORDER BY sort_order",
            params: [plantId]
        ) { stmt in
            columnText(stmt, 0)
        }

        return PlantCare(
            plant: plant,
            watering: watering,
            light: light,
            temperature: temperature,
            soil: soil,
            fertilizer: fertilizer,
            seasonalCare: seasonalCare,
            tips: tips
        )
    }

    // MARK: - Diseases

    func getDiseaseTreatment(diseaseId: String) -> DiseaseDetail? {
        let diseases = executeQuery(
            "SELECT id, common_name, scientific_name, type FROM diseases WHERE id = ?",
            params: [diseaseId]
        ) { stmt in
            Disease(
                id: columnText(stmt, 0),
                commonName: columnText(stmt, 1),
                scientificName: columnOptionalText(stmt, 2),
                type: columnText(stmt, 3)
            )
        }

        guard let disease = diseases.first else { return nil }

        let symptoms = executeQuery(
            "SELECT symptom FROM disease_symptoms WHERE disease_id = ? ORDER BY sort_order",
            params: [diseaseId]
        ) { stmt in columnText(stmt, 0) }

        let causes = executeQuery(
            "SELECT cause FROM disease_causes WHERE disease_id = ?",
            params: [diseaseId]
        ) { stmt in columnText(stmt, 0) }

        let treatmentRows = executeQuery(
            "SELECT treatment_type, description FROM treatments WHERE disease_id = ? ORDER BY sort_order",
            params: [diseaseId]
        ) { stmt in (columnText(stmt, 0), columnText(stmt, 1)) }

        var treatments: [String: [String]] = [:]
        for (type, desc) in treatmentRows {
            treatments[type, default: []].append(desc)
        }

        let prevention = executeQuery(
            "SELECT method FROM prevention_methods WHERE disease_id = ? ORDER BY sort_order",
            params: [diseaseId]
        ) { stmt in columnText(stmt, 0) }

        return DiseaseDetail(
            disease: disease,
            symptoms: symptoms,
            causes: causes,
            treatments: treatments,
            prevention: prevention
        )
    }

    // MARK: - Classification Result Lookup

    func getClassificationResult(modelLabel: String) -> (plantId: String?, plantName: String?, diseaseId: String?, diseaseName: String?, isHealthy: Bool, diseaseType: String?)? {
        let results = executeQuery(
            "SELECT plant_id, plant_name, disease_id, disease_name, is_healthy, disease_type FROM classification_result WHERE model_label = ?",
            params: [modelLabel]
        ) { stmt in (
            columnOptionalText(stmt, 0),
            columnOptionalText(stmt, 1),
            columnOptionalText(stmt, 2),
            columnOptionalText(stmt, 3),
            sqlite3_column_int(stmt, 4) != 0,
            columnOptionalText(stmt, 5)
        )}
        return results.first
    }

    // MARK: - SQLite Helpers

    private func executeQuery<T>(_ query: String, params: [String] = [], transform: (OpaquePointer) -> T) -> [T] {
        guard let db = db else { return [] }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, query, -1, &stmt, nil) == SQLITE_OK else {
            print("SQL error: \(String(cString: sqlite3_errmsg(db)))")
            return []
        }
        defer { sqlite3_finalize(stmt) }

        for (i, param) in params.enumerated() {
            sqlite3_bind_text(stmt, Int32(i + 1), (param as NSString).utf8String, -1, nil)
        }

        var results: [T] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            results.append(transform(stmt!))
        }
        return results
    }

    private func columnText(_ stmt: OpaquePointer?, _ index: Int32) -> String {
        if let text = sqlite3_column_text(stmt, index) {
            return String(cString: text)
        }
        return ""
    }

    private func columnOptionalText(_ stmt: OpaquePointer?, _ index: Int32) -> String? {
        if sqlite3_column_type(stmt, index) == SQLITE_NULL { return nil }
        if let text = sqlite3_column_text(stmt, index) {
            return String(cString: text)
        }
        return nil
    }

    private func columnInt(_ stmt: OpaquePointer?, _ index: Int32) -> Int? {
        if sqlite3_column_type(stmt, index) == SQLITE_NULL { return nil }
        return Int(sqlite3_column_int(stmt, index))
    }

    private func columnOptionalDouble(_ stmt: OpaquePointer?, _ index: Int32) -> Double? {
        if sqlite3_column_type(stmt, index) == SQLITE_NULL { return nil }
        return sqlite3_column_double(stmt, index)
    }

    private func parseJSONArray(_ json: String) -> [String] {
        guard let data = json.data(using: .utf8),
              let array = try? JSONSerialization.jsonObject(with: data) as? [String] else {
            return []
        }
        return array
    }
}
