"""
database/client.py
Python client for the plant care database.

Usage:
    from database.client import PlantCareDB
    
    db = PlantCareDB()
    
    # After ML model classifies an image
    result = db.get_classification_result("Tomato___Early_blight")
    print(result['plant_name'])      # "Tomato"
    print(result['disease_name'])    # "Early Blight"
    print(result['is_healthy'])      # False
    
    # Get full care info
    care = db.get_plant_care(result['plant_id'])
    
    # Get treatment
    treatment = db.get_disease_treatment(result['disease_id'])
"""

import os
from typing import Optional, Dict, List, Any
from dataclasses import dataclass
import psycopg2
from psycopg2.extras import RealDictCursor
from contextlib import contextmanager


@dataclass
class DatabaseConfig:
    host: str = "localhost"
    port: int = 5432
    database: str = "plantcare"
    user: str = "plantcare"
    password: str = ""
    
    @classmethod
    def from_env(cls) -> "DatabaseConfig":
        """Load config from environment variables."""
        return cls(
            host=os.getenv("DB_HOST", "localhost"),
            port=int(os.getenv("DB_PORT", "5432")),
            database=os.getenv("DB_NAME", "plantcare"),
            user=os.getenv("DB_USER", "plantcare"),
            password=os.getenv("DB_PASSWORD", ""),
        )


