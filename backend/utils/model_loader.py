"""
Loader model kompatibel Keras 2 (TF 2.12) untuk file yang disimpan
oleh Keras 3 (Colab). Rebuild arsitektur yang identik lalu menyalin
weight dari file .h5 berdasarkan nama layer.
"""

import h5py
import numpy as np
from tensorflow.keras.models import Model
from tensorflow.keras.applications import MobileNetV2
from tensorflow.keras.layers import (
    GlobalAveragePooling2D,
    BatchNormalization,
    Dropout,
    Dense
)

# Urutan weight yang disimpan Keras 3 untuk tiap jenis layer.
# Dipetakan ke urutan weight Keras 2 (set_weights).
_WEIGHT_ORDER = {
    "conv": ["kernel", "bias"],
    "depthwise": ["kernel", "bias"],
    "bn": ["gamma", "beta", "moving_mean", "moving_variance"],
    "dense": ["kernel", "bias"],
}


def _layer_type(dataset_names: set) -> str:
    if "gamma" in dataset_names or "moving_mean" in dataset_names:
        return "bn"
    return "generic"


def build_model():
    """Bangun arsitektur yang identik dengan notebook Colab."""
    base = MobileNetV2(
        input_shape=(224, 224, 3),
        include_top=False,
        weights=None
    )
    base.trainable = False

    x = base.output
    x = GlobalAveragePooling2D()(x)
    x = BatchNormalization()(x)
    x = Dropout(0.40)(x)
    x = Dense(256, activation="relu")(x)
    x = BatchNormalization()(x)
    x = Dropout(0.30)(x)
    output = Dense(1, activation="sigmoid")(x)

    return Model(inputs=base.input, outputs=output)


def _load_weights_into(model: Model, h5_path: str) -> None:
    """Salin weight dari file Keras 3 .h5 ke model Keras 2."""
    layer_map = {layer.name: layer for layer in model.layers}
    assigned = set()

    with h5py.File(h5_path, "r") as f:
        weights_group = f["model_weights"]

        for layer_name in weights_group.keys():
            if layer_name == "top_level_model_weights":
                continue

            layer = layer_map.get(layer_name)
            if layer is None:
                continue

            group = weights_group[layer_name]
            # Keras 3 menyimpan weight pada <name>/<name>/<dataset>
            if layer_name in group:
                group = group[layer_name]

            datasets = {
                name: np.array(group[name], dtype="float32")
                for name in group.keys()
                if isinstance(group[name], h5py.Dataset)
            }

            if not datasets:
                continue

            dtype = _layer_type(set(datasets.keys()))

            if dtype == "bn":
                weights = [
                    datasets["gamma"],
                    datasets["beta"],
                    datasets["moving_mean"],
                    datasets["moving_variance"],
                ]
            else:
                weights = [
                    datasets["kernel"],
                    datasets.get("bias"),
                ]
                weights = [w for w in weights if w is not None]

            try:
                layer.set_weights(weights)
                assigned.add(layer_name)
            except Exception as e:
                raise ValueError(
                    f"Gagal assign weight untuk layer '{layer_name}': {e}"
                )

    print(f"Weight dimuat untuk {len(assigned)} layer.")


def load_cataract_model(h5_path: str) -> Model:
    """Muat model deteksi katarak dari file .h5."""
    model = build_model()
    _load_weights_into(model, h5_path)
    return model
