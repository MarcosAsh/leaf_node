#!/usr/bin/env python3
"""
Fetch plant taxonomy and disease information from botanical databases.
- POWO (Plants of the World Online) - Kew Gardens
- IPNI (International Plant Names Index)
- USDA Plants Database

Note: These are used to BUILD the list of target plants, not disease images.
For disease images, use collect_inaturalist.py and download_plantdoc.py.
"""

import json
import requests
import time
from pathlib import Path
from typing import Optional, List, Dict

OUTPUT_DIR = Path("/Users/marcosash/leaf_node-2/dataset/metadata")
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

# Rate limiting
REQUEST_DELAY = 1.0


class POWOClient:
    """Client for Plants of the World Online API."""

    BASE_URL = "https://powo.science.kew.org/api/2"

    def __init__(self):
        self.session = requests.Session()
        self.session.headers.update({
            "User-Agent": "LeafNode-Research/1.0"
        })

    def search(self, query: str, filters: Optional[Dict] = None) -> Dict:
        """Search for plants."""
        params = {"q": query}
        if filters:
            params["filters"] = json.dumps(filters)

        try:
            response = self.session.get(
                f"{self.BASE_URL}/search",
                params=params,
                timeout=30
            )
            response.raise_for_status()
            time.sleep(REQUEST_DELAY)
            return response.json()
        except Exception as e:
            print(f"POWO search error: {e}")
            return {}

    def get_taxon(self, fqId: str) -> Dict:
        """Get details for a specific taxon."""
        try:
            response = self.session.get(
                f"{self.BASE_URL}/taxon/{fqId}",
                timeout=30
            )
            response.raise_for_status()
            time.sleep(REQUEST_DELAY)
            return response.json()
        except Exception as e:
            print(f"POWO taxon error: {e}")
            return {}


