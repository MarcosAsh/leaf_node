#!/usr/bin/env python3
"""
Comprehensive Houseplant Disease Data Collector
Collects from multiple sources for maximum coverage.
"""

import os
import json
import time
import hashlib
import requests
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
from urllib.parse import quote

OUTPUT_DIR = Path("/Users/marcosash/leaf_node-2/dataset/raw/houseplants")
METADATA_DIR = Path("/Users/marcosash/leaf_node-2/dataset/metadata")

# Rate limiting
REQUEST_DELAY = 1.0

# =============================================================================
# HOUSEPLANTS - Common indoor plants people actually have
# =============================================================================

HOUSEPLANTS = [
    # Aroids (most popular houseplants)
    {"name": "Pothos", "scientific": "Epipremnum aureum", "taxon_id": 77258},
    {"name": "Monstera", "scientific": "Monstera deliciosa", "taxon_id": 129542},
    {"name": "Philodendron", "scientific": "Philodendron", "taxon_id": 47912},
    {"name": "Peace Lily", "scientific": "Spathiphyllum", "taxon_id": 127016},
    {"name": "Chinese Evergreen", "scientific": "Aglaonema", "taxon_id": 127010},
    {"name": "Dieffenbachia", "scientific": "Dieffenbachia", "taxon_id": 127048},
    {"name": "Anthurium", "scientific": "Anthurium", "taxon_id": 126834},
    {"name": "Alocasia", "scientific": "Alocasia", "taxon_id": 126831},
    {"name": "Caladium", "scientific": "Caladium", "taxon_id": 126960},
    {"name": "ZZ Plant", "scientific": "Zamioculcas zamiifolia", "taxon_id": 127143},

    # Succulents & Cacti
    {"name": "Aloe Vera", "scientific": "Aloe vera", "taxon_id": 167155},
    {"name": "Jade Plant", "scientific": "Crassula ovata", "taxon_id": 119230},
    {"name": "Snake Plant", "scientific": "Dracaena trifasciata", "taxon_id": 158314},
    {"name": "Echeveria", "scientific": "Echeveria", "taxon_id": 55831},
    {"name": "Haworthia", "scientific": "Haworthia", "taxon_id": 55808},
    {"name": "String of Pearls", "scientific": "Senecio rowleyanus", "taxon_id": 169962},
    {"name": "Christmas Cactus", "scientific": "Schlumbergera", "taxon_id": 63557},
    {"name": "Burros Tail", "scientific": "Sedum morganianum", "taxon_id": 119416},

    # Ficus family
    {"name": "Fiddle Leaf Fig", "scientific": "Ficus lyrata", "taxon_id": 579835},
    {"name": "Rubber Plant", "scientific": "Ficus elastica", "taxon_id": 165912},
    {"name": "Weeping Fig", "scientific": "Ficus benjamina", "taxon_id": 165901},
    {"name": "Ficus Audrey", "scientific": "Ficus benghalensis", "taxon_id": 165899},

    # Dracaenas
    {"name": "Dracaena", "scientific": "Dracaena", "taxon_id": 47916},
    {"name": "Corn Plant", "scientific": "Dracaena fragrans", "taxon_id": 158279},
    {"name": "Dragon Tree", "scientific": "Dracaena marginata", "taxon_id": 158306},

    # Palms
    {"name": "Areca Palm", "scientific": "Dypsis lutescens", "taxon_id": 136179},
    {"name": "Parlor Palm", "scientific": "Chamaedorea elegans", "taxon_id": 136030},
    {"name": "Majesty Palm", "scientific": "Ravenea rivularis", "taxon_id": 136547},
    {"name": "Ponytail Palm", "scientific": "Beaucarnea recurvata", "taxon_id": 158194},

    # Ferns
    {"name": "Boston Fern", "scientific": "Nephrolepis exaltata", "taxon_id": 64059},
    {"name": "Maidenhair Fern", "scientific": "Adiantum", "taxon_id": 47542},
    {"name": "Birds Nest Fern", "scientific": "Asplenium nidus", "taxon_id": 63842},
    {"name": "Staghorn Fern", "scientific": "Platycerium", "taxon_id": 64073},

    # Prayer Plants family
    {"name": "Calathea", "scientific": "Calathea", "taxon_id": 127317},
    {"name": "Prayer Plant", "scientific": "Maranta leuconeura", "taxon_id": 127394},
    {"name": "Stromanthe", "scientific": "Stromanthe", "taxon_id": 127426},

    # Other popular
    {"name": "Spider Plant", "scientific": "Chlorophytum comosum", "taxon_id": 126955},
    {"name": "English Ivy", "scientific": "Hedera helix", "taxon_id": 55770},
    {"name": "Croton", "scientific": "Codiaeum variegatum", "taxon_id": 136419},
    {"name": "Peperomia", "scientific": "Peperomia", "taxon_id": 53510},
    {"name": "Pilea", "scientific": "Pilea peperomioides", "taxon_id": 500811},
    {"name": "Hoya", "scientific": "Hoya", "taxon_id": 55672},
    {"name": "Orchid", "scientific": "Phalaenopsis", "taxon_id": 47221},
    {"name": "African Violet", "scientific": "Saintpaulia", "taxon_id": 55431},
    {"name": "Begonia", "scientific": "Begonia", "taxon_id": 47655},
    {"name": "Coleus", "scientific": "Coleus", "taxon_id": 55957},
    {"name": "Schefflera", "scientific": "Schefflera", "taxon_id": 55762},
    {"name": "Yucca", "scientific": "Yucca", "taxon_id": 47931},
    {"name": "Cast Iron Plant", "scientific": "Aspidistra elatior", "taxon_id": 126900},
    {"name": "Nerve Plant", "scientific": "Fittonia", "taxon_id": 55317},
    {"name": "Polka Dot Plant", "scientific": "Hypoestes phyllostachya", "taxon_id": 55332},
    {"name": "Tradescantia", "scientific": "Tradescantia", "taxon_id": 47993},
    {"name": "Bird of Paradise", "scientific": "Strelitzia", "taxon_id": 127429},
]

