#!/usr/bin/env python3
"""
Custom Plant Disease Model Training
Optimized for houseplants and garden plants.
"""

import os
import json
import shutil
from pathlib import Path
from datetime import datetime
import numpy as np
import tensorflow as tf
from tensorflow import keras
from tensorflow.keras import layers, callbacks, mixed_precision
from sklearn.model_selection import train_test_split
from sklearn.utils.class_weight import compute_class_weight
from collections import Counter
import matplotlib.pyplot as plt

# Paths
DATASET_DIR = Path("/Users/marcosash/leaf_node-2/dataset/processed")
RAW_DIR = Path("/Users/marcosash/leaf_node-2/dataset/raw")
MODELS_DIR = Path("/Users/marcosash/leaf_node-2/models")
LOGS_DIR = Path("/Users/marcosash/leaf_node-2/logs")

# Training configuration
CONFIG = {
    "model_name": "leafnode_houseplant_v1",
    "base_model": "EfficientNetV2S",  # Options: EfficientNetV2S, EfficientNetV2M, MobileNetV3Large
    "input_size": 384,
    "batch_size": 32,
    "epochs": 50,
    "initial_lr": 1e-4,
    "min_lr": 1e-7,
    "weight_decay": 0.01,
    "label_smoothing": 0.1,
    "dropout_rate": 0.3,
    "min_samples_per_class": 50,  # Minimum images per class
    "val_split": 0.15,
    "test_split": 0.15,
}


def setup_gpu():
    """Configure GPU settings."""
    print("Setting up GPU...")

    gpus = tf.config.list_physical_devices('GPU')
    if gpus:
        print(f"Found {len(gpus)} GPU(s)")
        for gpu in gpus:
            tf.config.experimental.set_memory_growth(gpu, True)
            print(f"  - {gpu.name}")
    else:
        print("No GPU found, using CPU")

    # Enable mixed precision for faster training on supported GPUs
    # Disabled for MPS (Apple Silicon) as it can cause issues
    if gpus and 'GPU:0' in str(gpus[0]):
        try:
            mixed_precision.set_global_policy('mixed_float16')
            print("Enabled mixed precision training")
        except Exception as e:
            print(f"Mixed precision not available: {e}")


def prepare_dataset():
    """Prepare dataset from raw collected images."""
    print("\n" + "=" * 60)
    print("Preparing Dataset")
    print("=" * 60)

    # Collect all images from raw directories
    all_images = []
    categories = set()

    for source_dir in RAW_DIR.iterdir():
        if not source_dir.is_dir():
            continue

        for category_dir in source_dir.iterdir():
            if not category_dir.is_dir():
                continue

            category = category_dir.name

            # Skip categories with too few images
            images = list(category_dir.glob("*.[jJ][pP][gG]")) + \
                     list(category_dir.glob("*.[pP][nN][gG]"))

            for img_path in images:
                all_images.append({
                    "path": str(img_path),
                    "category": category
                })
                categories.add(category)

    print(f"Found {len(all_images)} images in {len(categories)} categories")

    # Count per category
    category_counts = Counter([img["category"] for img in all_images])
    print("\nCategory distribution:")
    for cat, count in sorted(category_counts.items(), key=lambda x: -x[1]):
        status = "✓" if count >= CONFIG["min_samples_per_class"] else "⚠ (low)"
        print(f"  {cat}: {count} {status}")

    # Filter out categories with too few samples
    valid_categories = {cat for cat, count in category_counts.items()
                       if count >= CONFIG["min_samples_per_class"]}

    filtered_images = [img for img in all_images if img["category"] in valid_categories]

    print(f"\nAfter filtering: {len(filtered_images)} images in {len(valid_categories)} categories")

    # Create class index
    class_names = sorted(valid_categories)
    class_to_idx = {name: idx for idx, name in enumerate(class_names)}

    # Split dataset
    train_images, temp_images = train_test_split(
        filtered_images,
        test_size=CONFIG["val_split"] + CONFIG["test_split"],
        stratify=[img["category"] for img in filtered_images],
        random_state=42
    )

    val_images, test_images = train_test_split(
        temp_images,
        test_size=CONFIG["test_split"] / (CONFIG["val_split"] + CONFIG["test_split"]),
        stratify=[img["category"] for img in temp_images],
        random_state=42
    )

    print(f"\nSplit: {len(train_images)} train, {len(val_images)} val, {len(test_images)} test")

    # Copy images to processed directory structure
    for split_name, split_images in [("train", train_images), ("val", val_images), ("test", test_images)]:
        split_dir = DATASET_DIR / split_name

        # Clear existing
        if split_dir.exists():
            shutil.rmtree(split_dir)

        for img_info in split_images:
            category = img_info["category"]
            src_path = Path(img_info["path"])

            dest_dir = split_dir / category
            dest_dir.mkdir(parents=True, exist_ok=True)

            dest_path = dest_dir / src_path.name
            shutil.copy2(src_path, dest_path)

    # Save class names
    class_names_file = DATASET_DIR / "class_names.json"
    with open(class_names_file, 'w') as f:
        json.dump(class_names, f, indent=2)

    return class_names


