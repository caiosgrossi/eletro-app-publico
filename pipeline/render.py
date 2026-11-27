"""Gera imagens sintéticas de ECG em papel (3x4 + ritmo DII, ou 12x1) e simula foto de celular.

Serve para ter ground truth: sabemos exatamente o sinal que foi "impresso".
"""

import cv2
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402

from . import FS, LEADS  # noqa: E402

LAYOUT_3X4 = [["I", "aVR", "V1", "V4"], ["II", "aVL", "V2", "V5"], ["III", "aVF", "V3", "V6"]]
PAPER_W_MM = 250  # 10 s a 25 mm/s
ROW_H_MM = {"3x4": 30, "12x1": 20}  # mm por linha; com 15 mm (A4 deitado) os QRS cruzam linhas e o digitalizador perde trechos
LAYOUTS = tuple(ROW_H_MM)


def render_paper(signal_mv: np.ndarray, out_path: str, dpi: int = 200, layout: str = "3x4") -> None:
    """signal_mv: (12, 5000) a 500 Hz. Escreve PNG no formato 3x4+1R padrão ou 12x1 (10 s de cada derivação)."""
    row_h = ROW_H_MM[layout]
    rows = 4 if layout == "3x4" else 12
    h_mm = rows * row_h + 10
    fig = plt.figure(figsize=(PAPER_W_MM / 25.4, h_mm / 25.4), dpi=dpi)
    ax = fig.add_axes((0, 0, 1, 1))
    ax.set_xlim(0, PAPER_W_MM)
    ax.set_ylim(0, h_mm)
    ax.axis("off")
    for x in np.arange(0, PAPER_W_MM + 0.1, 1):
        ax.axvline(x, color="#f4b6b6", lw=0.6 if x % 5 == 0 else 0.25, zorder=0)
    for y in np.arange(0, h_mm + 0.1, 1):
        ax.axhline(y, color="#f4b6b6", lw=0.6 if y % 5 == 0 else 0.25, zorder=0)

    if layout == "12x1":
        t_mm = np.arange(signal_mv.shape[1]) / FS * 25
        for r, lead in enumerate(LEADS):
            base = h_mm - 5 - (r + 0.5) * row_h
            ax.plot(t_mm, base + signal_mv[r] * 10, color="k", lw=0.8)
            ax.text(2, base + 5, lead, fontsize=9)
        fig.savefig(out_path, dpi=dpi)
        plt.close(fig)
        return

    seg = FS * 10 // 4  # 2,5 s por derivação
    t_mm = np.arange(seg) / FS * 25
    for r, row in enumerate(LAYOUT_3X4):
        base = h_mm - 5 - (r + 0.5) * row_h
        for c, lead in enumerate(row):
            s = signal_mv[LEADS.index(lead), c * seg:(c + 1) * seg]
            ax.plot(c * 62.5 + t_mm, base + s * 10, color="k", lw=0.8)
            ax.text(c * 62.5 + 2, base + 8, lead, fontsize=9)
    base = h_mm - 5 - 3.5 * row_h
    s = signal_mv[LEADS.index("II")]
    ax.plot(np.arange(s.size) / FS * 25, base + s * 10, color="k", lw=0.8)
    ax.text(2, base + 8, "II", fontsize=9)
    fig.savefig(out_path, dpi=dpi)
    plt.close(fig)


def simulate_photo(in_path: str, out_path: str, severity: float, rng: np.random.Generator) -> None:
    """severity 0..1: perspectiva, rotação, sombra, desfoque, ruído e JPEG."""
    img = cv2.imread(in_path)
    h, w = img.shape[:2]
    pad = int(0.12 * max(h, w))
    canvas = np.full((h + 2 * pad, w + 2 * pad, 3), (90, 100, 110), np.uint8)  # "mesa"
    canvas[pad:pad + h, pad:pad + w] = img
    H, W = canvas.shape[:2]

    src = np.float32([[pad, pad], [pad + w, pad], [pad + w, pad + h], [pad, pad + h]])
    jitter = rng.uniform(-1, 1, (4, 2)) * severity * 0.07 * np.array([w, h])
    ang = np.deg2rad(rng.uniform(-1, 1) * 8 * severity)
    c = np.array([W / 2, H / 2])
    rot = np.array([[np.cos(ang), -np.sin(ang)], [np.sin(ang), np.cos(ang)]])
    dst = ((src + jitter - c) @ rot.T + c).astype(np.float32)
    M = cv2.getPerspectiveTransform(src, dst)
    out = cv2.warpPerspective(canvas, M, (W, H), borderValue=(90, 100, 110)).astype(np.float32)

    # iluminação irregular: gradiente + sombra
    gx, gy = np.meshgrid(np.linspace(0, 1, W), np.linspace(0, 1, H))
    light = 1 - severity * 0.35 * (rng.uniform() * gx + rng.uniform() * gy)
    out *= light[..., None]
    out *= rng.uniform(0.85, 1.05, 3)  # tom de cor (balanço de branco)

    k = int(1 + 2 * round(severity * 2))
    out = cv2.GaussianBlur(out, (k, k), 0)
    out += rng.normal(0, 4 + 8 * severity, out.shape)
    out = np.clip(out, 0, 255).astype(np.uint8)
    q = int(95 - 45 * severity)
    cv2.imwrite(out_path, out, [cv2.IMWRITE_JPEG_QUALITY, q])
