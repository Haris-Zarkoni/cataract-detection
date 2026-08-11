# DOKUMEN REKAYASA PERANGKAT LUNAK
## Aplikasi Klasifikasi Katarak — Flutter + FastAPI

**Proyek:** Deteksi Dini Katarak Berbasis Citra Mata Menggunakan MobileNetV2 dengan CLAHE
**Arsitektur:** Flutter (Cross-Platform) + FastAPI (Python Backend)
**Model:** MobileNetV2 + CLAHE (.keras / .h5)

---

## PART 1: MINIMUM VIABLE PRODUCT (MVP) SCOPE

### 1.1 User Story Utuh

```
SEBAGAI pengguna aplikasi mobile/web
SAYA INGIN mengambil foto mata saya atau memilih dari galeri
AGAR SAYA MENGETAHUI status kesehatan mata saya (Normal / Katarak)
beserta tingkat kepercayaan model (%)
```

**Alur Pengguna (Happy Path):**

```
1. User membuka aplikasi
   ↓
2. Halaman utama menampilkan tombol "Ambil Foto" dan "Pilih dari Galeri"
   ↓
3. User mengambil foto mata (kamera) ATAU memilih dari galeri
   ↓
4. Gambar preview ditampilkan di layar
   ↓
5. User menekan tombol "Prediksi"
   ↓
6. Aplikasi menampilkan loading spinner
   ↓
7. Hasil deteksi ditampilkan:
   ├── Label: "Normal" atau "Katarak"
   ├── Confidence: XX.XX%
   └── Warna indikator (hijau = normal, merah = katarak)
   ↓
8. User dapat memilih gambar baru untuk prediksi ulang
```

### 1.2 Batasan Fitur MVP

| Fitur | Status | Keterangan |
|-------|--------|------------|
| Prediksi katarak via kamera | ✅ MVP | Fitur utama |
| Prediksi katarak via galeri | ✅ MVP | Fitur utama |
| Tampilkan label + confidence | ✅ MVP | Output wajib |
| Loading indicator | ✅ MVP | UX wajib |
| Multi-platform (Android + Web) | ✅ MVP | Flutter cross-platform |
| Riwayat prediksi | ❌ Post-MVP | Penyimpanan lokal |
| Autentikasi user | ❌ Post-MVP | Tidak diperlukan MVP |
| Simpan hasil ke server | ❌ Post-MVP | Backend stateless |
| Dashboard analitik | ❌ Post-MVP | Fitur enterprise |

---

## PART 2: SOFTWARE DESIGN DESCRIPTION (SDD)

### 2.1 Arsitektur Sistem & Alur Data

#### Arsitektur Client-Server

```
┌─────────────────────────────────────────────────────────────┐
│                    FLUTTER CLIENT                           │
│                 (Android + Web)                             │
│                                                             │
│  ┌──────────┐   ┌──────────────┐   ┌───────────────────┐   │
│  │ Camera / │──▶│ Image Preview│──▶│ HTTP Multipart    │   │
│  │ Gallery  │   │   Widget     │   │ Request (POST)    │   │
│  └──────────┘   └──────────────┘   └─────────┬─────────┘   │
│                                              │              │
│                                              ▼              │
│                                    ┌───────────────────┐    │
│                                    │  Response JSON    │    │
│                                    │  {label, conf%}   │    │
│                                    └─────────┬─────────┘    │
│                                              │              │
│                                              ▼              │
│                                    ┌───────────────────┐    │
│                                    │  Result Screen    │    │
│                                    │  Label + Confidence│   │
│                                    └───────────────────┘    │
└──────────────────────────┬──────────────────────────────────┘
                           │
                    HTTP POST /predict
                    (multipart/form-data)
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│                   FASTAPI BACKEND                           │
│              http://localhost:8000                           │
│                                                             │
│  ┌──────────────┐   ┌──────────────────────────────────┐   │
│  │ UploadFile   │──▶│ Preprocessing Pipeline           │   │
│  │ Endpoint     │   │                                  │   │
│  └──────────────┘   │  1. Decode bytes → BGR           │   │
│                     │  2. BGR → RGB                    │   │
│                     │  3. RGB → LAB                    │   │
│                     │  4. CLAHE on L channel            │   │
│                     │  5. LAB → RGB                    │   │
│                     │  6. Resize (224×224)              │   │
│                     │  7. float32 + MobileNetV2         │   │
│                     │     preprocess_input              │   │
│                     └───────────────┬──────────────────┘   │
│                                     │                      │
│                                     ▼                      │
│                     ┌──────────────────────────────────┐   │
│                     │  TensorFlow Inference            │   │
│                     │  MobileNetV2 (.keras/.h5)        │   │
│                     │  Output: sigmoid probability     │   │
│                     └───────────────┬──────────────────┘   │
│                                     │                      │
│                                     ▼                      │
│                     ┌──────────────────────────────────┐   │
│                     │  Response JSON                   │   │
│                     │  {                               │   │
│                     │    "label": "Katarak",           │   │
│                     │    "confidence": 92.34,          │   │
│                     │    "raw_output": 0.9234          │   │
│                     │  }                               │   │
│                     └──────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

#### Data Lifecycle (Siklus Data)

```
┌──────────────────────────────────────────────────────────────────┐
│ TAHAP 1: INPUT                                                   │
│ ──────────────────                                               │
│ • User ambil foto (kamera) atau pilih dari galeri                │
│ • Flutter menyimpan gambar sebagai bytes                          │
│ • Format: JPEG / PNG                                             │
└────────────────────────────┬─────────────────────────────────────┘
                             │
                             ▼
