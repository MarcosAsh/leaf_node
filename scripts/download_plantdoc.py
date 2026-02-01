#!/usr/bin/env python3
"""
Download and organize PlantDoc dataset.
PlantDoc: A Dataset for Visual Plant Disease Detection
https://github.com/pratikkayal/PlantDoc-Dataset
"""

import os
import shutil
import zipfile
from pathlib import Path
import requests

OUTPUT_DIR = Path("/Users/marcosash/leaf_node-2/dataset/raw/plantdoc")
TEMP_DIR = Path("/tmp/plantdoc_download")

# PlantDoc dataset URL (GitHub release)
DATASET_URL = "https://github.com/pratikkayal/PlantDoc-Dataset/archive/refs/heads/master.zip"


def download_file(url: str, filepath: Path) -> bool:
    """Download a file with progress indication."""
    print(f"Downloading from {url}...")

    try:
        response = requests.get(url, stream=True, timeout=120)
        response.raise_for_status()

        total_size = int(response.headers.get('content-length', 0))
        downloaded = 0

        filepath.parent.mkdir(parents=True, exist_ok=True)

        with open(filepath, 'wb') as f:
            for chunk in response.iter_content(chunk_size=8192):
                f.write(chunk)
                downloaded += len(chunk)
                if total_size > 0:
                    pct = (downloaded / total_size) * 100
                    print(f"\r  Progress: {pct:.1f}%", end="", flush=True)

        print()
        return True

    except Exception as e:
        print(f"\nDownload failed: {e}")
        return False


def extract_and_organize():
    """Extract the dataset and organize into our structure."""
    print("\nExtracting and organizing PlantDoc dataset...")

    zip_path = TEMP_DIR / "plantdoc.zip"
    extract_dir = TEMP_DIR / "extracted"

    # Extract zip
    with zipfile.ZipFile(zip_path, 'r') as zip_ref:
        zip_ref.extractall(extract_dir)

    # Find the train directory (structure varies)
    source_dirs = list(extract_dir.rglob("train"))

    if not source_dirs:
        source_dirs = list(extract_dir.rglob("PlantDoc-Dataset-master"))

    if not source_dirs:
        print("Could not find dataset directory structure")
        return False

    source_dir = source_dirs[0]
    print(f"Found source directory: {source_dir}")

    # Copy and organize images
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    image_count = 0
    categories = {}

    for category_dir in source_dir.iterdir():
        if not category_dir.is_dir():
            continue

        category_name = category_dir.name.lower().replace(" ", "_")

        # Normalize category names
        category_map = {
            "apple_scab": "scab",
            "apple_black_rot": "black_rot",
            "apple_cedar_apple_rust": "rust",
            "apple_healthy": "healthy",
            "cherry_powdery_mildew": "powdery_mildew",
            "cherry_healthy": "healthy",
            "corn_cercospora_leaf_spot": "leaf_spot_fungal",
            "corn_common_rust": "rust",
            "corn_northern_leaf_blight": "leaf_blight",
            "corn_healthy": "healthy",
            "grape_black_rot": "black_rot",
            "grape_esca": "esca",
            "grape_leaf_blight": "leaf_blight",
            "grape_healthy": "healthy",
            "peach_bacterial_spot": "leaf_spot_bacterial",
            "peach_healthy": "healthy",
            "pepper_bacterial_spot": "leaf_spot_bacterial",
            "pepper_healthy": "healthy",
            "potato_early_blight": "early_blight",
            "potato_late_blight": "late_blight",
            "potato_healthy": "healthy",
            "strawberry_leaf_scorch": "leaf_scorch",
            "strawberry_healthy": "healthy",
            "tomato_bacterial_spot": "leaf_spot_bacterial",
            "tomato_early_blight": "early_blight",
            "tomato_late_blight": "late_blight",
            "tomato_leaf_mold": "leaf_mold",
            "tomato_septoria_leaf_spot": "leaf_spot_fungal",
            "tomato_spider_mites": "spider_mites",
            "tomato_target_spot": "target_spot",
            "tomato_yellow_leaf_curl_virus": "viral_yellowing",
            "tomato_mosaic_virus": "mosaic_virus",
            "tomato_healthy": "healthy",
        }

        mapped_category = category_map.get(category_name, category_name)
        output_category_dir = OUTPUT_DIR / mapped_category
        output_category_dir.mkdir(parents=True, exist_ok=True)

        # Copy images
        for img_file in category_dir.glob("*"):
            if img_file.suffix.lower() in ['.jpg', '.jpeg', '.png', '.webp']:
                # Prefix with original category for traceability
                new_name = f"plantdoc_{category_name}_{img_file.name}"
                dest = output_category_dir / new_name

                shutil.copy2(img_file, dest)
                image_count += 1

                categories[mapped_category] = categories.get(mapped_category, 0) + 1

    print(f"\nOrganized {image_count} images into {len(categories)} categories:")
    for cat, count in sorted(categories.items(), key=lambda x: -x[1]):
        print(f"  {cat}: {count}")

    return True


def cleanup():
    """Clean up temporary files."""
    if TEMP_DIR.exists():
        shutil.rmtree(TEMP_DIR)


def main():
    print("=" * 60)
    print("PlantDoc Dataset Downloader")
    print("=" * 60)

    TEMP_DIR.mkdir(parents=True, exist_ok=True)

    # Download
    zip_path = TEMP_DIR / "plantdoc.zip"
    if not download_file(DATASET_URL, zip_path):
        return

    # Extract and organize
    if extract_and_organize():
        print(f"\nDataset saved to: {OUTPUT_DIR}")
    else:
        print("\nFailed to organize dataset")

    # Cleanup
    cleanup()
    print("\nDone!")


if __name__ == "__main__":
    main()
