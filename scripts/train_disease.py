#!/usr/bin/env python3
"""
scripts/train_disease.py
Train disease detection model on PlantVillage dataset using TensorFlow.

Architecture: EfficientNetB0 with transfer learning
Expected accuracy: 95-98% on PlantVillage test set

Usage:
    python scripts/train_disease.py
    python scripts/train_disease.py --epochs 100 --batch-size 64
    python scripts/train_disease.py --backbone EfficientNetB1
"""

import os
import sys
import argparse
import json
from datetime import datetime
from pathlib import Path

import numpy as np
import tensorflow as tf
from tensorflow import keras
from tensorflow.keras import layers, Model
from tensorflow.keras.applications import (
    EfficientNetB0,
    EfficientNetB1,
    EfficientNetB2,
    MobileNetV3Large,
    MobileNetV3Small,
)
from tensorflow.keras.callbacks import (
    EarlyStopping,
    ModelCheckpoint,
    ReduceLROnPlateau,
    TensorBoard,
    LearningRateScheduler,
)
from tensorflow.keras.optimizers import Adam
from sklearn.model_selection import train_test_split
import yaml

# Suppress TF warnings
os.environ["TF_CPP_MIN_LOG_LEVEL"] = "2"


def load_config(config_path: str = "configs/config.yaml") -> dict:
    """Load YAML configuration."""
    with open(config_path, "r") as f:
        return yaml.safe_load(f)


def setup_gpu():
    """Configure GPU/Metal for training."""
    print("\n" + "=" * 60)
    print("HARDWARE CONFIGURATION")
    print("=" * 60)

    gpus = tf.config.list_physical_devices("GPU")
    if gpus:
        print(f"GPUs available: {len(gpus)}")
        for gpu in gpus:
            print(f"  - {gpu}")
            # Enable memory growth to avoid OOM
            try:
                tf.config.experimental.set_memory_growth(gpu, True)
            except RuntimeError as e:
                print(f"  Memory growth setting failed: {e}")
    else:
        print("No GPU found. Training on CPU (will be slower).")

    # Check for Metal (Apple Silicon)
    if tf.config.list_physical_devices("GPU"):
        print("Metal/GPU acceleration enabled")

    return len(gpus) > 0


def get_backbone(name: str, input_shape: tuple, weights: str = "imagenet"):
    """Get pretrained backbone model."""
    backbones = {
        "EfficientNetB0": EfficientNetB0,
        "EfficientNetB1": EfficientNetB1,
        "EfficientNetB2": EfficientNetB2,
        "MobileNetV3Large": MobileNetV3Large,
        "MobileNetV3Small": MobileNetV3Small,
    }

    if name not in backbones:
        raise ValueError(f"Unknown backbone: {name}. Choose from {list(backbones.keys())}")

    return backbones[name](
        include_top=False,
        weights=weights,
        input_shape=input_shape,
        pooling="avg",
    )


def create_model(
    num_classes: int,
    backbone_name: str = "EfficientNetB0",
    input_size: int = 224,
    dropout_rate: float = 0.3,
) -> Model:
    """
    Create classification model with pretrained backbone.
    
    Architecture:
        Input -> EfficientNet (frozen) -> GlobalAvgPool -> Dropout -> Dense -> Output
    """
    input_shape = (input_size, input_size, 3)

    # Input layer
    inputs = keras.Input(shape=input_shape)

    # Data augmentation (applied during training only)
    x = layers.RandomFlip("horizontal")(inputs)
    x = layers.RandomRotation(0.1)(x)
    x = layers.RandomZoom(0.1)(x)
    x = layers.RandomBrightness(0.1)(x)
    x = layers.RandomContrast(0.1)(x)

    # Pretrained backbone
    backbone = get_backbone(backbone_name, input_shape)
    backbone.trainable = False  # Freeze initially

    x = backbone(x, training=False)

    # Classification head
    x = layers.Dropout(dropout_rate)(x)
    x = layers.Dense(512, activation="relu")(x)
    x = layers.Dropout(dropout_rate / 2)(x)
    outputs = layers.Dense(num_classes, activation="softmax")(x)

    model = Model(inputs, outputs, name=f"plant_disease_{backbone_name}")

    return model, backbone


