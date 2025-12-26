#!/usr/bin/env python3
"""
scripts/download_data.py
Download and prepare datasets for training.

Datasets:
1. PlantVillage - Disease detection (38 classes, ~55k images)
2. PlantNet-300K - Species identification

Usage:
    python scripts/download_data.py --dataset plantvillage
    python scripts/download_data.py --dataset plantnet
    python scripts/download_data.py --dataset all
"""

import os
import sys
import argparse
import shutil
from pathlib import Path
from tqdm import tqdm


def download_plantvillage(data_dir: Path) -> None:
    """Download PlantVillage dataset from Kaggle."""
    print("\n" + "=" * 60)
    print("DOWNLOADING PLANTVILLAGE DATASET")
    print("=" * 60)

    plantvillage_dir = data_dir / "plantvillage"

    if plantvillage_dir.exists() and len(list(plantvillage_dir.iterdir())) > 0:
        print(f"PlantVillage already exists at {plantvillage_dir}")
        return

    try:
        import kagglehub

        print("\nDownloading from Kaggle (this may take a while)...")
        path = kagglehub.dataset_download("abdallahalidev/plantvillage-dataset")
        print(f"Downloaded to: {path}")

        downloaded_path = Path(path)

        # Find the color images directory
        color_dir = None
        for root, dirs, files in os.walk(downloaded_path):
            for d in dirs:
                if d.lower() == "color":
                    color_dir = Path(root) / d
                    break
            if color_dir:
                break

        # If no 'color' folder, look for directory with many subdirectories
        if color_dir is None:
            for item in downloaded_path.rglob("*"):
                if item.is_dir():
                    subdirs = [d for d in item.iterdir() if d.is_dir()]
                    if len(subdirs) > 30:  # PlantVillage has 38 classes
                        color_dir = item
                        break

        if color_dir is None:
            print(f"Could not find image directory. Contents:")
            for item in list(downloaded_path.rglob("*"))[:20]:
                print(f"  {item}")
            raise ValueError("Could not locate PlantVillage images")

        # Copy to our data directory
        print(f"\nCopying from {color_dir} to {plantvillage_dir}...")
        plantvillage_dir.mkdir(parents=True, exist_ok=True)
        
        for class_dir in tqdm(list(color_dir.iterdir()), desc="Copying classes"):
            if class_dir.is_dir():
                dest = plantvillage_dir / class_dir.name
                shutil.copytree(class_dir, dest)

        # Print summary
        classes = [d for d in plantvillage_dir.iterdir() if d.is_dir()]
        total_images = sum(len(list(c.glob("*"))) for c in classes)
        print(f"\nPlantVillage dataset ready!")
        print(f"  Location: {plantvillage_dir}")
        print(f"  Classes: {len(classes)}")
        print(f"  Total images: {total_images}")

    except ImportError:
        print("\nkagglehub not installed. Install with: pip install kagglehub")
        print("\nAlternatively, download manually:")
        print("1. Go to: https://www.kaggle.com/datasets/abdallahalidev/plantvillage-dataset")
        print("2. Download and extract to: data/plantvillage/")
        print("3. Ensure structure is: data/plantvillage/<class_name>/<images>")


def download_plantnet_subset(data_dir: Path) -> None:
    """Provide instructions for PlantNet-300K dataset."""
    print("\n" + "=" * 60)
    print("PLANTNET-300K DATASET")
    print("=" * 60)

    plantnet_dir = data_dir / "plantnet"

    if plantnet_dir.exists() and len(list(plantnet_dir.iterdir())) > 0:
        print(f"PlantNet already exists at {plantnet_dir}")
        return

    print("""
PlantNet-300K is a large dataset (~25GB). Options:

OPTION 1: Hugging Face (Recommended for subset)
------------------------------------------------
pip install datasets

from datasets import load_dataset

# Load a subset (e.g., 50k images)
dataset = load_dataset("nelorth/plantnet-300k", split="train[:50000]")

# Save to disk in folder structure
for item in dataset:
    species = item['species']
    # Save image to data/plantnet/{species}/

OPTION 2: Direct Download
-------------------------
Download from: https://zenodo.org/record/5645731

OPTION 3: Oxford Flowers 102 (smaller, for prototyping)
-------------------------------------------------------
import tensorflow_datasets as tfds
dataset = tfds.load('oxford_flowers102', split='train')
""")

    plantnet_dir.mkdir(parents=True, exist_ok=True)
    (plantnet_dir / "README.txt").write_text(
        "Download PlantNet-300K or use Hugging Face. See instructions above."
    )


def verify_dataset(data_dir: Path, dataset_name: str) -> bool:
    """Verify dataset structure."""
    dataset_path = data_dir / dataset_name

    if not dataset_path.exists():
        print(f"❌ {dataset_name} not found at {dataset_path}")
        return False

    classes = [d for d in dataset_path.iterdir() if d.is_dir()]
    if len(classes) == 0:
        print(f"❌ {dataset_name} has no class directories")
        return False

    total_images = 0
    for class_dir in classes:
        images = (
            list(class_dir.glob("*.[jJ][pP][gG]"))
            + list(class_dir.glob("*.[jJ][pP][eE][gG]"))
            + list(class_dir.glob("*.[pP][nN][gG]"))
        )
        total_images += len(images)

    if total_images == 0:
        print(f"❌ {dataset_name} has no images")
        return False

    print(f"✓ {dataset_name}: {len(classes)} classes, {total_images} images")
    return True


def main():
    parser = argparse.ArgumentParser(description="Download plant datasets")
    parser.add_argument(
        "--dataset",
        type=str,
        choices=["plantvillage", "plantnet", "all"],
        default="plantvillage",
        help="Which dataset to download",
    )
    parser.add_argument(
        "--data-dir", type=str, default="data", help="Directory to store datasets"
    )
    args = parser.parse_args()

    data_dir = Path(args.data_dir)
    data_dir.mkdir(parents=True, exist_ok=True)

    if args.dataset in ["plantvillage", "all"]:
        download_plantvillage(data_dir)

    if args.dataset in ["plantnet", "all"]:
        download_plantnet_subset(data_dir)

    # Verify
    print("\n" + "=" * 60)
    print("VERIFICATION")
    print("=" * 60)

    if args.dataset in ["plantvillage", "all"]:
        verify_dataset(data_dir, "plantvillage")

    print("\nDone! Run training with:")
    print("  python scripts/train_disease.py")
    print("  python scripts/train_species.py")


if __name__ == "__main__":
    main()