┌──────────────────────────────────────────────────────────────────┐
│ TAHAP 2: TRANSMISI                                               │
│ ──────────────────                                               │
│ • Flutter buat HTTP MultipartRequest ke POST /predict            │
│ • Body: file field "file" berisi gambar bytes                    │
│ • Content-Type: multipart/form-data                              │
│ • Timeout: 30 detik                                              │
└────────────────────────────┬─────────────────────────────────────┘
                             │
                             ▼
┌──────────────────────────────────────────────────────────────────┐
│ TAHAP 3: PREPROCESSING (Backend)                                 │
│ ──────────────────────────────────                               │
│ • FastAPI terima UploadFile                                      │
│ • Bytes → numpy array (cv2.imdecode)                             │
│ • BGR → RGB (cv2.COLOR_BGR2RGB)                                  │
│ • RGB → LAB (cv2.COLOR_RGB2LAB)                                  │
│ • Split L, A, B channels                                        │
│ • CLAHE apply on L channel (clipLimit=2.0, tileGridSize=8×8)    │
│ • Merge L, A, B → LAB                                           │
│ • LAB → RGB (cv2.COLOR_LAB2RGB)                                  │
│ • Resize ke (224, 224)                                           │
│ • Cast ke float32                                                │
│ • MobileNetV2 preprocess_input (normalize ke [-1, 1])            │
│ • Expand dims → (1, 224, 224, 3)                                │
└────────────────────────────┬─────────────────────────────────────┘
                             │
                             ▼
┌──────────────────────────────────────────────────────────────────┐
│ TAHAP 4: INFERENSI                                               │
│ ──────────────────                                               │
│ • Model.predict(img_array)                                       │
│ • Output: [[sigmoid_value]]                                      │
│ • sigmoid > 0.5 → Katarak                                       │
│ • sigmoid ≤ 0.5 → Normal                                        │
└────────────────────────────┬─────────────────────────────────────┘
                             │
                             ▼
┌──────────────────────────────────────────────────────────────────┐
│ TAHAP 5: RESPONS                                                 │
│ ──────────────────                                               │
│ • JSON response dikirim ke Flutter                               │
│ • { "label": "...", "confidence": ..., "raw_output": ... }      │
│ • Flutter tampilkan hasil ke UI                                  │
└──────────────────────────────────────────────────────────────────┘
```

---

### 2.2 Struktur Direktori Proyek Lengkap

```
C:\Users\AlanzoYu\Documents\Aplikasi skripsi cataract\
│
├── DESIGN_DOCUMENT.md              ← Dokumen ini
├── cataract_rapi.ipynb             ← Notebook Colab asli
├── labels.txt                      ← Label kelas
├── training_history.csv            ← History training
│
├── backend\                        ← FastAPI Backend
│   ├── app.py                      ← Main application
│   ├── requirements.txt            ← Dependencies Python
│   ├── models\                     ← Folder model
│   │   ├── Deteksi_Katarak_MobileNetV2_CLAHE.keras
│   │   └── Deteksi_Katarak_MobileNetV2_CLAHE.h5
│   └── utils\
│       └── preprocessing.py        ← Fungsi CLAHE & preprocessing
│
├── frontend\                       ← Flutter Frontend
│   ├── pubspec.yaml
│   ├── lib\
│   │   ├── main.dart               ← Entry point
│   │   ├── screens\
│   │   │   └── home_screen.dart    ← Halaman utama
│   │   ├── services\
│   │   │   └── api_service.dart    ← HTTP client
│   │   └── models\
│   │       └── prediction.dart     ← Data model
│   └── android\                    ← (auto-generated)
│   └── web\                        ← (auto-generated)
│
└── docs\                           ← Dokumentasi tambahan
    └── api-spec.md                 ← API documentation
