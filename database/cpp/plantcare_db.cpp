/**
 * PlantCareDB Implementation
 * 
 * Compile with:
 *   g++ -std=c++17 -c plantcare_db.cpp -o plantcare_db.o
 *   
 * Or as part of your project:
 *   g++ -std=c++17 main.cpp plantcare_db.cpp -lpqxx -lpq -o plantcare
 */

#include "plantcare_db.hpp"
#include <cstdlib>
#include <sstream>
#include <regex>
#include <iostream>

namespace plantcare {

// ─────────────────────────────────────────────────────────────
// DatabaseConfig
// ─────────────────────────────────────────────────────────────

DatabaseConfig DatabaseConfig::from_env() {
    DatabaseConfig config;
    
    if (const char* env = std::getenv("DB_HOST")) config.host = env;
    if (const char* env = std::getenv("DB_PORT")) config.port = std::stoi(env);
    if (const char* env = std::getenv("DB_NAME")) config.database = env;
    if (const char* env = std::getenv("DB_USER")) config.user = env;
    if (const char* env = std::getenv("DB_PASSWORD")) config.password = env;
    
    return config;
}

// ─────────────────────────────────────────────────────────────
// PlantCareDB Implementation
// ─────────────────────────────────────────────────────────────

PlantCareDB::PlantCareDB(const DatabaseConfig& config) 
    : config_(config) {
    conn_ = std::make_unique<pqxx::connection>(config_.connection_string());
}

PlantCareDB::~PlantCareDB() {
    if (conn_ && conn_->is_open()) {
        conn_->close();
    }
    conn_.reset();
}

PlantCareDB::PlantCareDB(PlantCareDB&&) noexcept = default;
PlantCareDB& PlantCareDB::operator=(PlantCareDB&&) noexcept = default;

void PlantCareDB::ensure_connected() {
    if (!conn_ || !conn_->is_open()) {
        conn_ = std::make_unique<pqxx::connection>(config_.connection_string());
    }
}

bool PlantCareDB::test_connection() {
    try {
        ensure_connected();
        pqxx::work txn(*conn_);
        txn.exec1("SELECT 1");
        return true;
    } catch (const std::exception& e) {
        std::cerr << "Connection test failed: " << e.what() << std::endl;
        return false;
    }
}

std::vector<std::string> PlantCareDB::parse_pg_array(const std::string& arr) {
    std::vector<std::string> result;
    
    if (arr.empty() || arr == "{}") {
        return result;
    }
    
    // Remove { and }
    std::string content = arr.substr(1, arr.size() - 2);
    
    // Simple parsing (doesn't handle escaped quotes perfectly)
    std::stringstream ss(content);
    std::string item;
    bool in_quotes = false;
    std::string current;
    
    for (char c : content) {
        if (c == '"') {
            in_quotes = !in_quotes;
        } else if (c == ',' && !in_quotes) {
            if (!current.empty()) {
                result.push_back(current);
                current.clear();
            }
        } else {
            current += c;
        }
    }
    
    if (!current.empty()) {
        result.push_back(current);
    }
    
    return result;
}

// ─────────────────────────────────────────────────────────────
// MAIN API
// ─────────────────────────────────────────────────────────────

std::optional<ClassificationResult> PlantCareDB::get_classification_result(
    const std::string& model_label) {
    
    ensure_connected();
    
    try {
        pqxx::work txn(*conn_);
        
        auto result = txn.exec_params(
            R"(
                SELECT 
                    model_label,
                    plant_id::text,
                    plant_name,
                    disease_id::text,
                    disease_name,
                    is_healthy,
                    disease_type
                FROM classification_result
                WHERE model_label = $1
            )",
            model_label
        );
        
        if (result.empty()) {
            return std::nullopt;
        }
        
        auto row = result[0];
        
        ClassificationResult cr;
        cr.model_label = row["model_label"].as<std::string>();
        cr.plant_id = row["plant_id"].is_null() ? "" : row["plant_id"].as<std::string>();
        cr.plant_name = row["plant_name"].is_null() ? "" : row["plant_name"].as<std::string>();
        cr.disease_id = row["disease_id"].is_null() ? "" : row["disease_id"].as<std::string>();
        cr.disease_name = row["disease_name"].is_null() ? "" : row["disease_name"].as<std::string>();
        cr.is_healthy = row["is_healthy"].as<bool>();
        cr.disease_type = row["disease_type"].is_null() ? "" : row["disease_type"].as<std::string>();
        
        return cr;
        
    } catch (const std::exception& e) {
        std::cerr << "Error in get_classification_result: " << e.what() << std::endl;
        return std::nullopt;
    }
}