# =============================================================================
# DISEASES & PROBLEMS - What goes wrong with houseplants
# =============================================================================

PLANT_PROBLEMS = [
    # Fungal diseases
    {"name": "Powdery Mildew", "search": "powdery mildew houseplant", "category": "powdery_mildew"},
    {"name": "Root Rot", "search": "root rot plant", "category": "root_rot"},
    {"name": "Leaf Spot Fungal", "search": "fungal leaf spot", "category": "leaf_spot_fungal"},
    {"name": "Botrytis", "search": "botrytis gray mold plant", "category": "botrytis"},
    {"name": "Anthracnose", "search": "anthracnose leaf", "category": "anthracnose"},
    {"name": "Rust", "search": "rust fungus plant leaf", "category": "rust"},
    {"name": "Sooty Mold", "search": "sooty mold plant", "category": "sooty_mold"},
    {"name": "Downy Mildew", "search": "downy mildew plant", "category": "downy_mildew"},

    # Bacterial
    {"name": "Bacterial Leaf Spot", "search": "bacterial leaf spot", "category": "leaf_spot_bacterial"},
    {"name": "Bacterial Blight", "search": "bacterial blight plant", "category": "bacterial_blight"},

    # Pests
    {"name": "Spider Mites", "search": "spider mites plant damage", "category": "spider_mites"},
    {"name": "Mealybugs", "search": "mealybugs plant", "category": "mealybugs"},
    {"name": "Scale Insects", "search": "scale insects plant", "category": "scale"},
    {"name": "Aphids", "search": "aphids plant damage", "category": "aphids"},
    {"name": "Whiteflies", "search": "whiteflies plant", "category": "whiteflies"},
    {"name": "Thrips", "search": "thrips damage plant", "category": "thrips"},
    {"name": "Fungus Gnats", "search": "fungus gnats plant", "category": "fungus_gnats"},

    # Environmental/Care issues
    {"name": "Overwatering", "search": "overwatered plant yellow leaves", "category": "overwatering"},
    {"name": "Underwatering", "search": "underwatered plant wilting", "category": "underwatering"},
    {"name": "Sunburn", "search": "sunburned plant leaves", "category": "sunburn"},
    {"name": "Nutrient Deficiency", "search": "nutrient deficiency plant yellow", "category": "nutrient_deficiency"},
    {"name": "Edema", "search": "edema plant leaves bumps", "category": "edema"},
    {"name": "Cold Damage", "search": "frost damage plant", "category": "cold_damage"},
    {"name": "Brown Tips", "search": "brown leaf tips houseplant", "category": "brown_tips"},
]