```

---

### 2.3 Spesifikasi Backend (FastAPI)

#### 2.3.1 File: `backend/requirements.txt`

```
fastapi==0.104.1
uvicorn[standard]==0.24.0
python-multipart==0.0.6
tensorflow==2.15.0
opencv-python-headless==4.8.1.78
numpy==1.24.3
Pillow==10.1.0
```

#### 2.3.2 File: `backend/utils/preprocessing.py`

```python
"""
Preprocessing pipeline untuk deteksi katarak.
Mengikuti exact pipeline dari notebook Colab:
RGB → LAB → CLAHE on L → LAB → RGB → Resize → float32 → preprocess_input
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
        2. CLAHE (RGB → LAB → CLAHE on L → LAB → RGB)
        3. Cast ke float32
        4. MobileNetV2 preprocess_input (normalize ke [-1, 1])
    
    Args:
        image: Array gambar RGB (H, W, 3)
        
    Returns:
        Array gambar siap inferensi (1, 224, 224, 3) float32
    """
    # Resize
    image = cv2.resize(
        image,
        (IMG_SIZE, IMG_SIZE),
        interpolation=cv2.INTER_AREA
    )

    # CLAHE
    image = apply_clahe(image)

    # Float32
    image = image.astype("float32")

    # MobileNetV2 normalization
    image = preprocess_input(image)

    # Expand dims untuk batch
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
```

#### 2.3.3 File: `backend/app.py`

```python
"""
Backend FastAPI untuk Aplikasi Deteksi Katarak.
Endpoint: POST /predict
Model: MobileNetV2 + CLAHE (.keras / .h5)
"""

import os
import sys
import logging
from pathlib import Path

import cv2
import numpy as np
from fastapi import FastAPI, File, UploadFile, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from tensorflow.keras.models import load_model

from utils.preprocessing import preprocess_image, decode_prediction

# ============================================================
# KONFIGURASI
# ============================================================

BASE_DIR = Path(__file__).resolve().parent
MODEL_DIR = BASE_DIR / "models"

# Coba muat model .keras lebih dulu, fallback ke .h5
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

    if MODEL_KERAS.exists():
        logger.info(f"Memuat model dari: {MODEL_KERAS}")
        model = load_model(str(MODEL_KERAS))
    elif MODEL_H5.exists():
        logger.info(f"Memuat model dari: {MODEL_H5}")
        model = load_model(str(MODEL_H5))
    else:
        logger.error(
            f"Model tidak ditemukan! "
            f"Harap letakkan file model di: {MODEL_DIR}"
        )
        raise FileNotFoundError(
            f"Model tidak ditemukan di {MODEL_DIR}. "
            f"Harap letakkan Deteksi_Katarak_MobileNetV2_CLAHE.keras "
            f"atau .h5"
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
        "model_path": str(MODEL_KERAS if MODEL_KERAS.exists() else MODEL_H5)
    }