std::optional<PlantCare> PlantCareDB::get_plant_care(
    const std::string& plant_id,
    const std::string& language) {
    
    ensure_connected();
    
    try {
        pqxx::work txn(*conn_);
        
        // Get basic plant info
        auto plant_result = txn.exec_params(
            R"(
                SELECT 
                    p.id::text,
                    p.scientific_name,
                    p.category,
                    p.difficulty,
                    pn.name AS common_name
                FROM plants p
                LEFT JOIN plant_names pn ON p.id = pn.plant_id 
                    AND pn.language = $2 AND pn.is_primary = TRUE
                WHERE p.id = $1::uuid
            )",
            plant_id, language
        );
        
        if (plant_result.empty()) {
            return std::nullopt;
        }
        
        auto plant_row = plant_result[0];
        
        PlantCare care;
        care.id = plant_row["id"].as<std::string>();
        care.scientific_name = plant_row["scientific_name"].as<std::string>();
        care.common_name = plant_row["common_name"].is_null() ? "" : plant_row["common_name"].as<std::string>();
        care.category = plant_row["category"].as<std::string>();
        care.difficulty = plant_row["difficulty"].as<std::string>();
        
        // Get watering info
        auto water_result = txn.exec_params(
            R"(
                SELECT frequency, amount, method, 
                       signs_underwatered::text, signs_overwatered::text
                FROM watering_info WHERE plant_id = $1::uuid
            )",
            plant_id
        );
        
        if (!water_result.empty()) {
            auto row = water_result[0];
            WateringInfo wi;
            wi.frequency = row["frequency"].is_null() ? "" : row["frequency"].as<std::string>();
            wi.amount = row["amount"].is_null() ? "" : row["amount"].as<std::string>();
            wi.method = row["method"].is_null() ? "" : row["method"].as<std::string>();
            
            if (!row["signs_underwatered"].is_null()) {
                wi.signs_underwatered = parse_pg_array(row["signs_underwatered"].as<std::string>());
            }
            if (!row["signs_overwatered"].is_null()) {
                wi.signs_overwatered = parse_pg_array(row["signs_overwatered"].as<std::string>());
            }
            
            care.watering = wi;
        }
        
        // Get light info
        auto light_result = txn.exec_params(
            R"(
                SELECT ideal, hours_min, hours_max, indoor_placement, notes
                FROM light_info WHERE plant_id = $1::uuid
            )",
            plant_id
        );
        
        if (!light_result.empty()) {
            auto row = light_result[0];
            LightInfo li;
            li.ideal = row["ideal"].is_null() ? "" : row["ideal"].as<std::string>();
            li.hours_min = row["hours_min"].is_null() ? 0 : row["hours_min"].as<int>();
            li.hours_max = row["hours_max"].is_null() ? 0 : row["hours_max"].as<int>();
            li.indoor_placement = row["indoor_placement"].is_null() ? "" : row["indoor_placement"].as<std::string>();
            li.notes = row["notes"].is_null() ? "" : row["notes"].as<std::string>();
            
            care.light = li;
        }
        
        // Get temperature info
        auto temp_result = txn.exec_params(
            R"(
                SELECT ideal_min_c, ideal_max_c, absolute_min_c, absolute_max_c, 
                       frost_hardy, notes
                FROM temperature_info WHERE plant_id = $1::uuid
            )",
            plant_id
        );
        
        if (!temp_result.empty()) {
            auto row = temp_result[0];
            TemperatureInfo ti;
            ti.ideal_min_c = row["ideal_min_c"].is_null() ? 0 : row["ideal_min_c"].as<float>();
            ti.ideal_max_c = row["ideal_max_c"].is_null() ? 0 : row["ideal_max_c"].as<float>();
            ti.absolute_min_c = row["absolute_min_c"].is_null() ? 0 : row["absolute_min_c"].as<float>();
            ti.absolute_max_c = row["absolute_max_c"].is_null() ? 0 : row["absolute_max_c"].as<float>();
            ti.frost_hardy = row["frost_hardy"].is_null() ? false : row["frost_hardy"].as<bool>();
            ti.notes = row["notes"].is_null() ? "" : row["notes"].as<std::string>();
            
            care.temperature = ti;
        }
        
        // Get tips
        auto tips_result = txn.exec_params(
            R"(
                SELECT tip FROM plant_tips 
                WHERE plant_id = $1::uuid 
                ORDER BY sort_order
            )",
            plant_id
        );
        
        for (const auto& row : tips_result) {
            care.tips.push_back(row["tip"].as<std::string>());
        }
        
        // Get diseases (inline to avoid nested transaction)
        auto diseases_result = txn.exec_params(
            R"(
                SELECT 
                    d.id::text,
                    d.common_name,
                    d.scientific_name,
                    d.type,
                    pd.susceptibility,
                    COALESCE(dn.name, d.common_name) AS localized_name
                FROM plant_diseases pd
                JOIN diseases d ON pd.disease_id = d.id
                LEFT JOIN disease_names dn ON d.id = dn.disease_id AND dn.language = $2
                WHERE pd.plant_id = $1::uuid
                ORDER BY pd.susceptibility DESC, d.common_name
            )",
            plant_id, language
        );
        
        for (const auto& row : diseases_result) {
            DiseaseInfo di;
            di.id = row["id"].as<std::string>();
            di.common_name = row["common_name"].as<std::string>();
            di.scientific_name = row["scientific_name"].is_null() ? "" : row["scientific_name"].as<std::string>();
            di.type = row["type"].as<std::string>();
            di.susceptibility = row["susceptibility"].as<std::string>();
            di.localized_name = row["localized_name"].as<std::string>();
            care.diseases.push_back(di);
        }
        
        return care;
        
    } catch (const std::exception& e) {
        std::cerr << "Error in get_plant_care: " << e.what() << std::endl;
        return std::nullopt;
    }
}

