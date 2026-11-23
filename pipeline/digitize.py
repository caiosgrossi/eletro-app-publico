"""Wrapper do Open-ECG-Digitizer: imagem -> sinal 12 derivações (mV, 500 Hz, 10 s).

Usa a classe oficial InferenceWrapper com a config padrão do repo; só ajusta
device, caminhos (absolutos) e a lista de layouts (todos os 13 suportados).
"""

import sys
from dataclasses import dataclass

import numpy as np
import torch
from torchvision.io import decode_image

from . import DIGITIZER_DIR, DURATION_S, FS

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
    px_per_mm: float
    debug: dict


class Digitizer:
    def __init__(self, device: str | None = None, layouts: str = "lead_layouts_all.yml"):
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
        ])
        # 10 s a 500 Hz: formato de entrada do ECGFounder
        cfg.MODEL.KWARGS.config.LAYOUT_IDENTIFIER.KWARGS.target_num_samples = FS * DURATION_S
        self.model = import_class_from_path(cfg.MODEL.class_path)(**cfg.MODEL.KWARGS)

    @torch.no_grad()
    def __call__(self, image_path: str) -> Digitized:
        image = decode_image(str(image_path), mode="RGB").unsqueeze(0)
        out = self.model(image, layout_should_include_substring=None)

        canonical = out["signal"]["canonical_lines"]
        if canonical is None:
            raise RuntimeError("Layout não identificado")
        signal_uv = canonical.squeeze().cpu().numpy().astype(np.float64)
        assert signal_uv.shape == (12, FS * DURATION_S), signal_uv.shape

        return Digitized(
            signal_mv=signal_uv / 1000.0,
            layout=out["layout_name"],
            layout_cost=float(out["signal"]["layout_matching_cost"]),
            px_per_mm=float(out["pixel_spacing_mm"]["average_pixel_per_mm"]),
            debug=out,
        )
