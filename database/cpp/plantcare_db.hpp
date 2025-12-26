#pragma once

/**
 * PlantCareDB - C++ client for the plant care PostgreSQL database
 * 
 * Dependencies:
 *   - libpqxx (C++ PostgreSQL client)
 *   - nlohmann/json (JSON handling)
 * 
 * Install on Arch Linux:
 *   sudo pacman -S libpqxx nlohmann-json
 * 
 * Compile:
 *   g++ -std=c++17 main.cpp -lpqxx -lpq -o plantcare
 */

#ifndef PLANTCARE_DB_HPP
#define PLANTCARE_DB_HPP

#include <string>
#include <vector>
#include <optional>
#include <memory>
#include <pqxx/pqxx>
#include <nlohmann/json.hpp>

namespace plantcare {

using json = nlohmann::json;

// ─────────────────────────────────────────────────────────────
// DATA STRUCTURES
// ─────────────────────────────────────────────────────────────

struct DatabaseConfig {
    std::string host = "localhost";
    int port = 5432;
    std::string database = "plantcare";
    std::string user = "plantcare";
    std::string password = "";
    
    // Build connection string
    std::string connection_string() const {
        return "host=" + host +
               " port=" + std::to_string(port) +
               " dbname=" + database +
               " user=" + user +
               " password=" + password;
    }
    
    // Load from environment variables
    static DatabaseConfig from_env();
};

struct ClassificationResult {
    std::string model_label;
    std::string plant_id;
    std::string plant_name;
    std::string disease_id;
    std::string disease_name;
    bool is_healthy;
    std::string disease_type;
};

struct QuickCare {
    std::string name;
    std::string difficulty;
    std::string water_frequency;
    std::string light_needs;
    std::string light_hours;
    std::string temp_range;
    bool frost_hardy;
};

struct PlantSearchResult {
    std::string plant_id;
    std::string name;
    std::string scientific_name;
    std::string category;
    std::string difficulty;
    float match_score;
};

struct DiseaseInfo {
    std::string id;
    std::string common_name;
    std::string scientific_name;
    std::string type;
    std::string susceptibility;
    std::string localized_name;
};

struct WateringInfo {
    std::string frequency;
    std::string amount;
    std::string method;
    std::vector<std::string> signs_underwatered;
    std::vector<std::string> signs_overwatered;
};

struct LightInfo {
    std::string ideal;
    int hours_min;
    int hours_max;
    std::string indoor_placement;
    std::string notes;
};

struct TemperatureInfo {
    float ideal_min_c;
    float ideal_max_c;
    float absolute_min_c;
    float absolute_max_c;
    bool frost_hardy;
    std::string notes;
};

struct Treatment {
    std::string treatment_type;  // "immediate", "organic", "conventional"
    std::string description;
    std::string application_frequency;
};

struct DiseaseDetail {
    std::string id;
    std::string common_name;
    std::string scientific_name;
    std::string type;
    std::string localized_name;
    std::vector<std::string> symptoms;
    std::vector<std::string> causes;
    std::vector<Treatment> treatments;
    std::vector<std::string> prevention;
};

struct PlantCare {
    std::string id;
    std::string scientific_name;
    std::string common_name;
    std::string category;
    std::string difficulty;
    
    std::optional<WateringInfo> watering;
    std::optional<LightInfo> light;
    std::optional<TemperatureInfo> temperature;
    
    std::vector<std::string> tips;
    std::vector<DiseaseInfo> diseases;
};

// ─────────────────────────────────────────────────────────────
// DATABASE CLIENT
// ─────────────────────────────────────────────────────────────

class PlantCareDB {
public:
    explicit PlantCareDB(const DatabaseConfig& config = DatabaseConfig::from_env());
    ~PlantCareDB();
    
    // Prevent copying
    PlantCareDB(const PlantCareDB&) = delete;
    PlantCareDB& operator=(const PlantCareDB&) = delete;
    
    // Allow moving
    PlantCareDB(PlantCareDB&&) noexcept;
    PlantCareDB& operator=(PlantCareDB&&) noexcept;
    
    // ─────────────────────────────────────────────────────────
    // MAIN API - Call after ML classification
    // ─────────────────────────────────────────────────────────
    
    /**
     * Get plant and disease info from ML model output.
     * This is the main entry point after classification.
     * 
     * @param model_label The label from ML model (e.g., "Tomato___Early_blight")
     * @return ClassificationResult or nullopt if not found
     */
    std::optional<ClassificationResult> get_classification_result(const std::string& model_label);
    
    /**
     * Get complete care information for a plant.
     * 
     * @param plant_id UUID of the plant
     * @param language Language code (default: "en")
     * @return PlantCare struct with all care info
     */
    std::optional<PlantCare> get_plant_care(const std::string& plant_id, 
                                            const std::string& language = "en");
    
    /**
     * Get treatment information for a disease.
     * 
     * @param disease_id UUID of the disease
     * @param language Language code (default: "en")
     * @return DiseaseDetail with symptoms, treatments, prevention
     */
    std::optional<DiseaseDetail> get_disease_treatment(const std::string& disease_id,
                                                       const std::string& language = "en");
    
    // ─────────────────────────────────────────────────────────
    // SEARCH
    // ─────────────────────────────────────────────────────────
    
    /**
     * Search plants by name (fuzzy matching).
     */
    std::vector<PlantSearchResult> search_plants(const std::string& query,
                                                  const std::string& language = "en",
                                                  int limit = 20);
    
    // ─────────────────────────────────────────────────────────
    // LISTS
    // ─────────────────────────────────────────────────────────
    
    /**
     * List all diseases that can affect a specific plant.
     */
    std::vector<DiseaseInfo> list_diseases_for_plant(const std::string& plant_id,
                                                      const std::string& language = "en");
    
    /**
     * Get quick care summary (for widgets/quick view).
     */
    std::optional<QuickCare> get_quick_care(const std::string& plant_id);
    
    // ─────────────────────────────────────────────────────────
    // UTILITY
    // ─────────────────────────────────────────────────────────
    
    /**
     * Test database connection.
     */
    bool test_connection();
    
    /**
     * Get as JSON (useful for API responses).
     */
    json get_classification_result_json(const std::string& model_label);
    json get_plant_care_json(const std::string& plant_id, const std::string& language = "en");
    json get_disease_treatment_json(const std::string& disease_id, const std::string& language = "en");

private:
    std::unique_ptr<pqxx::connection> conn_;
    DatabaseConfig config_;
    
    // Helper to parse PostgreSQL arrays
    std::vector<std::string> parse_pg_array(const std::string& arr);
    
    // Reconnect if needed
    void ensure_connected();
};

} // namespace plantcare

#endif // PLANTCARE_DB_HPP