class PlantCareDB:
    """Client for plant care database."""
    
    def __init__(self, config: Optional[DatabaseConfig] = None):
        self.config = config or DatabaseConfig.from_env()
        self._conn = None
    
    @contextmanager
    def get_cursor(self):
        """Get a database cursor with automatic cleanup."""
        conn = psycopg2.connect(
            host=self.config.host,
            port=self.config.port,
            dbname=self.config.database,
            user=self.config.user,
            password=self.config.password,
        )
        try:
            with conn.cursor(cursor_factory=RealDictCursor) as cur:
                yield cur
            conn.commit()
        except Exception:
            conn.rollback()
            raise
        finally:
            conn.close()
    
    # ─────────────────────────────────────────────────────────────
    # MAIN API - What the iOS app calls after classification
    # ─────────────────────────────────────────────────────────────
    
    def get_classification_result(self, model_label: str) -> Optional[Dict]:
        """
        Get plant and disease info from ML model output.
        
        This is the main entry point after the model classifies an image.
        
        Args:
            model_label: The label from the ML model (e.g., "Tomato___Early_blight")
            
        Returns:
            Dict with plant_id, plant_name, disease_id, disease_name, is_healthy
        """
        with self.get_cursor() as cur:
            cur.execute("""
                SELECT * FROM classification_result
                WHERE model_label = %s
            """, (model_label,))
            return dict(cur.fetchone()) if cur.fetchone() else None
    
    def get_plant_care(self, plant_id: str, language: str = "en") -> Optional[Dict]:
        """
        Get complete care information for a plant.
        
        Args:
            plant_id: UUID of the plant
            language: Language code (default: "en")
            
        Returns:
            Complete care info including watering, light, soil, tips, etc.
        """
        with self.get_cursor() as cur:
            # Use the database function
            cur.execute("SELECT get_plant_care(%s)", (plant_id,))
            result = cur.fetchone()
            
            if result and result[0]:
                care_data = result[0]
                
                # Get localized name
                cur.execute("""
                    SELECT name FROM plant_names
                    WHERE plant_id = %s AND language = %s AND is_primary = TRUE
                """, (plant_id, language))
                name_row = cur.fetchone()
                if name_row:
                    care_data['localized_name'] = name_row['name']
                
                return care_data
            return None
    
    def get_disease_treatment(self, disease_id: str, language: str = "en") -> Optional[Dict]:
        """
        Get treatment information for a disease.
        
        Args:
            disease_id: UUID of the disease
            language: Language code (default: "en")
            
        Returns:
            Disease info including symptoms, causes, treatments, prevention
        """
        with self.get_cursor() as cur:
            cur.execute("SELECT get_disease_treatment(%s)", (disease_id,))
            result = cur.fetchone()
            
            if result and result[0]:
                treatment_data = result[0]
                
                # Get localized name
                cur.execute("""
                    SELECT name FROM disease_names
                    WHERE disease_id = %s AND language = %s AND is_primary = TRUE
                """, (disease_id, language))
                name_row = cur.fetchone()
                if name_row:
                    treatment_data['localized_name'] = name_row['name']
                
                return treatment_data
            return None
    
    # ─────────────────────────────────────────────────────────────
    # SEARCH
    # ─────────────────────────────────────────────────────────────
    
    def search_plants(self, query: str, language: str = "en", limit: int = 20) -> List[Dict]:
        """
        Search for plants by name (fuzzy matching).
        
        Args:
            query: Search term
            language: Language to search in
            limit: Max results
            
        Returns:
            List of matching plants with similarity scores
        """
        with self.get_cursor() as cur:
            cur.execute("""
                SELECT 
                    pn.plant_id,
                    pn.name,
                    p.scientific_name,
                    p.category,
                    p.difficulty,
                    similarity(pn.name, %s) AS match_score
                FROM plant_names pn
                JOIN plants p ON pn.plant_id = p.id
                WHERE pn.language = %s
                AND (
                    pn.name ILIKE %s
                    OR similarity(pn.name, %s) > 0.3
                )
                ORDER BY match_score DESC
                LIMIT %s
            """, (query, language, f"%{query}%", query, limit))
            
            return [dict(row) for row in cur.fetchall()]
    
    def search_diseases(self, query: str, language: str = "en", limit: int = 20) -> List[Dict]:
        """Search for diseases by name."""
        with self.get_cursor() as cur:
            cur.execute("""
                SELECT 
                    d.id,
                    d.common_name,
                    d.scientific_name,
                    d.type,
                    COALESCE(dn.name, d.common_name) AS localized_name
                FROM diseases d
                LEFT JOIN disease_names dn ON d.id = dn.disease_id AND dn.language = %s
                WHERE 
                    d.common_name ILIKE %s
                    OR d.scientific_name ILIKE %s
                    OR dn.name ILIKE %s
                LIMIT %s
            """, (language, f"%{query}%", f"%{query}%", f"%{query}%", limit))
            
            return [dict(row) for row in cur.fetchall()]
    
    # ─────────────────────────────────────────────────────────────
    # LISTS
    # ─────────────────────────────────────────────────────────────
    
    def list_plants(
        self, 
        category: Optional[str] = None,
        difficulty: Optional[str] = None,
        language: str = "en",
        limit: int = 100,
        offset: int = 0
    ) -> List[Dict]:
        """List all plants with optional filters."""
        with self.get_cursor() as cur:
            query = """
                SELECT 
                    p.id,
                    p.scientific_name,
                    p.category,
                    p.difficulty,
                    pn.name AS common_name
                FROM plants p
                LEFT JOIN plant_names pn ON p.id = pn.plant_id 
                    AND pn.language = %s AND pn.is_primary = TRUE
                WHERE 1=1
            """
            params = [language]
            
            if category:
                query += " AND p.category = %s"
                params.append(category)
            
            if difficulty:
                query += " AND p.difficulty = %s"
                params.append(difficulty)
            
            query += " ORDER BY pn.name LIMIT %s OFFSET %s"
            params.extend([limit, offset])
            
            cur.execute(query, params)
            return [dict(row) for row in cur.fetchall()]
    
    def list_diseases_for_plant(self, plant_id: str, language: str = "en") -> List[Dict]:
        """Get all diseases that can affect a specific plant."""
        with self.get_cursor() as cur:
            cur.execute("""
                SELECT 
                    d.id,
                    d.common_name,
                    d.scientific_name,
                    d.type,
                    pd.susceptibility,
                    COALESCE(dn.name, d.common_name) AS localized_name
                FROM plant_diseases pd
                JOIN diseases d ON pd.disease_id = d.id
                LEFT JOIN disease_names dn ON d.id = dn.disease_id AND dn.language = %s
                WHERE pd.plant_id = %s
                ORDER BY pd.susceptibility DESC, d.common_name
            """, (language, plant_id))
            
            return [dict(row) for row in cur.fetchall()]
    
    def get_companion_plants(self, plant_id: str, language: str = "en") -> Dict[str, List[Dict]]:
        """Get companion and incompatible plants."""
        with self.get_cursor() as cur:
            cur.execute("""
                SELECT 
                    cr.relationship,
                    cr.reason,
                    p.id AS companion_id,
                    pn.name AS companion_name
                FROM companion_relationships cr
                JOIN plants p ON cr.companion_plant_id = p.id
                LEFT JOIN plant_names pn ON p.id = pn.plant_id 
                    AND pn.language = %s AND pn.is_primary = TRUE
                WHERE cr.plant_id = %s
            """, (language, plant_id))
            
            results = {"beneficial": [], "harmful": []}
            for row in cur.fetchall():
                row_dict = dict(row)
                relationship = row_dict.pop("relationship")
                results[relationship].append(row_dict)
            
            return results
    
    # ─────────────────────────────────────────────────────────────
    # LOCATION-AWARE
    # ─────────────────────────────────────────────────────────────
    
    def get_plants_for_zone(self, zone: str, language: str = "en") -> List[Dict]:
        """Get plants suitable for a hardiness zone."""
        with self.get_cursor() as cur:
            cur.execute("""
                SELECT 
                    p.id,
                    p.scientific_name,
                    p.category,
                    pn.name AS common_name,
                    ph.suitability
                FROM plant_hardiness ph
                JOIN plants p ON ph.plant_id = p.id
                JOIN hardiness_zones hz ON ph.zone_id = hz.id
                LEFT JOIN plant_names pn ON p.id = pn.plant_id 
                    AND pn.language = %s AND pn.is_primary = TRUE
                WHERE hz.zone = %s
                ORDER BY ph.suitability, pn.name
            """, (language, zone))
            
            return [dict(row) for row in cur.fetchall()]
    
    # ─────────────────────────────────────────────────────────────
    # QUICK CARE SUMMARY (for iOS widget / quick view)
    # ─────────────────────────────────────────────────────────────
    
    def get_quick_care(self, plant_id: str) -> Optional[Dict]:
        """
        Get minimal care info for quick display.
        
        Returns just the essentials:
        - Water frequency
        - Light needs
        - Temperature range
        - Difficulty
        """
        with self.get_cursor() as cur:
            cur.execute("""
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
                WHERE p.id = %s
            """, (plant_id,))
            
            row = cur.fetchone()
            return dict(row) if row else None