@app.post("/predict")
async def predict(file: UploadFile = File(...)):
    """
    Endpoint prediksi katarak.
    
    Menerima gambar mata (JPEG/PNG), melakukan preprocessing
    (CLAHE + Resize + MobileNetV2 normalization), lalu mengembalikan
    hasil prediksi dalam format JSON.
    
    Returns:
        {
            "label": "Normal" | "Katarak",
            "confidence": float (persentase),
            "raw_output": float (nilai sigmoid),
            "filename": str,
            "status": "success"
        }
    """
    # --------------------------------------------------------
    # VALIDASI MODEL
    # --------------------------------------------------------
    if model is None:
        raise HTTPException(
            status_code=503,
            detail="Model belum dimuat. Silakan restart server."
        )

    # --------------------------------------------------------
    # VALIDASI FILE
    # --------------------------------------------------------
    if file.filename is None:
        raise HTTPException(
            status_code=400,
            detail="Nama file tidak ditemukan."
        )

    # Cek ekstensi
    file_ext = Path(file.filename).suffix.lower()
    if file_ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(
            status_code=400,
            detail=(
                f"Format file tidak didukung: {file_ext}. "
                f"Format yang didukung: {', '.join(ALLOWED_EXTENSIONS)}"
            )
        )

    # --------------------------------------------------------
    # BACA FILE
    # --------------------------------------------------------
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

    # --------------------------------------------------------
    # DECODE GAMBAR
    # --------------------------------------------------------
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

    # --------------------------------------------------------
    # PREPROCESSING
    # --------------------------------------------------------
    try:
        processed = preprocess_image(image_rgb)
        logger.info(f"Preprocessing selesai: shape={processed.shape}")

    except Exception as e:
        logger.error(f"Gagal preprocessing: {e}")
        raise HTTPException(
            status_code=500,
            detail=f"Gagal melakukan preprocessing: {str(e)}"
        )

    # --------------------------------------------------------
    # INFERENSI
    # --------------------------------------------------------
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

    # --------------------------------------------------------
    # DECODE HASIL
    # --------------------------------------------------------
    result = decode_prediction(raw_output)
    result["filename"] = file.filename
    result["status"] = "success"

    logger.info(
        f"Hasil: {result['label']} "
        f"({result['confidence']}%)"
    )

    return result


# ============================================================
# MAIN
# ============================================================

if __name__ == "__main__":
    import uvicorn

    uvicorn.run(
        "app:app",
        host="0.0.0.0",
        port=8000,
        reload=True
    )
```

#### 2.3.4 Menjalankan Backend

```bash
# 1. Pindah ke direktori backend
cd C:\Users\AlanzoYu\Documents\Aplikasi skripsi cataract\backend

# 2. Buat virtual environment
python -m venv venv
venv\Scripts\activate

# 3. Install dependencies
pip install -r requirements.txt

# 4. Jalankan server
python app.py
# ATAU
uvicorn app:app --host 0.0.0.0 --port 8000 --reload
```

Server berjalan di: `http://localhost:8000`

**Swagger UI (docs):** `http://localhost:8000/docs`

---

### 2.4 Spesifikasi Frontend (Flutter Cross-Platform)

#### 2.4.1 Inisialisasi Proyek Flutter

```bash
cd C:\Users\AlanzoYu\Documents\Aplikasi skripsi cataract
flutter create frontend
cd frontend
```

#### 2.4.2 File: `frontend/pubspec.yaml`

```yaml
name: cataract_detection
description: Aplikasi Deteksi Katarak dengan MobileNetV2 + CLAHE
publish_to: 'none'
version: 1.0.0+1

environment:
  sdk: '>=3.0.0 <4.0.0'

dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.6
  http: ^1.1.0
  image_picker: ^1.0.4
  path: ^1.8.3

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^3.0.1

flutter:
  uses-material-design: true
```

#### 2.4.3 Struktur Direktori `lib/`

```
frontend\lib\
│
├── main.dart                     ← Entry point Flutter
├── screens\
│   └── home_screen.dart          ← UI halaman utama
├── services\
│   └── api_service.dart          ← HTTP client ke FastAPI
└── models\
    └── prediction.dart           ← Data model Response
```

#### 2.4.4 File: `frontend/lib/models/prediction.dart`

```dart
/// Data model untuk response prediksi dari backend.
class PredictionResult {
  final String label;
  final double confidence;
  final double rawOutput;
  final String filename;
  final String status;

  PredictionResult({
    required this.label,
    required this.confidence,
    required this.rawOutput,
    required this.filename,
    required this.status,
  });

  /// Parse dari JSON response backend.
  factory PredictionResult.fromJson(Map<String, dynamic> json) {
    return PredictionResult(
      label: json['label'] ?? 'Unknown',
      confidence: (json['confidence'] ?? 0).toDouble(),
      rawOutput: (json['raw_output'] ?? 0).toDouble(),
      filename: json['filename'] ?? '',
      status: json['status'] ?? 'error',
    );
  }

  /// Apakah hasilnya katarak?
  bool get isCataract => label == 'Katarak';

  /// Warna berdasarkan hasil.
  bool get isNormal => label == 'Normal';
}
```

