"""Avaliação no fold de teste inteiro do PTB-XL contra os laudos (os 71 códigos SCP).

Para cada registro: sinal original -> classificador (teto)
                    sinal -> papel -> foto simulada (severidade s) -> pipeline.analyze (o mesmo código do app)
O ground truth é o laudo do PTB-XL: cada código SCP presente em scp_codes, com qualquer probabilidade, conta como positivo.
O classificador foi treinado nos folds 1-9 (PTB-XL 1.0.1), então só o fold 10 é teste limpo.
Reporta as classes com pelo menos --min-pos positivos no fold, com IC de 95% por bootstrap de registros, em dois modos:
  app:     como o app, só nas fotos aceitas pelo filtro (mais a taxa de rejeição);
  forçado: em todas as fotos, classificando o que foi digitalizado mesmo quando o app rejeitaria; sem sinal algum
           (erro de digitalização), o modelo recebe um sinal vazio.

Uso: python -m pipeline.evaluate --severities 0 [--layout 12x1] [--limit 20] [--name fold10]
Retoma de onde parou: cada registro fica em cache em <saída>/cache/.
Em paralelo: rode --shard 1/2 e --shard 2/2 com o mesmo --name (cada um só preenche o cache) e depois o mesmo comando
sem --shard, que só agrega.
No 12x1 rode um processo só: cada um usa 10-13 GB de GPU e dois na RTX 4090 falham por falta de memória (e as fotos
ficariam no cache como digitization_error).
"""

import argparse
import ast
import contextlib
import json
import subprocess
import time
from datetime import date
from pathlib import Path

import numpy as np
import pandas as pd
import wfdb
from sklearn.metrics import roc_auc_score
from tqdm import tqdm

from . import ROOT
from .analyze import Analyzer
from .benchmark import load_record, signal_metrics
from .render import LAYOUTS, render_paper, simulate_photo

PTBXL_FULL = ROOT / "ptb-xl-1.0.3"  # cópia completa local, se existir; senão baixa sob demanda
OUT_ROOT = ROOT / "data" / "experiments"
# v2: probabilidades também nas fotos rejeitadas (modo forçado); v3: classificador do PTB-XL;
# v4: sinal digitalizado no cache, para avaliar outro classificador sem digitalizar de novo
CACHE_VERSION = 4
MAX_LAG = 50  # amostras (100 ms): o traço digitalizado sai deslocado alguns ms em relação ao WFDB


def save_cache(path: Path, res: dict) -> None:
    # grava e só depois renomeia: uma interrupção no meio não deixa um .npz corrompido que quebraria a retomada
    tmp = path.with_suffix(".tmp.npz")
    np.savez_compressed(tmp, **res)
    tmp.replace(path)


def scp_codes() -> list[str]:
    """Os 71 códigos na ordem das saídas do classificador."""
    return sorted(pd.read_csv(ROOT / "data" / "ptbxl" / "scp_statements.csv", index_col=0).index)


def load_labels(fold: int) -> pd.DataFrame:
    """Registros do fold com o laudo (scp_codes) como texto, como no ptbxl_database.csv."""
    db = pd.read_csv(ROOT / "data" / "ptbxl" / "ptbxl_database.csv", index_col="ecg_id")
    return db.loc[db.strat_fold == fold, ["filename_hr", "scp_codes"]]


def label_matrix(scp: pd.Series, codes: list[str]) -> np.ndarray:
    return np.array([[c in ast.literal_eval(s) for c in codes] for s in scp], dtype=int)


def read_signal(filename_hr: str) -> np.ndarray:
    local = PTBXL_FULL / filename_hr
    if local.with_suffix(".dat").exists():
        sig, _ = wfdb.rdsamp(str(local))
        return sig.T
    return load_record(filename_hr)


def aligned_metrics(gt: np.ndarray, est: np.ndarray) -> dict:
    """Pearson e ganho por derivação depois de compensar o atraso (correlação cruzada até MAX_LAG)."""
    corrs, gains, lags = [], [], []
    for g, e in zip(gt, est):
        ok = ~np.isnan(e)
        if ok.sum() < 100:
            continue
        e0 = e[ok] - np.median(e[ok])
        best_r, best_lag = -np.inf, 0
        for lag in range(-MAX_LAG, MAX_LAG + 1):
            g0 = np.roll(g, lag)[ok]
            g0 = g0 - np.median(g0)
            if g0.std() < 1e-6 or e0.std() < 1e-6:
                continue
            r = np.corrcoef(g0, e0)[0, 1]
            if r > best_r:
                best_r, best_lag = r, lag
        if np.isfinite(best_r):
            g0 = np.roll(g, best_lag)[ok]
            corrs.append(best_r)
            gains.append(e0.std() / (g0 - np.median(g0)).std())
            lags.append(best_lag * 2)  # ms a 500 Hz
    med = lambda v: float(np.median(v)) if v else np.nan  # noqa: E731
    return {"pearson_aligned": med(corrs), "gain": med(gains), "lag_ms": med(lags)}