class USDAClient:
    """Client for USDA Plants Database."""

    # USDA doesn't have a public API, but we can use their data exports
    # For now, we'll use a curated list

    @staticmethod
    def get_common_houseplants() -> List[Dict]:
        """Return curated list of common houseplants with USDA info."""
        return [
            {"common_name": "Pothos", "scientific_name": "Epipremnum aureum", "family": "Araceae", "native": "Southeast Asia"},
            {"common_name": "Snake Plant", "scientific_name": "Dracaena trifasciata", "family": "Asparagaceae", "native": "West Africa"},
            {"common_name": "Spider Plant", "scientific_name": "Chlorophytum comosum", "family": "Asparagaceae", "native": "South Africa"},
            {"common_name": "Peace Lily", "scientific_name": "Spathiphyllum", "family": "Araceae", "native": "Americas, Southeast Asia"},
            {"common_name": "Rubber Plant", "scientific_name": "Ficus elastica", "family": "Moraceae", "native": "South Asia"},
            {"common_name": "Fiddle Leaf Fig", "scientific_name": "Ficus lyrata", "family": "Moraceae", "native": "West Africa"},
            {"common_name": "Monstera", "scientific_name": "Monstera deliciosa", "family": "Araceae", "native": "Central America"},
            {"common_name": "Philodendron", "scientific_name": "Philodendron spp.", "family": "Araceae", "native": "Americas"},
            {"common_name": "ZZ Plant", "scientific_name": "Zamioculcas zamiifolia", "family": "Araceae", "native": "East Africa"},
            {"common_name": "Aloe Vera", "scientific_name": "Aloe vera", "family": "Asphodelaceae", "native": "Arabian Peninsula"},
            {"common_name": "Jade Plant", "scientific_name": "Crassula ovata", "family": "Crassulaceae", "native": "South Africa"},
            {"common_name": "Chinese Evergreen", "scientific_name": "Aglaonema", "family": "Araceae", "native": "Southeast Asia"},
            {"common_name": "Dracaena", "scientific_name": "Dracaena spp.", "family": "Asparagaceae", "native": "Africa, Asia"},
            {"common_name": "Boston Fern", "scientific_name": "Nephrolepis exaltata", "family": "Nephrolepidaceae", "native": "Americas"},
            {"common_name": "English Ivy", "scientific_name": "Hedera helix", "family": "Araliaceae", "native": "Europe"},
            {"common_name": "Calathea", "scientific_name": "Calathea spp.", "family": "Marantaceae", "native": "Americas"},
            {"common_name": "Prayer Plant", "scientific_name": "Maranta leuconeura", "family": "Marantaceae", "native": "Brazil"},
            {"common_name": "Croton", "scientific_name": "Codiaeum variegatum", "family": "Euphorbiaceae", "native": "Southeast Asia"},
            {"common_name": "Dieffenbachia", "scientific_name": "Dieffenbachia spp.", "family": "Araceae", "native": "Americas"},
            {"common_name": "Orchid", "scientific_name": "Phalaenopsis", "family": "Orchidaceae", "native": "Southeast Asia"},
        ]

    @staticmethod
    def get_common_garden_plants() -> List[Dict]:
        """Return curated list of common garden plants."""
        return [
            {"common_name": "Rose", "scientific_name": "Rosa spp.", "family": "Rosaceae", "type": "ornamental"},
            {"common_name": "Hydrangea", "scientific_name": "Hydrangea macrophylla", "family": "Hydrangeaceae", "type": "ornamental"},
            {"common_name": "Tomato", "scientific_name": "Solanum lycopersicum", "family": "Solanaceae", "type": "vegetable"},
            {"common_name": "Pepper", "scientific_name": "Capsicum annuum", "family": "Solanaceae", "type": "vegetable"},
            {"common_name": "Basil", "scientific_name": "Ocimum basilicum", "family": "Lamiaceae", "type": "herb"},
            {"common_name": "Lavender", "scientific_name": "Lavandula", "family": "Lamiaceae", "type": "ornamental"},
            {"common_name": "Mint", "scientific_name": "Mentha", "family": "Lamiaceae", "type": "herb"},
            {"common_name": "Marigold", "scientific_name": "Tagetes", "family": "Asteraceae", "type": "ornamental"},
            {"common_name": "Petunia", "scientific_name": "Petunia", "family": "Solanaceae", "type": "ornamental"},
            {"common_name": "Geranium", "scientific_name": "Pelargonium", "family": "Geraniaceae", "type": "ornamental"},
            {"common_name": "Hosta", "scientific_name": "Hosta", "family": "Asparagaceae", "type": "ornamental"},
            {"common_name": "Hibiscus", "scientific_name": "Hibiscus rosa-sinensis", "family": "Malvaceae", "type": "ornamental"},
            {"common_name": "Azalea", "scientific_name": "Rhododendron", "family": "Ericaceae", "type": "ornamental"},
            {"common_name": "Strawberry", "scientific_name": "Fragaria × ananassa", "family": "Rosaceae", "type": "fruit"},
            {"common_name": "Cucumber", "scientific_name": "Cucumis sativus", "family": "Cucurbitaceae", "type": "vegetable"},
            {"common_name": "Lettuce", "scientific_name": "Lactuca sativa", "family": "Asteraceae", "type": "vegetable"},
            {"common_name": "Sunflower", "scientific_name": "Helianthus annuus", "family": "Asteraceae", "type": "ornamental"},
            {"common_name": "Zinnia", "scientific_name": "Zinnia elegans", "family": "Asteraceae", "type": "ornamental"},
            {"common_name": "Dahlia", "scientific_name": "Dahlia", "family": "Asteraceae", "type": "ornamental"},
            {"common_name": "Rosemary", "scientific_name": "Salvia rosmarinus", "family": "Lamiaceae", "type": "herb"},
        ]