std::optional<DiseaseDetail> PlantCareDB::get_disease_treatment(
    const std::string& disease_id,
    const std::string& language) {
    
    ensure_connected();
    
    try {
        pqxx::work txn(*conn_);
        
        // Get basic disease info
        auto disease_result = txn.exec_params(
            R"(
                SELECT 
                    d.id::text,
                    d.common_name,
                    d.scientific_name,
                    d.type,
                    COALESCE(dn.name, d.common_name) AS localized_name
                FROM diseases d
                LEFT JOIN disease_names dn ON d.id = dn.disease_id AND dn.language = $2
                WHERE d.id = $1::uuid
            )",
            disease_id, language
        );
        
        if (disease_result.empty()) {
            return std::nullopt;
        }
        
        auto row = disease_result[0];
        
        DiseaseDetail detail;
        detail.id = row["id"].as<std::string>();
        detail.common_name = row["common_name"].as<std::string>();
        detail.scientific_name = row["scientific_name"].is_null() ? "" : row["scientific_name"].as<std::string>();
        detail.type = row["type"].as<std::string>();
        detail.localized_name = row["localized_name"].as<std::string>();
        
        // Get symptoms
        auto symptoms_result = txn.exec_params(
            R"(
                SELECT symptom FROM disease_symptoms 
                WHERE disease_id = $1::uuid 
                ORDER BY sort_order
            )",
            disease_id
        );
        
        for (const auto& r : symptoms_result) {
            detail.symptoms.push_back(r["symptom"].as<std::string>());
        }
        
        // Get causes
        auto causes_result = txn.exec_params(
            "SELECT cause FROM disease_causes WHERE disease_id = $1::uuid",
            disease_id
        );
        
        for (const auto& r : causes_result) {
            detail.causes.push_back(r["cause"].as<std::string>());
        }
        
        // Get treatments
        auto treatments_result = txn.exec_params(
            R"(
                SELECT treatment_type, description, application_frequency
                FROM treatments 
                WHERE disease_id = $1::uuid 
                ORDER BY treatment_type, sort_order
            )",
            disease_id
        );
        
        for (const auto& r : treatments_result) {
            Treatment t;
            t.treatment_type = r["treatment_type"].as<std::string>();
            t.description = r["description"].as<std::string>();
            t.application_frequency = r["application_frequency"].is_null() ? "" : r["application_frequency"].as<std::string>();
            detail.treatments.push_back(t);
        }
        
        // Get prevention
        auto prevention_result = txn.exec_params(
            R"(
                SELECT method FROM prevention_methods 
                WHERE disease_id = $1::uuid 
                ORDER BY sort_order
            )",
            disease_id
        );
        
        for (const auto& r : prevention_result) {
            detail.prevention.push_back(r["method"].as<std::string>());
        }
        
        return detail;
        
    } catch (const std::exception& e) {
        std::cerr << "Error in get_disease_treatment: " << e.what() << std::endl;
        return std::nullopt;
    }
}

