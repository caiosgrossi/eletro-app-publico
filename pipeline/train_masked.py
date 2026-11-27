"""Ajuste fino do xresnet1d101 com entrada mascarada no padrão do papel 3×4.

No 3×4 cada grupo de 3 derivações só aparece na sua coluna de 2,5 s (DII inteiro na tira de ritmo); o resto chega
como zero e o modelo original lê isso como alteração (QRS anormal, infarto anterosseptal, BRD incompleto). Aqui o
treino vê as mesmas janelas de 2,5 s da inferência, cortadas de um sinal de 10 s mascarado como o papel.

Dados: folds 1-8 para treino, 9 para validação (escolha da época), 10 só no relatório final, como no benchmark.
O cache a 100 Hz já padronizado (data/ptbxl/x100.npy) é gerado uma vez a partir de ptb-xl-1.0.3/records500.

Uso: python -m pipeline.train_masked --name ft_p08 [--init pretrained|scratch] [--p-mask 0.8] [--epochs 30]
     python -m pipeline.train_masked --build-cache   (só gera o cache e sai)
"""

import argparse
import ast
import json
import time
from concurrent.futures import ProcessPoolExecutor
from datetime import date

import numpy as np
import pandas as pd
import torch
import torch.nn.functional as F
import wfdb
from sklearn.metrics import roc_auc_score

from . import ROOT
from .classify import MODEL_DIR, SCALER_MEAN, SCALER_STD, STRIDE, WINDOW, _load_xresnet, preprocess

PTBXL_FULL = ROOT / "ptb-xl-1.0.3"
CACHE = ROOT / "data" / "ptbxl" / "x100.npy"
OUT_ROOT = ROOT / "data" / "experiments" / "treino"
N = 1000  # 10 s a 100 Hz
COL = N // 4
GROUPS = [[0, 1, 2], [3, 4, 5], [6, 7, 8], [9, 10, 11]]  # I-III, aVR-aVF, V1-V3, V4-V6 por coluna
ZERO = -SCALER_MEAN / SCALER_STD  # 0 mV depois da padronização: o que a derivação ausente vira na inferência


def _read(filename_hr: str) -> np.ndarray:
    sig, _ = wfdb.rdsamp(str(PTBXL_FULL / filename_hr))
    return preprocess(sig.T)  # mesma reamostragem e padronização da inferência, em janelas


def build_cache(db: pd.DataFrame) -> None:
    with ProcessPoolExecutor() as ex:
        wins = list(ex.map(_read, db.filename_hr, chunksize=64))
    # preprocess devolve janelas sobrepostas; o sinal inteiro é a 1ª, 3ª, 5ª e 7ª concatenadas
    x = np.stack([np.concatenate(w[::2], axis=1) for w in wins]).astype(np.float32)
    assert x.shape[1:] == (12, N), x.shape
    CACHE.parent.mkdir(parents=True, exist_ok=True)
    np.save(CACHE, x)


def mask_3x4(x: torch.Tensor, jitter: int) -> torch.Tensor:
    """x: (B, 12, 1000) padronizado. Zera cada derivação fora da sua coluna, com fronteiras deslocadas
    em até ±jitter amostras (o traço digitalizado sai alguns ms fora do lugar)."""
    b = x.shape[0]
    t = torch.arange(N, device=x.device)
    keep = torch.zeros(b, 12, N, dtype=torch.bool, device=x.device)
    for c, leads in enumerate(GROUPS):
        lo = c * COL + torch.randint(-jitter, jitter + 1, (b, 1), device=x.device)
        hi = (c + 1) * COL + torch.randint(-jitter, jitter + 1, (b, 1), device=x.device)
        keep[:, leads] = ((t >= lo) & (t < hi)).unsqueeze(1)
    keep[:, 1] = True  # tira de ritmo
    return torch.where(keep, x, torch.full_like(x, ZERO))


@torch.no_grad()
def predict(model, x: torch.Tensor, masked: bool, bs: int = 2048) -> np.ndarray:
    """Igual à inferência: 7 janelas de 2,5 s com passo de 1,25 s e máximo entre elas."""
    model.eval()
    if masked:
        x = mask_3x4(x, 0)
    starts = range(0, N - WINDOW + 1, STRIDE)
    w = torch.stack([x[:, :, s:s + WINDOW] for s in starts], 1).flatten(0, 1)
    out = torch.cat([torch.sigmoid(model(w[i:i + bs]).float()) for i in range(0, len(w), bs)])
    return out.view(len(x), len(starts), -1).amax(1).cpu().numpy()


