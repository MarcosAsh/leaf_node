# LeafNode iOS App

Offline plant disease detection and care guide.

## Setup in Xcode

1. Open Xcode and create a new iOS App project:
   - Product Name: **LeafNode**
   - Interface: **SwiftUI**
   - Language: **Swift**
   - Minimum Deployment: **iOS 15.0**

2. Delete the auto-generated ContentView.swift and LeafNodeApp.swift

3. Drag the contents of `LeafNode/` into your Xcode project:
   - All `.swift` files (Models/, Services/, Views/)
   - `Resources/plantcare.sqlite`
   - `Info.plist`

4. Add your trained CoreML models:
   - `DiseaseClassifier.mlmodel` (from `python scripts/convert_to_coreml.py`)
   - Drag into the Xcode project navigator

5. Build and run on a device (camera requires a real device)

## Generating the SQLite database

From the project root:

```bash
# Start PostgreSQL (if adding new data via SQL)
docker compose up -d

# Export to SQLite (reads schema.sql + seed.sql directly)
python scripts/export_to_sqlite.py
```

## Architecture

```
LeafNode/
├── Models/          # Data structs (Plant, Disease, ClassificationResult)
├── Services/
│   ├── DatabaseService.swift    # SQLite queries (bundled DB, no network)
│   ├── PlantClassifier.swift    # CoreML + Vision inference
│   └── CameraService.swift      # Photo picker + camera capture
└── Views/
    ├── DiagnoseTab/  # Camera → classify → show results
    ├── PlantsTab/    # Browse plants + care details
    └── Components/   # CareCard, ConfidenceBadge
```

## No model yet?

The app works without ML models - you can browse the plant database.
The Diagnose tab will show a message asking you to add the model.