// ─────────────────────────────────────────────────────────────
// SEARCH
// ─────────────────────────────────────────────────────────────

std::vector<PlantSearchResult> PlantCareDB::search_plants(
    const std::string& query,
    const std::string& language,
    int limit) {
    
    ensure_connected();
    std::vector<PlantSearchResult> results;
    
    try {
        pqxx::work txn(*conn_);
        
        auto result = txn.exec_params(
            R"(
                SELECT 
                    pn.plant_id::text,
                    pn.name,
                    p.scientific_name,
                    p.category,
                    p.difficulty,
                    similarity(pn.name, $1) AS match_score
                FROM plant_names pn
                JOIN plants p ON pn.plant_id = p.id
                WHERE pn.language = $2
                AND (
                    pn.name ILIKE '%' || $1 || '%'
                    OR similarity(pn.name, $1) > 0.3
                )
                ORDER BY match_score DESC
                LIMIT $3
            )",
            query, language, limit
        );
        
        for (const auto& row : result) {
            PlantSearchResult psr;
            psr.plant_id = row["plant_id"].as<std::string>();
            psr.name = row["name"].as<std::string>();
            psr.scientific_name = row["scientific_name"].as<std::string>();
            psr.category = row["category"].as<std::string>();
            psr.difficulty = row["difficulty"].as<std::string>();
            psr.match_score = row["match_score"].as<float>();
            results.push_back(psr);
        }
        
    } catch (const std::exception& e) {
        std::cerr << "Error in search_plants: " << e.what() << std::endl;
    }
    
    return results;
}

// ─────────────────────────────────────────────────────────────
// LISTS
// ─────────────────────────────────────────────────────────────

std::vector<DiseaseInfo> PlantCareDB::list_diseases_for_plant(
    const std::string& plant_id,
    const std::string& language) {
    
    ensure_connected();
    std::vector<DiseaseInfo> results;
    
    try {
        pqxx::work txn(*conn_);
        
        auto result = txn.exec_params(
            R"(
                SELECT 
                    d.id::text,
                    d.common_name,
                    d.scientific_name,
                    d.type,
                    pd.susceptibility,
                    COALESCE(dn.name, d.common_name) AS localized_name
                FROM plant_diseases pd
                JOIN diseases d ON pd.disease_id = d.id
                LEFT JOIN disease_names dn ON d.id = dn.disease_id AND dn.language = $2
                WHERE pd.plant_id = $1::uuid
                ORDER BY pd.susceptibility DESC, d.common_name
            )",
            plant_id, language
        );
        
        for (const auto& row : result) {
            DiseaseInfo di;
            di.id = row["id"].as<std::string>();
            di.common_name = row["common_name"].as<std::string>();
            di.scientific_name = row["scientific_name"].is_null() ? "" : row["scientific_name"].as<std::string>();
            di.type = row["type"].as<std::string>();
            di.susceptibility = row["susceptibility"].as<std::string>();
            di.localized_name = row["localized_name"].as<std::string>();
            results.push_back(di);
        }
        
    } catch (const std::exception& e) {
        std::cerr << "Error in list_diseases_for_plant: " << e.what() << std::endl;
    }
    
    return results;
}