def create_data_augmentation():
    """Create data augmentation pipeline."""
    return keras.Sequential([
        layers.RandomRotation(0.1),
        layers.RandomZoom(0.1),
        layers.RandomFlip("horizontal"),
        layers.RandomContrast(0.1),
        layers.RandomBrightness(0.1),
    ], name="augmentation")


def create_datasets(class_names):
    """Create TensorFlow datasets with augmentation."""
    print("\n" + "=" * 60)
    print("Creating Data Pipelines")
    print("=" * 60)

    img_size = (CONFIG["input_size"], CONFIG["input_size"])

    # Load datasets
    train_ds = keras.utils.image_dataset_from_directory(
        DATASET_DIR / "train",
        image_size=img_size,
        batch_size=CONFIG["batch_size"],
        label_mode="categorical",
        shuffle=True,
        seed=42,
    )

    val_ds = keras.utils.image_dataset_from_directory(
        DATASET_DIR / "val",
        image_size=img_size,
        batch_size=CONFIG["batch_size"],
        label_mode="categorical",
        shuffle=False,
    )

    test_ds = keras.utils.image_dataset_from_directory(
        DATASET_DIR / "test",
        image_size=img_size,
        batch_size=CONFIG["batch_size"],
        label_mode="categorical",
        shuffle=False,
    )

    # Compute class weights for imbalanced data
    train_labels = []
    for _, labels in train_ds.unbatch():
        train_labels.append(np.argmax(labels.numpy()))

    class_weights = compute_class_weight(
        'balanced',
        classes=np.unique(train_labels),
        y=train_labels
    )
    class_weight_dict = dict(enumerate(class_weights))

    print(f"Class weights computed for {len(class_weight_dict)} classes")

    # Data augmentation
    augmentation = create_data_augmentation()

    # Preprocessing for EfficientNet (expects [0, 255] input)
    def preprocess_train(images, labels):
        images = augmentation(images, training=True)
        return images, labels

    def preprocess_val(images, labels):
        return images, labels

    # Apply preprocessing
    AUTOTUNE = tf.data.AUTOTUNE

    train_ds = train_ds.map(preprocess_train, num_parallel_calls=AUTOTUNE)
    train_ds = train_ds.prefetch(AUTOTUNE)

    val_ds = val_ds.map(preprocess_val, num_parallel_calls=AUTOTUNE)
    val_ds = val_ds.prefetch(AUTOTUNE)

    test_ds = test_ds.prefetch(AUTOTUNE)

    return train_ds, val_ds, test_ds, class_weight_dict


