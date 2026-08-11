# Dockerfile untuk Belmo (FastAPI + TensorFlow 2.12)
# Backend berada di subfolder backend/, sehingga COPY mengarah ke sana.
FROM python:3.10-slim

WORKDIR /app

# Dependensi sistem yang dibutuhkan OpenCV/TensorFlow
RUN apt-get update && apt-get install -y --no-install-recommends \
    libgl1 \
    libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/*

# Copy requirements dulu agar layer pip bisa di-cache
COPY backend/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy kode backend + model .h5
COPY backend/app.py .
COPY backend/utils ./utils
COPY backend/models ./models

# Belmo mendeteksi port dari EXPOSE dan merutekan HTTPS ke sana.
EXPOSE 8000

# Batasi thread agar hemat memori (penting di free tier 512MB)
ENV OMP_NUM_THREADS=2 \
    TF_NUM_INTRAOP_THREADS=2 \
    TF_NUM_INTEROP_THREADS=2 \
    KMP_DUPLICATE_LIB_OK=TRUE

CMD ["uvicorn", "app:app", "--host", "0.0.0.0", "--port", "8000"]
