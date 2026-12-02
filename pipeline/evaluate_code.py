"""Avaliação no CODE-test (Ribeiro et al., Nat Commun 2020): o app contra residentes e estudantes de medicina.

São 827 exames com padrão-ouro de cardiologistas e a leitura de dois residentes de cardiologia, dois de emergência e
dois estudantes (cada leitor viu metade dos exames), em 6 classes. Para cada exame:
    sinal original -> classificador                                   (teto, R0)
    sinal composto no 3×4, mascarado como o papel -> classificador    (formato, R1)
    sinal -> papel 3×4 -> foto simulada (severidade s) -> pipeline.analyze   (o mesmo código do app, R3)
O classificador nunca viu o CODE: é uma validação externa (Brasil, Telessaúde-MG) do modelo treinado no PTB-XL.

Exames de 7 s (65% do conjunto): o papel 3×4 tem 10 s. Cada coluna recebe um trecho real de 2,5 s da derivação; quando
a janela da coluna passa do fim do exame, o trecho é o final do exame (as colunas 3 e 4 podem repetir o mesmo intervalo
de tempo). A tira de ritmo (DII) tem o exame inteiro e segue como linha reta (0 mV) até 10 s: em branco, o digitalizador
toma a tira curta como referência da largura do papel e desloca as colunas 3 e 4 (no exame 0, Pearson de V4-V6 caiu
para 0,2-0,4). Para o classificador, 0 mV e derivação ausente dão a mesma entrada. Os resultados saem também separados
por duração.

Limiar: o leitor humano responde sim ou não, então o app também precisa de um limiar por classe. O principal é o que
maximiza o F1 no fold 9 do PTB-XL com entrada mascarada no 3×4, sem olhar o CODE. O limiar ótimo no próprio teste, como
o de Ribeiro et al., sai só como referência otimista.

Uso: python -m pipeline.evaluate_code --severities 0 1 [--limit 20] [--name code_test]
     python -m pipeline.evaluate_code --classe LBBB --limit 20   (teste rápido: 10 positivos e 10 negativos da classe)
Retoma de onde parou (cache por exame em <saída>/cache/). Em paralelo: --shard k/n com o mesmo --name em cada processo
e depois o mesmo comando sem --shard, que só agrega.
"""

import argparse
import contextlib
import json
import subprocess
import time
from datetime import date
from pathlib import Path

import h5py
import numpy as np
import pandas as pd
import torch
from scipy.signal import resample_poly
from scipy.stats import binomtest
from sklearn.metrics import roc_auc_score
from tqdm import tqdm

from . import FS, LEADS, ROOT
from .analyze import Analyzer
from .benchmark import signal_metrics
from .classify import MODEL_FS, STRIDE, WINDOW, Classifier, preprocess
from .evaluate import aligned_metrics, label_matrix, save_cache
from .render import LAYOUT_3X4, render_paper, simulate_photo

CODE_ROOT = ROOT / "data" / "code-test"
OUT_ROOT = ROOT / "data" / "experiments"
CODE_FS = 400
CODE_LEADS = ["I", "II", "III", "aVL", "aVF", "aVR", "V1", "V2", "V3", "V4", "V5", "V6"]  # ordem do HDF5 (README)
CLASSES = {"1dAVb": "1AVB", "RBBB": "CRBBB", "LBBB": "CLBBB", "SB": "SBRAD", "AF": "AFIB", "ST": "STACH"}
READERS = {"cardiology_residents": "res. cardiologia", "emergency_residents": "res. emergência",
           "medical_students": "estudantes", "dnn": "DNN de Ribeiro et al."}
N = FS * 10
SEG = N // 4
CACHE_VERSION = 2  # v2: tira de ritmo do exame de 7 s completada com linha reta


def find_data(root: Path) -> Path:
    # o zip do Zenodo pode vir aninhado (data/code-test/data/...); vale a pasta que tem o HDF5
    hits = sorted(root.rglob("ecg_tracings.hdf5"))
    if not hits:
        raise SystemExit(f"ecg_tracings.hdf5 não encontrado em {root}")
    return hits[0].parent


def load_code(data: Path) -> tuple[np.ndarray, np.ndarray]:
    """Sinais (827, 12, 5000) em mV a 500 Hz na ordem LEADS, NaN depois do fim, e duração de cada exame em amostras.

    O README diz escala de 1e-4 V, mas a amplitude pico a pico mediana do QRS em DII é ~1,9, o que só faz sentido em mV.
    """
    x = h5py.File(data / "ecg_tracings.hdf5", "r")["tracings"][:].astype(np.float64)  # (827, 4096, 12)
    x = x[:, :, [CODE_LEADS.index(lead) for lead in LEADS]].transpose(0, 2, 1)
    out = np.full((len(x), 12, N), np.nan)
    lengths = np.zeros(len(x), dtype=int)
    for i, e in enumerate(x):
        # o zero de preenchimento fica dos dois lados; o exame é o trecho entre a primeira e a última amostra não nula
        nz = np.flatnonzero(np.abs(e).sum(0) > 0)
        s = resample_poly(e[:, nz[0]:nz[-1] + 1], FS, CODE_FS, axis=1)[:, :N]
        out[i, :, :s.shape[1]] = s
        lengths[i] = s.shape[1]
    return out, lengths