def load_dataset(
    data_dir: str,
    input_size: int = 224,
    batch_size: int = 32,
    validation_split: float = 0.15,
    test_split: float = 0.15,
    seed: int = 42,
):
    """
    Load dataset from directory structure.
    
    Expected structure:
        data_dir/
            class1/
                img1.jpg
                img2.jpg
            class2/
                ...
    """
    data_path = Path(data_dir)

    if not data_path.exists():
        raise FileNotFoundError(
            f"Data directory not found: {data_dir}\n"
            "Run: python scripts/download_data.py --dataset plantvillage"
        )

    # Get class names
    class_names = sorted([d.name for d in data_path.iterdir() if d.is_dir()])
    num_classes = len(class_names)
    print(f"Found {num_classes} classes")

    # Collect all image paths and labels
    all_paths = []
    all_labels = []

    for idx, class_name in enumerate(class_names):
        class_dir = data_path / class_name
        for img_path in class_dir.glob("*"):
            if img_path.suffix.lower() in [".jpg", ".jpeg", ".png"]:
                all_paths.append(str(img_path))
                all_labels.append(idx)

    print(f"Total images: {len(all_paths)}")

    # Split into train/val/test
    # First: train+val vs test
    train_val_paths, test_paths, train_val_labels, test_labels = train_test_split(
        all_paths,
        all_labels,
        test_size=test_split,
        stratify=all_labels,
        random_state=seed,
    )

    # Second: train vs val
    val_ratio = validation_split / (1 - test_split)
    train_paths, val_paths, train_labels, val_labels = train_test_split(
        train_val_paths,
        train_val_labels,
        test_size=val_ratio,
        stratify=train_val_labels,
        random_state=seed,
    )

    print(f"Train: {len(train_paths)}, Val: {len(val_paths)}, Test: {len(test_paths)}")

    # Create tf.data.Dataset
    def load_and_preprocess(path, label):
        """Load and preprocess a single image."""
        # Read file
        img = tf.io.read_file(path)
        img = tf.image.decode_jpeg(img, channels=3)
        img = tf.image.resize(img, [input_size, input_size])
        img = tf.cast(img, tf.float32) / 255.0  # Normalize to [0, 1]
        return img, label

    def create_dataset(paths, labels, shuffle=False, augment=False):
        """Create tf.data.Dataset from paths and labels."""
        ds = tf.data.Dataset.from_tensor_slices((paths, labels))

        if shuffle:
            ds = ds.shuffle(buffer_size=len(paths), seed=seed)

        ds = ds.map(load_and_preprocess, num_parallel_calls=tf.data.AUTOTUNE)
        ds = ds.batch(batch_size)
        ds = ds.prefetch(tf.data.AUTOTUNE)

        return ds

    train_ds = create_dataset(train_paths, train_labels, shuffle=True, augment=True)
    val_ds = create_dataset(val_paths, val_labels, shuffle=False)
    test_ds = create_dataset(test_paths, test_labels, shuffle=False)

    return train_ds, val_ds, test_ds, class_names


def cosine_decay_with_warmup(epoch, total_epochs, warmup_epochs, initial_lr, min_lr=1e-6):
    """Cosine decay learning rate schedule with warmup."""
    if epoch < warmup_epochs:
        # Linear warmup
        return initial_lr * (epoch + 1) / warmup_epochs
    else:
        # Cosine decay
        progress = (epoch - warmup_epochs) / (total_epochs - warmup_epochs)
        return min_lr + (initial_lr - min_lr) * 0.5 * (1 + np.cos(np.pi * progress))