#### 2.4.5 File: `frontend/lib/services/api_service.dart`

```dart
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import '../models/prediction.dart';

/// Service untuk berkomunikasi dengan FastAPI backend.
class ApiService {
  /// URL backend FastAPI.
  /// - Android emulator: http://10.0.2.2:8000
  /// - Android physical: http://<IP_LAPTOP>:8000
  /// - Web: http://localhost:8000
  static String get baseUrl {
    if (kIsWeb) {
      return 'http://localhost:8000';
    }
    // Untuk Android emulator, gunakan 10.0.2.2
    // Untuk physical device, ganti dengan IP laptop
    return 'http://10.0.2.2:8000';
  }

  /// Kirim gambar ke backend untuk prediksi.
  ///
  /// [imagePath]: Path lokal file gambar (Android).
  /// [imageBytes]: Bytes gambar (Web).
  /// [fileName]: Nama file.
  Future<PredictionResult> predict({
    String? imagePath,
    Uint8List? imageBytes,
    String fileName = 'image.jpg',
  }) async {
    final uri = Uri.parse('$baseUrl/predict');
    final request = http.MultipartRequest('POST', uri);

    // Tambahkan file ke request
    if (kIsWeb && imageBytes != null) {
      // Web: kirim langsung dari bytes
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          imageBytes,
          filename: fileName,
        ),
      );
    } else if (imagePath != null) {
      // Android: kirim dari file path
      final file = File(imagePath);
      final extension = p.extension(imagePath);
      request.files.add(
        await http.MultipartFile.fromPath(
          'file',
          imagePath,
          filename: 'upload$extension',
        ),
      );
    } else {
      throw Exception('Tidak ada gambar untuk dikirim');
    }

    // Kirim request dengan timeout
    final streamedResponse = await request.send().timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        throw Exception(
          'Koneksi timeout. Pastikan backend berjalan.',
        );
      },
    );

    // Baca response
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      // Parse JSON response
      final Map<String, dynamic> json =
          _parseJson(response.body);
      return PredictionResult.fromJson(json);
    } else {
      throw Exception(
        'Gagal prediksi (HTTP ${response.statusCode}): '
        '${response.body}',
      );
    }
  }

  /// Parse JSON string manual (tanpa dependency json package).
  Map<String, dynamic> _parseJson(String jsonString) {
    // Simple JSON parsing untuk response sederhana
    final result = <String, dynamic>{};
    jsonString = jsonString.trim();

    if (jsonString.startsWith('{') && jsonString.endsWith('}')) {
      jsonString = jsonString.substring(1, jsonString.length - 1);
      final pairs = jsonString.split(',');
      for (final pair in pairs) {
        final colonIndex = pair.indexOf(':');
        if (colonIndex != -1) {
          var key = pair.substring(0, colonIndex).trim();
          var value = pair.substring(colonIndex + 1).trim();

          // Hapus kutip
          key = key.replaceAll('"', '');

          // Parse value types
          if (value == 'true') {
            result[key] = true;
          } else if (value == 'false') {
            result[key] = false;
          } else if (value == 'null') {
            result[key] = null;
          } else if (value.startsWith('"') && value.endsWith('"')) {
            result[key] = value.substring(1, value.length - 1);
          } else {
            result[key] = double.tryParse(value) ?? value;
          }
        }
      }
    }

    return result;
  }

  /// Cek koneksi ke backend.
  Future<bool> checkConnection() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/'))
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
```

#### 2.4.6 File: `frontend/lib/screens/home_screen.dart`