# Common plant diseases and their descriptions
PLANT_DISEASES = {
    # Fungal diseases
    "powdery_mildew": {
        "name": "Powdery Mildew",
        "type": "fungal",
        "symptoms": "White powdery spots on leaves and stems",
        "causes": "High humidity, poor air circulation",
        "treatment": "Fungicide, improve airflow, remove affected leaves",
        "affected_plants": ["rose", "cucumber", "squash", "phlox", "zinnia", "grape"]
    },
    "downy_mildew": {
        "name": "Downy Mildew",
        "type": "fungal",
        "symptoms": "Yellow spots on leaf tops, fuzzy growth underneath",
        "causes": "Cool, wet conditions",
        "treatment": "Fungicide, remove affected plants, improve drainage",
        "affected_plants": ["basil", "cucumber", "grape", "lettuce", "spinach"]
    },
    "leaf_spot_fungal": {
        "name": "Fungal Leaf Spot",
        "type": "fungal",
        "symptoms": "Brown or black spots with yellow halos",
        "causes": "Wet foliage, overcrowding",
        "treatment": "Remove affected leaves, fungicide, water at base",
        "affected_plants": ["tomato", "pepper", "strawberry", "rose", "hydrangea"]
    },
    "root_rot": {
        "name": "Root Rot",
        "type": "fungal",
        "symptoms": "Wilting, yellowing, mushy roots",
        "causes": "Overwatering, poor drainage",
        "treatment": "Reduce watering, improve drainage, repot in fresh soil",
        "affected_plants": ["pothos", "peace_lily", "snake_plant", "fiddle_leaf_fig", "orchid"]
    },
    "botrytis": {
        "name": "Botrytis (Gray Mold)",
        "type": "fungal",
        "symptoms": "Gray fuzzy mold on flowers and leaves",
        "causes": "High humidity, cool temperatures",
        "treatment": "Remove affected parts, improve ventilation, fungicide",
        "affected_plants": ["strawberry", "grape", "petunia", "geranium", "begonia"]
    },
    "rust": {
        "name": "Rust",
        "type": "fungal",
        "symptoms": "Orange or rust-colored pustules on leaves",
        "causes": "Wet conditions, infected plant material",
        "treatment": "Remove affected leaves, fungicide, avoid overhead watering",
        "affected_plants": ["rose", "hollyhock", "snapdragon", "bean", "apple"]
    },
    "black_spot": {
        "name": "Black Spot",
        "type": "fungal",
        "symptoms": "Black spots with fringed edges, yellowing leaves",
        "causes": "Wet leaves, warm weather",
        "treatment": "Fungicide, remove fallen leaves, water at base",
        "affected_plants": ["rose"]
    },
    "anthracnose": {
        "name": "Anthracnose",
        "type": "fungal",
        "symptoms": "Sunken dark lesions on leaves, stems, fruit",
        "causes": "Warm, wet conditions",
        "treatment": "Remove affected parts, fungicide, improve air circulation",
        "affected_plants": ["tomato", "pepper", "cucumber", "bean", "mango"]
    },

    # Bacterial diseases
    "leaf_spot_bacterial": {
        "name": "Bacterial Leaf Spot",
        "type": "bacterial",
        "symptoms": "Water-soaked spots that turn brown, often with yellow halo",
        "causes": "Wet conditions, contaminated tools",
        "treatment": "Remove affected leaves, copper-based bactericide, sanitize tools",
        "affected_plants": ["tomato", "pepper", "lettuce", "peach", "plum"]
    },

    # Pests
    "spider_mites": {
        "name": "Spider Mites",
        "type": "pest",
        "symptoms": "Tiny webs, stippled/yellowing leaves, tiny moving dots",
        "causes": "Dry conditions, indoor plants",
        "treatment": "Increase humidity, insecticidal soap, neem oil, predatory mites",
        "affected_plants": ["rose", "tomato", "cucumber", "houseplants", "fruit_trees"]
    },
    "mealybugs": {
        "name": "Mealybugs",
        "type": "pest",
        "symptoms": "White cottony masses on stems and leaves",
        "causes": "Overwatering, high nitrogen",
        "treatment": "Alcohol swab, insecticidal soap, neem oil",
        "affected_plants": ["orchid", "succulent", "citrus", "ficus", "hibiscus"]
    },
    "scale": {
        "name": "Scale Insects",
        "type": "pest",
        "symptoms": "Brown bumps on stems/leaves, sticky residue",
        "causes": "Stress, indoor conditions",
        "treatment": "Scrape off, horticultural oil, systemic insecticide",
        "affected_plants": ["ficus", "citrus", "orchid", "fern", "palm"]
    },
    "aphids": {
        "name": "Aphids",
        "type": "pest",
        "symptoms": "Clusters of small insects, curled leaves, sticky residue",
        "causes": "New growth, warm weather",
        "treatment": "Strong water spray, insecticidal soap, ladybugs",
        "affected_plants": ["rose", "pepper", "tomato", "lettuce", "fruit_trees"]
    },
    "whiteflies": {
        "name": "Whiteflies",
        "type": "pest",
        "symptoms": "Small white flying insects, yellowing leaves, sticky residue",
        "causes": "Warm conditions, greenhouse",
        "treatment": "Yellow sticky traps, insecticidal soap, neem oil",
        "affected_plants": ["tomato", "pepper", "poinsettia", "hibiscus", "fuchsia"]
    },
    "thrips": {
        "name": "Thrips",
        "type": "pest",
        "symptoms": "Silvery streaks on leaves, distorted growth",
        "causes": "Warm, dry conditions",
        "treatment": "Blue sticky traps, insecticidal soap, spinosad",
        "affected_plants": ["rose", "onion", "pepper", "houseplants", "gladiolus"]
    },
    "fungus_gnats": {
        "name": "Fungus Gnats",
        "type": "pest",
        "symptoms": "Small flies near soil, larvae in soil, wilting seedlings",
        "causes": "Overwatering, organic matter in soil",
        "treatment": "Let soil dry, yellow sticky traps, BTI, sand layer",
        "affected_plants": ["houseplants", "seedlings", "herbs"]
    },

    # Environmental issues
    "overwatering": {
        "name": "Overwatering",
        "type": "environmental",
        "symptoms": "Yellow leaves, wilting despite wet soil, root rot",
        "causes": "Too frequent watering, poor drainage",
        "treatment": "Reduce watering, improve drainage, check roots",
        "affected_plants": ["all"]
    },
    "underwatering": {
        "name": "Underwatering",
        "type": "environmental",
        "symptoms": "Wilting, dry crispy leaves, leaf drop",
        "causes": "Insufficient watering",
        "treatment": "Water thoroughly, establish watering schedule",
        "affected_plants": ["all"]
    },
    "nutrient_deficiency": {
        "name": "Nutrient Deficiency",
        "type": "environmental",
        "symptoms": "Yellowing leaves (nitrogen), purple leaves (phosphorus), brown edges (potassium)",
        "causes": "Poor soil, lack of fertilization",
        "treatment": "Fertilize appropriately, test soil",
        "affected_plants": ["all"]
    },
    "sunburn": {
        "name": "Sunburn",
        "type": "environmental",
        "symptoms": "White or brown scorched patches on leaves",
        "causes": "Sudden exposure to direct sun",
        "treatment": "Move to indirect light, gradual acclimation",
        "affected_plants": ["houseplants", "shade_plants"]
    }
}