def run_record(ecg_id: int, filename_hr: str, severities: list[float], analyze: Analyzer, work: Path,
               p_empty: np.ndarray, layout: str) -> dict:
    gt = read_signal(filename_hr)
    out = {"p_ref": analyze.model.predict(gt), "cache_version": CACHE_VERSION, "layout": layout}
    paper = work / f"{ecg_id}_paper.png"
    render_paper(gt, str(paper), layout=layout)
    for sev in severities:
        photo = work / f"{ecg_id}_s{sev:.1f}.jpg"
        # seed por (registro, severidade): a mesma foto em qualquer execução
        simulate_photo(str(paper), str(photo), sev, np.random.default_rng([ecg_id, round(sev * 10)]))
        t0 = time.time()
        r = analyze(str(photo), gate=False)
        key = f"s{sev:.1f}"
        out[f"{key}_seconds"] = time.time() - t0
        out[f"{key}_status"] = r.reason or "ok"
        out[f"{key}_p"] = r.probs if r.probs is not None else p_empty
        if r.signal_mv is not None:
            out[f"{key}_signal"] = r.signal_mv.astype(np.float16)
            out.update({f"{key}_{k}": v for k, v in signal_metrics(gt, r.signal_mv).items()})
            out.update({f"{key}_{k}": v for k, v in aligned_metrics(gt, r.signal_mv).items()})
        photo.unlink()
    paper.unlink()
    return out


