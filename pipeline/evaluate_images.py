"""Avaliação em imagens reais do ECG-Image-Database (pasta D0) contra os laudos do PTB-XL.

O D0 tem 977 registros do PTB-XL; o número do diretório é o ecg_id (D0_000022 -> 22). Cada registro tem até 10
imagens (variantes _02 ... _15: geradas, escaneadas, fotografadas, amassadas, na tela). Para cada registro do fold:
  sinal original -> classificador (teto)
  cada imagem    -> pipeline.analyze (o mesmo código do app)
e tudo é comparado com os 71 códigos SCP do laudo, nos modos app e forçado do evaluate.py.
O classificador foi treinado nos folds 1-9: fora do fold 10 o resultado é otimista.

Uso: python -m pipeline.evaluate_images [--fold 10] [--limit 5] [--name d0_fold10]
Retoma de onde parou (cache por registro) e aceita --shard k/n como o evaluate.py.
"""

import argparse
import contextlib
import json
import subprocess
import time
from pathlib import Path

import numpy as np
import pandas as pd
import wfdb
from tqdm import tqdm

from . import LEADS, ROOT
from .analyze import Analyzer
from .benchmark import signal_metrics
from .evaluate import OUT_ROOT, aligned_metrics, bootstrap_auroc, label_matrix, save_cache, scp_codes

D0_DIR = ROOT / "data" / "ecg-image-database" / "D0"
CACHE_VERSION = 2  # v2: classificador do PTB-XL; guarda o sinal digitalizado para trocar de classificador sem
# digitalizar de novo, e a cobertura por derivação e o layout para calibrar a rejeição só a partir do cache
SOURCES_EXT = (".png", ".jpeg", ".jpg")  # os PDFs (_01, _14) são as mesmas páginas de _02 e _15


def load_labels(fold: int) -> pd.DataFrame:
    """Registros do D0 no fold (0 = todos), com o laudo (scp_codes) como texto."""
    db = pd.read_csv(ROOT / "data" / "ptbxl" / "ptbxl_database.csv", index_col="ecg_id")
    ids = sorted(int(d.name.split("_")[1]) for d in D0_DIR.iterdir() if d.name.startswith("D0_"))
    if fold:
        ids = [i for i in ids if db.loc[i, "strat_fold"] == fold]
    return db.loc[ids, ["filename_hr", "scp_codes"]]


def record_dir(ecg_id: int) -> Path:
    return D0_DIR / f"D0_{ecg_id:06d}"


def variants(ecg_id: int) -> dict[str, Path]:
    d = record_dir(ecg_id)
    return {f"v{p.stem.rsplit('_', 1)[1]}": p for p in sorted(d.iterdir()) if p.suffix.lower() in SOURCES_EXT}


