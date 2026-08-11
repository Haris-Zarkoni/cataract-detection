"""
Preprocessing pipeline untuk deteksi katarak.
Mengikuti exact pipeline dari notebook Colab:
RGB -> LAB -> CLAHE on L -> LAB -> RGB -> Resize -> float32 -> preprocess_input
"""

import cv2
import numpy as np
from tensorflow.keras.applications.mobilenet_v2 import preprocess_input


IMG_SIZE = 224


def apply_clahe(image: np.ndarray) -> np.ndarray:
    """
    Terapkan CLAHE pada channel L (Lightness) dalam ruang warna LAB.

    Args:
        image: Array gambar dalam format RGB (H, W, 3)

    Returns:
        Array gambar RGB setelah CLAHE
    """
    lab = cv2.cvtColor(image, cv2.COLOR_RGB2LAB)
    l, a, b = cv2.split(lab)

    clahe = cv2.createCLAHE(
        clipLimit=2.0,
        tileGridSize=(8, 8)
    )
    l = clahe.apply(l)

    lab = cv2.merge((l, a, b))
    image = cv2.cvtColor(lab, cv2.COLOR_LAB2RGB)

    return image


def preprocess_image(image: np.ndarray) -> np.ndarray:
    """
    Pipeline preprocessing lengkap sesuai notebook Colab.

    Steps:
        1. Resize ke (224, 224)
        2. CLAHE (RGB -> LAB -> CLAHE on L -> LAB -> RGB)
        3. Cast ke float32
        4. MobileNetV2 preprocess_input (normalize ke [-1, 1])

    Args:
        image: Array gambar RGB (H, W, 3)

    Returns:
        Array gambar siap inferensi (1, 224, 224, 3) float32
    """
    image = cv2.resize(
        image,
        (IMG_SIZE, IMG_SIZE),
        interpolation=cv2.INTER_AREA
    )

    image = apply_clahe(image)

    image = image.astype("float32")

    image = preprocess_input(image)

    image = np.expand_dims(image, axis=0)

    return image


def decode_prediction(
    raw_output: float,
    threshold: float = 0.5
) -> dict:
    """
    Decode output sigmoid model menjadi label dan confidence.

    Args:
        raw_output: Nilai sigmoid dari model (0.0 - 1.0)
        threshold: Batas keputusan (default 0.5)

    Returns:
        Dict berisi label, confidence, dan raw_output
    """
    if raw_output >= threshold:
        label = "Katarak"
        confidence = raw_output * 100
    else:
        label = "Normal"
        confidence = (1 - raw_output) * 100

    return {
        "label": label,
        "confidence": round(confidence, 2),
        "raw_output": round(raw_output, 4)
    }
