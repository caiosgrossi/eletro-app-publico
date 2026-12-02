"""Foto de ECG -> resultado estruturado (diagnóstico ou motivo da rejeição).

Ponto de entrada único para o CLI e o servidor: o que o app recebe é exatamente o que medimos aqui.
"""

import subprocess
from dataclasses import asdict, dataclass, field

import numpy as np

from . import DIGITIZER_DIR, LEADS, PTBXL_BENCH_DIR, ROOT
from .classify import Classifier
from .digitize import Digitizer

# Provisório até a calibração do R2/R3: no 3×4 cada derivação cobre ~25% do traçado, então abaixo disso
# a derivação foi perdida ou cortada e o diagnóstico usaria zeros no lugar dela.
MIN_LEAD_COVERAGE = 0.1


@dataclass
class Result:
    status: str  # "ok" | "rejected"
    reason: str | None = None  # "digitization_error" | "unknown_layout" | "missing_leads"
    detail: str | None = None
    layout: str | None = None
    layout_cost: float | None = None
    coverage: dict[str, float] = field(default_factory=dict)
    top: list[dict] = field(default_factory=list)
    scores: list[dict] = field(default_factory=list)  # os 71 códigos SCP, {"code", "prob"}, da maior prob. para a menor
    versions: dict[str, str | None] = field(default_factory=dict)
    signal_mv: np.ndarray | None = None  # (12, 5000), NaN onde a derivação não foi impressa
    probs: np.ndarray | None = None  # (71,), na ordem de Classifier.labels, para avaliação; fica fora do JSON do servidor

    def to_dict(self, with_signal: bool = False) -> dict:
        d = asdict(self)
        d.pop("probs")
        d["signal_mv"] = None
        if with_signal and self.signal_mv is not None:
            d["signal_mv"] = [[None if np.isnan(v) else round(float(v), 4) for v in lead] for lead in self.signal_mv]
        return d


def _git_rev(path) -> str | None:
    try:
        return subprocess.run(["git", "-C", str(path), "rev-parse", "--short", "HEAD"],
                              capture_output=True, text=True, check=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return None


class Analyzer:
    def __init__(self, device: str | None = None, top_k: int = 8):
        self.digitizer = Digitizer(device)
        self.model = Classifier(device)
        self.top_k = top_k
        self.versions = {"pipeline": _git_rev(ROOT), "digitizer": _git_rev(DIGITIZER_DIR),
                         "classifier": _git_rev(PTBXL_BENCH_DIR)}

    def __call__(self, image_path: str, gate: bool = True) -> Result:
        """gate=False só para avaliação: a foto continua marcada como rejeitada, mas recebe probabilidades
        para medir o que o filtro evita. O app e o servidor usam sempre o padrão."""
        try:
            d = self.digitizer(image_path)
        except Exception as e:
            return Result("rejected", "digitization_error", str(e), versions=self.versions)

        coverage = {lead: round(float((~np.isnan(s)).mean()), 3) for lead, s in zip(LEADS, d.signal_mv)}
        base = dict(layout=d.layout, layout_cost=round(d.layout_cost, 4), coverage=coverage,
                    versions=self.versions, signal_mv=d.signal_mv)
        reason, detail = None, None
        if d.layout == "Unknown layout":
            # sem layout as derivações estão em posição arbitrária
            reason = "unknown_layout"
        elif d.n_rows != d.layout_rows:
            # com o filtro 3×4, um 12×1 é encaixado num 3×4 e passa na cobertura com as derivações trocadas
            reason, detail = "unknown_layout", f"{d.n_rows} linhas de traçado; o layout {d.layout} tem {d.layout_rows}"
        elif missing := [lead for lead, c in coverage.items() if c < MIN_LEAD_COVERAGE]:
            reason, detail = "missing_leads", ", ".join(missing)
        if reason:
            probs = None if gate else self.model.predict(d.signal_mv)
            return Result("rejected", reason, detail, probs=probs, **base)

        probs = self.model.predict(d.signal_mv)
        top = [{"label": lbl, "prob": round(p, 3)} for lbl, p in self.model.top(probs, self.top_k)]
        scores = [{"code": self.model.labels[i], "prob": round(float(probs[i]), 3)} for i in np.argsort(probs)[::-1]]
        return Result("ok", top=top, scores=scores, probs=probs, **base)