def run_record(ecg_id: int, analyze: Analyzer, p_empty: np.ndarray) -> dict:
    d = record_dir(ecg_id)
    gt, _ = wfdb.rdsamp(str(d / d.name))  # idêntico ao records500 do PTB-XL
    gt = gt.T
    out = {"p_ref": analyze.model.predict(gt), "cache_version": CACHE_VERSION}
    for key, path in tqdm(variants(ecg_id).items(), desc=f"{ecg_id}", unit="imagem", leave=False):
        t0 = time.time()
        r = analyze(str(path), gate=False)
        out[f"{key}_seconds"] = time.time() - t0
        out[f"{key}_status"] = r.reason or "ok"
        out[f"{key}_p"] = r.probs if r.probs is not None else p_empty
        if r.signal_mv is not None:
            out[f"{key}_signal"] = r.signal_mv.astype(np.float32)
            out[f"{key}_lead_coverage"] = np.array([r.coverage[lead] for lead in LEADS])
            out[f"{key}_layout"] = r.layout
            out[f"{key}_layout_cost"] = r.layout_cost
            out.update({f"{key}_{k}": v for k, v in signal_metrics(gt, r.signal_mv).items()})
            out.update({f"{key}_{k}": v for k, v in aligned_metrics(gt, r.signal_mv).items()})
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--fold", type=int, default=10, help="fold do PTB-XL (0 = todo o D0, inclusive os folds de treino)")
    ap.add_argument("--min-pos", type=int, default=10, help="mínimo de positivos para reportar a classe")
    ap.add_argument("--boot", type=int, default=1000)
    ap.add_argument("--limit", type=int, default=None, help="só os N primeiros registros (teste rápido)")
    ap.add_argument("--name", default=None, help="pasta em data/experiments/ (padrão: d0_fold<N>)")
    ap.add_argument("--device", default=None, help="padrão: cuda se disponível")
    ap.add_argument("--shard", default=None, help="k/n: processa só a k-ésima de n partes e não agrega")
    args = ap.parse_args()
    shard = tuple(map(int, args.shard.split("/"))) if args.shard else None

    out_dir = OUT_ROOT / (args.name or f"d0_fold{args.fold}")
    cache = out_dir / "cache"
    cache.mkdir(parents=True, exist_ok=True)
    labels = load_labels(args.fold)
    if args.limit:
        labels = labels.iloc[: args.limit]
    commit = subprocess.run(["git", "-C", str(ROOT), "rev-parse", "--short", "HEAD"],
                            capture_output=True, text=True).stdout.strip()
    config = "config.json" if not shard else f"config_shard{shard[0]}of{shard[1]}.json"
    (out_dir / config).write_text(json.dumps({**vars(args), "commit": commit, "n": len(labels)}, indent=2))

    def cached(ecg_id: int) -> bool:
        f = cache / f"{ecg_id}.npz"
        if not f.exists():
            return False
        z = np.load(f)
        return int(z["cache_version"]) == CACHE_VERSION and all(f"{k}_p" in z.files for k in variants(ecg_id))

    mine = labels.iloc[shard[0] - 1::shard[1]] if shard else labels
    todo = [i for i in mine.index if not cached(i)]
    if todo:
        analyze = Analyzer(args.device)
        p_empty = analyze.model.predict(np.full((12, 5000), np.nan))
        log = open(out_dir / "digitizer.log", "a")
        rejected = 0
        bar = tqdm(todo, desc=f"parte {shard[0]}/{shard[1]}" if shard else None, unit="ECG", dynamic_ncols=True)
        for i in bar:
            with contextlib.redirect_stdout(log):
                res = run_record(i, analyze, p_empty)
            save_cache(cache / f"{i}.npz", res)
            keys = [k[:-7] for k in res if k.endswith("_status")]
            rejected += sum(res[f"{k}_status"] != "ok" for k in keys)
            bar.set_postfix(rejeitadas=rejected, s_por_imagem=f"{np.mean([res[f'{k}_seconds'] for k in keys]):.1f}")
        log.close()
    if shard:
        print(f"parte {shard[0]}/{shard[1]} concluída ({len(mine)} ECGs). Agregue rodando o mesmo comando sem --shard "
              "quando todas as partes terminarem.")
        return
    tasks = scp_codes()

    ids = list(labels.index)
    recs = [dict(np.load(cache / f"{i}.npz")) for i in ids]
    y = label_matrix(labels.scp_codes, tasks)
    ref = np.stack([r["p_ref"] for r in recs])
    pos = y.sum(0)
    cls = [j for j in range(len(tasks)) if pos[j] >= args.min_pos and pos[j] < len(ids)]
    keys = sorted({k[:-7] for r in recs for k in r if k.endswith("_status")})
    rng = np.random.default_rng(0)

    # previsões lado a lado: laudo, sinal original e cada imagem, nas classes reportadas
    preds = [{"ecg_id": i, "label": tasks[j], "y": int(y[n, j]), "p_signal": float(ref[n, j]),
              **{f"p_{k}": float(r[f"{k}_p"][j]) if f"{k}_p" in r else np.nan for k in keys}}
             for n, (i, r) in enumerate(zip(ids, recs)) for j in cls]

    per_record, per_class, summary = [], [], {"n": len(ids), "classes": len(cls), "commit": commit}
    for k in keys:
        has = np.array([f"{k}_p" in r for r in recs])  # nem todo registro tem todas as variantes
        p = np.stack([r[f"{k}_p"] if f"{k}_p" in r else ref[n] for n, r in enumerate(recs)])
        status = np.array([str(r.get(f"{k}_status", "missing")) for r in recs])
        ok = status == "ok"
        for i, r in zip(ids, recs):
            if f"{k}_p" in r:
                per_record.append({"ecg_id": i, "variant": k, "status": str(r[f"{k}_status"]),
                                   **{m: float(r.get(f"{k}_{m}", np.nan)) for m in
                                      ("pearson", "snr_db", "coverage", "pearson_aligned", "gain", "lag_ms",
                                       "seconds")}})
        for mode, sel in (("app", ok), ("forced", has)):
            for j in tqdm(cls, desc=f"bootstrap {k} {mode}", unit="classe", leave=False):
                if not 0 < y[sel, j].sum() < sel.sum():
                    continue
                stats = bootstrap_auroc(y[sel, j], p[sel, j], ref[sel, j], args.boot, rng)
                per_class.append({"variant": k, "mode": mode, "label": tasks[j], "n": int(sel.sum()),
                                  "n_pos": int(y[sel, j].sum()), **stats})
        pc = pd.DataFrame([c for c in per_class if c["variant"] == k], columns=["mode", "auroc", "auroc_ref"])
        app, forced = pc[pc["mode"] == "app"], pc[pc["mode"] == "forced"]
        pr = pd.DataFrame([r for r in per_record if r["variant"] == k])
        summary[k] = {
            "n_images": int(has.sum()),
            "rejection_rate": float(1 - ok[has].mean()),
            "rejections": pd.Series(status[has & ~ok]).value_counts().to_dict(),
            "median_pearson": float(pr.pearson.median()),
            "median_pearson_aligned": float(pr.pearson_aligned.median()),
            "median_seconds": float(pr.seconds.median()),
            "app_mean_auroc": float(app.auroc.mean()) if len(app) else None,
            "app_mean_auroc_ref": float(app.auroc_ref.mean()) if len(app) else None,
            "forced_mean_auroc": float(forced.auroc.mean()) if len(forced) else None,
            "forced_mean_auroc_ref": float(forced.auroc_ref.mean()) if len(forced) else None,
        }

    pd.DataFrame(preds).to_csv(out_dir / "predictions.csv", index=False)
    pd.DataFrame(per_record).to_csv(out_dir / "per_record.csv", index=False)
    pd.DataFrame(per_class).to_csv(out_dir / "per_class.csv", index=False)
    (out_dir / "summary.json").write_text(json.dumps(summary, indent=2, ensure_ascii=False))
    print(json.dumps(summary, indent=2, ensure_ascii=False))
    print(f"saída em {out_dir}")


if __name__ == "__main__":
    main()
