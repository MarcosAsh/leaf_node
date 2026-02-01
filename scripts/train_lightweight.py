#!/usr/bin/env python3
"""
Lightweight Model Training - Optimized for mobile deployment
Uses MobileNetV3-Large for best size/accuracy tradeoff.
Final model: ~8-10 MB, <100ms inference on iPhone
"""

import os
import json
import shutil
import random
from pathlib import Path
from datetime import datetime
import numpy as np
import tensorflow as tf
from tensorflow import keras
from tensorflow.keras import layers, callbacks
from sklearn.utils.class_weight import compute_class_weight

# Paths
DATASET_DIR = Path("/Users/marcosash/leaf_node-2/dataset/processed")
RAW_DIR = Path("/Users/marcosash/leaf_node-2/dataset/raw")
MODELS_DIR = Path("/Users/marcosash/leaf_node-2/models")
LOGS_DIR = Path("/Users/marcosash/leaf_node-2/logs")

# Lightweight config - optimized for mobile
CONFIG = {
    "model_name": "leafnode_mobile",
    "backbone": "MobileNetV3Large",  # or "EfficientNetLite0"
    "input_size": 224,  # Smaller = faster
    "batch_size": 32,
    "epochs_stage1": 15,
    "epochs_stage2": 35,
    "initial_lr": 1e-3,
    "finetune_lr": 1e-5,
    "min_samples": 15,
    "dropout": 0.3,
    "label_smoothing": 0.1,
}


def setup_gpu():
    gpus = tf.config.list_physical_devices('GPU')
    if gpus:
        for gpu in gpus:
            tf.config.experimental.set_memory_growth(gpu, True)
        print(f"GPU: {gpus[0].name}")
    return bool(gpus)


def prepare_dataset():
    """Prepare dataset from all raw sources."""
    print("\n" + "=" * 50)
    print("Preparing Dataset")
    print("=" * 50)

    # Collect images from all sources
    all_images = []
    for source in RAW_DIR.iterdir():
        if not source.is_dir():
            continue
        for cat_dir in source.iterdir():
            if not cat_dir.is_dir():
                continue
            for img in cat_dir.glob("*"):
                if img.suffix.lower() in [".jpg", ".jpeg", ".png"]:
                    all_images.append({
                        "path": img,
                        "category": cat_dir.name
                    })

    # Count categories
    from collections import Counter
    counts = Counter(img["category"] for img in all_images)

    print(f"Total images: {len(all_images)}")
    print(f"Categories: {len(counts)}")

    # Filter low-count categories
    valid_cats = {c for c, n in counts.items() if n >= CONFIG["min_samples"]}
    filtered = [img for img in all_images if img["category"] in valid_cats]

    print(f"After filtering (min {CONFIG['min_samples']}): {len(filtered)} images, {len(valid_cats)} categories")

    # Show category distribution
    print("\nCategories:")
    for cat, count in counts.most_common(20):
        marker = "✓" if cat in valid_cats else "✗"
        print(f"  {marker} {cat}: {count}")
    if len(counts) > 20:
        print(f"  ... and {len(counts) - 20} more")

    # Create stratified splits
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

    # Split 70/15/15
    for cat, images in by_cat.items():
        random.shuffle(images)
        n = len(images)
        train_end = int(n * 0.7)
        val_end = int(n * 0.85)

        for d in [train_dir, val_dir, test_dir]:
            (d / cat).mkdir(exist_ok=True)

        for img in images[:train_end]:
            shutil.copy2(img, train_dir / cat / img.name)
        for img in images[train_end:val_end]:
            shutil.copy2(img, val_dir / cat / img.name)
        for img in images[val_end:]:
            shutil.copy2(img, test_dir / cat / img.name)

    train_n = sum(1 for _ in train_dir.rglob("*.*"))
    val_n = sum(1 for _ in val_dir.rglob("*.*"))
    test_n = sum(1 for _ in test_dir.rglob("*.*"))

    print(f"\nSplit: {train_n} train / {val_n} val / {test_n} test")

    return len(valid_cats)


