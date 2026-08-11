"""
Backend FastAPI untuk Aplikasi Deteksi Katarak.
Endpoint: POST /predict
Model: MobileNetV2 + CLAHE (.keras / .h5)
"""

from utils import env  # WAJIB PERTAMA: set env var sebelum import tensorflow  # noqa: F401

import logging
from pathlib import Path

import cv2
import numpy as np
from fastapi import FastAPI, File, UploadFile, HTTPException
from fastapi.middleware.cors import CORSMiddleware

from utils.preprocessing import preprocess_image, decode_prediction
from utils.model_loader import load_cataract_model
from utils.gradcam import compute_gradcam, gradcam_to_base64

# ============================================================
# KONFIGURASI
# ============================================================

BASE_DIR = Path(__file__).resolve().parent
MODEL_DIR = BASE_DIR / "models"

MODEL_KERAS = MODEL_DIR / "Deteksi_Katarak_MobileNetV2_CLAHE.keras"
MODEL_H5 = MODEL_DIR / "Deteksi_Katarak_MobileNetV2_CLAHE.h5"

ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png", ".bmp", ".tif", ".tiff"}
MAX_FILE_SIZE_MB = 10

# ============================================================
# LOGGING
# ============================================================

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s | %(levelname)s | %(message)s"
)
logger = logging.getLogger(__name__)

# ============================================================
# APP INIT
# ============================================================

app = FastAPI(
    title="Cataract Detection API",
    description="API untuk deteksi dini katarak menggunakan MobileNetV2 + CLAHE",
    version="1.0.0"
)

# CORS — izinkan Flutter Web
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ============================================================
# LOAD MODEL SAAT STARTUP
# ============================================================

model = None


@app.on_event("startup")
def load_ml_model():
    global model

    logger.info("Memuat model ML...")

    if MODEL_H5.exists():
        logger.info(f"Memuat model dari: {MODEL_H5}")
        model = load_cataract_model(str(MODEL_H5))
    elif MODEL_KERAS.exists():
        logger.warning(
            "File .keras berformat Keras 3 tidak dapat dimuat langsung "
            "oleh TensorFlow 2.12 (Keras 2). Gunakan file .h5."
        )
        raise FileNotFoundError(
            "Hanya file .h5 yang didukung pada build ini. "
            "Letakkan Deteksi_Katarak_MobileNetV2_CLAHE.h5 di models/."
        )
    else:
        logger.error(
            f"Model tidak ditemukan! "
            f"Harap letakkan file model di: {MODEL_DIR}"
        )
        raise FileNotFoundError(
            f"Model tidak ditemukan di {MODEL_DIR}. "
            f"Harap letakkan Deteksi_Katarak_MobileNetV2_CLAHE.h5"
        )

    logger.info("Model berhasil dimuat!")


# ============================================================
# ENDPOINTS
# ============================================================


@app.get("/")
def root():
    """Health check endpoint."""
    return {
        "status": "ok",
        "message": "Cataract Detection API is running",
        "model_loaded": model is not None
    }


@app.get("/health")
def health_check():
    """Detail health check."""
    return {
        "status": "healthy",
        "model_loaded": model is not None,
        "model_path": str(MODEL_H5 if MODEL_H5.exists() else MODEL_KERAS)
    }


@app.post("/predict")
async def predict(file: UploadFile = File(...)):
    """
    Endpoint prediksi katarak.

    Menerima gambar mata (JPEG/PNG), melakukan preprocessing
    (CLAHE + Resize + MobileNetV2 normalization), lalu mengembalikan
    hasil prediksi dalam format JSON.
    """
    if model is None:
        raise HTTPException(
            status_code=503,
            detail="Model belum dimuat. Silakan restart server."
        )

    if file.filename is None:
        raise HTTPException(
            status_code=400,
            detail="Nama file tidak ditemukan."
        )

    file_ext = Path(file.filename).suffix.lower()
    if file_ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(
            status_code=400,
            detail=(
                f"Format file tidak didukung: {file_ext}. "
                f"Format yang didukung: {', '.join(ALLOWED_EXTENSIONS)}"
            )
        )

    try:
        contents = await file.read()

        if len(contents) == 0:
            raise HTTPException(
                status_code=400,
                detail="File kosong."
            )

        size_mb = len(contents) / (1024 * 1024)
        if size_mb > MAX_FILE_SIZE_MB:
            raise HTTPException(
                status_code=400,
                detail=f"Ukuran file terlalu besar. Maksimal {MAX_FILE_SIZE_MB}MB."
            )

        logger.info(
            f"Menerima file: {file.filename} "
            f"({size_mb:.2f} MB)"
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Gagal membaca file: {e}")
        raise HTTPException(
            status_code=400,
            detail=f"Gagal membaca file: {str(e)}"
        )

    try:
        nparr = np.frombuffer(contents, np.uint8)
        image_bgr = cv2.imdecode(nparr, cv2.IMREAD_COLOR)

        if image_bgr is None:
            raise HTTPException(
                status_code=400,
                detail="Gagal decode gambar. File mungkin rusak."
            )

        image_rgb = cv2.cvtColor(image_bgr, cv2.COLOR_BGR2RGB)

        logger.info(
            f"Gambar di-decode: {image_rgb.shape[1]}x{image_rgb.shape[0]}"
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Gagal decode gambar: {e}")
        raise HTTPException(
            status_code=400,
            detail=f"Gagal decode gambar: {str(e)}"
        )

    try:
        processed = preprocess_image(image_rgb)
        logger.info(f"Preprocessing selesai: shape={processed.shape}")

    except Exception as e:
        logger.error(f"Gagal preprocessing: {e}")
        raise HTTPException(
            status_code=500,
            detail=f"Gagal melakukan preprocessing: {str(e)}"
        )

    try:
        prediction = model.predict(processed, verbose=0)
        raw_output = float(prediction[0][0])

        logger.info(f"Prediksi raw: {raw_output}")

    except Exception as e:
        logger.error(f"Gagal inferensi: {e}")
        raise HTTPException(
            status_code=500,
            detail=f"Gagal melakukan prediksi: {str(e)}"
        )

    result = decode_prediction(raw_output)
    result["filename"] = file.filename
    result["status"] = "success"

    # Hitung Grad-CAM: overlay heatmap pada citra asli (opsional).
    try:
        overlay = compute_gradcam(model, processed, image_rgb)
        result["gradcam_image"] = gradcam_to_base64(overlay)
        logger.info("Grad-CAM berhasil dihitung.")
    except Exception as e:
        logger.warning(f"Grad-CAM gagal dihitung: {e}")
        result["gradcam_image"] = None

    logger.info(
        f"Hasil: {result['label']} "
        f"({result['confidence']}%)"
    )

    return result


# ============================================================
# MAIN
# ============================================================

if __name__ == "__main__":
    import os
    import uvicorn

    port = int(os.environ.get("PORT", 8000))

    uvicorn.run(
        "app:app",
        host="0.0.0.0",
        port=port
    )