# iNaturalist Taxon IDs for diseases/pests
DISEASE_TAXA = [
    {"name": "Powdery Mildew", "taxon_id": 48460, "category": "powdery_mildew"},  # Erysiphales
    {"name": "Rust Fungi", "taxon_id": 53530, "category": "rust"},  # Pucciniales
    {"name": "Spider Mites", "taxon_id": 83187, "category": "spider_mites"},  # Tetranychidae
    {"name": "Mealybugs", "taxon_id": 53873, "category": "mealybugs"},  # Pseudococcidae
    {"name": "Scale Insects", "taxon_id": 53863, "category": "scale"},  # Coccoidea
    {"name": "Aphids", "taxon_id": 52967, "category": "aphids"},  # Aphidoidea
    {"name": "Whiteflies", "taxon_id": 126791, "category": "whiteflies"},  # Aleyrodidae
    {"name": "Thrips", "taxon_id": 47792, "category": "thrips"},  # Thysanoptera
    {"name": "Botrytis", "taxon_id": 126843, "category": "botrytis"},  # Botrytis
]


def download_image(url: str, filepath: Path) -> bool:
    """Download image with error handling."""
    try:
        headers = {"User-Agent": "LeafNode-Research/1.0"}
        response = requests.get(url, headers=headers, timeout=30)
        response.raise_for_status()

        filepath.parent.mkdir(parents=True, exist_ok=True)
        with open(filepath, 'wb') as f:
            f.write(response.content)
        return True
    except Exception as e:
        return False


def get_image_hash(url: str) -> str:
    """Generate unique hash for URL."""
    return hashlib.md5(url.encode()).hexdigest()[:12]


def fetch_inaturalist(query: str = None, taxon_id: int = None,
                      per_page: int = 200, page: int = 1) -> dict:
    """Fetch from iNaturalist API."""
    url = "https://api.inaturalist.org/v1/observations"
    params = {
        "quality_grade": "research",
        "photos": True,
        "per_page": per_page,
        "page": page,
        "order_by": "votes",
    }
    if query:
        params["q"] = query
    if taxon_id:
        params["taxon_id"] = taxon_id

    try:
        headers = {"User-Agent": "LeafNode-Research/1.0"}
        response = requests.get(url, params=params, headers=headers, timeout=30)
        response.raise_for_status()
        time.sleep(REQUEST_DELAY)
        return response.json()
    except Exception as e:
        print(f"  Error: {e}")
        return {}


def collect_disease_images(category: str, search: str = None,
                          taxon_id: int = None, max_images: int = 300):
    """Collect images for a disease category."""
    output_dir = OUTPUT_DIR / category
    output_dir.mkdir(parents=True, exist_ok=True)

    collected = 0
    page = 1

    print(f"\n  Collecting: {category}")

    while collected < max_images and page <= 10:
        results = fetch_inaturalist(query=search, taxon_id=taxon_id, page=page)
        observations = results.get("results", [])

        if not observations:
            break

        for obs in observations:
            if collected >= max_images:
                break

            photos = obs.get("photos", [])
            if not photos:
                continue

            photo = photos[0]
            photo_url = photo.get("url", "").replace("square", "large")

            if not photo_url:
                continue

            img_hash = get_image_hash(photo_url)
            filename = f"{category}_{img_hash}.jpg"
            filepath = output_dir / filename

            if filepath.exists():
                continue

            if download_image(photo_url, filepath):
                collected += 1
                if collected % 50 == 0:
                    print(f"    {collected}/{max_images}")

        page += 1

    print(f"    Done: {collected} images")
    return collected


