"""
Download and combine multiple plant datasets
"""

import os
import subprocess
import sys
from pathlib import Path

def run(cmd):
    print(f"\n>>> {cmd}")
    subprocess.run(cmd, shell=True, check=True)

def download_plantvillage():
    """PlantVillage - crop diseases (already have this)"""
    if Path('data/plantvillage').exists():
        print("✓ PlantVillage already exists")
        return
    run("python scripts/download_data.py --dataset plantvillage")

def download_plantdoc():
    """PlantDoc - real-world disease photos"""
    output = Path('data/plantdoc')
    if output.exists():
        print("✓ PlantDoc already exists")
        return
    
    print("Downloading PlantDoc...")
    try:
        import kagglehub
        path = kagglehub.dataset_download("vipoooool/new-plant-diseases-dataset")
        # Move to our data folder
        run(f"mv {path}/* data/plantdoc/")
    except Exception as e:
        print(f"PlantDoc download failed: {e}")
        print("You can manually download from: https://www.kaggle.com/datasets/vipoooool/new-plant-diseases-dataset")

def download_houseplants():
    """Houseplant dataset from various sources"""
    output = Path('data/houseplants')
    if output.exists():
        print("✓ Houseplants already exists")
        return
    
    output.mkdir(parents=True, exist_ok=True)
    
    print("Downloading houseplant images...")
    try:
        import kagglehub
        # Common houseplants dataset
        path = kagglehub.dataset_download("kacpergregorowicz/house-plant-species")
        run(f"cp -r {path}/* data/houseplants/")
    except Exception as e:
        print(f"Houseplant download failed: {e}")
        print("Trying alternative...")
        try:
            path = kagglehub.dataset_download("marquis03/plants-classification")
            run(f"cp -r {path}/* data/houseplants/")
        except:
            print("Manual download needed for houseplants")

def download_ip102():
    """IP102 - Pest identification dataset"""
    output = Path('data/ip102')
    if output.exists():
        print("✓ IP102 already exists")
        return
    
    print("Downloading IP102 pest dataset...")
    try:
        import kagglehub
        path = kagglehub.dataset_download("rtlmhjbn/ip02-dataset")
        run(f"mv {path}/* data/ip102/")
    except Exception as e:
        print(f"IP102 download failed: {e}")

def summarize_data():
    """Print summary of all datasets"""
    print("\n" + "="*60)
    print("DATASET SUMMARY")
    print("="*60)
    
    data_dir = Path('data')
    total_images = 0
    total_classes = 0
    
    for dataset in data_dir.iterdir():
        if not dataset.is_dir():
            continue
        
        classes = [d for d in dataset.iterdir() if d.is_dir()]
        images = sum(len(list(c.glob('*'))) for c in classes)
        
        print(f"\n{dataset.name}:")
        print(f"  Classes: {len(classes)}")
        print(f"  Images:  {images}")
        
        total_classes += len(classes)
        total_images += images
    
    print(f"\n{'='*60}")
    print(f"TOTAL: {total_classes} classes, {total_images} images")

def main():
    print("Downloading all plant datasets...")
    
    os.makedirs('data', exist_ok=True)
    
    download_plantvillage()
    download_plantdoc()
    download_houseplants()
    download_ip102()
    
    summarize_data()
    
    print("\n✓ Done! Ready to train.")

if __name__ == '__main__':
    main()
