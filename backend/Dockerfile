# Dockerfile untuk Google Cloud Run (FastAPI + TensorFlow 2.12)
FROM python:3.10-slim

WORKDIR /app

# Dependensi sistem yang dibutuhkan OpenCV/TensorFlow
RUN apt-get update && apt-get install -y --no-install-recommends \
    libgl1 \
    libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/*

# Copy requirements dulu agar layer pip bisa di-cache
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy kode backend + model .h5
COPY app.py .
COPY utils ./utils
COPY models ./models

# Cloud Run menginjeksi port via $PORT (default 8080)
ENV PORT=8080

# Batasi thread agar hemat memori (penting di free tier)
ENV OMP_NUM_THREADS=2 \
    TF_NUM_INTRAOP_THREADS=2 \
    TF_NUM_INTEROP_THREADS=2 \
    KMP_DUPLICATE_LIB_OK=TRUE

EXPOSE 8080

CMD ["sh", "-c", "uvicorn app:app --host 0.0.0.0 --port $PORT"]
