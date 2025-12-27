-- Seed data for Plant Care App
-- Run after schema.sql

------------------------------------------------------------
-- PLANTS
------------------------------------------------------------

INSERT INTO plants (id, scientific_name, category, difficulty) VALUES
    ('a0000001-0000-0000-0000-000000000001', 'Solanum lycopersicum', 'vegetable', 'beginner'),
    ('a0000001-0000-0000-0000-000000000002', 'Malus domestica', 'fruit_tree', 'intermediate'),
    ('a0000001-0000-0000-0000-000000000003', 'Solanum tuberosum', 'vegetable', 'beginner'),
    ('a0000001-0000-0000-0000-000000000004', 'Vitis vinifera', 'fruit_vine', 'intermediate'),
    ('a0000001-0000-0000-0000-000000000005', 'Zea mays', 'vegetable', 'beginner'),
    ('a0000001-0000-0000-0000-000000000006', 'Capsicum annuum', 'vegetable', 'beginner'),
    ('a0000001-0000-0000-0000-000000000007', 'Fragaria × ananassa', 'fruit', 'beginner'),
    ('a0000001-0000-0000-0000-000000000008', 'Citrus × sinensis', 'fruit_tree', 'intermediate'),
    ('a0000001-0000-0000-0000-000000000009', 'Prunus persica', 'fruit_tree', 'intermediate'),
    ('a0000001-0000-0000-0000-000000000010', 'Cucumis sativus', 'vegetable', 'beginner');

-- Plant names (English)
INSERT INTO plant_names (plant_id, name, language, is_primary) VALUES
    ('a0000001-0000-0000-0000-000000000001', 'Tomato', 'en', TRUE),
    ('a0000001-0000-0000-0000-000000000002', 'Apple', 'en', TRUE),
    ('a0000001-0000-0000-0000-000000000003', 'Potato', 'en', TRUE),
    ('a0000001-0000-0000-0000-000000000004', 'Grape', 'en', TRUE),
    ('a0000001-0000-0000-0000-000000000005', 'Corn', 'en', TRUE),
    ('a0000001-0000-0000-0000-000000000005', 'Maize', 'en', FALSE),
    ('a0000001-0000-0000-0000-000000000006', 'Bell Pepper', 'en', TRUE),
    ('a0000001-0000-0000-0000-000000000006', 'Sweet Pepper', 'en', FALSE),
    ('a0000001-0000-0000-0000-000000000007', 'Strawberry', 'en', TRUE),
    ('a0000001-0000-0000-0000-000000000008', 'Orange', 'en', TRUE),
    ('a0000001-0000-0000-0000-000000000009', 'Peach', 'en', TRUE),
    ('a0000001-0000-0000-0000-000000000010', 'Cucumber', 'en', TRUE);

-- Plant names (Spanish)
INSERT INTO plant_names (plant_id, name, language, is_primary) VALUES
    ('a0000001-0000-0000-0000-000000000001', 'Tomate', 'es', TRUE),
    ('a0000001-0000-0000-0000-000000000002', 'Manzana', 'es', TRUE),
    ('a0000001-0000-0000-0000-000000000003', 'Patata', 'es', TRUE),
    ('a0000001-0000-0000-0000-000000000003', 'Papa', 'es', FALSE),
    ('a0000001-0000-0000-0000-000000000004', 'Uva', 'es', TRUE),
    ('a0000001-0000-0000-0000-000000000005', 'Maíz', 'es', TRUE),
    ('a0000001-0000-0000-0000-000000000006', 'Pimiento', 'es', TRUE),
    ('a0000001-0000-0000-0000-000000000007', 'Fresa', 'es', TRUE),
    ('a0000001-0000-0000-0000-000000000008', 'Naranja', 'es', TRUE),
    ('a0000001-0000-0000-0000-000000000009', 'Melocotón', 'es', TRUE),
    ('a0000001-0000-0000-0000-000000000010', 'Pepino', 'es', TRUE);