def train_model(
    model: Model,
    backbone: Model,
    train_ds,
    val_ds,
    config: dict,
    models_dir: Path,
    logs_dir: Path,
):
    """Train the model with two-phase training."""
    training_config = config["training"]
    epochs = training_config["epochs"]
    initial_lr = training_config["initial_learning_rate"]
    fine_tune_lr = training_config["fine_tune_learning_rate"]
    fine_tune_epoch = training_config["fine_tune_at_epoch"]
    patience = training_config["early_stopping_patience"]

    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")

    # Callbacks
    callbacks = [
        # Save best model
        ModelCheckpoint(
            str(models_dir / "disease_best.keras"),
            monitor="val_accuracy",
            mode="max",
            save_best_only=True,
            verbose=1,
        ),
        # Save latest checkpoint
        ModelCheckpoint(
            str(models_dir / "disease_checkpoint.keras"),
            save_freq="epoch",
            verbose=0,
        ),
        # Early stopping
        EarlyStopping(
            monitor="val_accuracy",
            mode="max",
            patience=patience,
            restore_best_weights=True,
            verbose=1,
        ),
        # Reduce LR on plateau (backup to cosine decay)
        ReduceLROnPlateau(
            monitor="val_loss",
            factor=0.5,
            patience=patience // 2,
            min_lr=1e-7,
            verbose=1,
        ),
        # TensorBoard
        TensorBoard(
            log_dir=str(logs_dir / f"disease_{timestamp}"),
            histogram_freq=1,
        ),
    ]

    # Phase 1: Train with frozen backbone
    print("\n" + "=" * 60)
    print("PHASE 1: Training classification head (backbone frozen)")
    print("=" * 60)

    model.compile(
        optimizer=Adam(learning_rate=initial_lr),
        loss="sparse_categorical_crossentropy",
        metrics=["accuracy"],
    )

    # Learning rate schedule for phase 1
    lr_schedule_1 = LearningRateScheduler(
        lambda epoch: cosine_decay_with_warmup(
            epoch,
            total_epochs=fine_tune_epoch,
            warmup_epochs=3,
            initial_lr=initial_lr,
        )
    )

    history1 = model.fit(
        train_ds,
        epochs=fine_tune_epoch,
        validation_data=val_ds,
        callbacks=[lr_schedule_1] + callbacks,
    )

    # Phase 2: Fine-tune entire model
    print("\n" + "=" * 60)
    print("PHASE 2: Fine-tuning entire model")
    print("=" * 60)

    # Unfreeze backbone
    backbone.trainable = True

    # Freeze early layers (keep BatchNorm frozen for stability)
    for layer in backbone.layers:
        if isinstance(layer, layers.BatchNormalization):
            layer.trainable = False

    # Recompile with lower learning rate
    model.compile(
        optimizer=Adam(learning_rate=fine_tune_lr),
        loss="sparse_categorical_crossentropy",
        metrics=["accuracy"],
    )

    # Print trainable status
    trainable_params = sum([tf.size(w).numpy() for w in model.trainable_weights])
    total_params = sum([tf.size(w).numpy() for w in model.weights])
    print(f"Trainable parameters: {trainable_params:,} / {total_params:,}")

    # Learning rate schedule for phase 2
    remaining_epochs = epochs - fine_tune_epoch
    lr_schedule_2 = LearningRateScheduler(
        lambda epoch: cosine_decay_with_warmup(
            epoch,
            total_epochs=remaining_epochs,
            warmup_epochs=2,
            initial_lr=fine_tune_lr,
        )
    )

    history2 = model.fit(
        train_ds,
        epochs=remaining_epochs,
        validation_data=val_ds,
        callbacks=[lr_schedule_2] + callbacks,
    )

    return history1, history2


def evaluate_model(model: Model, test_ds, class_names: list):
    """Evaluate model on test set."""
    print("\n" + "=" * 60)
    print("EVALUATION ON TEST SET")
    print("=" * 60)

    # Overall metrics
    results = model.evaluate(test_ds, verbose=1)
    print(f"\nTest Loss: {results[0]:.4f}")
    print(f"Test Accuracy: {results[1] * 100:.2f}%")

    # Per-class predictions for detailed analysis
    y_true = []
    y_pred = []
    y_pred_proba = []

    for images, labels in test_ds:
        predictions = model.predict(images, verbose=0)
        y_true.extend(labels.numpy())
        y_pred.extend(np.argmax(predictions, axis=1))
        y_pred_proba.extend(np.max(predictions, axis=1))

    y_true = np.array(y_true)
    y_pred = np.array(y_pred)
    y_pred_proba = np.array(y_pred_proba)

    # Top-5 accuracy
    # (Recalculate with full probability matrix for proper top-5)
    correct_top1 = np.sum(y_true == y_pred)
    top1_acc = correct_top1 / len(y_true) * 100

    print(f"Top-1 Accuracy: {top1_acc:.2f}%")
    print(f"Average Confidence: {np.mean(y_pred_proba) * 100:.2f}%")

    # Find worst performing classes
    from collections import Counter

    errors = Counter()
    for true, pred in zip(y_true, y_pred):
        if true != pred:
            errors[class_names[true]] += 1

    if errors:
        print("\nMost confused classes:")
        for class_name, count in errors.most_common(5):
            print(f"  {class_name}: {count} errors")

    return {
        "test_loss": float(results[0]),
        "test_accuracy": float(results[1]),
        "top1_accuracy": top1_acc,
        "avg_confidence": float(np.mean(y_pred_proba)),
    }


