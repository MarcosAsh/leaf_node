/**
 * Plant Care App - C++ Database Client Example
 * 
 * Build:
 *   g++ -std=c++17 main.cpp plantcare_db.cpp -lpqxx -lpq -o plantcare
 * 
 * Run:
 *   export DB_PASSWORD=plantcare_dev_password
 *   ./plantcare
 * 
 * Or with explicit connection:
 *   ./plantcare "Tomato___Early_blight"
 */

#include <iostream>
#include <iomanip>
#include "plantcare_db.hpp"

using namespace plantcare;

void print_separator(const std::string& title = "") {
    std::cout << "\n";
    if (!title.empty()) {
        std::cout << "═══════════════════════════════════════════════════════════\n";
        std::cout << "  " << title << "\n";
        std::cout << "═══════════════════════════════════════════════════════════\n";
    } else {
        std::cout << "───────────────────────────────────────────────────────────\n";
    }
}

void demo_classification(PlantCareDB& db, const std::string& model_label) {
    print_separator("CLASSIFICATION RESULT");
    
    std::cout << "Model output: " << model_label << "\n\n";
    
    auto result = db.get_classification_result(model_label);
    
    if (!result) {
        std::cout << "❌ No match found in database\n";
        return;
    }
    
    std::cout << "Plant:    " << result->plant_name << "\n";
    std::cout << "Healthy:  " << (result->is_healthy ? "✓ Yes" : "✗ No") << "\n";
    
    if (!result->is_healthy) {
        std::cout << "Disease:  " << result->disease_name << "\n";
        std::cout << "Type:     " << result->disease_type << "\n";
        
        // Get treatment
        if (!result->disease_id.empty()) {
            auto treatment = db.get_disease_treatment(result->disease_id);
            
            if (treatment) {
                print_separator("SYMPTOMS");
                for (const auto& symptom : treatment->symptoms) {
                    std::cout << "  • " << symptom << "\n";
                }
                
                print_separator("IMMEDIATE ACTIONS");
                for (const auto& t : treatment->treatments) {
                    if (t.treatment_type == "immediate") {
                        std::cout << "  → " << t.description << "\n";
                    }
                }
                
                print_separator("ORGANIC TREATMENTS");
                for (const auto& t : treatment->treatments) {
                    if (t.treatment_type == "organic") {
                        std::cout << "  • " << t.description;
                        if (!t.application_frequency.empty()) {
                            std::cout << " (" << t.application_frequency << ")";
                        }
                        std::cout << "\n";
                    }
                }
                
                print_separator("PREVENTION");
                for (const auto& p : treatment->prevention) {
                    std::cout << "  • " << p << "\n";
                }
            }
        }
    }
    
    // Get care info
    if (!result->plant_id.empty()) {
        auto care = db.get_plant_care(result->plant_id);
        
        if (care) {
            print_separator("CARE TIPS FOR " + care->common_name);
            
            if (care->watering) {
                std::cout << "💧 Water:  " << care->watering->frequency << "\n";
                std::cout << "          " << care->watering->method << "\n";
            }
            
            if (care->light) {
                std::cout << "☀️  Light:  " << care->light->ideal;
                std::cout << " (" << care->light->hours_min << "-" << care->light->hours_max << " hours)\n";
            }
            
            if (care->temperature) {
                std::cout << "🌡️  Temp:   " << care->temperature->ideal_min_c << "-" 
                          << care->temperature->ideal_max_c << "°C\n";
                std::cout << "          Frost hardy: " 
                          << (care->temperature->frost_hardy ? "Yes" : "No") << "\n";
            }
            
            if (!care->tips.empty()) {
                std::cout << "\n📝 Tips:\n";
                for (const auto& tip : care->tips) {
                    std::cout << "  • " << tip << "\n";
                }
            }
        }
    }
}

void demo_search(PlantCareDB& db, const std::string& query) {
    print_separator("SEARCH: " + query);
    
    auto results = db.search_plants(query);
    
    if (results.empty()) {
        std::cout << "No plants found matching '" << query << "'\n";
        return;
    }
    
    std::cout << std::left;
    std::cout << std::setw(20) << "Name" 
              << std::setw(25) << "Scientific Name"
              << std::setw(12) << "Category"
              << std::setw(12) << "Difficulty"
              << "Score\n";
    std::cout << std::string(75, '-') << "\n";
    
    for (const auto& r : results) {
        std::cout << std::setw(20) << r.name
                  << std::setw(25) << r.scientific_name
                  << std::setw(12) << r.category
                  << std::setw(12) << r.difficulty
                  << std::fixed << std::setprecision(2) << r.match_score << "\n";
    }
}

void demo_json_output(PlantCareDB& db, const std::string& model_label) {
    print_separator("JSON OUTPUT");
    
    auto json = db.get_classification_result_json(model_label);
    std::cout << json.dump(2) << "\n";
}

void demo_spanish(PlantCareDB& db) {
    print_separator("SPANISH LANGUAGE DEMO");
    
    auto result = db.get_classification_result("Tomato___Early_blight");
    
    if (result && !result->disease_id.empty()) {
        auto treatment = db.get_disease_treatment(result->disease_id, "es");
        
        if (treatment) {
            std::cout << "Disease (ES): " << treatment->localized_name << "\n";
        }
    }
    
    // Search in Spanish
    std::cout << "\nSearching for 'Tomate' in Spanish:\n";
    auto results = db.search_plants("Tomate", "es");
    
    for (const auto& r : results) {
        std::cout << "  • " << r.name << " (" << r.scientific_name << ")\n";
    }
}

int main(int argc, char* argv[]) {
    std::cout << "\n🌱 Plant Care Database Client\n";
    
    // Configure database (reads from environment or uses defaults)
    DatabaseConfig config;
    config.host = "localhost";
    config.port = 5432;
    config.database = "plantcare";
    config.user = "plantcare";
    config.password = "plantcare_dev_password";  // Or use: DatabaseConfig::from_env()
    
    try {
        PlantCareDB db(config);
        
        // Test connection
        if (!db.test_connection()) {
            std::cerr << "Failed to connect to database!\n";
            std::cerr << "Make sure PostgreSQL is running:\n";
            std::cerr << "  docker-compose up -d\n";
            return 1;
        }
        
        std::cout << "✓ Connected to database\n";
        
        // Get model label from command line or use default
        std::string model_label = "Tomato___Early_blight";
        if (argc > 1) {
            model_label = argv[1];
        }
        
        // Run demos
        demo_classification(db, model_label);
        demo_search(db, "tom");
        demo_json_output(db, model_label);
        demo_spanish(db);
        
        print_separator();
        std::cout << "✓ Demo complete!\n\n";
        
    } catch (const std::exception& e) {
        std::cerr << "Error: " << e.what() << "\n";
        return 1;
    }
    
    return 0;
}