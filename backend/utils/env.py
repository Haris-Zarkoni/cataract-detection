"""
Wajib di-import PERTAMA KALI sebelum modul TensorFlow.

Menghindari error/hang pada Windows:
- KMP_DUPLICATE_LIB_OK: cegah crash karena OpenMP ganda
- OMP/TF thread: batasi thread agar inisialisasi stabil
"""

import os

os.environ.setdefault("KMP_DUPLICATE_LIB_OK", "TRUE")
os.environ.setdefault("OMP_NUM_THREADS", "2")
os.environ.setdefault("TF_NUM_INTRAOP_THREADS", "2")
os.environ.setdefault("TF_NUM_INTEROP_THREADS", "2")
