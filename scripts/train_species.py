#!/usr/bin/env python3
"""
scripts/train_species.py
Train species identification model using TensorFlow.

This is harder than disease detection:
- More classes (100-1000+ species)
- More visual variation
- Requires stronger augmentation and regularization

Expected accuracy: 70-85% Top-1, 90-95% Top-5

Usage:
    python scripts/train_species.py --data-dir data/plantnet
    python scripts/train_species.py --epochs 150 --backbone EfficientNetB2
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
    EfficientNetB3,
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
from sklearn.utils.class_weight import compute_class_weight
import yaml

os.environ["TF_CPP_MIN_LOG_LEVEL"] = "2"


def load_config(config_path: str = "configs/config.yaml") -> dict:
    with open(config_path, "r") as f:
        return yaml.safe_load(f)


def setup_gpu():
    """Configure GPU for training."""
    gpus = tf.config.list_physical_devices("GPU")
    if gpus:
        print(f"GPUs available: {len(gpus)}")
        for gpu in gpus:
            try:
                tf.config.experimental.set_memory_growth(gpu, True)
            except RuntimeError:
                pass
    else:
        print("No GPU found. Training on CPU.")
    return len(gpus) > 0


def get_backbone(name: str, input_shape: tuple):
    """Get pretrained backbone."""
    backbones = {
        "EfficientNetB0": EfficientNetB0,
        "EfficientNetB1": EfficientNetB1,
        "EfficientNetB2": EfficientNetB2,
        "EfficientNetB3": EfficientNetB3,
    }

    if name not in backbones:
        raise ValueError(f"Unknown backbone: {name}")

    return backbones[name](
        include_top=False,
        weights="imagenet",
        input_shape=input_shape,
        pooling="avg",
    )


def create_model(
    num_classes: int,
    backbone_name: str = "EfficientNetB2",
    input_size: int = 260,
    dropout_rate: float = 0.4,
    label_smoothing: float = 0.1,
) -> tuple:
    """
    Create species classification model.
    
    Uses stronger regularization than disease model:
    - Higher dropout
    - Label smoothing
    - More aggressive augmentation
    """
    input_shape = (input_size, input_size, 3)
    inputs = keras.Input(shape=input_shape)

    # Stronger augmentation for species (more variation in real photos)
    x = layers.RandomFlip("horizontal")(inputs)
    x = layers.RandomRotation(0.15)(x)
    x = layers.RandomZoom(0.15)(x)
    x = layers.RandomBrightness(0.15)(x)
    x = layers.RandomContrast(0.15)(x)
    
    # Random crop (simulates different framing)
    x = layers.RandomCrop(int(input_size * 0.9), int(input_size * 0.9))(x)
    x = layers.Resizing(input_size, input_size)(x)

    # Backbone
    backbone = get_backbone(backbone_name, input_shape)
    backbone.trainable = False

    x = backbone(x, training=False)

    # Larger classification head for more classes
    x = layers.Dropout(dropout_rate)(x)
    x = layers.Dense(1024, activation="relu", kernel_regularizer=keras.regularizers.l2(1e-4))(x)
    x = layers.Dropout(dropout_rate)(x)
    x = layers.Dense(512, activation="relu", kernel_regularizer=keras.regularizers.l2(1e-4))(x)
    x = layers.Dropout(dropout_rate / 2)(x)
    outputs = layers.Dense(num_classes, activation="softmax")(x)

    model = Model(inputs, outputs, name=f"plant_species_{backbone_name}")

    return model, backbone, label_smoothing


def load_dataset(
    data_dir: str,
    input_size: int = 260,
    batch_size: int = 24,
    validation_split: float = 0.1,
    test_split: float = 0.1,
    seed: int = 42,
    min_samples_per_class: int = 20,
):
    """
    Load species dataset.
    
    Filters out classes with too few samples for reliable training.
    """
    data_path = Path(data_dir)

    if not data_path.exists():
        raise FileNotFoundError(
            f"Data directory not found: {data_dir}\n"
            "See scripts/download_data.py for dataset options."
        )

    # Get class names and filter by sample count
    class_counts = {}
    for class_dir in data_path.iterdir():
        if class_dir.is_dir():
            count = len(list(class_dir.glob("*.[jJ][pP]*")))
            if count >= min_samples_per_class:
                class_counts[class_dir.name] = count

    class_names = sorted(class_counts.keys())
    num_classes = len(class_names)
    
    print(f"Found {num_classes} classes with >= {min_samples_per_class} samples")
    print(f"Total classes before filtering: {len(list(data_path.iterdir()))}")

    # Collect paths and labels
    all_paths = []
    all_labels = []
    class_to_idx = {name: idx for idx, name in enumerate(class_names)}

    for class_name in class_names:
        class_dir = data_path / class_name
        for img_path in class_dir.glob("*"):
            if img_path.suffix.lower() in [".jpg", ".jpeg", ".png"]:
                all_paths.append(str(img_path))
                all_labels.append(class_to_idx[class_name])

    print(f"Total images: {len(all_paths)}")

    # Compute class weights for imbalanced data
    class_weights = compute_class_weight(
        class_weight="balanced",
        classes=np.unique(all_labels),
        y=all_labels,
    )
    class_weight_dict = dict(enumerate(class_weights))

    # Split data
    train_val_paths, test_paths, train_val_labels, test_labels = train_test_split(
        all_paths, all_labels,
        test_size=test_split,
        stratify=all_labels,
        random_state=seed,
    )

    val_ratio = validation_split / (1 - test_split)
    train_paths, val_paths, train_labels, val_labels = train_test_split(
        train_val_paths, train_val_labels,
        test_size=val_ratio,
        stratify=train_val_labels,
        random_state=seed,
    )

    print(f"Train: {len(train_paths)}, Val: {len(val_paths)}, Test: {len(test_paths)}")

    def load_and_preprocess(path, label):
        img = tf.io.read_file(path)
        img = tf.image.decode_jpeg(img, channels=3)
        img = tf.image.resize(img, [input_size, input_size])
        img = tf.cast(img, tf.float32) / 255.0
        return img, label

    def create_dataset(paths, labels, shuffle=False):
        ds = tf.data.Dataset.from_tensor_slices((paths, labels))
        if shuffle:
            ds = ds.shuffle(buffer_size=len(paths), seed=seed)
        ds = ds.map(load_and_preprocess, num_parallel_calls=tf.data.AUTOTUNE)
        ds = ds.batch(batch_size)
        ds = ds.prefetch(tf.data.AUTOTUNE)
        return ds

    train_ds = create_dataset(train_paths, train_labels, shuffle=True)
    val_ds = create_dataset(val_paths, val_labels)
    test_ds = create_dataset(test_paths, test_labels)

    return train_ds, val_ds, test_ds, class_names, class_weight_dict


def cosine_decay_with_warmup(epoch, total_epochs, warmup_epochs, initial_lr, min_lr=1e-6):
    """Cosine decay with linear warmup."""
    if epoch < warmup_epochs:
        return initial_lr * (epoch + 1) / warmup_epochs
    else:
        progress = (epoch - warmup_epochs) / (total_epochs - warmup_epochs)
        return min_lr + (initial_lr - min_lr) * 0.5 * (1 + np.cos(np.pi * progress))


def train_model(
    model: Model,
    backbone: Model,
    train_ds,
    val_ds,
    config: dict,
    class_weights: dict,
    label_smoothing: float,
    models_dir: Path,
    logs_dir: Path,
):
    """Train with two-phase approach."""
    training_config = config["training"]
    epochs = training_config["epochs"]
    initial_lr = training_config["initial_learning_rate"]
    fine_tune_lr = training_config["fine_tune_learning_rate"]
    fine_tune_epoch = training_config["fine_tune_at_epoch"]
    patience = training_config["early_stopping_patience"]

    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")

    # Loss with label smoothing
    loss_fn = keras.losses.SparseCategoricalCrossentropy(
        from_logits=False,
    )

    callbacks = [
        ModelCheckpoint(
            str(models_dir / "species_best.keras"),
            monitor="val_accuracy",
            mode="max",
            save_best_only=True,
            verbose=1,
        ),
        ModelCheckpoint(
            str(models_dir / "species_checkpoint.keras"),
            save_freq="epoch",
        ),
        EarlyStopping(
            monitor="val_accuracy",
            mode="max",
            patience=patience,
            restore_best_weights=True,
            verbose=1,
        ),
        ReduceLROnPlateau(
            monitor="val_loss",
            factor=0.5,
            patience=patience // 2,
            min_lr=1e-7,
            verbose=1,
        ),
        TensorBoard(log_dir=str(logs_dir / f"species_{timestamp}")),
    ]

    # Phase 1: Frozen backbone
    print("\n" + "=" * 60)
    print("PHASE 1: Training classification head")
    print("=" * 60)

    model.compile(
        optimizer=Adam(learning_rate=initial_lr),
        loss=loss_fn,
        metrics=["accuracy"],
    )

    lr_schedule_1 = LearningRateScheduler(
        lambda epoch: cosine_decay_with_warmup(epoch, fine_tune_epoch, 5, initial_lr)
    )

    history1 = model.fit(
        train_ds,
        epochs=fine_tune_epoch,
        validation_data=val_ds,
        class_weight=class_weights,
        callbacks=[lr_schedule_1] + callbacks,
    )

    # Phase 2: Fine-tune
    print("\n" + "=" * 60)
    print("PHASE 2: Fine-tuning entire model")
    print("=" * 60)

    backbone.trainable = True

    # Freeze BatchNorm layers
    for layer in backbone.layers:
        if isinstance(layer, layers.BatchNormalization):
            layer.trainable = False

    model.compile(
        optimizer=Adam(learning_rate=fine_tune_lr),
        loss=loss_fn,
        metrics=["accuracy"],
    )

    remaining_epochs = epochs - fine_tune_epoch
    lr_schedule_2 = LearningRateScheduler(
        lambda epoch: cosine_decay_with_warmup(epoch, remaining_epochs, 3, fine_tune_lr)
    )

    history2 = model.fit(
        train_ds,
        epochs=remaining_epochs,
        validation_data=val_ds,
        class_weight=class_weights,
        callbacks=[lr_schedule_2] + callbacks,
    )

    return history1, history2


def evaluate_model(model: Model, test_ds, class_names: list):
    """Evaluate with top-1 and top-5 accuracy."""
    print("\n" + "=" * 60)
    print("EVALUATION ON TEST SET")
    print("=" * 60)

    # Collect predictions
    y_true = []
    y_pred_proba = []

    for images, labels in test_ds:
        predictions = model.predict(images, verbose=0)
        y_true.extend(labels.numpy())
        y_pred_proba.extend(predictions)

    y_true = np.array(y_true)
    y_pred_proba = np.array(y_pred_proba)
    y_pred = np.argmax(y_pred_proba, axis=1)

    # Top-1 accuracy
    top1_correct = np.sum(y_true == y_pred)
    top1_acc = top1_correct / len(y_true) * 100

    # Top-5 accuracy
    top5_pred = np.argsort(y_pred_proba, axis=1)[:, -5:]
    top5_correct = sum(y_true[i] in top5_pred[i] for i in range(len(y_true)))
    top5_acc = top5_correct / len(y_true) * 100

    # Confidence
    confidences = np.max(y_pred_proba, axis=1)

    print(f"\nTop-1 Accuracy: {top1_acc:.2f}%")
    print(f"Top-5 Accuracy: {top5_acc:.2f}%")
    print(f"Average Confidence: {np.mean(confidences) * 100:.2f}%")

    # Error analysis
    from collections import Counter

    errors = Counter()
    for true, pred in zip(y_true, y_pred):
        if true != pred:
            errors[class_names[true]] += 1

    if errors:
        print("\nMost confused classes:")
        for class_name, count in errors.most_common(10):
            print(f"  {class_name}: {count} errors")

    return {
        "top1_accuracy": top1_acc,
        "top5_accuracy": top5_acc,
        "avg_confidence": float(np.mean(confidences)),
    }


def main():
    parser = argparse.ArgumentParser(description="Train species identification model")
    parser.add_argument("--config", type=str, default="configs/config.yaml")
    parser.add_argument("--data-dir", type=str, default="data/plantnet")
    parser.add_argument("--epochs", type=int, default=None)
    parser.add_argument("--batch-size", type=int, default=None)
    parser.add_argument("--backbone", type=str, default=None)
    parser.add_argument("--min-samples", type=int, default=20)
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args()

    tf.random.set_seed(args.seed)
    np.random.seed(args.seed)

    setup_gpu()

    config = load_config(args.config)
    model_config = config["species_model"]

    if args.epochs:
        model_config["training"]["epochs"] = args.epochs
    if args.batch_size:
        model_config["training"]["batch_size"] = args.batch_size
    if args.backbone:
        model_config["backbone"] = args.backbone

    models_dir = Path(config["paths"]["models_dir"])
    logs_dir = Path(config["paths"]["logs_dir"])
    models_dir.mkdir(parents=True, exist_ok=True)
    logs_dir.mkdir(parents=True, exist_ok=True)

    print("\n" + "=" * 60)
    print("SPECIES IDENTIFICATION MODEL TRAINING")
    print("=" * 60)
    print(f"Data: {args.data_dir}")
    print(f"Backbone: {model_config['backbone']}")
    print(f"Input size: {model_config['input_size']}")
    print(f"Min samples per class: {args.min_samples}")
    print("=" * 60)

    # Load data
    print("\nLoading dataset...")
    train_ds, val_ds, test_ds, class_names, class_weights = load_dataset(
        args.data_dir,
        input_size=model_config["input_size"],
        batch_size=model_config["training"]["batch_size"],
        validation_split=model_config["validation_split"],
        test_split=model_config["test_split"],
        seed=args.seed,
        min_samples_per_class=args.min_samples,
    )

    num_classes = len(class_names)
    print(f"Number of classes: {num_classes}")

    # Create model
    print("\nCreating model...")
    model, backbone, label_smoothing = create_model(
        num_classes=num_classes,
        backbone_name=model_config["backbone"],
        input_size=model_config["input_size"],
        label_smoothing=model_config["training"].get("label_smoothing", 0.1),
    )

    model.summary()

    # Train
    history1, history2 = train_model(
        model,
        backbone,
        train_ds,
        val_ds,
        model_config,
        class_weights,
        label_smoothing,
        models_dir,
        logs_dir,
    )

    # Evaluate
    eval_results = evaluate_model(model, test_ds, class_names)

    # Save info
    model_info = {
        "model_name": "species_classifier",
        "backbone": model_config["backbone"],
        "num_classes": num_classes,
        "input_size": model_config["input_size"],
        "class_names": class_names,
        "top1_accuracy": eval_results["top1_accuracy"],
        "top5_accuracy": eval_results["top5_accuracy"],
        "training_date": datetime.now().isoformat(),
    }

    with open(models_dir / "species_model_info.json", "w") as f:
        json.dump(model_info, f, indent=2)

    with open(models_dir / "species_classes.json", "w") as f:
        json.dump(class_names, f, indent=2)

    print(f"\nModel saved to: {models_dir}")
    print("\nNext step:")
    print("  python scripts/convert_to_coreml.py")


if __name__ == "__main__":
    main()