def build_complete_plant_database():
    """Build comprehensive plant database for the app."""
    print("Building plant database...")

    usda = USDAClient()

    # Combine plant lists
    houseplants = usda.get_common_houseplants()
    garden_plants = usda.get_common_garden_plants()

    # Add disease susceptibility to each plant
    for plant in houseplants:
        plant["category"] = "houseplant"
        plant["common_diseases"] = get_diseases_for_plant(plant["common_name"])

    for plant in garden_plants:
        plant["category"] = "garden"
        plant["common_diseases"] = get_diseases_for_plant(plant["common_name"])

    database = {
        "plants": houseplants + garden_plants,
        "diseases": PLANT_DISEASES,
        "version": "1.0",
        "source": "USDA Plants Database, POWO, extension services"
    }

    # Save to file
    output_file = OUTPUT_DIR / "plant_database.json"
    with open(output_file, 'w') as f:
        json.dump(database, f, indent=2)

    print(f"Saved {len(database['plants'])} plants to {output_file}")
    return database


def get_diseases_for_plant(plant_name: str) -> List[str]:
    """Get list of diseases that commonly affect a plant."""
    plant_lower = plant_name.lower()
    diseases = []

    for disease_id, disease_info in PLANT_DISEASES.items():
        affected = disease_info.get("affected_plants", [])
        for affected_plant in affected:
            if affected_plant.lower() in plant_lower or plant_lower in affected_plant.lower():
                diseases.append(disease_id)
                break
        # Also include generic diseases
        if "all" in affected or "houseplants" in affected:
            if disease_id not in diseases:
                diseases.append(disease_id)

    return diseases


def main():
    print("=" * 60)
    print("Plant Data Fetcher")
    print("=" * 60)

    # Build plant database
    database = build_complete_plant_database()

    # Print summary
    print("\n" + "=" * 60)
    print("Summary")
    print("=" * 60)
    print(f"Total plants: {len(database['plants'])}")
    print(f"Total diseases: {len(database['diseases'])}")

    print("\nHouseplants:")
    for plant in database["plants"]:
        if plant["category"] == "houseplant":
            print(f"  - {plant['common_name']} ({plant['scientific_name']})")

    print("\nGarden plants:")
    for plant in database["plants"]:
        if plant["category"] == "garden":
            print(f"  - {plant['common_name']} ({plant['scientific_name']})")

    print(f"\nDatabase saved to: {OUTPUT_DIR / 'plant_database.json'}")


if __name__ == "__main__":
    main()
