# LeafNode

AI-powered plant disease detection for houseplants and garden plants.

**No ads. No subscriptions. No data collection. Works offline.**

## Features

- **Disease Detection** - ML-powered diagnosis from leaf photos
- **My Garden** - Track your plants and their health
- **Care Reminders** - Notifications for watering, fertilizing
- **Treatment Tracker** - Log treatments and track recovery
- **Weather Integration** - Care tips based on local weather (cached offline)
- **Plant Encyclopedia** - Browse plants and common diseases
- **Disease Mind Map** - Visual disease exploration

## Screenshots

*Coming soon*

## Project Structure

```
leaf_node-2/
├── ios/LeafNode/           # iOS app (SwiftUI)
├── scripts/
│   ├── train_quick.py      # Fast validation (~5 min)
│   ├── train_full.py       # Production training (~2 hrs)
│   ├── convert_to_coreml.py
│   ├── collect_inaturalist.py
│   ├── download_plantdoc.py
│   └── fetch_plant_data.py
├── models/                 # Trained models (gitignored)
├── dataset/                # Training data (gitignored)
└── database/               # Plant database utilities
```

## Quick Start

### 1. Setup

```bash
python -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

### 2. Collect Data

```bash
# Download PlantDoc dataset (~2,500 images)
python scripts/download_plantdoc.py

# Collect from iNaturalist (optional, ~3,000+ images)
python scripts/collect_inaturalist.py

# Build plant taxonomy database
python scripts/fetch_plant_data.py
```

### 3. Train

```bash
# Quick test (5 epochs, validate dataset works)
python scripts/train_quick.py

# Full training (40 epochs, production model)
python scripts/train_full.py
```

### 4. Convert & Deploy

```bash
# Convert to CoreML for iOS
python scripts/convert_to_coreml.py

# Copy to iOS app
cp models/leafnode_v1.mlmodel ios/LeafNode/LeafNode/Models/
```

### 5. Build iOS App

Open `ios/LeafNode/LeafNode.xcodeproj` in Xcode and run.

## Model

| Model | Architecture | Input | Target Accuracy |
|-------|-------------|-------|-----------------|
| Disease Detection | EfficientNetV2-S | 384x384 | 90%+ |

### Target Categories

**Diseases**: Powdery mildew, root rot, leaf spot, rust, botrytis, anthracnose...

**Pests**: Spider mites, mealybugs, aphids, scale, whiteflies, thrips...

**Environmental**: Overwatering, underwatering, sunburn, nutrient deficiency...

## Data Sources

- [PlantDoc Dataset](https://github.com/pratikkayal/PlantDoc-Dataset) - CC-BY-SA
- [iNaturalist](https://www.inaturalist.org/) - Research-grade observations
- [POWO](https://powo.science.kew.org/) - Plant taxonomy (Kew Gardens)
- [USDA Plants](https://plants.usda.gov/) - US plant database

## Requirements

- Python 3.10+
- TensorFlow 2.15+ (with Metal for Apple Silicon)
- Xcode 15+
- iOS 16+

## Hardware

Tested on:
- Mac Mini M4 (training: ~10 min/epoch)
- Apple Silicon Macs with Metal acceleration

## License

MIT

## Links

- [GitHub](https://github.com/MarcosAsh/leaf_node)
- [Report Issues](https://github.com/MarcosAsh/leaf_node/issues)