------------------------------------------------------------
-- CARE INFO - TOMATO (as example, repeat pattern for others)
------------------------------------------------------------

-- Watering
INSERT INTO watering_info (plant_id, frequency, amount, method, signs_underwatered, signs_overwatered) VALUES
    ('a0000001-0000-0000-0000-000000000001', 
     'every 2-3 days', 
     'deep watering', 
     'Water at base, avoid wetting leaves',
     ARRAY['Wilting leaves', 'Dry soil', 'Yellow lower leaves'],
     ARRAY['Yellow leaves', 'Mushy stems', 'Root rot smell']);

-- Light
INSERT INTO light_info (plant_id, ideal, hours_min, hours_max, indoor_placement, notes) VALUES
    ('a0000001-0000-0000-0000-000000000001',
     'full sun',
     6, 8,
     'South-facing window',
     'Less sun = less fruit production');

-- Temperature
INSERT INTO temperature_info (plant_id, ideal_min_c, ideal_max_c, absolute_min_c, absolute_max_c, frost_hardy, notes) VALUES
    ('a0000001-0000-0000-0000-000000000001',
     18, 29, 10, 35,
     FALSE,
     'Blossom drop above 32°C');

-- Soil
INSERT INTO soil_info (plant_id, soil_type, ph_min, ph_max, amendments, notes) VALUES
    ('a0000001-0000-0000-0000-000000000001',
     'Well-draining, rich in organic matter',
     6.0, 6.8,
     ARRAY['Compost', 'Aged manure'],
     NULL);

-- Fertilizer
INSERT INTO fertilizer_info (plant_id, frequency, type, npk_ratio, notes) VALUES
    ('a0000001-0000-0000-0000-000000000001',
     'every 2 weeks',
     'Balanced, then low-nitrogen when fruiting',
     '10-10-10',
     'Too much nitrogen = lots of leaves, few fruits');

-- Seasonal care
INSERT INTO seasonal_care (plant_id, season, care_instructions) VALUES
    ('a0000001-0000-0000-0000-000000000001', 'spring', 'Start seeds indoors 6-8 weeks before last frost'),
    ('a0000001-0000-0000-0000-000000000001', 'summer', 'Stake plants, prune suckers, water consistently'),
    ('a0000001-0000-0000-0000-000000000001', 'fall', 'Harvest remaining fruits before frost'),
    ('a0000001-0000-0000-0000-000000000001', 'winter', 'Annual plant - compost spent plants');

-- Tips
INSERT INTO plant_tips (plant_id, tip, sort_order) VALUES
    ('a0000001-0000-0000-0000-000000000001', 'Remove suckers for larger fruits', 1),
    ('a0000001-0000-0000-0000-000000000001', 'Mulch to retain moisture', 2),
    ('a0000001-0000-0000-0000-000000000001', 'Consistent watering prevents blossom end rot', 3),
    ('a0000001-0000-0000-0000-000000000001', 'Rotate crops yearly to prevent disease', 4);

------------------------------------------------------------
-- DISEASES
------------------------------------------------------------

INSERT INTO diseases (id, common_name, scientific_name, type) VALUES
    ('d0000001-0000-0000-0000-000000000001', 'Early Blight', 'Alternaria solani', 'fungal'),
    ('d0000001-0000-0000-0000-000000000002', 'Late Blight', 'Phytophthora infestans', 'oomycete'),
    ('d0000001-0000-0000-0000-000000000003', 'Powdery Mildew', 'Various species', 'fungal'),
    ('d0000001-0000-0000-0000-000000000004', 'Apple Scab', 'Venturia inaequalis', 'fungal'),
    ('d0000001-0000-0000-0000-000000000005', 'Cedar Apple Rust', 'Gymnosporangium juniperi-virginianae', 'fungal'),
    ('d0000001-0000-0000-0000-000000000006', 'Black Rot', 'Guignardia bidwellii', 'fungal'),
    ('d0000001-0000-0000-0000-000000000007', 'Bacterial Spot', 'Xanthomonas species', 'bacterial'),
    ('d0000001-0000-0000-0000-000000000008', 'Septoria Leaf Spot', 'Septoria lycopersici', 'fungal'),
    ('d0000001-0000-0000-0000-000000000009', 'Leaf Mold', 'Passalora fulva', 'fungal'),
    ('d0000001-0000-0000-0000-000000000010', 'Spider Mites', 'Tetranychidae family', 'pest');