```dart
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../models/prediction.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ApiService _apiService = ApiService();
  final ImagePicker _picker = ImagePicker();

  // State
  File? _selectedFile;
  Uint8List? _webImageBytes;
  String? _webFileName;
  PredictionResult? _result;
  bool _isLoading = false;
  bool _isBackendConnected = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _checkBackend();
  }

  /// Cek apakah backend bisa diakses.
  Future<void> _checkBackend() async {
    final connected = await _apiService.checkConnection();
    setState(() {
      _isBackendConnected = connected;
    });
  }

  /// Ambil gambar dari kamera.
  Future<void> _pickFromCamera() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image != null) {
        await _handlePickedImage(image);
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal mengakses kamera: $e';
      });
    }
  }

  /// Ambil gambar dari galeri.
  Future<void> _pickFromGallery() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image != null) {
        await _handlePickedImage(image);
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal mengakses galeri: $e';
      });
    }
  }

  /// Handle gambar yang sudah dipilih.
  Future<void> _handlePickedImage(XFile image) async {
    if (kIsWeb) {
      final bytes = await image.readAsBytes();
      setState(() {
        _webImageBytes = bytes;
        _webFileName = image.name;
        _selectedFile = null;
        _result = null;
        _errorMessage = null;
      });
    } else {
      setState(() {
        _selectedFile = File(image.path);
        _webImageBytes = null;
        _result = null;
        _errorMessage = null;
      });
    }
  }

  /// Kirim gambar ke backend untuk prediksi.
  Future<void> _predict() async {
    if (_selectedFile == null && _webImageBytes == null) {
      setState(() {
        _errorMessage = 'Pilih gambar terlebih dahulu!';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _result = null;
    });

    try {
      final result = await _apiService.predict(
        imagePath: _selectedFile?.path,
        imageBytes: _webImageBytes,
        fileName: _webFileName ?? 'image.jpg',
      );

      setState(() {
        _result = result;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  /// Reset semua state.
  void _reset() {
    setState(() {
      _selectedFile = null;
      _webImageBytes = null;
      _webFileName = null;
      _result = null;
      _errorMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Deteksi Katarak'),
        centerTitle: true,
        actions: [
          // Status koneksi
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _isBackendConnected
                        ? Icons.check_circle
                        : Icons.error_outline,
                    color: _isBackendConnected
                        ? Colors.green
                        : Colors.red,
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _isBackendConnected ? 'Online' : 'Offline',
                    style: TextStyle(
                      fontSize: 12,
                      color: _isBackendConnected
                          ? Colors.green
                          : Colors.red,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── STATUS KONEKSI ──
            if (!_isBackendConnected)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.wifi_off, color: Colors.red.shade700),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Backend tidak terhubung. '
                        'Pastikan server berjalan di localhost:8000',
                        style: TextStyle(
                          color: Colors.red.shade700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _checkBackend,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),

            // ── AREA GAMBAR ──
            Container(
              height: 300,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.grey.shade300,
                  width: 2,
                ),
              ),
              child: _buildImagePreview(),
            ),

            const SizedBox(height: 16),

            // ── TOMBOL AKSI ──
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading ? null : _pickFromCamera,
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Kamera'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading ? null : _pickFromGallery,
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Galeri'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // ── TOMBOL PREDIKSI ──
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: (_selectedFile != null ||
                        _webImageBytes != null) &&
                    !_isLoading &&
                    _isBackendConnected
                    ? _predict
                    : null,
                icon: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.analytics),
                label: Text(
                  _isLoading ? 'Memproses...' : 'Prediksi',
                  style: const TextStyle(fontSize: 16),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade300,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // ── ERROR MESSAGE ──
            if (_errorMessage != null)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  _errorMessage!,
                  style: TextStyle(color: Colors.red.shade700),
                ),
              ),

            // ── HASIL PREDIKSI ──
            if (_result != null) _buildResultCard(),
          ],
        ),
      ),
    );
  }

  /// Build preview gambar.
  Widget _buildImagePreview() {
    if (kIsWeb && _webImageBytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(
          _webImageBytes!,
          fit: BoxFit.cover,
          width: double.infinity,
        ),
      );
    }

    if (_selectedFile != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          _selectedFile!,
          fit: BoxFit.cover,
          width: double.infinity,
        ),
      );
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.add_a_photo_outlined,
          size: 64,
          color: Colors.grey.shade400,
        ),
        const SizedBox(height: 8),
        Text(
          'Pilih atau ambil gambar mata',
          style: TextStyle(
            color: Colors.grey.shade500,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  /// Build card hasil prediksi.
  Widget _buildResultCard() {
    final isCataract = _result!.isCataract;
    final color = isCataract ? Colors.red : Colors.green;
    final icon = isCataract
        ? Icons.warning_amber_rounded
        : Icons.check_circle_rounded;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          // Icon
          Icon(
            icon,
            size: 64,
            color: color,
          ),
          const SizedBox(height: 12),

          // Label
          Text(
            _result!.label,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 8),

          // Confidence
          Text(
            'Confidence: ${_result!.confidence.toStringAsFixed(2)}%',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 4),

          // Raw output
          Text(
            'Raw Output: ${_result!.rawOutput.toStringAsFixed(4)}',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade500,
            ),
          ),
          const SizedBox(height: 16),

          // Tombol reset
          OutlinedButton.icon(
            onPressed: _reset,
            icon: const Icon(Icons.refresh),
            label: const Text('Prediksi Lagi'),
            style: OutlinedButton.styleFrom(
              foregroundColor: color,
              side: BorderSide(color: color),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
```

