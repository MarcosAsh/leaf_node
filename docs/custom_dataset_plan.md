# LeafNode Custom Dataset Plan

## Goal
Build a disease detection model focused on **houseplants and garden plants** (not agricultural crops).

## Target Plants (100 species)

### Houseplants (50)
1. Pothos (Epipremnum aureum)
2. Monstera deliciosa
3. Snake plant (Sansevieria)
4. Peace lily (Spathiphyllum)
5. Fiddle leaf fig (Ficus lyrata)
6. Rubber plant (Ficus elastica)
7. Spider plant (Chlorophytum comosum)
8. ZZ plant (Zamioculcas zamiifolia)
9. Philodendron (various)
10. Chinese evergreen (Aglaonema)
11. Dracaena (various)
12. Aloe vera
13. Jade plant (Crassula ovata)
14. Boston fern (Nephrolepis exaltata)
15. Calathea (various)
16. Croton (Codiaeum variegatum)
17. Dieffenbachia
18. English ivy (Hedera helix)
19. Palm varieties (Areca, Parlor, Majesty)
20. Orchid (Phalaenopsis)
21. African violet (Saintpaulia)
22. Begonia
23. Anthurium
24. Bird of paradise (Strelitzia)
25. String of pearls (Senecio rowleyanus)
26. Peperomia
27. Pilea peperomioides
28. Hoya
29. Alocasia
30. Maranta (Prayer plant)
31. Schefflera
32. Yucca
33. Cast iron plant (Aspidistra)
34. Nerve plant (Fittonia)
35. Polka dot plant (Hypoestes)
36. Cyclamen
37. Bromeliad
38. Air plants (Tillandsia)
39. Succulents (Echeveria, Sedum, etc.)
40. Cactus varieties
41. Christmas cactus (Schlumbergera)
42. Crown of thorns (Euphorbia milii)
43. Ponytail palm (Beaucarnea)
44. Norfolk Island pine
45. Bamboo palm
46. Money tree (Pachira aquatica)
47. Umbrella plant
48. Wandering Jew (Tradescantia)
49. Coleus
50. Caladium

### Garden Plants (50)
1. Rose
2. Hydrangea
3. Tomato
4. Pepper
5. Basil
6. Mint
7. Lavender
8. Petunia
9. Marigold
10. Zinnia
11. Impatiens
12. Geranium
13. Hostas
14. Daylily
15. Hibiscus
16. Azalea
17. Rhododendron
18. Boxwood
19. Holly
20. Camellia
21. Gardenia
22. Jasmine
23. Clematis
24. Wisteria
25. Bougainvillea
26. Fuchsia
27. Dahlia
28. Chrysanthemum
29. Sunflower
30. Coneflower (Echinacea)
31. Black-eyed Susan
32. Salvia
33. Snapdragon
34. Pansy
35. Viola
36. Strawberry
37. Blueberry
38. Raspberry
39. Cucumber
40. Zucchini
41. Lettuce
42. Kale
43. Spinach
44. Herbs (rosemary, thyme, oregano)
45. Squash
46. Bean
47. Pea
48. Carrot
49. Radish
50. Onion

## Target Conditions (20 categories)

### Diseases
1. Powdery mildew
2. Downy mildew
3. Leaf spot (bacterial)
4. Leaf spot (fungal)
5. Root rot
6. Botrytis (gray mold)
7. Anthracnose
8. Rust
9. Black spot
10. Sooty mold

### Pests
11. Spider mites
12. Mealybugs
13. Scale insects
14. Aphids
15. Whiteflies
16. Thrips
17. Fungus gnats

### Environmental Issues
18. Overwatering
19. Underwatering
20. Nutrient deficiency (yellowing)
21. Sunburn
22. Frost damage

### Healthy
23. Healthy plant (baseline)

## Data Collection Strategy

### Phase 1: Automated Collection

#### iNaturalist API
```python
# Search for observations with quality grade "research"
# Filter by taxon and annotation (disease/pest observations)
# ~500-1000 images per condition
```

#### PlantDoc Dataset
- Download from: https://github.com/pratikkayal/PlantDoc-Dataset
- 2,598 images across 27 classes
- Supplement with our target species

#### Kaggle Datasets
- New Plant Diseases Dataset
- Plant Pathology datasets
- Houseplant health datasets

### Phase 2: Web Scraping (with attribution)

#### University Extension Services
- Penn State Extension
- UC Davis Plant Pathology
- Cornell Plant Disease Diagnostic Clinic
- University of Florida IFAS

#### Garden Forums (with permission)
- Reddit r/plantclinic (ask permission)
- Garden Web forums
- iNaturalist Creative Commons images

### Phase 3: Manual Curation

1. Review all collected images
2. Remove duplicates
3. Verify labels with expert sources
4. Balance dataset (min 200 images per class)
5. Split: 70% train, 15% validation, 15% test

## Data Pipeline

```
/Users/marcosash/leaf_node-2/
├── dataset/
│   ├── raw/                    # Original downloaded images
│   │   ├── inaturalist/
│   │   ├── plantdoc/
│   │   ├── web_scraped/
│   │   └── manual/
│   ├── processed/              # Cleaned, resized, augmented
│   │   ├── train/
│   │   │   ├── powdery_mildew/
│   │   │   ├── root_rot/
│   │   │   ├── spider_mites/
│   │   │   └── healthy/
│   │   ├── val/
│   │   └── test/
│   └── metadata/
│       ├── labels.csv
│       ├── sources.csv         # Attribution tracking
│       └── plant_taxonomy.json
```

## Model Architecture

### Option A: Fine-tune EfficientNetV2 (recommended)
- Pre-trained on ImageNet
- Add custom classification head
- Progressive unfreezing

### Option B: Vision Transformer (ViT)
- Better for diverse image styles
- Requires more data

### Option C: Ensemble
- Combine multiple models
- Higher accuracy, larger size

## Training Configuration

```python
{
    "model": "EfficientNetV2-S",
    "input_size": 384,
    "batch_size": 32,
    "epochs": 50,
    "optimizer": "AdamW",
    "learning_rate": 1e-4,
    "weight_decay": 0.01,
    "augmentation": {
        "rotation": 30,
        "flip": "horizontal",
        "color_jitter": 0.2,
        "cutout": True
    },
    "class_weights": "balanced"
}
```

## Timeline

- Week 1: Set up data collection pipeline, download existing datasets
- Week 2: iNaturalist API scraping, web scraping
- Week 3: Manual curation and labeling
- Week 4: Train and evaluate model
- Week 5: Convert to CoreML, integrate into app

## Next Steps

1. [ ] Set up iNaturalist API access
2. [ ] Download PlantDoc dataset
3. [ ] Create web scraping scripts
4. [ ] Build data validation pipeline
5. [ ] Start training with initial dataset