-- Disease names (Spanish)
INSERT INTO disease_names (disease_id, name, language, is_primary) VALUES
    ('d0000001-0000-0000-0000-000000000001', 'Tizón Temprano', 'es', TRUE),
    ('d0000001-0000-0000-0000-000000000002', 'Tizón Tardío', 'es', TRUE),
    ('d0000001-0000-0000-0000-000000000003', 'Oídio', 'es', TRUE),
    ('d0000001-0000-0000-0000-000000000004', 'Roña del Manzano', 'es', TRUE),
    ('d0000001-0000-0000-0000-000000000010', 'Araña Roja', 'es', TRUE);

-- Plant-Disease relationships
INSERT INTO plant_diseases (plant_id, disease_id, susceptibility) VALUES
    -- Tomato diseases
    ('a0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000001', 'high'),    -- Early blight
    ('a0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000002', 'high'),    -- Late blight
    ('a0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000008', 'moderate'), -- Septoria
    ('a0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000009', 'moderate'), -- Leaf mold
    ('a0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000010', 'moderate'), -- Spider mites
    -- Potato diseases
    ('a0000001-0000-0000-0000-000000000003', 'd0000001-0000-0000-0000-000000000001', 'high'),
    ('a0000001-0000-0000-0000-000000000003', 'd0000001-0000-0000-0000-000000000002', 'high'),
    -- Apple diseases
    ('a0000001-0000-0000-0000-000000000002', 'd0000001-0000-0000-0000-000000000004', 'high'),
    ('a0000001-0000-0000-0000-000000000002', 'd0000001-0000-0000-0000-000000000005', 'moderate'),
    -- Grape diseases
    ('a0000001-0000-0000-0000-000000000004', 'd0000001-0000-0000-0000-000000000003', 'high'),
    ('a0000001-0000-0000-0000-000000000004', 'd0000001-0000-0000-0000-000000000006', 'high'),
    -- Pepper diseases
    ('a0000001-0000-0000-0000-000000000006', 'd0000001-0000-0000-0000-000000000007', 'moderate');

------------------------------------------------------------
-- EARLY BLIGHT - DETAILED INFO
------------------------------------------------------------

-- Symptoms
INSERT INTO disease_symptoms (disease_id, symptom, sort_order) VALUES
    ('d0000001-0000-0000-0000-000000000001', 'Dark brown spots with concentric rings (target pattern)', 1),
    ('d0000001-0000-0000-0000-000000000001', 'Starts on lower, older leaves', 2),
    ('d0000001-0000-0000-0000-000000000001', 'Yellow halo around spots', 3),
    ('d0000001-0000-0000-0000-000000000001', 'Leaves eventually turn brown and drop', 4);

-- Causes
INSERT INTO disease_causes (disease_id, cause) VALUES
    ('d0000001-0000-0000-0000-000000000001', 'Warm, humid conditions (24-29°C)'),
    ('d0000001-0000-0000-0000-000000000001', 'Overhead watering'),
    ('d0000001-0000-0000-0000-000000000001', 'Poor air circulation'),
    ('d0000001-0000-0000-0000-000000000001', 'Infected plant debris in soil');

