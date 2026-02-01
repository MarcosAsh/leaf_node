#!/usr/bin/env python3
"""
iNaturalist Data Collector for Plant Disease Images
Collects research-grade observations of plant diseases and pests.
"""

import os
import json
import time
import requests
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor, as_completed
from urllib.parse import urljoin
import hashlib

# Configuration
BASE_URL = "https://api.inaturalist.org/v1"
OUTPUT_DIR = Path("/Users/marcosash/leaf_node-2/dataset/raw/inaturalist")
METADATA_DIR = Path("/Users/marcosash/leaf_node-2/dataset/metadata")

# Rate limiting: iNaturalist allows 60 requests/minute
REQUEST_DELAY = 1.1  # seconds between requests

# Plant disease/pest search terms and their taxon IDs
# These are iNaturalist taxon IDs for common plant problems
SEARCH_CONFIGS = [
    # Fungal diseases
    {"query": "powdery mildew", "taxon_id": 48460, "category": "powdery_mildew"},  # Erysiphales
    {"query": "leaf spot fungus", "taxon_id": None, "category": "leaf_spot_fungal"},
    {"query": "rust fungus plant", "taxon_id": 53530, "category": "rust"},  # Pucciniales
    {"query": "botrytis gray mold", "taxon_id": 126843, "category": "botrytis"},
    {"query": "anthracnose", "taxon_id": None, "category": "anthracnose"},
    {"query": "black spot rose", "taxon_id": None, "category": "black_spot"},
    {"query": "downy mildew", "taxon_id": 48823, "category": "downy_mildew"},  # Peronosporales

    # Pests
    {"query": "spider mites plant", "taxon_id": 83187, "category": "spider_mites"},  # Tetranychidae
    {"query": "mealybugs", "taxon_id": 53873, "category": "mealybugs"},  # Pseudococcidae
    {"query": "scale insects plant", "taxon_id": 53863, "category": "scale"},  # Coccoidea
    {"query": "aphids plant", "taxon_id": 52967, "category": "aphids"},  # Aphidoidea
    {"query": "whiteflies", "taxon_id": 126791, "category": "whiteflies"},  # Aleyrodidae
    {"query": "thrips plant", "taxon_id": 47792, "category": "thrips"},  # Thysanoptera
]

# Common houseplants to search with "healthy" label
HOUSEPLANT_TAXA = [
    {"name": "Pothos", "taxon_id": 77258},
    {"name": "Monstera", "taxon_id": 129542},
    {"name": "Snake plant", "taxon_id": 158314},
    {"name": "Peace lily", "taxon_id": 127016},
    {"name": "Fiddle leaf fig", "taxon_id": 579835},
    {"name": "Philodendron", "taxon_id": 47912},
    {"name": "Spider plant", "taxon_id": 126955},
    {"name": "Rubber plant", "taxon_id": 165912},
    {"name": "Dracaena", "taxon_id": 47916},
    {"name": "Aloe vera", "taxon_id": 167155},
]

# Garden plants
GARDEN_PLANT_TAXA = [
    {"name": "Rose", "taxon_id": 47083},
    {"name": "Hydrangea", "taxon_id": 50253},
    {"name": "Tomato", "taxon_id": 55266},
    {"name": "Basil", "taxon_id": 55932},
    {"name": "Lavender", "taxon_id": 48102},
    {"name": "Marigold", "taxon_id": 58601},
    {"name": "Petunia", "taxon_id": 55297},
    {"name": "Geranium", "taxon_id": 47089},
    {"name": "Hibiscus", "taxon_id": 48220},
    {"name": "Hosta", "taxon_id": 55801},
]


def make_request(endpoint: str, params: dict) -> dict:
    """Make a rate-limited request to iNaturalist API."""
    url = urljoin(BASE_URL + "/", endpoint)

    headers = {
        "User-Agent": "LeafNode-DataCollector/1.0 (plant disease research project)"
    }

    try:
        response = requests.get(url, params=params, headers=headers, timeout=30)
        response.raise_for_status()
        time.sleep(REQUEST_DELAY)
        return response.json()
    except requests.exceptions.RequestException as e:
        print(f"Request error: {e}")
        return {}


def search_observations(query: str = None, taxon_id: int = None,
                       quality_grade: str = "research",
                       per_page: int = 200, page: int = 1,
                       photos: bool = True) -> dict:
    """Search for observations matching criteria."""
    params = {
        "quality_grade": quality_grade,
        "per_page": per_page,
        "page": page,
        "photos": photos,
        "order_by": "votes",  # Get most-validated observations
    }

    if query:
        params["q"] = query
    if taxon_id:
        params["taxon_id"] = taxon_id

    return make_request("observations", params)


def download_image(url: str, filepath: Path) -> bool:
    """Download an image from URL to filepath."""
    try:
        response = requests.get(url, timeout=30)
        response.raise_for_status()

        filepath.parent.mkdir(parents=True, exist_ok=True)
        with open(filepath, 'wb') as f:
            f.write(response.content)
        return True
    except Exception as e:
        print(f"Failed to download {url}: {e}")
        return False


def get_image_hash(url: str) -> str:
    """Generate a hash from URL for deduplication."""
    return hashlib.md5(url.encode()).hexdigest()[:12]


