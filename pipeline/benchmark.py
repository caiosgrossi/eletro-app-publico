"""Benchmark ponta a ponta com ground truth do PTB-XL.

Para cada registro: sinal original -> ECGFounder (referência)
                    sinal -> papel -> "foto" (severidade s) -> digitalização -> ECGFounder
Mede fidelidade do sinal e quanto o diagnóstico muda por causa da digitalização.

Uso: python -m pipeline.benchmark --per-class 10 --severities 0 0.5 1
"""

import argparse
import ast
import json
import time
import urllib.request
from pathlib import Path

import numpy as np
import pandas as pd
import wfdb
from sklearn.metrics import roc_auc_score

from . import ROOT
from .classify import ECGFounder
from .digitize import Digitizer
from .render import render_paper, simulate_photo

PTBXL_URL = "https://physionet-open.s3.amazonaws.com/ptb-xl/1.0.3/"
PTBXL_DIR = ROOT / "data" / "ptbxl"
OUT_DIR = ROOT / "data" / "benchmark"

# código SCP do PTB-XL -> rótulo do ECGFounder
CLASSES = {
    "NORM": "NORMAL ECG",
    "AFIB": "ATRIAL FIBRILLATION",
    "CLBBB": "LEFT BUNDLE BRANCH BLOCK",
    "CRBBB": "RIGHT BUNDLE BRANCH BLOCK",
    "IMI": "INFERIOR INFARCT",
    "SBRAD": "SINUS BRADYCARDIA",
    "STACH": "SINUS TACHYCARDIA",
    "LVH": "LEFT VENTRICULAR HYPERTROPHY",
}


def pick_records(per_class: int, seed: int = 0) -> pd.DataFrame:
    db = pd.read_csv(PTBXL_DIR / "ptbxl_database.csv", index_col="ecg_id")
    db = db[db.strat_fold == 10]  # fold de teste do PTB-XL
    db["codes"] = db.scp_codes.apply(lambda s: {k for k, v in ast.literal_eval(s).items() if v >= 50 or k in ("AFIB", "SBRAD", "STACH")})
    chosen = []
    for code in CLASSES:
        pool = db[db.codes.apply(lambda c: code in c) & ~db.index.isin(chosen)]
        chosen += list(pool.sample(min(per_class, len(pool)), random_state=seed).index)
    return db.loc[chosen]


def load_record(filename_hr: str) -> np.ndarray:
    local = PTBXL_DIR / filename_hr
    local.parent.mkdir(parents=True, exist_ok=True)
    for ext in (".hea", ".dat"):
        if not local.with_suffix(ext).exists():
            urllib.request.urlretrieve(PTBXL_URL + filename_hr + ext, local.with_suffix(ext))
    sig, _ = wfdb.rdsamp(str(local))
    return sig.T  # (12, 5000) mV, ordem I..V6 igual à nossa


def signal_metrics(gt: np.ndarray, est: np.ndarray) -> dict:
    """Pearson e SNR por derivação, só onde a digitalização tem valor."""
    corrs, snrs, cover = [], [], []
    for g, e in zip(gt, est):
        ok = ~np.isnan(e)
        cover.append(ok.mean())
        if ok.sum() < 100:
            continue
        g0, e0 = g[ok] - np.median(g[ok]), e[ok] - np.median(e[ok])
        if g0.std() < 1e-6 or e0.std() < 1e-6:
            continue
        corrs.append(np.corrcoef(g0, e0)[0, 1])
        snrs.append(10 * np.log10(np.sum(g0**2) / np.sum((g0 - e0) ** 2)))
    return {
        "pearson": float(np.median(corrs)) if corrs else np.nan,
        "snr_db": float(np.median(snrs)) if snrs else np.nan,
        "coverage": float(np.mean(cover)),
    }


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--per-class", type=int, default=10)
    ap.add_argument("--severities", type=float, nargs="+", default=[0.0, 0.5, 1.0])
    ap.add_argument("--device", default=None, help="padrão: cuda se disponível")
    args = ap.parse_args()

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    recs = pick_records(args.per_class)
    print(f"{len(recs)} registros do PTB-XL (fold 10)")
    digitizer, model = Digitizer(args.device), ECGFounder(args.device)
    idx = {code: model.labels.index(lbl) for code, lbl in CLASSES.items()}
    rng = np.random.default_rng(0)

    rows = []
    for ecg_id, rec in recs.iterrows():
        gt = load_record(rec.filename_hr)
        p_gt = model.predict(gt)
        paper = OUT_DIR / f"{ecg_id}_paper.png"
        render_paper(gt, str(paper))
        for sev in args.severities:
            photo = OUT_DIR / f"{ecg_id}_photo_s{sev:.1f}.jpg"
            simulate_photo(str(paper), str(photo), sev, rng)
            row = {"ecg_id": ecg_id, "severity": sev, "codes": sorted(rec.codes)}
            t0 = time.time()
            try:
                d = digitizer(str(photo))
                row.update(signal_metrics(gt, d.signal_mv), layout=d.layout, ok=d.layout != "Unknown layout")
                p_dig = model.predict(d.signal_mv)
            except Exception as e:  # falha de digitalização conta como erro
                row.update(ok=False, error=str(e))
                p_dig = np.full_like(p_gt, np.nan)
            row["seconds"] = time.time() - t0
            for code, i in idx.items():
                row[f"gt_{code}"] = float(p_gt[i])
                row[f"dig_{code}"] = float(p_dig[i])
            row["top1_gt"] = model.labels[int(np.argmax(p_gt[1:]) + 1)]  # ignora "ABNORMAL ECG"
            row["top1_dig"] = model.labels[int(np.nanargmax(p_dig[1:]) + 1)] if not np.isnan(p_dig).all() else None
            rows.append(row)
            print(f"{ecg_id} s={sev:.1f} ok={row['ok']} r={row.get('pearson', np.nan):.3f} "
                  f"snr={row.get('snr_db', np.nan):.1f}dB {row['seconds']:.1f}s")

    df = pd.DataFrame(rows)
    df.to_csv(OUT_DIR / "results.csv", index=False)

    summary = {}
    for sev, g in df.groupby("severity"):
        s = {
            "n": len(g),
            "layout_ok_rate": float(g.ok.mean()),
            "median_pearson": float(g.pearson.median()),
            "median_snr_db": float(g.snr_db.median()),
            "median_coverage": float(g.coverage.median()),
            "top1_agreement": float((g.top1_gt == g.top1_dig).mean()),
            "median_seconds": float(g.seconds.median()),
            "auroc": {},
        }
        for code in CLASSES:
            y = g.codes.apply(lambda c: code in c).values
            if 0 < y.sum() < len(y):
                dig = g[f"dig_{code}"].fillna(0).values
                s["auroc"][code] = {
                    "sinal_original": round(roc_auc_score(y, g[f"gt_{code}"]), 3),
                    "foto_digitalizada": round(roc_auc_score(y, dig), 3),
                }
        summary[f"severity_{sev}"] = s
    (OUT_DIR / "summary.json").write_text(json.dumps(summary, indent=2, ensure_ascii=False))
    print(json.dumps(summary, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