# ─────────────────────────────────────────────────────────────
# EXAMPLE USAGE
# ─────────────────────────────────────────────────────────────

if __name__ == "__main__":
    # Example: What happens after ML model classifies an image
    
    db = PlantCareDB()
    
    # Simulated ML output
    model_prediction = "Tomato___Early_blight"
    
    # Step 1: Get basic classification result
    result = db.get_classification_result(model_prediction)
    
    if result:
        print(f"Plant: {result['plant_name']}")
        print(f"Healthy: {result['is_healthy']}")
        
        if not result['is_healthy']:
            print(f"Disease: {result['disease_name']}")
            
            # Step 2: Get treatment info
            treatment = db.get_disease_treatment(result['disease_id'])
            
            if treatment:
                print("\nSymptoms:")
                for symptom in treatment.get('symptoms', []):
                    print(f"  - {symptom}")
                
                print("\nImmediate actions:")
                for action in treatment.get('treatments', {}).get('immediate', []):
                    print(f"  - {action}")
                
                print("\nOrganic treatments:")
                for t in treatment.get('treatments', {}).get('organic', []):
                    print(f"  - {t}")
        
        # Step 3: Get general care info
        care = db.get_plant_care(result['plant_id'])
        
        if care:
            print(f"\nCare tips for {result['plant_name']}:")
            print(f"  Water: {care.get('watering', {}).get('frequency')}")
            print(f"  Light: {care.get('light', {}).get('ideal')}")