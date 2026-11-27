"""Protótipo do pipeline foto de ECG -> sinal -> diagnóstico."""

from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIGITIZER_DIR = ROOT / "third_party" / "Open-ECG-Digitizer"
PTBXL_BENCH_DIR = ROOT / "third_party" / "ecg_ptbxl_benchmarking"

LEADS = ["I", "II", "III", "aVR", "aVL", "aVF", "V1", "V2", "V3", "V4", "V5", "V6"]
FS = 500  # Hz, saída do digitalizador
DURATION_S = 10