-- Treatments
INSERT INTO treatments (disease_id, treatment_type, description, application_frequency, sort_order) VALUES
    ('d0000001-0000-0000-0000-000000000001', 'immediate', 'Remove affected leaves immediately', NULL, 1),
    ('d0000001-0000-0000-0000-000000000001', 'immediate', 'Do not compost - bag and trash', NULL, 2),
    ('d0000001-0000-0000-0000-000000000001', 'immediate', 'Improve air circulation', NULL, 3),
    ('d0000001-0000-0000-0000-000000000001', 'organic', 'Copper fungicide spray', 'every 7-10 days', 1),
    ('d0000001-0000-0000-0000-000000000001', 'organic', 'Neem oil', 'every 7-14 days', 2),
    ('d0000001-0000-0000-0000-000000000001', 'organic', 'Baking soda spray (1 tbsp per gallon water)', 'every 7 days', 3),
    ('d0000001-0000-0000-0000-000000000001', 'conventional', 'Chlorothalonil', 'every 7-10 days', 1),
    ('d0000001-0000-0000-0000-000000000001', 'conventional', 'Mancozeb', 'every 7-10 days', 2);

-- Prevention
INSERT INTO prevention_methods (disease_id, method, sort_order) VALUES
    ('d0000001-0000-0000-0000-000000000001', 'Rotate crops - no tomatoes/potatoes in same spot for 3 years', 1),
    ('d0000001-0000-0000-0000-000000000001', 'Mulch to prevent soil splash onto leaves', 2),
    ('d0000001-0000-0000-0000-000000000001', 'Water at base, not overhead', 3),
    ('d0000001-0000-0000-0000-000000000001', 'Remove lower leaves that touch soil', 4),
    ('d0000001-0000-0000-0000-000000000001', 'Stake plants for better airflow', 5),
    ('d0000001-0000-0000-0000-000000000001', 'Choose resistant varieties', 6);

------------------------------------------------------------
-- MODEL MAPPINGS (PlantVillage labels → our database)
------------------------------------------------------------

INSERT INTO model_disease_mapping (model_label, plant_id, disease_id, is_healthy) VALUES
    -- Tomato
    ('Tomato___Early_blight', 'a0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000001', FALSE),
    ('Tomato___Late_blight', 'a0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000002', FALSE),
    ('Tomato___Septoria_leaf_spot', 'a0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000008', FALSE),
    ('Tomato___Leaf_Mold', 'a0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000009', FALSE),
    ('Tomato___Spider_mites Two-spotted_spider_mite', 'a0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000010', FALSE),
    ('Tomato___Bacterial_spot', 'a0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000007', FALSE),
    ('Tomato___healthy', 'a0000001-0000-0000-0000-000000000001', NULL, TRUE),
    
    -- Apple  
    ('Apple___Apple_scab', 'a0000001-0000-0000-0000-000000000002', 'd0000001-0000-0000-0000-000000000004', FALSE),
    ('Apple___Cedar_apple_rust', 'a0000001-0000-0000-0000-000000000002', 'd0000001-0000-0000-0000-000000000005', FALSE),
    ('Apple___Black_rot', 'a0000001-0000-0000-0000-000000000002', 'd0000001-0000-0000-0000-000000000006', FALSE),
    ('Apple___healthy', 'a0000001-0000-0000-0000-000000000002', NULL, TRUE),
    
    -- Potato
    ('Potato___Early_blight', 'a0000001-0000-0000-0000-000000000003', 'd0000001-0000-0000-0000-000000000001', FALSE),
    ('Potato___Late_blight', 'a0000001-0000-0000-0000-000000000003', 'd0000001-0000-0000-0000-000000000002', FALSE),
    ('Potato___healthy', 'a0000001-0000-0000-0000-000000000003', NULL, TRUE),
    
    -- Grape
    ('Grape___Black_rot', 'a0000001-0000-0000-0000-000000000004', 'd0000001-0000-0000-0000-000000000006', FALSE),
    ('Grape___Esca_(Black_Measles)', 'a0000001-0000-0000-0000-000000000004', NULL, FALSE),
    ('Grape___healthy', 'a0000001-0000-0000-0000-000000000004', NULL, TRUE),
    
    -- Corn
    ('Corn_(maize)___Common_rust_', 'a0000001-0000-0000-0000-000000000005', NULL, FALSE),
    ('Corn_(maize)___Northern_Leaf_Blight', 'a0000001-0000-0000-0000-000000000005', NULL, FALSE),
    ('Corn_(maize)___healthy', 'a0000001-0000-0000-0000-000000000005', NULL, TRUE),
    
    -- Pepper
    ('Pepper,_bell___Bacterial_spot', 'a0000001-0000-0000-0000-000000000006', 'd0000001-0000-0000-0000-000000000007', FALSE),
    ('Pepper,_bell___healthy', 'a0000001-0000-0000-0000-000000000006', NULL, TRUE),
    
    -- Strawberry
    ('Strawberry___Leaf_scorch', 'a0000001-0000-0000-0000-000000000007', NULL, FALSE),
    ('Strawberry___healthy', 'a0000001-0000-0000-0000-000000000007', NULL, TRUE),
    
    -- Orange
    ('Orange___Haunglongbing_(Citrus_greening)', 'a0000001-0000-0000-0000-000000000008', NULL, FALSE),
    
    -- Peach
    ('Peach___Bacterial_spot', 'a0000001-0000-0000-0000-000000000009', 'd0000001-0000-0000-0000-000000000007', FALSE),
    ('Peach___healthy', 'a0000001-0000-0000-0000-000000000009', NULL, TRUE);