def bootstrap_auroc(y: np.ndarray, p: np.ndarray, ref: np.ndarray, n_boot: int, rng: np.random.Generator) -> dict:
    """AUROC da foto, do teto e da diferença pareada, com IC de 95% por reamostragem de registros."""
    base = {"auroc": roc_auc_score(y, p), "auroc_ref": roc_auc_score(y, ref)}
    boots = []
    for _ in range(n_boot):
        i = rng.integers(0, len(y), len(y))
        if 0 < y[i].sum() < len(i):
            boots.append((roc_auc_score(y[i], p[i]), roc_auc_score(y[i], ref[i])))
    b = np.array(boots)
    lo, hi = np.percentile(b, [2.5, 97.5], axis=0)
    dlo, dhi = np.percentile(b[:, 0] - b[:, 1], [2.5, 97.5])
    return {**base, "ci_lo": lo[0], "ci_hi": hi[0], "ref_ci_lo": lo[1], "ref_ci_hi": hi[1],
            "delta": base["auroc"] - base["auroc_ref"], "delta_ci_lo": dlo, "delta_ci_hi": dhi}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--fold", type=int, default=10)
    ap.add_argument("--severities", type=float, nargs="+", default=[0.0])
    ap.add_argument("--layout", choices=LAYOUTS, default="3x4", help="formato do papel impresso")
    ap.add_argument("--min-pos", type=int, default=30, help="mínimo de positivos no fold para reportar a classe")
    ap.add_argument("--boot", type=int, default=1000)
    ap.add_argument("--limit", type=int, default=None, help="só os N primeiros registros (teste rápido)")
    ap.add_argument("--name", default=None, help="pasta em data/experiments/ (padrão: <data>_fold<N>)")
    ap.add_argument("--device", default=None, help="padrão: cuda se disponível")
    ap.add_argument("--shard", default=None, help="k/n: processa só a k-ésima de n partes e não agrega")
    args = ap.parse_args()
    shard = tuple(map(int, args.shard.split("/"))) if args.shard else None

    out_dir = OUT_ROOT / (args.name or f"{date.today()}_fold{args.fold}_{args.layout}")
    cache, work = out_dir / "cache", out_dir / "work"
    cache.mkdir(parents=True, exist_ok=True)
    work.mkdir(exist_ok=True)
    labels = load_labels(args.fold)
    if args.limit:
        labels = labels.iloc[: args.limit]
    commit = subprocess.run(["git", "-C", str(ROOT), "rev-parse", "--short", "HEAD"],
                            capture_output=True, text=True).stdout.strip()
    config = "config.json" if not shard else f"config_shard{shard[0]}of{shard[1]}.json"
    (out_dir / config).write_text(json.dumps({**vars(args), "commit": commit, "n": len(labels)}, indent=2))

    keys = [f"s{s:.1f}" for s in args.severities]

    def cached(ecg_id: int) -> bool:
        # cache vale só se for da versão atual e tiver todas as severidades pedidas
        f = cache / f"{ecg_id}.npz"
        if not f.exists():
            return False
        z = np.load(f)
        return "cache_version" in z.files and int(z["cache_version"]) == CACHE_VERSION \
            and str(z["layout"]) == args.layout and all(f"{k}_p" in z.files for k in keys)

    mine = labels.iloc[shard[0] - 1::shard[1]] if shard else labels
    todo = [row for row in mine.itertuples() if not cached(row.Index)]
    if todo:
        analyze = Analyzer(args.device)  # só carrega os modelos se houver o que processar
        p_empty = analyze.model.predict(np.full((12, 5000), np.nan))
        # o digitalizador imprime diagnósticos internos a cada foto; vão para o log para não atropelar a barra
        log = open(out_dir / "digitizer.log", "a")
        rejected = 0
        desc = f"parte {shard[0]}/{shard[1]}" if shard else None
        bar = tqdm(todo, desc=desc, unit="ECG", dynamic_ncols=True)
        for row in bar:
            with contextlib.redirect_stdout(log):
                res = run_record(row.Index, row.filename_hr, args.severities, analyze, work, p_empty, args.layout)
            save_cache(cache / f"{row.Index}.npz", res)
            rejected += sum(res[f"{k}_status"] != "ok" for k in keys)
            bar.set_postfix(rejeitadas=rejected, s_por_foto=f"{np.mean([res[f'{k}_seconds'] for k in keys]):.1f}")
        log.close()
    if shard:
        print(f"parte {shard[0]}/{shard[1]} concluída ({len(mine)} ECGs). Agregue rodando o mesmo comando sem --shard "
              "quando todas as partes terminarem.")
        return
    tasks = scp_codes()

    # agrega a partir do cache
    ids = list(labels.index)
    recs = [dict(np.load(cache / f"{i}.npz")) for i in ids]
    y = label_matrix(labels.scp_codes, tasks)
    ref = np.stack([r["p_ref"] for r in recs])
    pos = y.sum(0)
    cls = [j for j in range(len(tasks)) if pos[j] >= args.min_pos and pos[j] < len(ids)]
    rng = np.random.default_rng(0)

    per_record, per_class, summary = [], [], {"n": len(ids), "classes": len(cls), "commit": commit}
    for k in keys:
        p = np.stack([r[f"{k}_p"] for r in recs])
        status = np.array([str(r[f"{k}_status"]) for r in recs])
        ok = status == "ok"
        for i, r in zip(ids, recs):
            per_record.append({"ecg_id": i, "severity": k, "status": str(r[f"{k}_status"]),
                               **{m: float(r.get(f"{k}_{m}", np.nan)) for m in
                                  ("pearson", "snr_db", "coverage", "pearson_aligned", "gain", "lag_ms", "seconds")}})
        for mode, sel in (("app", ok), ("forced", np.ones_like(ok))):
            for j in tqdm(cls, desc=f"bootstrap {k} {mode}", unit="classe", leave=False):
                if not 0 < y[sel, j].sum() < sel.sum():
                    continue
                stats = bootstrap_auroc(y[sel, j], p[sel, j], ref[sel, j], args.boot, rng)
                per_class.append({"severity": k, "mode": mode, "label": tasks[j], "n": int(sel.sum()),
                                  "n_pos": int(y[sel, j].sum()), **stats})
        pc = pd.DataFrame([c for c in per_class if c["severity"] == k], columns=["mode", "auroc", "auroc_ref"])
        app, forced = pc[pc["mode"] == "app"], pc[pc["mode"] == "forced"]
        pr = pd.DataFrame([r for r in per_record if r["severity"] == k])
        summary[k] = {
            "rejection_rate": float(1 - ok.mean()),
            "rejections": pd.Series(status[~ok]).value_counts().to_dict(),
            "median_pearson": float(pr.pearson.median()),
            "median_pearson_aligned": float(pr.pearson_aligned.median()),
            "median_gain": float(pr.gain.median()),
            "median_lag_ms": float(pr.lag_ms.median()),
            "median_seconds": float(pr.seconds.median()),
            "app_mean_auroc": float(app.auroc.mean()) if len(app) else None,
            "app_mean_auroc_ref": float(app.auroc_ref.mean()) if len(app) else None,
            "forced_mean_auroc": float(forced.auroc.mean()) if len(forced) else None,
            "forced_mean_auroc_ref": float(forced.auroc_ref.mean()) if len(forced) else None,
        }

    pd.DataFrame(per_record).to_csv(out_dir / "per_record.csv", index=False)
    pd.DataFrame(per_class).to_csv(out_dir / "per_class.csv", index=False)
    (out_dir / "summary.json").write_text(json.dumps(summary, indent=2, ensure_ascii=False))
    print(json.dumps(summary, indent=2, ensure_ascii=False))
    print(f"saída em {out_dir}")


if __name__ == "__main__":
    main()
