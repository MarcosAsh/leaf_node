-- Plant Care App Database Schema
-- PostgreSQL 15+

-- Enable extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";  -- For fuzzy text search

------------------------------------------------------------
-- CORE TABLES
------------------------------------------------------------

-- Plant species
CREATE TABLE plants (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    scientific_name VARCHAR(255) UNIQUE NOT NULL,
    category VARCHAR(50) NOT NULL,  -- vegetable, fruit, houseplant, tree, etc.
    difficulty VARCHAR(20) NOT NULL CHECK (difficulty IN ('beginner', 'intermediate', 'advanced')),
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

-- Plant common names (supports multiple languages)
CREATE TABLE plant_names (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    plant_id UUID REFERENCES plants(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    language VARCHAR(10) NOT NULL DEFAULT 'en',  -- ISO 639-1 codes
    is_primary BOOLEAN DEFAULT FALSE,
    UNIQUE(plant_id, name, language)
);

-- Watering requirements
CREATE TABLE watering_info (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    plant_id UUID UNIQUE REFERENCES plants(id) ON DELETE CASCADE,
    frequency VARCHAR(100),           -- "every 2-3 days"
    amount VARCHAR(100),              -- "deep watering"
    method TEXT,                      -- "Water at base, avoid leaves"
    signs_underwatered TEXT[],
    signs_overwatered TEXT[]
);

-- Light requirements  
CREATE TABLE light_info (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    plant_id UUID UNIQUE REFERENCES plants(id) ON DELETE CASCADE,
    ideal VARCHAR(50),                -- "full sun", "partial shade", etc.
    hours_min INT,
    hours_max INT,
    indoor_placement VARCHAR(255),
    notes TEXT
);

-- Temperature requirements
CREATE TABLE temperature_info (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    plant_id UUID UNIQUE REFERENCES plants(id) ON DELETE CASCADE,
    ideal_min_c DECIMAL(4,1),
    ideal_max_c DECIMAL(4,1),
    absolute_min_c DECIMAL(4,1),
    absolute_max_c DECIMAL(4,1),
    frost_hardy BOOLEAN DEFAULT FALSE,
    chill_hours INT,                  -- For fruit trees
    notes TEXT
);

-- Soil requirements
CREATE TABLE soil_info (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    plant_id UUID UNIQUE REFERENCES plants(id) ON DELETE CASCADE,
    soil_type VARCHAR(255),
    ph_min DECIMAL(3,1),
    ph_max DECIMAL(3,1),
    amendments TEXT[],
    notes TEXT
);

-- Fertilizer requirements
CREATE TABLE fertilizer_info (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    plant_id UUID UNIQUE REFERENCES plants(id) ON DELETE CASCADE,
    frequency VARCHAR(100),
    type VARCHAR(255),
    npk_ratio VARCHAR(20),            -- "10-10-10"
    notes TEXT
);

-- Seasonal care tips
CREATE TABLE seasonal_care (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    plant_id UUID REFERENCES plants(id) ON DELETE CASCADE,
    season VARCHAR(20) NOT NULL CHECK (season IN ('spring', 'summer', 'fall', 'winter')),
    care_instructions TEXT NOT NULL,
    UNIQUE(plant_id, season)
);

-- General tips
CREATE TABLE plant_tips (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    plant_id UUID REFERENCES plants(id) ON DELETE CASCADE,
    tip TEXT NOT NULL,
    sort_order INT DEFAULT 0,
    contributed_by UUID,              -- Future: user contributions
    verified BOOLEAN DEFAULT FALSE
);

------------------------------------------------------------
-- COMPANION PLANTING
------------------------------------------------------------

CREATE TABLE companion_relationships (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    plant_id UUID REFERENCES plants(id) ON DELETE CASCADE,
    companion_plant_id UUID REFERENCES plants(id) ON DELETE CASCADE,
    relationship VARCHAR(20) NOT NULL CHECK (relationship IN ('beneficial', 'harmful')),
    reason TEXT,
    UNIQUE(plant_id, companion_plant_id)
);

------------------------------------------------------------
-- DISEASES & PROBLEMS
------------------------------------------------------------

CREATE TABLE diseases (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    common_name VARCHAR(255) NOT NULL,
    scientific_name VARCHAR(255),
    type VARCHAR(50) NOT NULL,        -- fungal, bacterial, viral, pest, nutrient, environmental
    created_at TIMESTAMP DEFAULT NOW()
);

-- Disease names in multiple languages
CREATE TABLE disease_names (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    disease_id UUID REFERENCES diseases(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    language VARCHAR(10) NOT NULL DEFAULT 'en',
    is_primary BOOLEAN DEFAULT FALSE,
    UNIQUE(disease_id, name, language)
);

-- Which plants can get which diseases
CREATE TABLE plant_diseases (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    plant_id UUID REFERENCES plants(id) ON DELETE CASCADE,
    disease_id UUID REFERENCES diseases(id) ON DELETE CASCADE,
    susceptibility VARCHAR(20) DEFAULT 'moderate' CHECK (susceptibility IN ('low', 'moderate', 'high')),
    UNIQUE(plant_id, disease_id)
);

-- Visual symptoms for identification
CREATE TABLE disease_symptoms (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    disease_id UUID REFERENCES diseases(id) ON DELETE CASCADE,
    symptom TEXT NOT NULL,
    sort_order INT DEFAULT 0
);

-- What causes the disease
CREATE TABLE disease_causes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    disease_id UUID REFERENCES diseases(id) ON DELETE CASCADE,
    cause TEXT NOT NULL
);

-- Treatments
CREATE TABLE treatments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    disease_id UUID REFERENCES diseases(id) ON DELETE CASCADE,
    treatment_type VARCHAR(20) NOT NULL CHECK (treatment_type IN ('immediate', 'organic', 'conventional')),
    description TEXT NOT NULL,
    application_frequency VARCHAR(100),
    sort_order INT DEFAULT 0
);

-- Prevention methods
CREATE TABLE prevention_methods (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    disease_id UUID REFERENCES diseases(id) ON DELETE CASCADE,
    method TEXT NOT NULL,
    sort_order INT DEFAULT 0
);

------------------------------------------------------------
-- HARDINESS ZONES (for location-aware care)
------------------------------------------------------------

CREATE TABLE hardiness_zones (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    zone VARCHAR(10) NOT NULL UNIQUE,  -- "5a", "9b", etc.
    min_temp_c DECIMAL(4,1),
    max_temp_c DECIMAL(4,1),
    description VARCHAR(255)
);

-- Which plants grow well in which zones
CREATE TABLE plant_hardiness (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    plant_id UUID REFERENCES plants(id) ON DELETE CASCADE,
    zone_id UUID REFERENCES hardiness_zones(id) ON DELETE CASCADE,
    suitability VARCHAR(20) DEFAULT 'suitable' CHECK (suitability IN ('ideal', 'suitable', 'marginal')),
    UNIQUE(plant_id, zone_id)
);

------------------------------------------------------------
-- MODEL MAPPINGS (connects ML model labels to database)
------------------------------------------------------------

-- Maps PlantVillage class names to our database
CREATE TABLE model_disease_mapping (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    model_label VARCHAR(255) NOT NULL UNIQUE,  -- "Tomato___Early_blight"
    plant_id UUID REFERENCES plants(id),
    disease_id UUID REFERENCES diseases(id),   -- NULL if healthy
    is_healthy BOOLEAN DEFAULT FALSE
);

-- Maps species model output to our database
CREATE TABLE model_species_mapping (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    model_label VARCHAR(255) NOT NULL UNIQUE,  -- Whatever the species model outputs
    plant_id UUID REFERENCES plants(id) ON DELETE CASCADE
);

------------------------------------------------------------
-- INDEXES FOR PERFORMANCE
------------------------------------------------------------

CREATE INDEX idx_plant_names_search ON plant_names USING gin(name gin_trgm_ops);
CREATE INDEX idx_plant_names_plant ON plant_names(plant_id);
CREATE INDEX idx_plant_names_lang ON plant_names(language);

CREATE INDEX idx_disease_names_search ON disease_names USING gin(name gin_trgm_ops);
CREATE INDEX idx_disease_names_disease ON disease_names(disease_id);

CREATE INDEX idx_plant_diseases_plant ON plant_diseases(plant_id);
CREATE INDEX idx_plant_diseases_disease ON plant_diseases(disease_id);

CREATE INDEX idx_model_disease_label ON model_disease_mapping(model_label);
CREATE INDEX idx_model_species_label ON model_species_mapping(model_label);

------------------------------------------------------------
-- HELPER VIEWS
------------------------------------------------------------

-- Easy plant lookup with primary English name
CREATE VIEW plants_view AS
SELECT 
    p.id,
    p.scientific_name,
    pn.name AS common_name,
    p.category,
    p.difficulty,
    w.frequency AS water_frequency,
    l.ideal AS light_needs,
    t.ideal_min_c,
    t.ideal_max_c,
    t.frost_hardy
FROM plants p
LEFT JOIN plant_names pn ON p.id = pn.plant_id AND pn.is_primary = TRUE AND pn.language = 'en'
LEFT JOIN watering_info w ON p.id = w.plant_id
LEFT JOIN light_info l ON p.id = l.plant_id
LEFT JOIN temperature_info t ON p.id = t.plant_id;

-- Disease lookup with symptoms
CREATE VIEW diseases_view AS
SELECT 
    d.id,
    d.common_name,
    d.scientific_name,
    d.type,
    array_agg(DISTINCT ds.symptom) AS symptoms
FROM diseases d
LEFT JOIN disease_symptoms ds ON d.id = ds.disease_id
GROUP BY d.id;

-- Full model result lookup (what the app queries after classification)
CREATE VIEW classification_result AS
SELECT 
    m.model_label,
    p.id AS plant_id,
    pn.name AS plant_name,
    d.id AS disease_id,
    d.common_name AS disease_name,
    m.is_healthy,
    d.type AS disease_type
FROM model_disease_mapping m
LEFT JOIN plants p ON m.plant_id = p.id
LEFT JOIN plant_names pn ON p.id = pn.plant_id AND pn.is_primary = TRUE AND pn.language = 'en'
LEFT JOIN diseases d ON m.disease_id = d.id;

------------------------------------------------------------
-- FUNCTIONS
------------------------------------------------------------

-- Search plants by name (fuzzy)
CREATE OR REPLACE FUNCTION search_plants(search_term TEXT, lang VARCHAR DEFAULT 'en')
RETURNS TABLE(
    plant_id UUID,
    name VARCHAR,
    scientific_name VARCHAR,
    similarity REAL
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        pn.plant_id,
        pn.name,
        p.scientific_name,
        similarity(pn.name, search_term) AS sim
    FROM plant_names pn
    JOIN plants p ON pn.plant_id = p.id
    WHERE pn.language = lang
    AND (
        pn.name ILIKE '%' || search_term || '%'
        OR similarity(pn.name, search_term) > 0.3
    )
    ORDER BY sim DESC
    LIMIT 20;
END;
$$ LANGUAGE plpgsql;

-- Get full care info for a plant
CREATE OR REPLACE FUNCTION get_plant_care(p_id UUID)
RETURNS JSON AS $$
DECLARE
    result JSON;
BEGIN
    SELECT json_build_object(
        'plant', row_to_json(p),
        'names', (SELECT json_agg(row_to_json(pn)) FROM plant_names pn WHERE pn.plant_id = p_id),
        'watering', row_to_json(w),
        'light', row_to_json(l),
        'temperature', row_to_json(t),
        'soil', row_to_json(s),
        'fertilizer', row_to_json(f),
        'seasonal_care', (SELECT json_agg(row_to_json(sc)) FROM seasonal_care sc WHERE sc.plant_id = p_id),
        'tips', (SELECT json_agg(tip ORDER BY sort_order) FROM plant_tips pt WHERE pt.plant_id = p_id),
        'diseases', (
            SELECT json_agg(json_build_object(
                'disease', row_to_json(d),
                'susceptibility', pd.susceptibility
            ))
            FROM plant_diseases pd
            JOIN diseases d ON pd.disease_id = d.id
            WHERE pd.plant_id = p_id
        )
    ) INTO result
    FROM plants p
    LEFT JOIN watering_info w ON p.id = w.plant_id
    LEFT JOIN light_info l ON p.id = l.plant_id
    LEFT JOIN temperature_info t ON p.id = t.plant_id
    LEFT JOIN soil_info s ON p.id = s.plant_id
    LEFT JOIN fertilizer_info f ON p.id = f.plant_id
    WHERE p.id = p_id;
    
    RETURN result;
END;
$$ LANGUAGE plpgsql;

-- Get treatment for a disease
CREATE OR REPLACE FUNCTION get_disease_treatment(d_id UUID)
RETURNS JSON AS $$
DECLARE
    result JSON;
BEGIN
    SELECT json_build_object(
        'disease', row_to_json(d),
        'symptoms', (SELECT json_agg(symptom ORDER BY sort_order) FROM disease_symptoms WHERE disease_id = d_id),
        'causes', (SELECT json_agg(cause) FROM disease_causes WHERE disease_id = d_id),
        'treatments', (
            SELECT json_object_agg(treatment_type, treatments_arr)
            FROM (
                SELECT treatment_type, json_agg(description ORDER BY sort_order) AS treatments_arr
                FROM treatments
                WHERE disease_id = d_id
                GROUP BY treatment_type
            ) t
        ),
        'prevention', (SELECT json_agg(method ORDER BY sort_order) FROM prevention_methods WHERE disease_id = d_id),
        'affected_plants', (
            SELECT json_agg(json_build_object(
                'plant_id', p.id,
                'name', pn.name,
                'susceptibility', pd.susceptibility
            ))
            FROM plant_diseases pd
            JOIN plants p ON pd.plant_id = p.id
            LEFT JOIN plant_names pn ON p.id = pn.plant_id AND pn.is_primary = TRUE
            WHERE pd.disease_id = d_id
        )
    ) INTO result
    FROM diseases d
    WHERE d.id = d_id;
    
    RETURN result;
END;
$$ LANGUAGE plpgsql;

------------------------------------------------------------
-- TRIGGERS
------------------------------------------------------------

-- Auto-update updated_at
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER plants_updated_at
    BEFORE UPDATE ON plants
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at();