def macro_auroc(y: np.ndarray, p: np.ndarray, min_pos: int = 10) -> float:
    cls = [j for j in range(y.shape[1]) if min_pos <= y[:, j].sum() < len(y)]
    return float(np.mean([roc_auc_score(y[:, j], p[:, j]) for j in cls]))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", default=None)
    ap.add_argument("--init", choices=["pretrained", "scratch"], default="pretrained")
    ap.add_argument("--p-mask", type=float, default=0.8, help="fração dos exemplos mascarados no padrão 3×4")
    ap.add_argument("--jitter", type=int, default=3, help="deslocamento máximo das colunas, em amostras de 100 Hz")
    ap.add_argument("--epochs", type=int, default=30)
    ap.add_argument("--lr", type=float, default=None, help="padrão: 1e-3 a partir dos pesos, 1e-2 do zero")
    ap.add_argument("--wd", type=float, default=1e-2)
    ap.add_argument("--bs", type=int, default=128)
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--device", default=None)
    ap.add_argument("--build-cache", action="store_true")
    args = ap.parse_args()

    db = pd.read_csv(ROOT / "data" / "ptbxl" / "ptbxl_database.csv", index_col="ecg_id")
    if args.build_cache or not CACHE.exists():
        t0 = time.time()
        build_cache(db)
        print(f"cache em {CACHE} ({time.time() - t0:.0f} s)")
        if args.build_cache:
            return

    torch.manual_seed(args.seed)
    rng = np.random.default_rng(args.seed)
    device = torch.device(args.device or ("cuda" if torch.cuda.is_available() else "cpu"))
    codes = sorted(pd.read_csv(ROOT / "data" / "ptbxl" / "scp_statements.csv", index_col=0).index)
    y_all = np.array([[c in ast.literal_eval(s) for c in codes] for s in db.scp_codes], dtype=np.float32)
    x_all = torch.from_numpy(np.load(CACHE)).to(device)
    folds = db.strat_fold.values
    split = {k: np.where(m)[0] for k, m in (("train", folds <= 8), ("val", folds == 9), ("test", folds == 10))}
    y_t = torch.from_numpy(y_all).to(device)

    model = _load_xresnet()(num_classes=len(codes), input_channels=12, kernel_size=5, ps_head=0.5,
                            lin_ftrs_head=[128])
    if args.init == "pretrained":
        ckpt = torch.load(MODEL_DIR / "models/fastai_xresnet1d101/models/fastai_xresnet1d101.pth",
                          map_location="cpu", weights_only=False)
        model.load_state_dict(ckpt["model"], strict=True)
    model.to(device)
    lr = args.lr or (1e-3 if args.init == "pretrained" else 1e-2)
    steps = args.epochs * (len(split["train"]) // args.bs)
    opt = torch.optim.AdamW(model.parameters(), lr=lr, weight_decay=args.wd)
    sched = torch.optim.lr_scheduler.OneCycleLR(opt, max_lr=lr, total_steps=steps)

    out = OUT_ROOT / (args.name or f"{date.today()}_{args.init}_p{args.p_mask}")
    out.mkdir(parents=True, exist_ok=True)
    (out / "config.json").write_text(json.dumps({**vars(args), "lr": lr}, indent=2))

    def evaluate(idx: np.ndarray) -> dict:
        x, y = x_all[idx], y_all[idx]
        return {"full": macro_auroc(y, predict(model, x, False)), "3x4": macro_auroc(y, predict(model, x, True))}

    log, best = [], -1.0
    ev = evaluate(split["val"])
    print(f"época 0 (antes do treino): val completo {ev['full']:.4f}  val 3x4 {ev['3x4']:.4f}", flush=True)
    log.append({"epoch": 0, "loss": None, **{f"val_{k}": v for k, v in ev.items()}})
    for epoch in range(1, args.epochs + 1):
        model.train()
        t0, losses = time.time(), []
        perm = rng.permutation(split["train"])
        for i in range(0, len(perm) - args.bs + 1, args.bs):
            idx = torch.from_numpy(perm[i:i + args.bs]).to(device)
            x = x_all[idx]
            m = torch.rand(len(idx), device=device) < args.p_mask
            x = torch.where(m[:, None, None], mask_3x4(x, args.jitter), x)
            s = torch.randint(0, N - WINDOW + 1, (len(idx),), device=device)  # janela aleatória, como no treino original
            x = torch.gather(x, 2, (s[:, None, None] + torch.arange(WINDOW, device=device)).expand(-1, 12, -1))
            loss = F.binary_cross_entropy_with_logits(model(x), y_t[idx])
            opt.zero_grad(set_to_none=True)
            loss.backward()
            opt.step()
            sched.step()
            losses.append(loss.item())
        ev = evaluate(split["val"])
        log.append({"epoch": epoch, "loss": float(np.mean(losses)), **{f"val_{k}": v for k, v in ev.items()}})
        # a época é escolhida pelo 3×4, que é o que o app vê
        if ev["3x4"] > best:
            best = ev["3x4"]
            torch.save({"model": model.state_dict(), "codes": codes, "epoch": epoch}, out / "best.pth")
        print(f"época {epoch}/{args.epochs}: perda {np.mean(losses):.4f}  val completo {ev['full']:.4f}  "
              f"val 3x4 {ev['3x4']:.4f}{'  *' if ev['3x4'] >= best else ''}  {time.time() - t0:.0f} s", flush=True)
        pd.DataFrame(log).to_csv(out / "log.csv", index=False)

    model.load_state_dict(torch.load(out / "best.pth", map_location=device)["model"])
    test = evaluate(split["test"])
    (out / "test.json").write_text(json.dumps(test, indent=2))
    print(f"fold 10 com a melhor época: completo {test['full']:.4f}  3x4 {test['3x4']:.4f}  -> {out}")


if __name__ == "__main__":
    main()