def compose_3x4(sig: np.ndarray, length: int) -> np.ndarray:
    """O que o papel 3×4 mostra, em (12, 5000) com NaN no resto: cada derivação na sua coluna e DII inteira."""
    out = np.full_like(sig, np.nan)
    for c in range(4):
        src = min(c * SEG, length - SEG)  # exame curto: a coluna que passaria do fim pega os últimos 2,5 s
        for row in LAYOUT_3X4:
            j = LEADS.index(row[c])
            out[j, c * SEG:(c + 1) * SEG] = sig[j, src:src + SEG]
    ii = LEADS.index("II")
    out[ii] = 0.0
    out[ii, :length] = sig[ii, :length]
    return out


@torch.no_grad()
def predict_ceiling(clf: Classifier, sig: np.ndarray, length: int) -> np.ndarray:
    """Teto no sinal original só com as janelas de 2,5 s que cabem no exame: no de 7 s, as janelas do fim seriam só
    zeros, e o máximo entre janelas pegaria a resposta do modelo a um sinal vazio (a mesma em todo exame curto)."""
    w = preprocess(sig)
    n = 1 + (length * MODEL_FS // FS - WINDOW) // STRIDE
    x = torch.from_numpy(w[:n]).float().to(clf.device)
    return torch.sigmoid(clf.model(x)).amax(0).cpu().numpy()


def ptbxl_thresholds(clf: Classifier) -> dict[str, float]:
    """Limiar que maximiza o F1 de cada classe no fold 9 do PTB-XL, com a entrada mascarada no 3×4 (como no papel)."""
    from .train_masked import CACHE, predict

    db = pd.read_csv(ROOT / "data" / "ptbxl" / "ptbxl_database.csv", index_col="ecg_id")
    sel = (db.strat_fold == 9).to_numpy()  # o cache x100 segue a ordem do ptbxl_database.csv
    x = torch.from_numpy(np.load(CACHE, mmap_mode="r")[sel]).to(clf.device)
    p = predict(clf.model, x, masked=True)
    codes = list(CLASSES.values())
    y = label_matrix(db.scp_codes[sel], codes)
    return {code: best_f1(y[:, k], p[:, clf.labels.index(code)])[0] for k, code in enumerate(codes)}


def best_f1(y: np.ndarray, p: np.ndarray) -> tuple[float, float]:
    """(limiar, F1) que maximiza o F1, varrendo os valores de p."""
    order = np.argsort(-p)
    tp = np.cumsum(y[order])
    f1 = 2 * tp / (np.arange(1, len(p) + 1) + y.sum())
    k = int(np.argmax(f1))
    return float(p[order[k]]), float(f1[k])


def scores(y: np.ndarray, yhat: np.ndarray) -> dict:
    tp, fp = int((yhat & y).sum()), int((yhat & ~y).sum())
    fn, tn = int((~yhat & y).sum()), int((~yhat & ~y).sum())
    div = lambda a, b: a / b if b else np.nan  # noqa: E731
    return {"ppv": div(tp, tp + fp), "sens": div(tp, tp + fn), "spec": div(tn, tn + fp),
            "f1": div(2 * tp, 2 * tp + fp + fn)}


def paired(y: np.ndarray, a: np.ndarray, b: np.ndarray, n_boot: int, rng: np.random.Generator) -> dict:
    """F1 de a menos F1 de b com IC de 95% por bootstrap de exames, e McNemar exato nos acertos."""
    d = []
    for _ in range(n_boot):
        i = rng.integers(0, len(y), len(y))
        d.append(scores(y[i], a[i])["f1"] - scores(y[i], b[i])["f1"])
    lo, hi = np.nanpercentile(d, [2.5, 97.5])
    ok_a, ok_b = a == y, b == y
    n01, n10 = int((ok_a & ~ok_b).sum()), int((~ok_a & ok_b).sum())
    p = binomtest(n01, n01 + n10).pvalue if n01 + n10 else 1.0
    return {"df1": scores(y, a)["f1"] - scores(y, b)["f1"], "df1_lo": lo, "df1_hi": hi,
            "only_app_right": n01, "only_reader_right": n10, "mcnemar_p": p}


def run_exam(i: int, sig: np.ndarray, length: int, severities: list[float], analyze: Analyzer, work: Path,
             p_empty: np.ndarray) -> dict:
    paper_sig = compose_3x4(sig, length)
    out = {"p_mask": analyze.model.predict(paper_sig),
           "cache_version": CACHE_VERSION}
    paper = work / f"{i}_paper.png"
    render_paper(paper_sig, str(paper), layout="3x4")
    for sev in severities:
        photo = work / f"{i}_s{sev:.1f}.jpg"
        simulate_photo(str(paper), str(photo), sev, np.random.default_rng([i, round(sev * 10)]))
        t0 = time.time()
        r = analyze(str(photo), gate=False)
        key = f"s{sev:.1f}"
        out[f"{key}_seconds"] = time.time() - t0
        out[f"{key}_status"] = r.reason or "ok"
        out[f"{key}_p"] = r.probs if r.probs is not None else p_empty
        if r.signal_mv is not None:
            # o sinal digitalizado fica no cache para avaliar outro classificador sem digitalizar de novo
            out[f"{key}_signal"] = r.signal_mv.astype(np.float16)
            out.update({f"{key}_{k}": v for k, v in signal_metrics(paper_sig, r.signal_mv).items()})
            out.update({f"{key}_{k}": v for k, v in aligned_metrics(paper_sig, r.signal_mv).items()})
        photo.unlink()
    paper.unlink()
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--data", type=Path, default=CODE_ROOT, help="pasta com o ecg_tracings.hdf5 (busca recursiva)")
    ap.add_argument("--severities", type=float, nargs="+", default=[0.0, 1.0])
    ap.add_argument("--boot", type=int, default=1000)
    ap.add_argument("--limit", type=int, default=None, help="só os N primeiros exames (teste rápido)")
    ap.add_argument("--classe", choices=list(CLASSES), default=None,
                    help="com --limit: metade positivos e metade negativos dessa classe, para a AUROC ter os dois lados")
    ap.add_argument("--name", default=None, help="pasta em data/experiments/ (padrão: <data>_code_test)")
    ap.add_argument("--device", default=None, help="padrão: cuda se disponível")
    ap.add_argument("--shard", default=None, help="k/n: processa só a k-ésima de n partes e não agrega")
    args = ap.parse_args()
    shard = tuple(map(int, args.shard.split("/"))) if args.shard else None

    data = find_data(args.data)
    out_dir = OUT_ROOT / (args.name or f"{date.today()}_code_test")
    cache, work = out_dir / "cache", out_dir / "work"
    cache.mkdir(parents=True, exist_ok=True)
    work.mkdir(exist_ok=True)
    sigs, lengths = load_code(data)
    ids = list(range(len(sigs)))[: args.limit]
    if args.classe and args.limit:
        g = pd.read_csv(data / "annotations" / "gold_standard.csv")[args.classe].to_numpy().astype(bool)
        half = args.limit // 2
        ids = sorted(list(np.flatnonzero(g)[:half]) + list(np.flatnonzero(~g)[:args.limit - half]))
    commit = subprocess.run(["git", "-C", str(ROOT), "describe", "--always", "--dirty"],
                            capture_output=True, text=True).stdout.strip()
    config = "config.json" if not shard else f"config_shard{shard[0]}of{shard[1]}.json"
    (out_dir / config).write_text(json.dumps({**vars(args), "data": str(data), "commit": commit, "n": len(ids)},
                                             indent=2))
    keys = [f"s{s:.1f}" for s in args.severities]

    def cached(i: int) -> bool:
        f = cache / f"{i}.npz"
        if not f.exists():
            return False
        z = np.load(f)
        return int(z["cache_version"]) == CACHE_VERSION and all(f"{k}_p" in z.files for k in keys)

    mine = ids[shard[0] - 1::shard[1]] if shard else ids
    todo = [i for i in mine if not cached(i)]
    if todo:
        analyze = Analyzer(args.device)
        p_empty = analyze.model.predict(np.full((12, N), np.nan))
        log = open(out_dir / "digitizer.log", "a")
        rejected = 0
        bar = tqdm(todo, desc=f"parte {shard[0]}/{shard[1]}" if shard else None, unit="ECG", dynamic_ncols=True)
        for i in bar:
            with contextlib.redirect_stdout(log):
                res = run_exam(i, sigs[i], lengths[i], args.severities, analyze, work, p_empty)
            save_cache(cache / f"{i}.npz", res)
            rejected += sum(res[f"{k}_status"] != "ok" for k in keys)
            bar.set_postfix(rejeitadas=rejected, s_por_foto=f"{np.mean([res[f'{k}_seconds'] for k in keys]):.1f}")
        log.close()
    if shard:
        print(f"parte {shard[0]}/{shard[1]} concluída ({len(mine)} exames). Agregue rodando o mesmo comando sem "
              "--shard quando todas as partes terminarem.")
        return

    # agrega a partir do cache
    clf = Classifier(args.device)
    thr = ptbxl_thresholds(clf)
    col = [clf.labels.index(c) for c in CLASSES.values()]
    gold = pd.read_csv(data / "annotations" / "gold_standard.csv").to_numpy().astype(bool)[ids]
    readers = {}
    for f, name in READERS.items():
        df = pd.read_csv(data / "annotations" / f"{f}.csv")
        readers[name] = df[list(CLASSES)].to_numpy().astype(bool)[ids]
    recs = [dict(np.load(cache / f"{i}.npz")) for i in ids]
    short = lengths[ids] < N
    ref = np.stack([predict_ceiling(clf, sigs[i], lengths[i]) for i in ids])
    probs = {"teto (sinal original)": ref[:, col],
             "3×4 sem imagem": np.stack([r["p_mask"] for r in recs])[:, col]}
    status = {}
    for k in keys:
        probs[f"app {k}"] = np.stack([r[f"{k}_p"] for r in recs])[:, col]
        status[k] = np.array([str(r[f"{k}_status"]) for r in recs])

    # todos os exames (o app classifica até o que rejeitaria) e, por severidade, as aceitas e as rejeitadas pelo filtro;
    # os médicos e o teto entram nos mesmos exames de cada subconjunto, para a comparação continuar pareada
    subsets = {"todos": (np.ones(len(ids), bool), list(probs))}
    for k in keys:
        fixed = [n for n in probs if not n.startswith("app")]
        subsets[f"aceitas {k}"] = (status[k] == "ok", fixed + [f"app {k}"])
        subsets[f"rejeitadas {k}"] = (status[k] != "ok", fixed + [f"app {k}"])
    rng = np.random.default_rng(0)
    rows, cmp_rows = [], []
    for sub, (sel, names) in subsets.items():
        for k, (cls, code) in enumerate(CLASSES.items()):
            y = gold[sel, k]
            base = {"subconjunto": sub, "n": int(sel.sum()), "n_pos": int(y.sum()), "classe": cls}
            for name, yhat in readers.items():
                rows.append({**base, "leitor": name, "limiar": "", **scores(y, yhat[sel, k])})
            for name in names:
                p = probs[name][sel, k]
                t_opt, _ = best_f1(y, p) if y.any() else (np.nan, np.nan)
                for lim, t in (("PTB-XL fold 9", thr[code]), ("ótimo no teste (otimista)", t_opt)):
                    yhat = p >= t
                    sh = short[sel]
                    rows.append({**base, "leitor": name, "limiar": lim, "t": t, **scores(y, yhat),
                                 "auroc": roc_auc_score(y, p) if 0 < y.sum() < len(y) else np.nan,
                                 "f1_10s": scores(y[~sh], yhat[~sh])["f1"], "f1_7s": scores(y[sh], yhat[sh])["f1"]})
                    if name.startswith("app") and lim == "PTB-XL fold 9" and y.any():
                        for rname, r in readers.items():
                            cmp_rows.append({**base, "app": name, "leitor": rname,
                                             **paired(y, yhat, r[sel, k], args.boot, rng)})
    table, cmp = pd.DataFrame(rows), pd.DataFrame(cmp_rows)
    summary = {"n": len(ids), "n_7s": int(short.sum()), "commit": commit, "thresholds_ptbxl": thr}
    for k in keys:
        pr = pd.DataFrame([{m: float(r.get(f"{k}_{m}", np.nan)) for m in
                            ("pearson", "pearson_aligned", "coverage", "seconds")} for r in recs])
        ok = status[k] == "ok"
        summary[k] = {"rejection_rate": float(1 - ok.mean()),
                      "rejections": pd.Series(status[k][~ok]).value_counts().to_dict(),
                      "median_pearson_aligned": float(pr.pearson_aligned.median()),
                      "median_seconds": float(pr.seconds.median())}
    main_rows = table[table.limiar.isin(["", "PTB-XL fold 9"])]
    summary["mean_f1"] = {sub: g.groupby("leitor").f1.mean().round(3).to_dict()
                          for sub, g in main_rows.groupby("subconjunto", sort=False)}

    table.to_csv(out_dir / "per_class.csv", index=False)
    cmp.to_csv(out_dir / "paired.csv", index=False)
    (out_dir / "summary.json").write_text(json.dumps(summary, indent=2, ensure_ascii=False))
    for metric in ("f1", "auroc"):
        t = main_rows.dropna(subset=metric).pivot(index=["subconjunto", "leitor"], columns="classe", values=metric)
        print(f"{metric.upper()}\n" + t.round(3).to_string())
    print(json.dumps(summary, indent=2, ensure_ascii=False))
    print(f"saída em {out_dir}")


if __name__ == "__main__":
    main()
