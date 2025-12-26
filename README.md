# 🌱 Plant Care App - ML Training Pipeline

Open-source plant identification and disease detection for iOS.

**No ads. No subscriptions. No data collection. Works offline.**

## Overview

This repository contains the ML training pipeline for:

1. **Disease Detection** - Identifies plant diseases from leaf photos (PlantVillage dataset)
2. **Species Identification** - Identifies plant species (PlantNet dataset)

Models are trained in TensorFlow and converted to Core ML for on-device inference on iOS.

## Expected Accuracy

| Model | Top-1 Accuracy | Top-5 Accuracy | Model Size |
|-------|---------------|----------------|------------|
| Disease Detection | 95-98% | 99%+ | ~15 MB |
| Species ID | 70-85% | 90-95% | ~20 MB |

## Project Structure

```
plant-care-app/
├── configs/
│   └── config.yaml          # Training configuration
├── data/
│   ├── plantvillage/        # Disease detection dataset
│   └── plantnet/            # Species identification dataset
├── models/
│   ├── disease_best.keras   # Trained disease model
│   ├── species_best.keras   # Trained species model
│   ├── DiseaseClassifier.mlmodel  # iOS-ready disease model
│   └── SpeciesClassifier.mlmodel  # iOS-ready species model
├── scripts/
│   ├── download_data.py     # Dataset downloader
│   ├── train_disease.py     # Disease model training
│   ├── train_species.py     # Species model training
│   └── convert_to_coreml.py # Core ML conversion
├── logs/                    # TensorBoard logs
├── requirements.txt         # Mac dependencies
└── requirements-linux.txt   # Linux dependencies
```

## Quick Start

### 1. Setup Environment

```bash
# Clone the repo
git clone https://github.com/yourusername/plant-care-app.git
cd plant-care-app

# Create virtual environment
python3 -m venv venv
source venv/bin/activate

# Install dependencies
# On Mac (M-series):
pip install -r requirements.txt

# On Linux:
pip install -r requirements-linux.txt
```

### 2. Download Data

```bash
# Download PlantVillage (disease detection)
python scripts/download_data.py --dataset plantvillage

# Download PlantNet info (species identification)
python scripts/download_data.py --dataset plantnet
```

### 3. Train Models

```bash
# Train disease detection (faster, start here)
python scripts/train_disease.py

# Train species identification (takes longer)
python scripts/train_species.py --data-dir data/plantnet
```

### 4. Convert to Core ML

```bash
# Convert both models for iOS
python scripts/convert_to_coreml.py
```

### 5. Integrate with iOS

Copy the `.mlmodel` files from `models/` to your Xcode project.

## Training on Different Hardware

### Mac M-series (M1/M2/M3/M4)

Uses Metal for GPU acceleration. Training times:
- Disease model: 1-2 hours
- Species model: 4-8 hours

```bash
pip install tensorflow-metal
```

### Linux with NVIDIA GPU

```bash
pip install tensorflow[and-cuda]
```

### Linux CPU only (your Arch laptop)

Will work but slower. Consider:
- Reducing batch size: `--batch-size 16`
- Using smaller backbone: `--backbone MobileNetV3Small`
- Training fewer epochs initially: `--epochs 20`

```bash
# Faster training on CPU
python scripts/train_disease.py --batch-size 16 --epochs 30
```

### Intel Arc / NPU

TensorFlow doesn't fully support Intel Arc yet. Options:
1. Use CPU (slower but works)
2. Use OpenVINO for Intel optimization (more setup)
3. Train on cloud (Colab, Kaggle)

## Configuration

Edit `configs/config.yaml` to customize:

```yaml
disease_model:
  backbone: "EfficientNetB0"  # or MobileNetV3Large for speed
  input_size: 224
  training:
    batch_size: 32
    epochs: 50
    learning_rate: 0.001
```

## Monitoring Training

TensorBoard logs are saved to `logs/`. View them:

```bash
tensorboard --logdir logs
```

## Model Details

### Disease Detection

- **Backbone**: EfficientNetB0 (pretrained on ImageNet)
- **Dataset**: PlantVillage (55,000 images, 38 classes)
- **Classes**: Various diseases across 14 plant species
- **Training**: Transfer learning with fine-tuning

### Species Identification

- **Backbone**: EfficientNetB2 (larger for harder task)
- **Dataset**: PlantNet-300K subset
- **Classes**: 100-300 species (configurable)
- **Training**: Heavy augmentation, class balancing

## iOS Integration

After conversion, you'll have:
- `DiseaseClassifier.mlmodel`
- `SpeciesClassifier.mlmodel`

Basic Swift usage:

```swift
import CoreML
import Vision

class PlantClassifier {
    let diseaseModel = try! DiseaseClassifier()
    let speciesModel = try! SpeciesClassifier()
    
    func classify(image: CGImage) -> (species: String, disease: String?) {
        // Create Vision request
        let request = VNCoreMLRequest(model: try! VNCoreMLModel(for: speciesModel.model))
        
        // Run inference
        let handler = VNImageRequestHandler(cgImage: image)
        try! handler.perform([request])
        
        // Get results
        let results = request.results as! [VNClassificationObservation]
        return (results[0].identifier, nil)
    }
}
```

## Contributing

Contributions welcome! Areas where help is needed:

- [ ] More plant species in training data
- [ ] Better disease detection for rare diseases
- [ ] Android port (TensorFlow Lite)
- [ ] Translations for plant care database
- [ ] Real-world testing and feedback

## License

GPL-3.0 - Keep it open source.

## Acknowledgments

- PlantVillage dataset (CC0)
- PlantNet-300K dataset
- TensorFlow and Core ML teams