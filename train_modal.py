import modal
import os

app = modal.App("plant-disease-training")

image = (
    modal.Image.debian_slim(python_version="3.11")
    .pip_install(
        "tensorflow",
        "numpy",
        "pandas",
        "pillow",
        "scikit-learn",
        "pyyaml",
        "tqdm",
        "kagglehub",
    )
    .add_local_dir("scripts", remote_path="/root/app/scripts")
    .add_local_dir("configs", remote_path="/root/app/configs")
)

volume = modal.Volume.from_name("plant-data", create_if_missing=True)

@app.function(
    image=image,
    gpu="A10G",  # Faster GPU
    timeout= 32000,  
    volumes={"/data": volume},
)
def train():
    import subprocess
    import sys
    import shutil
    
    os.chdir("/root/app")
    os.makedirs("models", exist_ok=True)
    os.makedirs("data", exist_ok=True)
    
    # Data already on volume from last run
    if os.path.exists("/data/plantvillage"):
        print("Dataset found on volume, creating symlink...")
        if not os.path.exists("data/plantvillage"):
            os.symlink("/data/plantvillage", "data/plantvillage")
    else:
        print("Downloading PlantVillage dataset...")
        subprocess.run([sys.executable, "scripts/download_data.py", "--dataset", "plantvillage"], check=True)
        shutil.copytree("data/plantvillage", "/data/plantvillage")
    
    # Train - fewer epochs since we're already at 95%
    print("Starting training...")
    subprocess.run([
        sys.executable, "scripts/train_disease.py",
        "--batch-size", "64",
        "--epochs", "30"
    ], check=True)
    
    # Save model to volume
    shutil.copy("models/disease_best.keras", "/data/disease_best.keras")
    volume.commit()
    print("Done! Model saved to volume.")

@app.local_entrypoint()
def main():
    train.remote()