def build_model(num_classes):
    """Build the model with EfficientNetV2 backbone."""
    print("\n" + "=" * 60)
    print("Building Model")
    print("=" * 60)

    img_size = CONFIG["input_size"]

    # Input
    inputs = keras.Input(shape=(img_size, img_size, 3))

    # Preprocessing layer (built into EfficientNetV2)
    x = layers.Rescaling(1./255)(inputs)

    # Base model
    if CONFIG["base_model"] == "EfficientNetV2S":
        base_model = keras.applications.EfficientNetV2S(
            include_top=False,
            weights="imagenet",
            input_shape=(img_size, img_size, 3),
            include_preprocessing=False,
        )
    elif CONFIG["base_model"] == "EfficientNetV2M":
        base_model = keras.applications.EfficientNetV2M(
            include_top=False,
            weights="imagenet",
            input_shape=(img_size, img_size, 3),
            include_preprocessing=False,
        )
    else:  # MobileNetV3Large
        base_model = keras.applications.MobileNetV3Large(
            include_top=False,
            weights="imagenet",
            input_shape=(img_size, img_size, 3),
            include_preprocessing=False,
        )

    # Freeze base model initially
    base_model.trainable = False

    x = base_model(x, training=False)

    # Classification head
    x = layers.GlobalAveragePooling2D()(x)
    x = layers.BatchNormalization()(x)
    x = layers.Dropout(CONFIG["dropout_rate"])(x)
    x = layers.Dense(512, activation="relu")(x)
    x = layers.BatchNormalization()(x)
    x = layers.Dropout(CONFIG["dropout_rate"])(x)

    # Output with label smoothing built into loss
    outputs = layers.Dense(num_classes, activation="softmax")(x)

    model = keras.Model(inputs, outputs)

    print(f"Base model: {CONFIG['base_model']}")
    print(f"Total parameters: {model.count_params():,}")
    print(f"Trainable parameters: {sum(tf.keras.backend.count_params(w) for w in model.trainable_weights):,}")

    return model, base_model


def create_callbacks(model_name):
    """Create training callbacks."""
    LOGS_DIR.mkdir(parents=True, exist_ok=True)
    MODELS_DIR.mkdir(parents=True, exist_ok=True)

    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")

    return [
        # Save best model
        callbacks.ModelCheckpoint(
            str(MODELS_DIR / f"{model_name}_best.keras"),
            monitor="val_accuracy",
            save_best_only=True,
            mode="max",
            verbose=1,
        ),

        # Learning rate reduction
        callbacks.ReduceLROnPlateau(
            monitor="val_loss",
            factor=0.5,
            patience=3,
            min_lr=CONFIG["min_lr"],
            verbose=1,
        ),

        # Early stopping
        callbacks.EarlyStopping(
            monitor="val_accuracy",
            patience=10,
            restore_best_weights=True,
            verbose=1,
        ),

        # TensorBoard logging
        callbacks.TensorBoard(
            log_dir=str(LOGS_DIR / f"{model_name}_{timestamp}"),
            histogram_freq=1,
        ),

        # CSV logging
        callbacks.CSVLogger(
            str(LOGS_DIR / f"{model_name}_{timestamp}.csv"),
        ),
    ]


