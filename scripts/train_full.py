#!/usr/bin/env python3
"""
Full Training Script - Production quality model
Uses EfficientNetV2 with progressive unfreezing, data augmentation, and class balancing.
"""

import os
import json
import shutil
from pathlib import Path
from datetime import datetime
import numpy as np
import tensorflow as tf
from tensorflow import keras
from tensorflow.keras import layers, callbacks
from sklearn.utils.class_weight import compute_class_weight
from collections import Counter

# Paths
DATASET_DIR = Path("/Users/marcosash/leaf_node-2/dataset/processed")
RAW_DIR = Path("/Users/marcosash/leaf_node-2/dataset/raw")
MODELS_DIR = Path("/Users/marcosash/leaf_node-2/models")
LOGS_DIR = Path("/Users/marcosash/leaf_node-2/logs")

# Production training config
CONFIG = {
    "model_name": "leafnode_v1",
    "input_size": 384,
    "batch_size": 32,
    "epochs_stage1": 10,   # Frozen base
    "epochs_stage2": 30,   # Fine-tuning
    "initial_lr": 1e-3,
    "finetune_lr": 1e-5,
    "min_samples_per_class": 20,
    "dropout": 0.3,
    "label_smoothing": 0.1,
}


def setup_gpu():
    """Configure GPU with memory growth."""
    gpus = tf.config.list_physical_devices('GPU')
    if gpus:
        for gpu in gpus:
            tf.config.experimental.set_memory_growth(gpu, True)
        print(f"GPU: {gpus[0].name}")
    return bool(gpus)


def prepare_dataset():
    """Prepare and validate dataset with proper splits."""
    print("\n" + "=" * 50)
    print("Preparing Dataset")
    print("=" * 50)

    import random

    # Collect all images
    all_images = []
    for source in RAW_DIR.iterdir():
        if not source.is_dir():
            continue
        for cat_dir in source.iterdir():
            if not cat_dir.is_dir():
                continue
            for img in cat_dir.glob("*"):
                if img.suffix.lower() in [".jpg", ".jpeg", ".png"]:
                    all_images.append({"path": img, "category": cat_dir.name})

    # Count by category
    counts = Counter(img["category"] for img in all_images)
    print(f"Total images: {len(all_images)}")
    print(f"Categories: {len(counts)}")

    # Filter low-count categories
    valid_cats = {c for c, n in counts.items() if n >= CONFIG["min_samples_per_class"]}
    filtered = [img for img in all_images if img["category"] in valid_cats]

    print(f"After filtering (min {CONFIG['min_samples_per_class']}): {len(filtered)} images, {len(valid_cats)} categories")

    # Show top categories
    print("\nTop categories:")
    for cat, count in counts.most_common(15):
        status = "✓" if cat in valid_cats else "✗"
        print(f"  {status} {cat}: {count}")

    # Create stratified split
    train_dir = DATASET_DIR / "train"
    val_dir = DATASET_DIR / "val"
    test_dir = DATASET_DIR / "test"

    for d in [train_dir, val_dir, test_dir]:
        if d.exists():
            shutil.rmtree(d)
        d.mkdir(parents=True)

    # Group by category
    by_cat = {}
    for img in filtered:
        cat = img["category"]
        if cat not in by_cat:
            by_cat[cat] = []
        by_cat[cat].append(img["path"])

    # Split each category 70/15/15
    for cat, images in by_cat.items():
        random.shuffle(images)
        n = len(images)
        train_end = int(n * 0.7)
        val_end = int(n * 0.85)

        (train_dir / cat).mkdir(exist_ok=True)
        (val_dir / cat).mkdir(exist_ok=True)
        (test_dir / cat).mkdir(exist_ok=True)

        for img in images[:train_end]:
            shutil.copy2(img, train_dir / cat / img.name)
        for img in images[train_end:val_end]:
            shutil.copy2(img, val_dir / cat / img.name)
        for img in images[val_end:]:
            shutil.copy2(img, test_dir / cat / img.name)

    # Final counts
    train_n = sum(1 for _ in train_dir.rglob("*.*"))
    val_n = sum(1 for _ in val_dir.rglob("*.*"))
    test_n = sum(1 for _ in test_dir.rglob("*.*"))

    print(f"\nSplit: {train_n} train / {val_n} val / {test_n} test")

    return len(valid_cats)


def create_augmentation():
    """Data augmentation for training."""
    return keras.Sequential([
        layers.RandomRotation(0.15),
        layers.RandomZoom(0.15),
        layers.RandomFlip("horizontal"),
        layers.RandomContrast(0.1),
        layers.RandomBrightness(0.1),
    ])


def create_model(num_classes):
    """Create EfficientNetV2 model."""
    print("\nBuilding EfficientNetV2-S model...")

    inputs = keras.Input(shape=(CONFIG["input_size"], CONFIG["input_size"], 3))

    # Preprocessing
    x = layers.Rescaling(1./255)(inputs)

    # Base model
    base = keras.applications.EfficientNetV2S(
        include_top=False,
        weights="imagenet",
        input_shape=(CONFIG["input_size"], CONFIG["input_size"], 3),
    )
    base.trainable = False

    x = base(x, training=False)

    # Head
    x = layers.GlobalAveragePooling2D()(x)
    x = layers.BatchNormalization()(x)
    x = layers.Dropout(CONFIG["dropout"])(x)
    x = layers.Dense(256, activation="relu")(x)
    x = layers.BatchNormalization()(x)
    x = layers.Dropout(CONFIG["dropout"])(x)
    outputs = layers.Dense(num_classes, activation="softmax")(x)

    model = keras.Model(inputs, outputs)

    print(f"Parameters: {model.count_params():,}")
    print(f"Trainable: {sum(keras.backend.count_params(w) for w in model.trainable_weights):,}")

    return model, base


