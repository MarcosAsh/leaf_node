#!/usr/bin/env python3
"""
scripts/convert_to_coreml.py
Convert trained TensorFlow models to Core ML format for iOS.

This creates .mlmodel files optimized for Apple Neural Engine.

Usage:
    python scripts/convert_to_coreml.py
    python scripts/convert_to_coreml.py --model disease
    python scripts/convert_to_coreml.py --model species --quantize
"""

import os
import sys
import argparse
import json
from pathlib import Path

import tensorflow as tf
import coremltools as ct
from coremltools.models.neural_network import quantization_utils
import yaml


def load_config(config_path: str = "configs/config.yaml") -> dict:
    with open(config_path, "r") as f:
        return yaml.safe_load(f)


def convert_model(
    keras_model_path: str,
    output_path: str,
    model_info: dict,
    coreml_config: dict,
    quantize: bool = True,
):
    """
    Convert Keras model to Core ML.
    
    Args:
        keras_model_path: Path to .keras model file
        output_path: Output .mlmodel path
        model_info: Model metadata (class names, input size, etc.)
        coreml_config: Core ML settings from config
        quantize: Whether to quantize to float16
    """
    print(f"\nLoading Keras model: {keras_model_path}")
    model = tf.keras.models.load_model(keras_model_path)

    input_size = model_info["input_size"]
    class_names = model_info["class_names"]

    print(f"Input size: {input_size}x{input_size}")
    print(f"Classes: {len(class_names)}")

    # Define input type
    image_input = ct.ImageType(
        name="image",
        shape=(1, input_size, input_size, 3),
        scale=1 / 255.0,  # Normalize to [0, 1]
        color_layout=ct.colorlayout.RGB,
    )

    print("\nConverting to Core ML...")
    mlmodel = ct.convert(
        model,
        inputs=[image_input],
        minimum_deployment_target=ct.target.iOS15,
        compute_units=ct.ComputeUnit.ALL,  # Use Neural Engine when available
    )

    # Add class labels
    labels = class_names
    mlmodel = ct.models.MLModel(
        mlmodel.get_spec(),
        weights_dir=mlmodel.weights_dir,
    )

    # Update output to be a classifier
    spec = mlmodel.get_spec()
    
    # Add classifier config
    ct.utils.rename_feature(spec, "Identity", "classLabelProbs")
    
    # Set up as classifier
    class_labels = labels
    
    # Add metadata
    mlmodel.short_description = model_info.get("model_name", "Plant Classifier")
    mlmodel.author = "Plant Care App"
    mlmodel.license = "MIT"
    mlmodel.version = "1.0"

    # Add class labels as metadata
    spec.description.predictedFeatureName = "classLabel"
    spec.description.predictedProbabilitiesName = "classLabelProbs"

    # Quantize to float16 for smaller model size
    if quantize:
        print("\nQuantizing to float16...")
        mlmodel = quantization_utils.quantize_weights(mlmodel, nbits=16)

    # Save
    print(f"\nSaving to: {output_path}")
    mlmodel.save(output_path)

    # Print model info
    model_size = os.path.getsize(output_path) / (1024 * 1024)
    print(f"Model size: {model_size:.1f} MB")

    return output_path


def convert_disease_model(models_dir: Path, coreml_config: dict, quantize: bool):
    """Convert disease detection model."""
    print("\n" + "=" * 60)
    print("CONVERTING DISEASE DETECTION MODEL")
    print("=" * 60)

    keras_path = models_dir / "disease_best.keras"
    info_path = models_dir / "disease_model_info.json"
    output_path = models_dir / "DiseaseClassifier.mlmodel"

    if not keras_path.exists():
        print(f"Model not found: {keras_path}")
        print("Run: python scripts/train_disease.py first")
        return None

    with open(info_path) as f:
        model_info = json.load(f)

    return convert_model(
        str(keras_path),
        str(output_path),
        model_info,
        coreml_config,
        quantize,
    )