#### 2.4.7 File: `frontend/lib/main.dart`

```dart
import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

/// Entry point aplikasi Deteksi Katarak.
void main() {
  runApp(const CataractApp());
}

class CataractApp extends StatelessWidget {
  const CataractApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Deteksi Katarak',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.blue,
        useMaterial3: true,
        brightness: Brightness.light,
      ),
      home: const HomeScreen(),
    );
  }
}
```

#### 2.4.8 Menjalankan Frontend

```bash
# 1. Pindah ke direktori frontend
cd C:\Users\AlanzoYu\Documents\Aplikasi skripsi cataract\frontend

# 2. Install dependencies
flutter pub get

# 3a. Jalankan di Web
flutter run -d chrome

# 3b. Jalankan di Android Emulator
flutter run -d emulator

# 3c. Jalankan di Android Physical Device
flutter run -d <device_id>
```

---

### 2.5 Pengaturan IP untuk Android Physical Device

Jika menjalankan di Android physical device (bukan emulator), ubah IP di `api_service.dart`:

```dart
// Ganti IP ini sesuai IP laptop Anda
static const String baseUrl = 'http://192.168.1.100:8000';
```

Cek IP laptop:
```bash
ipconfig
# Cari "IPv4 Address" pada Wi-Fi adapter
```

---

### 2.6 Checklist Implementasi

```
□ BACKEND
  □ Buat folder backend\ di direktori proyek
  □ Buat folder backend\models\ dan masukkan file .keras/.h5
  □ Buat folder backend\utils\
  □ Buat file backend\requirements.txt
  □ Buat file backend\utils\__init__.py (kosong)
  □ Buat file backend\utils\preprocessing.py
  □ Buat file backend\app.py
  □ Install virtual environment
  □ Install dependencies
  □ Jalankan server, test dengan curl/Postman

□ FRONTEND
  □ flutter create frontend
  □ Edit pubspec.yaml sesuai spesifikasi
  □ flutter pub get
  □ Buat struktur lib\screens\, lib\services\, lib\models\
  □ Buat file prediction.dart
  □ Buat file api_service.dart
  □ Buat file home_screen.dart
  □ Edit main.dart
  □ Jalankan flutter run

□ TESTING
  □ Test POST /predict via Swagger UI (http://localhost:8000/docs)
  □ Test koneksi Flutter → Backend
  □ Test prediksi gambar katarak → label "Katarak"
  □ Test prediksi gambar normal → label "Normal"
  □ Test error handling (file rusak, ukuran besar)
  □ Test di Android dan Web
```

---

### 2.7 Troubleshooting

| Masalah | Solusi |
|---------|--------|
| Backend tidak mau jalan | Cek `pip install -r requirements.txt` |
| Model tidak ditemukan | Pastikan file `.keras` ada di `backend/models/` |
| CORS error di Web | Pastikan `allow_origins=["*"]` di app.py |
| Android tidak bisa koneksi | Ganti `10.0.2.2` dengan IP laptop |
| Timeout | Cek ukuran gambar, maksimal 10MB |
| OpenCV error | Gunakan `opencv-python-headless` |

---

*Document generated for: Deteksi Dini Katarak Skripsi*
*Last updated: 2026-07-20*