def main():
    parser = argparse.ArgumentParser(description="Train disease detection model")
    parser.add_argument("--config", type=str, default="configs/config.yaml")
    parser.add_argument("--data-dir", type=str, default="data/plantvillage")
    parser.add_argument("--epochs", type=int, default=None)
    parser.add_argument("--batch-size", type=int, default=None)
    parser.add_argument("--backbone", type=str, default=None)
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args()

    # Set seed
    tf.random.set_seed(args.seed)
    np.random.seed(args.seed)

    # Setup GPU
    has_gpu = setup_gpu()

    # Load config
    config = load_config(args.config)
    model_config = config["disease_model"]

    # Override with command line args
    if args.epochs:
        model_config["training"]["epochs"] = args.epochs
    if args.batch_size:
        model_config["training"]["batch_size"] = args.batch_size
    if args.backbone:
        model_config["backbone"] = args.backbone

    # Setup directories
    models_dir = Path(config["paths"]["models_dir"])
    logs_dir = Path(config["paths"]["logs_dir"])
    models_dir.mkdir(parents=True, exist_ok=True)
    logs_dir.mkdir(parents=True, exist_ok=True)

    print("\n" + "=" * 60)
    print("DISEASE DETECTION MODEL TRAINING")
    print("=" * 60)
    print(f"Data: {args.data_dir}")
    print(f"Backbone: {model_config['backbone']}")
    print(f"Input size: {model_config['input_size']}")
    print(f"Epochs: {model_config['training']['epochs']}")
    print(f"Batch size: {model_config['training']['batch_size']}")
    print("=" * 60)

    # Load data
    print("\nLoading dataset...")
    train_ds, val_ds, test_ds, class_names = load_dataset(
        args.data_dir,
        input_size=model_config["input_size"],
        batch_size=model_config["training"]["batch_size"],
        validation_split=model_config["validation_split"],
        test_split=model_config["test_split"],
        seed=args.seed,
    )

    num_classes = len(class_names)
    print(f"Number of classes: {num_classes}")

    # Create model
    print("\nCreating model...")
    model, backbone = create_model(
        num_classes=num_classes,
        backbone_name=model_config["backbone"],
        input_size=model_config["input_size"],
    )

    model.summary()

    # Train
    history1, history2 = train_model(
        model,
        backbone,
        train_ds,
        val_ds,
        model_config,
        models_dir,
        logs_dir,
    )

    # Evaluate
    eval_results = evaluate_model(model, test_ds, class_names)

    # Save model info
    model_info = {
        "model_name": "disease_classifier",
        "backbone": model_config["backbone"],
        "num_classes": num_classes,
        "input_size": model_config["input_size"],
        "class_names": class_names,
        "test_accuracy": eval_results["test_accuracy"],
        "training_date": datetime.now().isoformat(),
    }

    with open(models_dir / "disease_model_info.json", "w") as f:
        json.dump(model_info, f, indent=2)

    # Save class names separately for inference
    with open(models_dir / "disease_classes.json", "w") as f:
        json.dump(class_names, f, indent=2)

    print(f"\nModel saved to: {models_dir}")
    print("\nNext steps:")
    print("  1. python scripts/train_species.py  # Train species model")
    print("  2. python scripts/convert_to_coreml.py  # Convert for iOS")


if __name__ == "__main__":
    main()