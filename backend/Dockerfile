# Dockerfile untuk Hugging Face Spaces (FastAPI + TensorFlow 2.12)
# HF Spaces Docker SDK mengharuskan app listen di port 7860.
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

# HF Spaces menginjeksi port via $PORT (default 7860)
ENV PORT=7860

# Batasi thread agar hemat memori (penting di free tier)
ENV OMP_NUM_THREADS=2 \
    TF_NUM_INTRAOP_THREADS=2 \
    TF_NUM_INTEROP_THREADS=2 \
    KMP_DUPLICATE_LIB_OK=TRUE

EXPOSE 7860

CMD ["sh", "-c", "uvicorn app:app --host 0.0.0.0 --port $PORT"]