def convert_species_model(models_dir: Path, coreml_config: dict, quantize: bool):
    """Convert species identification model."""
    print("\n" + "=" * 60)
    print("CONVERTING SPECIES IDENTIFICATION MODEL")
    print("=" * 60)

    keras_path = models_dir / "species_best.keras"
    info_path = models_dir / "species_model_info.json"
    output_path = models_dir / "SpeciesClassifier.mlmodel"

    if not keras_path.exists():
        print(f"Model not found: {keras_path}")
        print("Run: python scripts/train_species.py first")
        return None

    with open(info_path) as f:
        model_info = json.load(f)

    return convert_model(
        str(keras_path),
        str(output_path),
        model_info,
        coreml_config,
        quantize,
    )


def create_combined_pipeline(models_dir: Path):
    """
    Create a combined pipeline that runs both models.
    
    Flow:
        Image -> Species Model -> "Tomato"
              -> Disease Model -> "Early Blight" (if diseased)
    """
    print("\n" + "=" * 60)
    print("CREATING COMBINED PIPELINE")
    print("=" * 60)

    # This is more complex and typically done in Swift
    # For now, we'll just note that both models exist
    
    disease_path = models_dir / "DiseaseClassifier.mlmodel"
    species_path = models_dir / "SpeciesClassifier.mlmodel"

    if disease_path.exists() and species_path.exists():
        print("Both models ready for iOS integration!")
        print(f"\n  Disease: {disease_path}")
        print(f"  Species: {species_path}")
        print("\nIn your iOS app, load both models and run them sequentially:")
        print("""
```swift
// Load models
let diseaseModel = try DiseaseClassifier()
let speciesModel = try SpeciesClassifier()

// Classify image
func classifyPlant(image: CGImage) -> (species: String, disease: String?) {
    // Run species classification
    let speciesResult = try speciesModel.prediction(image: image)
    let species = speciesResult.classLabel
    
    // Run disease detection
    let diseaseResult = try diseaseModel.prediction(image: image)
    let disease = diseaseResult.classLabel
    
    // Check if healthy
    let isHealthy = disease.contains("healthy")
    
    return (species, isHealthy ? nil : disease)
}
```
""")
    else:
        print("One or both models missing. Train both first.")


def main():
    parser = argparse.ArgumentParser(description="Convert models to Core ML")
    parser.add_argument("--config", type=str, default="configs/config.yaml")
    parser.add_argument(
        "--model",
        type=str,
        choices=["disease", "species", "all"],
        default="all",
        help="Which model to convert",
    )
    parser.add_argument(
        "--quantize",
        action="store_true",
        default=True,
        help="Quantize to float16 (default: True)",
    )
    parser.add_argument(
        "--no-quantize",
        action="store_true",
        help="Keep full float32 precision",
    )
    args = parser.parse_args()

    config = load_config(args.config)
    coreml_config = config.get("coreml", {})
    models_dir = Path(config["paths"]["models_dir"])

    quantize = not args.no_quantize

    print("=" * 60)
    print("CORE ML MODEL CONVERSION")
    print("=" * 60)
    print(f"Quantize: {quantize}")
    print(f"Output directory: {models_dir}")

    if args.model in ["disease", "all"]:
        convert_disease_model(models_dir, coreml_config, quantize)

    if args.model in ["species", "all"]:
        convert_species_model(models_dir, coreml_config, quantize)

    if args.model == "all":
        create_combined_pipeline(models_dir)

    print("\n" + "=" * 60)
    print("DONE!")
    print("=" * 60)
    print("\nNext steps:")
    print("1. Copy .mlmodel files to your Xcode project")
    print("2. Xcode will automatically generate Swift classes")
    print("3. Use Vision framework for camera integration")
    print("\nSee ios/ directory for Swift integration code (coming next)")


if __name__ == "__main__":
    main()