std::optional<QuickCare> PlantCareDB::get_quick_care(const std::string& plant_id) {
    ensure_connected();
    
    try {
        pqxx::work txn(*conn_);
        
        auto result = txn.exec_params(
            R"(
                SELECT 
                    pn.name,
                    p.difficulty,
                    w.frequency AS water_frequency,
                    l.ideal AS light_needs,
                    l.hours_min || '-' || l.hours_max || ' hours' AS light_hours,
                    t.ideal_min_c || '-' || t.ideal_max_c || '°C' AS temp_range,
                    t.frost_hardy
                FROM plants p
                LEFT JOIN plant_names pn ON p.id = pn.plant_id AND pn.is_primary = TRUE
                LEFT JOIN watering_info w ON p.id = w.plant_id
                LEFT JOIN light_info l ON p.id = l.plant_id
                LEFT JOIN temperature_info t ON p.id = t.plant_id
                WHERE p.id = $1::uuid
            )",
            plant_id
        );
        
        if (result.empty()) {
            return std::nullopt;
        }
        
        auto row = result[0];
        
        QuickCare qc;
        qc.name = row["name"].is_null() ? "" : row["name"].as<std::string>();
        qc.difficulty = row["difficulty"].is_null() ? "" : row["difficulty"].as<std::string>();
        qc.water_frequency = row["water_frequency"].is_null() ? "" : row["water_frequency"].as<std::string>();
        qc.light_needs = row["light_needs"].is_null() ? "" : row["light_needs"].as<std::string>();
        qc.light_hours = row["light_hours"].is_null() ? "" : row["light_hours"].as<std::string>();
        qc.temp_range = row["temp_range"].is_null() ? "" : row["temp_range"].as<std::string>();
        qc.frost_hardy = row["frost_hardy"].is_null() ? false : row["frost_hardy"].as<bool>();
        
        return qc;
        
    } catch (const std::exception& e) {
        std::cerr << "Error in get_quick_care: " << e.what() << std::endl;
        return std::nullopt;
    }
}

// ─────────────────────────────────────────────────────────────
// JSON HELPERS
// ─────────────────────────────────────────────────────────────

json PlantCareDB::get_classification_result_json(const std::string& model_label) {
    auto result = get_classification_result(model_label);
    
    if (!result) {
        return json::object();
    }
    
    return json{
        {"model_label", result->model_label},
        {"plant_id", result->plant_id},
        {"plant_name", result->plant_name},
        {"disease_id", result->disease_id},
        {"disease_name", result->disease_name},
        {"is_healthy", result->is_healthy},
        {"disease_type", result->disease_type}
    };
}

json PlantCareDB::get_plant_care_json(const std::string& plant_id, const std::string& language) {
    auto care = get_plant_care(plant_id, language);
    
    if (!care) {
        return json::object();
    }
    
    json j = {
        {"id", care->id},
        {"scientific_name", care->scientific_name},
        {"common_name", care->common_name},
        {"category", care->category},
        {"difficulty", care->difficulty},
        {"tips", care->tips}
    };
    
    if (care->watering) {
        j["watering"] = {
            {"frequency", care->watering->frequency},
            {"amount", care->watering->amount},
            {"method", care->watering->method},
            {"signs_underwatered", care->watering->signs_underwatered},
            {"signs_overwatered", care->watering->signs_overwatered}
        };
    }
    
    if (care->light) {
        j["light"] = {
            {"ideal", care->light->ideal},
            {"hours_min", care->light->hours_min},
            {"hours_max", care->light->hours_max},
            {"indoor_placement", care->light->indoor_placement}
        };
    }
    
    if (care->temperature) {
        j["temperature"] = {
            {"ideal_min_c", care->temperature->ideal_min_c},
            {"ideal_max_c", care->temperature->ideal_max_c},
            {"absolute_min_c", care->temperature->absolute_min_c},
            {"absolute_max_c", care->temperature->absolute_max_c},
            {"frost_hardy", care->temperature->frost_hardy}
        };
    }
    
    json diseases_arr = json::array();
    for (const auto& d : care->diseases) {
        diseases_arr.push_back({
            {"id", d.id},
            {"common_name", d.common_name},
            {"type", d.type},
            {"susceptibility", d.susceptibility}
        });
    }
    j["diseases"] = diseases_arr;
    
    return j;
}

json PlantCareDB::get_disease_treatment_json(const std::string& disease_id, const std::string& language) {
    auto detail = get_disease_treatment(disease_id, language);
    
    if (!detail) {
        return json::object();
    }
    
    json treatments_obj = json::object();
    for (const auto& t : detail->treatments) {
        if (!treatments_obj.contains(t.treatment_type)) {
            treatments_obj[t.treatment_type] = json::array();
        }
        treatments_obj[t.treatment_type].push_back({
            {"description", t.description},
            {"frequency", t.application_frequency}
        });
    }
    
    return json{
        {"id", detail->id},
        {"common_name", detail->common_name},
        {"scientific_name", detail->scientific_name},
        {"type", detail->type},
        {"localized_name", detail->localized_name},
        {"symptoms", detail->symptoms},
        {"causes", detail->causes},
        {"treatments", treatments_obj},
        {"prevention", detail->prevention}
    };
}

} // namespace plantcare