"""ECGFounder (12 derivações, 150 rótulos) com o pré-processamento do repo oficial."""

import sys

import numpy as np
import torch

from . import ECGFOUNDER_DIR, FS

sys.path.insert(0, str(ECGFOUNDER_DIR))
from net1d import Net1D  # noqa: E402
from util import filter_bandpass  # noqa: E402


def preprocess(signal_mv: np.ndarray) -> np.ndarray:
    """(12, 5000) em mV -> filtro + z-score, igual ao dataset.py do ECGFounder."""
    x = np.nan_to_num(signal_mv, nan=0.0)
    x = filter_bandpass(x, FS)
    return (x - x.mean()) / (x.std() + 1e-8)


class ECGFounder:
    def __init__(self, device: str | None = None):
        self.device = torch.device(device or ("cuda" if torch.cuda.is_available() else "cpu"))
        self.model = Net1D(
            in_channels=12, base_filters=64, ratio=1,
            filter_list=[64, 160, 160, 400, 400, 1024, 1024],
            m_blocks_list=[2, 2, 2, 3, 3, 4, 4],
            kernel_size=16, stride=2, groups_width=16,
            verbose=False, use_bn=False, use_do=False, n_classes=150,
        )
        ckpt = torch.load(ECGFOUNDER_DIR / "checkpoint" / "12_lead_ECGFounder.pth",
                          map_location=self.device, weights_only=False)
        self.model.load_state_dict(ckpt["state_dict"], strict=True)
        self.model.to(self.device).eval()
        self.labels = (ECGFOUNDER_DIR / "tasks.txt").read_text().strip().splitlines()

    @torch.no_grad()
    def predict(self, signal_mv: np.ndarray) -> np.ndarray:
        """Retorna probabilidades (150,)."""
        x = torch.from_numpy(preprocess(signal_mv)).float().unsqueeze(0).to(self.device)
        return torch.sigmoid(self.model(x)).squeeze(0).cpu().numpy()

    def top(self, probs: np.ndarray, k: int = 8) -> list[tuple[str, float]]:
        idx = np.argsort(probs)[::-1][:k]
        return [(self.labels[i], float(probs[i])) for i in idx]