def collect_healthy_plants(max_per_plant: int = 30):
    """Collect healthy plant images for each houseplant."""
    output_dir = OUTPUT_DIR / "healthy"
    output_dir.mkdir(parents=True, exist_ok=True)

    total = 0

    print("\n  Collecting healthy plant images...")

    for plant in HOUSEPLANTS:
        collected = 0
        page = 1
        plant_name = plant["name"].lower().replace(" ", "_")

        while collected < max_per_plant and page <= 5:
            results = fetch_inaturalist(taxon_id=plant["taxon_id"], page=page)
            observations = results.get("results", [])

            if not observations:
                break

            for obs in observations:
                if collected >= max_per_plant:
                    break

                # Skip if tagged with disease keywords
                tags = " ".join(obs.get("tags", [])).lower()
                desc = (obs.get("description") or "").lower()

                skip_words = ["disease", "sick", "dying", "pest", "mildew",
                             "rot", "damage", "infected", "dead"]
                if any(word in tags or word in desc for word in skip_words):
                    continue

                photos = obs.get("photos", [])
                if not photos:
                    continue

                photo = photos[0]
                photo_url = photo.get("url", "").replace("square", "large")

                if not photo_url:
                    continue

                img_hash = get_image_hash(photo_url)
                filename = f"healthy_{plant_name}_{img_hash}.jpg"
                filepath = output_dir / filename

                if filepath.exists():
                    continue

                if download_image(photo_url, filepath):
                    collected += 1
                    total += 1

            page += 1

        if collected > 0:
            print(f"    {plant['name']}: {collected}")

    print(f"  Total healthy: {total}")
    return total


def main():
    print("=" * 60)
    print("Houseplant Disease Data Collector")
    print("=" * 60)
    print(f"Target plants: {len(HOUSEPLANTS)}")
    print(f"Target problems: {len(PLANT_PROBLEMS)}")

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    METADATA_DIR.mkdir(parents=True, exist_ok=True)

    total_disease = 0

    # Collect disease images from iNaturalist taxa
    print("\n" + "=" * 60)
    print("Collecting disease/pest images (iNaturalist taxa)")
    print("=" * 60)

    for disease in DISEASE_TAXA:
        count = collect_disease_images(
            disease["category"],
            taxon_id=disease["taxon_id"],
            max_images=300
        )
        total_disease += count

    # Collect disease images from search queries
    print("\n" + "=" * 60)
    print("Collecting disease images (search queries)")
    print("=" * 60)

    for problem in PLANT_PROBLEMS:
        count = collect_disease_images(
            problem["category"],
            search=problem["search"],
            max_images=200
        )
        total_disease += count

    # Collect healthy plant images
    print("\n" + "=" * 60)
    print("Collecting healthy plant images")
    print("=" * 60)

    healthy_count = collect_healthy_plants(max_per_plant=25)

    # Summary
    print("\n" + "=" * 60)
    print("Collection Summary")
    print("=" * 60)
    print(f"Disease/pest images: {total_disease}")
    print(f"Healthy plant images: {healthy_count}")
    print(f"Total: {total_disease + healthy_count}")
    print(f"\nSaved to: {OUTPUT_DIR}")

    # Save plant list
    with open(METADATA_DIR / "houseplants.json", "w") as f:
        json.dump(HOUSEPLANTS, f, indent=2)

    with open(METADATA_DIR / "problems.json", "w") as f:
        json.dump(PLANT_PROBLEMS + DISEASE_TAXA, f, indent=2)


if __name__ == "__main__":
    main()
