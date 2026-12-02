"""Wrapper do Open-ECG-Digitizer: imagem -> sinal 12 derivações (mV, 500 Hz, 10 s).

Usa a classe oficial InferenceWrapper com a config padrão do repo; só ajusta
device, caminhos (absolutos), a lista de layouts (os 13 suportados, filtrados para a família 3×4), liga o dewarping
e põe a tira de ritmo sempre em DII.
"""

import sys
from dataclasses import dataclass

import numpy as np
import torch
from torchvision.io import decode_image

from . import DIGITIZER_DIR, DURATION_S, FS, LEADS

# O app só aceita papel 3×4; o classificador foi ajustado para ele.
LAYOUT_FAMILY = "3x4"
# O papel 3×4 do app traz DII na tira de ritmo, como o render.py e o treino mascarado (train_masked.py) supõem.
RHYTHM_LEAD = "II"

sys.path.insert(0, str(DIGITIZER_DIR))
from src.config.default import get_cfg  # noqa: E402
from src.utils import import_class_from_path  # noqa: E402


def default_device() -> str:
    return "cuda" if torch.cuda.is_available() else "cpu"


@dataclass
class Digitized:
    signal_mv: np.ndarray  # (12, FS*DURATION_S), NaN onde a derivação não aparece no papel
    layout: str
    layout_cost: float  # quanto menor, melhor o encaixe; use como critério de qualidade
    n_rows: int  # linhas de traçado encontradas no papel
    layout_rows: int | None  # linhas que o layout escolhido tem; diferente de n_rows quando ele foi forçado
    px_per_mm: float
    debug: dict


class Digitizer:
    def __init__(self, device: str | None = None, layouts: str = "lead_layouts_all.yml",
                 layout_family: str | None = LAYOUT_FAMILY):
        self.layout_family = layout_family
        device = device or default_device()
        cfg_dir = DIGITIZER_DIR / "src" / "config"
        cfg = get_cfg(str(cfg_dir / "inference_wrapper.yml"))
        model_cfg = "MODEL.KWARGS.config."
        cfg.merge_from_list([
            "MODEL.KWARGS.device", device,
            model_cfg + "SEGMENTATION_MODEL.weight_path", str(DIGITIZER_DIR / "weights" / "unet_weights_07072025.pt"),
            model_cfg + "LAYOUT_IDENTIFIER.config_path", str(cfg_dir / layouts),
            model_cfg + "LAYOUT_IDENTIFIER.unet_config_path", str(cfg_dir / "lead_name_unet.yml"),
            model_cfg + "LAYOUT_IDENTIFIER.unet_weight_path",
            str(DIGITIZER_DIR / "weights" / "lead_name_unet_weights_07072025.pt"),
            model_cfg + "LAYOUT_IDENTIFIER.KWARGS.device", device,
            # desligado na config do repo; sem ele só a perspectiva é corrigida, e papel curvo ou amassado distorce o
            # tempo dentro da linha (no D0, fold 10: Pearson mediano 0,920 -> 0,971 e AUROC +0,018, ~2 s a mais por foto)
            "MODEL.KWARGS.apply_dewarping", True,
        ])
        # 10 s a 500 Hz
        cfg.MODEL.KWARGS.config.LAYOUT_IDENTIFIER.KWARGS.target_num_samples = FS * DURATION_S
        self.model = import_class_from_path(cfg.MODEL.class_path)(**cfg.MODEL.KWARGS)

    @torch.no_grad()
    def __call__(self, image_path: str) -> Digitized:
        image = decode_image(str(image_path), mode="RGB").unsqueeze(0)
        out = self.model(image, layout_should_include_substring=self.layout_family)

        canonical = out["signal"]["canonical_lines"]
        if canonical is None:
            raise RuntimeError("Layout não identificado")
        signal_uv = canonical.squeeze().cpu().numpy().astype(np.float64)
        assert signal_uv.shape == (12, FS * DURATION_S), signal_uv.shape
        signal_uv = self._rhythm_in_ii(out, signal_uv)

        return Digitized(
            signal_mv=signal_uv / 1000.0,
            layout=out["layout_name"],
            layout_cost=float(out["signal"]["layout_matching_cost"]),
            n_rows=int(out["signal"]["lines"].shape[0]),
            layout_rows=self.model.identifier.layouts.get(out["layout_name"], {}).get("total_rows"),
            px_per_mm=float(out["pixel_spacing_mm"]["average_pixel_per_mm"]),
            debug=out,
        )

    def _rhythm_in_ii(self, out: dict, signal_uv: np.ndarray) -> np.ndarray:
        """Refaz o canônico com a tira de ritmo em DII.

        O digitalizador não lê o rótulo da tira: escolhe a derivação mais parecida e sobrescreve a linha inteira dela.
        Como DII e aVF se parecem, no D0 ele errou ~40% das vezes, trocando aVF por 10 s de DII e deixando DII com
        2,5 s (AUROC +0,025 com a correção, IMI 0,81 -> 0,84). Fora de um layout com tira única, não mexe.
        """
        ldef = self.model.identifier.layouts.get(out["layout_name"])
        lines = out["signal"]["lines"].cpu().numpy().astype(np.float64)
        lines = lines.reshape(-1, lines.shape[-1])
        if (ldef is None or len(ldef.get("rhythm_leads", [])) != 1 or out["signal"].get("flip")
                or lines.shape[0] != ldef["total_rows"]):
            return signal_uv
        width, cols = lines.shape[1], ldef["layout"]["cols"]
        chunk = width // cols
        canonical = np.full_like(signal_uv, np.nan)
        # mesma divisão em colunas do _canonicalize_lines do digitalizador
        for row, row_leads in enumerate(ldef["leads"]):
            for col, lead in enumerate(row_leads):
                sign = -1 if lead.startswith("-") else 1
                lead = lead.lstrip("-")
                if lead in LEADS:
                    end = (col + 1) * chunk if col < cols - 1 else width
                    canonical[LEADS.index(lead), col * chunk:end] = sign * lines[row, col * chunk:end]
        canonical[LEADS.index(RHYTHM_LEAD)] = lines[-1]
        return canonical
