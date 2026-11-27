"""Digitaliza fotos de ECG e roda o classificador.

Uso: python -m pipeline.run_photos data/photos [--out data/output] [--top 8]
Para cada imagem salva <nome>.json (resultado ou motivo da rejeição) e, se aceita, <nome>.csv (sinal em mV, 500 Hz).
"""

import argparse
import json
from pathlib import Path

import numpy as np

from . import LEADS
from .analyze import Analyzer

EXTS = {".png", ".jpg", ".jpeg"}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("images", type=Path, help="arquivo ou pasta de imagens")
    ap.add_argument("--out", type=Path, default=Path("data/output"))
    ap.add_argument("--top", type=int, default=8)
    ap.add_argument("--device", default=None, help="padrão: cuda se disponível")
    args = ap.parse_args()

    paths = [args.images] if args.images.is_file() else sorted(
        p for p in args.images.rglob("*") if p.suffix.lower() in EXTS)
    args.out.mkdir(parents=True, exist_ok=True)
    analyze = Analyzer(args.device, args.top)

    for path in paths:
        r = analyze(str(path))
        (args.out / f"{path.stem}.json").write_text(
            json.dumps({"image": str(path), **r.to_dict()}, indent=2, ensure_ascii=False))
        if r.status != "ok":
            print(f"{path.name}: foto rejeitada ({r.reason}{': ' + r.detail if r.detail else ''})")
            continue
        np.savetxt(args.out / f"{path.stem}.csv", r.signal_mv.T, delimiter=",", header=",".join(LEADS), comments="")
        print(f"{path.name}: layout={r.layout} custo={r.layout_cost:.3f}")
        for item in r.top:
            print(f"  {item['prob']:.3f}  {item['label']}")


if __name__ == "__main__":
    main()