def train_model(model, base_model, train_ds, val_ds, class_weights, class_names):
    """Two-stage training: frozen base, then fine-tuning."""
    print("\n" + "=" * 60)
    print("Stage 1: Training Classification Head")
    print("=" * 60)

    model_name = CONFIG["model_name"]

    # Compile for stage 1
    model.compile(
        optimizer=keras.optimizers.AdamW(
            learning_rate=CONFIG["initial_lr"],
            weight_decay=CONFIG["weight_decay"],
        ),
        loss=keras.losses.CategoricalCrossentropy(
            label_smoothing=CONFIG["label_smoothing"]
        ),
        metrics=["accuracy"],
    )

    # Stage 1: Train only the head
    stage1_epochs = min(10, CONFIG["epochs"] // 3)
    history1 = model.fit(
        train_ds,
        epochs=stage1_epochs,
        validation_data=val_ds,
        class_weight=class_weights,
        callbacks=create_callbacks(f"{model_name}_stage1"),
    )

    print("\n" + "=" * 60)
    print("Stage 2: Fine-tuning Full Model")
    print("=" * 60)

    # Unfreeze base model
    base_model.trainable = True

    # Freeze early layers (keep first 50% frozen for stability)
    num_layers = len(base_model.layers)
    freeze_until = int(num_layers * 0.5)

    for layer in base_model.layers[:freeze_until]:
        layer.trainable = False

    print(f"Unfroze {num_layers - freeze_until}/{num_layers} layers")
    print(f"Trainable parameters: {sum(tf.keras.backend.count_params(w) for w in model.trainable_weights):,}")

    # Recompile with lower learning rate
    model.compile(
        optimizer=keras.optimizers.AdamW(
            learning_rate=CONFIG["initial_lr"] / 10,
            weight_decay=CONFIG["weight_decay"],
        ),
        loss=keras.losses.CategoricalCrossentropy(
            label_smoothing=CONFIG["label_smoothing"]
        ),
        metrics=["accuracy"],
    )

    # Stage 2: Fine-tune
    history2 = model.fit(
        train_ds,
        epochs=CONFIG["epochs"],
        initial_epoch=stage1_epochs,
        validation_data=val_ds,
        class_weight=class_weights,
        callbacks=create_callbacks(f"{model_name}_stage2"),
    )

    return model, history1, history2


def evaluate_and_save(model, test_ds, class_names):
    """Evaluate model and save artifacts."""
    print("\n" + "=" * 60)
    print("Evaluation")
    print("=" * 60)

    # Evaluate
    results = model.evaluate(test_ds, verbose=1)
    print(f"\nTest accuracy: {results[1]*100:.2f}%")
    print(f"Test loss: {results[0]:.4f}")

    # Save final model
    model_name = CONFIG["model_name"]
    final_model_path = MODELS_DIR / f"{model_name}_final.keras"
    model.save(final_model_path)
    print(f"\nModel saved to: {final_model_path}")

    # Save model info
    model_info = {
        "name": model_name,
        "version": "1.0",
        "input_size": CONFIG["input_size"],
        "num_classes": len(class_names),
        "class_names": class_names,
        "test_accuracy": float(results[1]),
        "test_loss": float(results[0]),
        "config": CONFIG,
        "trained_at": datetime.now().isoformat(),
    }

    info_path = MODELS_DIR / f"{model_name}_info.json"
    with open(info_path, 'w') as f:
        json.dump(model_info, f, indent=2)

    print(f"Model info saved to: {info_path}")

    return results


def main():
    """Main training pipeline."""
    print("=" * 60)
    print("LeafNode Custom Model Training")
    print("=" * 60)
    print(f"Configuration: {json.dumps(CONFIG, indent=2)}")

    # Setup
    setup_gpu()

    # Prepare dataset
    class_names = prepare_dataset()
    num_classes = len(class_names)

    if num_classes < 2:
        print("\nError: Need at least 2 classes to train. Collect more data first.")
        return

    # Create data pipelines
    train_ds, val_ds, test_ds, class_weights = create_datasets(class_names)

    # Build model
    model, base_model = build_model(num_classes)

    # Train
    model, history1, history2 = train_model(
        model, base_model, train_ds, val_ds, class_weights, class_names
    )

    # Evaluate and save
    evaluate_and_save(model, test_ds, class_names)

    print("\n" + "=" * 60)
    print("Training Complete!")
    print("=" * 60)
    print(f"\nNext steps:")
    print("1. Review model performance in TensorBoard")
    print("2. Convert to CoreML: python scripts/convert_to_coreml.py")
    print("3. Copy CoreML model to iOS app")


if __name__ == "__main__":
    main()