def create_model(num_classes):
    """Create lightweight mobile model."""
    print("\nBuilding lightweight model...")
    print(f"Backbone: {CONFIG['backbone']}")

    inputs = keras.Input(shape=(CONFIG["input_size"], CONFIG["input_size"], 3))

    # Preprocessing (MobileNet expects [0,1] range)
    x = layers.Rescaling(1./255)(inputs)

    # Choose backbone
    if CONFIG["backbone"] == "MobileNetV3Large":
        base = keras.applications.MobileNetV3Large(
            include_top=False,
            weights="imagenet",
            input_shape=(CONFIG["input_size"], CONFIG["input_size"], 3),
            include_preprocessing=False,
        )
    elif CONFIG["backbone"] == "MobileNetV3Small":
        base = keras.applications.MobileNetV3Small(
            include_top=False,
            weights="imagenet",
            input_shape=(CONFIG["input_size"], CONFIG["input_size"], 3),
            include_preprocessing=False,
        )
    else:  # EfficientNetV2B0 as fallback
        base = keras.applications.EfficientNetV2B0(
            include_top=False,
            weights="imagenet",
            input_shape=(CONFIG["input_size"], CONFIG["input_size"], 3),
            include_preprocessing=False,
        )

    base.trainable = False

    x = base(x, training=False)
    x = layers.GlobalAveragePooling2D()(x)
    x = layers.Dropout(CONFIG["dropout"])(x)
    outputs = layers.Dense(num_classes, activation="softmax")(x)

    model = keras.Model(inputs, outputs)

    # Count params
    total = model.count_params()
    trainable = sum(keras.backend.count_params(w) for w in model.trainable_weights)

    print(f"Total params: {total:,}")
    print(f"Trainable params: {trainable:,}")

    # Estimate model size
    size_mb = total * 4 / (1024 * 1024)  # 4 bytes per float32
    print(f"Estimated size: ~{size_mb:.1f} MB")

    return model, base


def create_augmentation():
    """Light augmentation for mobile."""
    return keras.Sequential([
        layers.RandomFlip("horizontal"),
        layers.RandomRotation(0.1),
        layers.RandomZoom(0.1),
        layers.RandomContrast(0.1),
    ])


def get_class_weights(train_ds):
    """Compute balanced class weights."""
    labels = []
    for _, y in train_ds.unbatch().take(10000):
        labels.append(np.argmax(y.numpy()))
    weights = compute_class_weight("balanced", classes=np.unique(labels), y=labels)
    return dict(enumerate(weights))


def train():
    """Two-stage training."""
    print("=" * 50)
    print("LIGHTWEIGHT MODEL TRAINING")
    print("=" * 50)
    print(f"Config: {json.dumps(CONFIG, indent=2)}")

    setup_gpu()
    num_classes = prepare_dataset()

    if num_classes < 2:
        print("ERROR: Need at least 2 classes!")
        return

    # Load data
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
    print(f"\nClasses ({num_classes}): {class_names[:10]}...")

    # Class weights
    class_weights = get_class_weights(train_ds)

    # Augmentation
    augment = create_augmentation()

    def augment_fn(x, y):
        return augment(x, training=True), y

    train_ds = train_ds.map(augment_fn, num_parallel_calls=AUTOTUNE).prefetch(AUTOTUNE)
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
            patience=10,
            restore_best_weights=True,
            verbose=1,
        ),
        callbacks.CSVLogger(str(LOGS_DIR / f"{CONFIG['model_name']}_{timestamp}.csv")),
    ]

    # Stage 1: Train head
    print("\n" + "=" * 50)
    print("Stage 1: Training head (frozen backbone)")
    print("=" * 50)

    model.compile(
        optimizer=keras.optimizers.legacy.Adam(CONFIG["initial_lr"]),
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
    print("Stage 2: Fine-tuning")
    print("=" * 50)

    base.trainable = True
    # Freeze first 70% of layers
    freeze_until = int(len(base.layers) * 0.7)
    for layer in base.layers[:freeze_until]:
        layer.trainable = False

    trainable = sum(keras.backend.count_params(w) for w in model.trainable_weights)
    print(f"Trainable params after unfreeze: {trainable:,}")

    model.compile(
        optimizer=keras.optimizers.legacy.Adam(CONFIG["finetune_lr"]),
        loss=keras.losses.CategoricalCrossentropy(label_smoothing=CONFIG["label_smoothing"]),
        metrics=["accuracy"],
    )

    total_epochs = CONFIG["epochs_stage1"] + CONFIG["epochs_stage2"]
    model.fit(
        train_ds,
        validation_data=val_ds,
        epochs=total_epochs,
        initial_epoch=CONFIG["epochs_stage1"],
        class_weight=class_weights,
        callbacks=cb,
    )

    # Evaluate
    print("\n" + "=" * 50)
    print("Final Evaluation")
    print("=" * 50)

    results = model.evaluate(test_ds)
    print(f"\nTest Accuracy: {results[1]*100:.2f}%")
    print(f"Test Loss: {results[0]:.4f}")

    # Save final model
    model.save(MODELS_DIR / f"{CONFIG['model_name']}_final.keras")

    # Save model info
    info = {
        "name": CONFIG["model_name"],
        "backbone": CONFIG["backbone"],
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
    print(f"Model: {MODELS_DIR / CONFIG['model_name']}_final.keras")
    print(f"\nConvert to CoreML:")
    print(f"  python scripts/convert_to_coreml.py --model {CONFIG['model_name']}")


if __name__ == "__main__":
    train()