def get_class_weights(train_ds):
    """Compute balanced class weights."""
    labels = []
    for _, y in train_ds.unbatch():
        labels.append(np.argmax(y.numpy()))

    weights = compute_class_weight("balanced", classes=np.unique(labels), y=labels)
    return dict(enumerate(weights))


def train():
    """Two-stage training pipeline."""
    print("=" * 50)
    print("FULL TRAINING - Production Model")
    print("=" * 50)
    print(f"Config: {json.dumps(CONFIG, indent=2)}")

    setup_gpu()
    num_classes = prepare_dataset()

    if num_classes < 2:
        print("\nERROR: Need at least 2 valid categories!")
        return

    # Load datasets
    img_size = (CONFIG["input_size"], CONFIG["input_size"])
    AUTOTUNE = tf.data.AUTOTUNE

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

    test_ds = keras.utils.image_dataset_from_directory(
        DATASET_DIR / "test",
        image_size=img_size,
        batch_size=CONFIG["batch_size"],
        label_mode="categorical",
    )

    # Save class names
    class_names = train_ds.class_names
    with open(DATASET_DIR / "class_names.json", "w") as f:
        json.dump(class_names, f, indent=2)
    print(f"\nClasses: {class_names}")

    # Class weights
    class_weights = get_class_weights(train_ds)

    # Augmentation
    augment = create_augmentation()

    def augment_train(x, y):
        return augment(x, training=True), y

    train_ds = train_ds.map(augment_train, num_parallel_calls=AUTOTUNE).prefetch(AUTOTUNE)
    val_ds = val_ds.prefetch(AUTOTUNE)
    test_ds = test_ds.prefetch(AUTOTUNE)

    # Build model
    model, base = create_model(num_classes)

    # Callbacks
    MODELS_DIR.mkdir(exist_ok=True)
    LOGS_DIR.mkdir(exist_ok=True)
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")

    cb = [
        callbacks.ModelCheckpoint(
            str(MODELS_DIR / f"{CONFIG['model_name']}_best.keras"),
            monitor="val_accuracy",
            save_best_only=True,
            mode="max",
            verbose=1,
        ),
        callbacks.ReduceLROnPlateau(
            monitor="val_loss",
            factor=0.5,
            patience=3,
            min_lr=1e-7,
            verbose=1,
        ),
        callbacks.EarlyStopping(
            monitor="val_accuracy",
            patience=8,
            restore_best_weights=True,
            verbose=1,
        ),
        callbacks.TensorBoard(log_dir=str(LOGS_DIR / timestamp)),
        callbacks.CSVLogger(str(LOGS_DIR / f"{timestamp}.csv")),
    ]

    # Stage 1: Train head only
    print("\n" + "=" * 50)
    print("Stage 1: Training classification head")
    print("=" * 50)

    model.compile(
        optimizer=keras.optimizers.Adam(CONFIG["initial_lr"]),
        loss=keras.losses.CategoricalCrossentropy(label_smoothing=CONFIG["label_smoothing"]),
        metrics=["accuracy"],
    )

    model.fit(
        train_ds,
        validation_data=val_ds,
        epochs=CONFIG["epochs_stage1"],
        class_weight=class_weights,
        callbacks=cb,
    )

    # Stage 2: Fine-tune
    print("\n" + "=" * 50)
    print("Stage 2: Fine-tuning full model")
    print("=" * 50)

    # Unfreeze top 50% of base
    base.trainable = True
    freeze_until = len(base.layers) // 2
    for layer in base.layers[:freeze_until]:
        layer.trainable = False

    print(f"Unfroze {len(base.layers) - freeze_until}/{len(base.layers)} layers")

    model.compile(
        optimizer=keras.optimizers.Adam(CONFIG["finetune_lr"]),
        loss=keras.losses.CategoricalCrossentropy(label_smoothing=CONFIG["label_smoothing"]),
        metrics=["accuracy"],
    )

    model.fit(
        train_ds,
        validation_data=val_ds,
        epochs=CONFIG["epochs_stage1"] + CONFIG["epochs_stage2"],
        initial_epoch=CONFIG["epochs_stage1"],
        class_weight=class_weights,
        callbacks=cb,
    )

    # Final evaluation
    print("\n" + "=" * 50)
    print("Final Evaluation")
    print("=" * 50)

    results = model.evaluate(test_ds, verbose=1)
    print(f"\nTest Accuracy: {results[1]*100:.2f}%")
    print(f"Test Loss: {results[0]:.4f}")

    # Save final model
    model.save(MODELS_DIR / f"{CONFIG['model_name']}_final.keras")

    # Save model info
    info = {
        "name": CONFIG["model_name"],
        "version": "1.0",
        "input_size": CONFIG["input_size"],
        "num_classes": num_classes,
        "class_names": class_names,
        "test_accuracy": float(results[1]),
        "trained_at": datetime.now().isoformat(),
    }
    with open(MODELS_DIR / f"{CONFIG['model_name']}_info.json", "w") as f:
        json.dump(info, f, indent=2)

    print("\n" + "=" * 50)
    print("TRAINING COMPLETE")
    print("=" * 50)
    print(f"Model saved: {MODELS_DIR / CONFIG['model_name']}_final.keras")
    print(f"\nNext: Convert to CoreML")
    print(f"  python scripts/convert_to_coreml.py")


if __name__ == "__main__":
    train()