def collect_disease_images(config: dict, max_images: int = 500):
    """Collect images for a specific disease/pest category."""
    category = config["category"]
    output_dir = OUTPUT_DIR / category
    output_dir.mkdir(parents=True, exist_ok=True)

    metadata = []
    collected = 0
    page = 1

    print(f"\nCollecting images for: {category}")

    while collected < max_images:
        results = search_observations(
            query=config.get("query"),
            taxon_id=config.get("taxon_id"),
            per_page=200,
            page=page
        )

        observations = results.get("results", [])
        if not observations:
            print(f"  No more results at page {page}")
            break

        for obs in observations:
            if collected >= max_images:
                break

            photos = obs.get("photos", [])
            if not photos:
                continue

            # Get the best quality photo
            photo = photos[0]
            photo_url = photo.get("url", "").replace("square", "large")

            if not photo_url:
                continue

            # Generate filename from hash
            img_hash = get_image_hash(photo_url)
            filename = f"{category}_{img_hash}.jpg"
            filepath = output_dir / filename

            # Skip if already downloaded
            if filepath.exists():
                continue

            # Download image
            if download_image(photo_url, filepath):
                collected += 1

                # Store metadata
                metadata.append({
                    "filename": filename,
                    "category": category,
                    "observation_id": obs.get("id"),
                    "taxon": obs.get("taxon", {}).get("name", "unknown"),
                    "quality_grade": obs.get("quality_grade"),
                    "url": f"https://www.inaturalist.org/observations/{obs.get('id')}",
                    "photo_url": photo_url,
                    "license": photo.get("license_code", "unknown"),
                    "attribution": photo.get("attribution", "unknown"),
                })

                if collected % 50 == 0:
                    print(f"  Collected {collected}/{max_images} images")

        page += 1

        # Safety limit
        if page > 50:
            print(f"  Reached page limit")
            break

    # Save metadata
    metadata_file = METADATA_DIR / f"{category}_metadata.json"
    with open(metadata_file, 'w') as f:
        json.dump(metadata, f, indent=2)

    print(f"  Completed: {collected} images collected for {category}")
    return collected


def collect_healthy_plant_images(plants: list, label: str = "healthy", max_per_plant: int = 50):
    """Collect healthy plant images for comparison."""
    output_dir = OUTPUT_DIR / label
    output_dir.mkdir(parents=True, exist_ok=True)

    metadata = []
    total_collected = 0

    print(f"\nCollecting healthy {label} images")

    for plant in plants:
        collected = 0
        page = 1

        print(f"  Searching for healthy {plant['name']}...")

        while collected < max_per_plant:
            results = search_observations(
                taxon_id=plant["taxon_id"],
                per_page=100,
                page=page
            )

            observations = results.get("results", [])
            if not observations:
                break

            for obs in observations:
                if collected >= max_per_plant:
                    break

                # Skip observations with disease-related tags
                tags = [t.lower() for t in obs.get("tags", [])]
                description = (obs.get("description") or "").lower()

                if any(word in description or word in ' '.join(tags)
                       for word in ["disease", "sick", "dying", "pest", "mildew", "rot", "spots"]):
                    continue

                photos = obs.get("photos", [])
                if not photos:
                    continue

                photo = photos[0]
                photo_url = photo.get("url", "").replace("square", "large")

                if not photo_url:
                    continue

                img_hash = get_image_hash(photo_url)
                plant_name = plant["name"].lower().replace(" ", "_")
                filename = f"healthy_{plant_name}_{img_hash}.jpg"
                filepath = output_dir / filename

                if filepath.exists():
                    continue

                if download_image(photo_url, filepath):
                    collected += 1
                    total_collected += 1

                    metadata.append({
                        "filename": filename,
                        "category": "healthy",
                        "plant_type": plant["name"],
                        "observation_id": obs.get("id"),
                        "taxon": obs.get("taxon", {}).get("name", "unknown"),
                        "url": f"https://www.inaturalist.org/observations/{obs.get('id')}",
                        "license": photo.get("license_code", "unknown"),
                        "attribution": photo.get("attribution", "unknown"),
                    })

            page += 1
            if page > 10:
                break

        print(f"    {plant['name']}: {collected} images")

    # Save metadata
    metadata_file = METADATA_DIR / f"{label}_metadata.json"
    with open(metadata_file, 'w') as f:
        json.dump(metadata, f, indent=2)

    print(f"  Total healthy images: {total_collected}")
    return total_collected


def main():
    """Main collection pipeline."""
    print("=" * 60)
    print("iNaturalist Plant Disease Data Collector")
    print("=" * 60)

    # Ensure directories exist
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    METADATA_DIR.mkdir(parents=True, exist_ok=True)

    # Collect disease/pest images
    total_disease = 0
    for config in SEARCH_CONFIGS:
        count = collect_disease_images(config, max_images=300)
        total_disease += count

    # Collect healthy houseplant images
    houseplant_count = collect_healthy_plant_images(
        HOUSEPLANT_TAXA,
        label="healthy_houseplants",
        max_per_plant=30
    )

    # Collect healthy garden plant images
    garden_count = collect_healthy_plant_images(
        GARDEN_PLANT_TAXA,
        label="healthy_garden",
        max_per_plant=30
    )

    print("\n" + "=" * 60)
    print("Collection Summary")
    print("=" * 60)
    print(f"Disease/pest images: {total_disease}")
    print(f"Healthy houseplants: {houseplant_count}")
    print(f"Healthy garden plants: {garden_count}")
    print(f"Total images: {total_disease + houseplant_count + garden_count}")
    print(f"\nImages saved to: {OUTPUT_DIR}")
    print(f"Metadata saved to: {METADATA_DIR}")


if __name__ == "__main__":
    main()
