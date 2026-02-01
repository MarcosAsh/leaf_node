#!/usr/bin/env python3
"""
Quick Training Script - For fast validation and testing
Uses MobileNetV3 with fine-tuning for quick validation.
"""

import os
import json
import shutil
import random
from pathlib import Path
import tensorflow as tf
from tensorflow import keras
from tensorflow.keras import layers

# Paths
DATASET_DIR = Path("/Users/marcosash/leaf_node-2/dataset/processed")
RAW_DIR = Path("/Users/marcosash/leaf_node-2/dataset/raw")
MODELS_DIR = Path("/Users/marcosash/leaf_node-2/models")

# Quick training config
CONFIG = {
    "model_name": "leafnode_quick",
    "input_size": 224,
    "batch_size": 32,
    "epochs": 10,
    "learning_rate": 1e-4,
}


def setup_gpu():
    """Configure GPU."""
    gpus = tf.config.list_physical_devices('GPU')
    if gpus:
        for gpu in gpus:
            tf.config.experimental.set_memory_growth(gpu, True)
        print(f"Using GPU: {gpus[0].name}")
    else:
        print("Using CPU")


def prepare_data():
    """Quick data preparation."""
    print("\nPreparing dataset...")

    # Collect all images
    categories = {}
    for source in RAW_DIR.iterdir():
        if not source.is_dir():
            continue
        for cat_dir in source.iterdir():
            if not cat_dir.is_dir():
                continue
            images = list(cat_dir.glob("*.jpg")) + list(cat_dir.glob("*.png")) + list(cat_dir.glob("*.jpeg"))
            if images:
                cat_name = cat_dir.name
                if cat_name not in categories:
                    categories[cat_name] = []
                categories[cat_name].extend(images)

    total = sum(len(imgs) for imgs in categories.values())
    print(f"Found {total} images in {len(categories)} categories")

    # Filter categories with at least 10 images
    valid_cats = {k: v for k, v in categories.items() if len(v) >= 10}
    print(f"After filtering (min 10): {len(valid_cats)} categories")

    # Show top categories
    for cat, imgs in sorted(valid_cats.items(), key=lambda x: -len(x[1]))[:10]:
        print(f"  {cat}: {len(imgs)}")

    # Create train/val split
    train_dir = DATASET_DIR / "train"
    val_dir = DATASET_DIR / "val"

    for d in [train_dir, val_dir]:
        if d.exists():
            shutil.rmtree(d)
        d.mkdir(parents=True)

    for cat, images in valid_cats.items():
        random.shuffle(images)
        split_idx = int(len(images) * 0.8)

        (train_dir / cat).mkdir(exist_ok=True)
        (val_dir / cat).mkdir(exist_ok=True)

        for img in images[:split_idx]:
            shutil.copy2(img, train_dir / cat / img.name)
        for img in images[split_idx:]:
            shutil.copy2(img, val_dir / cat / img.name)

    train_n = sum(1 for _ in train_dir.rglob("*.*"))
    val_n = sum(1 for _ in val_dir.rglob("*.*"))
    num_classes = len(list(train_dir.iterdir()))

    print(f"\nSplit: {train_n} train, {val_n} val, {num_classes} classes")
    return num_classes


def create_model(num_classes):
    """Create MobileNetV3 model with fine-tuning."""
    print("\nBuilding MobileNetV3 model...")

    # Use functional API for more control
    inputs = keras.Input(shape=(CONFIG["input_size"], CONFIG["input_size"], 3))

    # Preprocessing
    x = layers.Rescaling(1./255)(inputs)

    # Base model - use MobileNetV3Large for better accuracy
    base = keras.applications.MobileNetV3Large(
        include_top=False,
        weights="imagenet",
        input_shape=(CONFIG["input_size"], CONFIG["input_size"], 3),
    )

    # Fine-tune top layers
    base.trainable = True
    # Freeze first 80% of layers
    for layer in base.layers[:int(len(base.layers) * 0.8)]:
        layer.trainable = False

    x = base(x, training=True)
    x = layers.GlobalAveragePooling2D()(x)
    x = layers.Dropout(0.3)(x)
    outputs = layers.Dense(num_classes, activation="softmax")(x)

    model = keras.Model(inputs, outputs)

    model.compile(
        optimizer=keras.optimizers.legacy.Adam(CONFIG["learning_rate"]),
        loss="categorical_crossentropy",
        metrics=["accuracy"]
    )

    trainable = sum(keras.backend.count_params(w) for w in model.trainable_weights)
    total = model.count_params()
    print(f"Parameters: {total:,} total, {trainable:,} trainable")

    return model


def train():
    """Run quick training."""
    print("=" * 50)
    print("QUICK TRAINING - Dataset Validation")
    print("=" * 50)

    setup_gpu()
    num_classes = prepare_data()

    if num_classes < 2:
        print("\nERROR: Need at least 2 classes!")
        print("Run: python scripts/download_plantdoc.py")
        return

    # Load data with augmentation
    img_size = (CONFIG["input_size"], CONFIG["input_size"])

    train_ds = keras.utils.image_dataset_from_directory(
        DATASET_DIR / "train",
        image_size=img_size,
        batch_size=CONFIG["batch_size"],
        label_mode="categorical",
        shuffle=True,
    )

    val_ds = keras.utils.image_dataset_from_directory(
        DATASET_DIR / "val",
        image_size=img_size,
        batch_size=CONFIG["batch_size"],
        label_mode="categorical",
    )

    # Save class names
    class_names = train_ds.class_names
    with open(DATASET_DIR / "class_names.json", "w") as f:
        json.dump(class_names, f, indent=2)

    # Simple augmentation
    augment = keras.Sequential([
        layers.RandomFlip("horizontal"),
        layers.RandomRotation(0.1),
        layers.RandomZoom(0.1),
    ])

    def augment_fn(x, y):
        return augment(x, training=True), y

    AUTOTUNE = tf.data.AUTOTUNE
    train_ds = train_ds.map(augment_fn, num_parallel_calls=AUTOTUNE).prefetch(AUTOTUNE)
    val_ds = val_ds.prefetch(AUTOTUNE)

    # Build and train
    model = create_model(num_classes)

    print(f"\nTraining for {CONFIG['epochs']} epochs...")

    history = model.fit(
        train_ds,
        validation_data=val_ds,
        epochs=CONFIG["epochs"],
        callbacks=[
            keras.callbacks.ReduceLROnPlateau(patience=2, factor=0.5, verbose=1),
        ],
        verbose=1,
    )

    # Results
    final_acc = history.history["val_accuracy"][-1]
    best_acc = max(history.history["val_accuracy"])

    print("\n" + "=" * 50)
    print(f"QUICK VALIDATION COMPLETE")
    print(f"Final Accuracy: {final_acc*100:.1f}%")
    print(f"Best Accuracy: {best_acc*100:.1f}%")
    print("=" * 50)

    # Save model
    MODELS_DIR.mkdir(exist_ok=True)
    model.save(MODELS_DIR / "leafnode_quick.keras")

    # Recommendations
    print("\nNext steps:")
    if best_acc > 0.6:
        print(f"  Dataset validated! Run full training:")
        print(f"  python scripts/train_full.py")
    elif best_acc > 0.3:
        print(f"  Decent start. Consider:")
        print(f"  - Running more epochs")
        print(f"  - Collecting more data")
    else:
        print(f"  Accuracy is low. Check:")
        print(f"  - Label quality")
        print(f"  - Image quality")
        print(f"  - Category balance")

    return best_acc


if __name__ == "__main__":
    train()