------------------------------------------------------------
-- HARDINESS ZONES (USDA)
------------------------------------------------------------

INSERT INTO hardiness_zones (zone, min_temp_c, max_temp_c, description) VALUES
    ('1a', -51.1, -48.3, 'Extreme cold'),
    ('1b', -48.3, -45.6, 'Extreme cold'),
    ('2a', -45.6, -42.8, 'Very cold'),
    ('2b', -42.8, -40.0, 'Very cold'),
    ('3a', -40.0, -37.2, 'Cold'),
    ('3b', -37.2, -34.4, 'Cold'),
    ('4a', -34.4, -31.7, 'Cold'),
    ('4b', -31.7, -28.9, 'Cold'),
    ('5a', -28.9, -26.1, 'Moderate cold'),
    ('5b', -26.1, -23.3, 'Moderate cold'),
    ('6a', -23.3, -20.6, 'Moderate'),
    ('6b', -20.6, -17.8, 'Moderate'),
    ('7a', -17.8, -15.0, 'Moderate'),
    ('7b', -15.0, -12.2, 'Moderate'),
    ('8a', -12.2, -9.4, 'Mild'),
    ('8b', -9.4, -6.7, 'Mild'),
    ('9a', -6.7, -3.9, 'Warm'),
    ('9b', -3.9, -1.1, 'Warm'),
    ('10a', -1.1, 1.7, 'Hot'),
    ('10b', 1.7, 4.4, 'Hot'),
    ('11a', 4.4, 7.2, 'Tropical'),
    ('11b', 7.2, 10.0, 'Tropical'),
    ('12a', 10.0, 12.8, 'Tropical'),
    ('12b', 12.8, 15.6, 'Tropical'),
    ('13a', 15.6, 18.3, 'Tropical'),
    ('13b', 18.3, 21.1, 'Tropical');

------------------------------------------------------------
-- COMPANION PLANTING
------------------------------------------------------------

INSERT INTO companion_relationships (plant_id, companion_plant_id, relationship, reason) VALUES
    -- Tomato companions
    ('a0000001-0000-0000-0000-000000000001', 'a0000001-0000-0000-0000-000000000006', 'beneficial', 'Similar growing conditions'),
    
    -- Corn + beans + squash (Three Sisters)
    ('a0000001-0000-0000-0000-000000000005', 'a0000001-0000-0000-0000-000000000010', 'beneficial', 'Three sisters planting method');

-- Note: In a real app, you'd have a much larger companion planting matrix