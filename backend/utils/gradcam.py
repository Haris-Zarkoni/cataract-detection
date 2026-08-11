"""
Grad-CAM (Gradient-weighted Class Activation Mapping).

Menghitung peta aktivasi yang menunjukkan area citra yang paling
berkontribusi terhadap keputusan model, lalu menumpuknya (overlay)
sebagai heatmap di atas citra asli.

Referensi: Selvaraju et al., "Grad-CAM: Visual Explanations from Deep
Networks via Gradient-based Localization" (2017).
"""

import base64

import cv2
import numpy as np
import tensorflow as tf

# Layer konvolusi terakhir MobileNetV2 (output dari block terakhir).
TARGET_LAYER = "out_relu"

# Opasitas heatmap saat ditumpuk di atas citra asli.
ALPHA = 0.45


def _find_layer(model, name: str):
    """Cari layer dengan nama tertentu, termasuk di dalam sub-model."""
    try:
        return model.get_layer(name)
    except ValueError:
        for layer in model.layers:
            try:
                return layer.get_layer(name)
            except ValueError:
                continue
        raise ValueError(f"Layer '{name}' tidak ditemukan di model.")


def compute_gradcam(
    model,
    processed_input: np.ndarray,
    original_rgb: np.ndarray,
) -> np.ndarray:
    """
    Hitung Grad-CAM lalu overlay heatmap pada citra asli.

    Args:
        model: Model Keras (functional) dengan input (1, 224, 224, 3).
        processed_input: Input sudah di-preprocess (float32, shape 1x224x224x3).
        original_rgb: Citra asli RGB (H, W, 3) untuk overlay.

    Returns:
        Citra overlay RGB (H, W, 3) dengan heatmap Grad-CAM.
    """
    layer = _find_layer(model, TARGET_LAYER)

    grad_model = tf.keras.Model(
        inputs=model.inputs,
        outputs=[layer.output, model.output],
    )

    with tf.GradientTape() as tape:
        conv_outputs, predictions = grad_model(processed_input, training=False)
        # Nilai sigmoid kelas yang diprediksi (kanal 0).
        class_channel = predictions[:, 0]

    grads = tape.gradient(class_channel, conv_outputs)
    if grads is None:
        raise ValueError("Gradien tidak tersedia untuk layer target.")

    # Rata-rata gradien per kanal (global average pooling).
    pooled_grads = tf.reduce_mean(grads, axis=(0, 1, 2))

    # Bobotkan feature map dengan gradien, lalu jumlahkan per-pixel.
    conv_outputs = conv_outputs[0]
    heatmap = tf.reduce_sum(
        tf.multiply(conv_outputs, pooled_grads), axis=-1
    )
    heatmap = tf.nn.relu(heatmap).numpy()

    # Normalisasi ke rentang [0, 1].
    if heatmap.max() > 0:
        heatmap = heatmap / heatmap.max()
    else:
        heatmap = np.zeros_like(heatmap)

    # Resize heatmap ke ukuran citra asli.
    h, w = original_rgb.shape[:2]
    heatmap_resized = cv2.resize(
        heatmap, (w, h), interpolation=cv2.INTER_LINEAR
    )

    # Warnai heatmap dengan colormap JET lalu overlay ke citra asli.
    heatmap_uint8 = np.uint8(255 * heatmap_resized)
    colored = cv2.applyColorMap(heatmap_uint8, cv2.COLORMAP_JET)
    colored = cv2.cvtColor(colored, cv2.COLOR_BGR2RGB)

    overlay = cv2.addWeighted(original_rgb, 1.0 - ALPHA, colored, ALPHA, 0)

    return overlay


def gradcam_to_base64(overlay_rgb: np.ndarray) -> str:
    """
    Encode citra overlay RGB menjadi string base64 PNG (tanpa prefix data URI).
    """
    success, buffer = cv2.imencode(
        ".png",
        cv2.cvtColor(overlay_rgb, cv2.COLOR_RGB2BGR),
    )
    if not success:
        raise ValueError("Gagal encode citra Grad-CAM ke PNG.")

    return base64.b64encode(buffer.tobytes()).decode("ascii")
