---
title: Cataract Detection API
emoji: 👁️
colorFrom: indigo
colorTo: teal
sdk: docker
pinned: false
app_port: 7860
---

# Cataract Detection API

Backend FastAPI untuk deteksi katarak menggunakan MobileNetV2 + CLAHE,
lengkap dengan visualisasi Grad-CAM.

- Endpoint: `POST /predict`
- Health check: `GET /` dan `GET /health`
