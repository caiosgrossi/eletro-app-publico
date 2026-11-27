"""xresnet1d101 do benchmark do PTB-XL (Strodthoff et al., 2021), tarefa "all": os 71 códigos SCP do laudo.

Os pesos em uso (weights/xresnet1d101_ptbxl_3x4.pth) são os do benchmark ajustados com entrada mascarada no padrão do
papel 3×4 (pipeline/train_masked.py); a arquitetura e os pesos de partida vêm de third_party/ecg_ptbxl_benchmarking.
"""

import importlib.util
import sys
import types

import numpy as np
import pandas as pd
import torch
import torch.nn as nn
from scipy.signal import resample_poly

from . import FS, PTBXL_BENCH_DIR, ROOT

MODEL_DIR = PTBXL_BENCH_DIR / "output" / "exp0"  # pesos originais: ponto de partida do treino
WEIGHTS = ROOT / "weights" / "xresnet1d101_ptbxl_3x4.pth"
MODEL_FS = 100
WINDOW, STRIDE = 250, 125  # 2,5 s com passo de 1,25 s, como na validação do repo; agrega pelo máximo
# StandardScaler global do treino (output/exp0/data/standard_scaler.pkl), copiado para não abrir pickle em produção
SCALER_MEAN, SCALER_STD = -0.00077717, 0.23895642


def preprocess(signal_mv: np.ndarray) -> np.ndarray:
    """(12, 5000) em mV a 500 Hz -> (7, 12, 250): janelas a 100 Hz com a padronização do treino."""
    x = np.nan_to_num(signal_mv, nan=0.0)
    x = resample_poly(x, 1, FS // MODEL_FS, axis=1)
    x = (x - SCALER_MEAN) / SCALER_STD
    return np.stack([x[:, s:s + WINDOW] for s in range(0, x.shape[1] - WINDOW + 1, STRIDE)])


class _Flatten(nn.Module):
    def forward(self, x):
        return x.view(x.size(0), -1)


class _ConcatPool(nn.Module):
    def __init__(self):
        super().__init__()
        self.ap, self.mp = nn.AdaptiveAvgPool1d(1), nn.AdaptiveMaxPool1d(1)

    def forward(self, x):
        return torch.cat([self.mp(x), self.ap(x)], 1)


def _head(nf: int, nc: int, lin_ftrs: list[int], ps: float, **_) -> nn.Sequential:
    """Mesma estrutura do create_head1d do repo, que depende do fastai v1 (bn_drop_lin com BN, dropout e linear)."""
    sizes = [2 * nf] + lin_ftrs + [nc]
    drops = [ps / 2] * (len(sizes) - 2) + [ps]
    layers = [_ConcatPool(), _Flatten()]
    for i, (ni, no, p) in enumerate(zip(sizes[:-1], sizes[1:], drops)):
        layers += [nn.BatchNorm1d(ni), nn.Dropout(p), nn.Linear(ni, no)]
        if i < len(sizes) - 2:
            layers.append(nn.ReLU(inplace=True))
    return nn.Sequential(*layers)


def _load_xresnet():
    # xresnet1d.py é PyTorch puro, mas importa a cabeça de models.basic_conv1d (fastai v1): troca só esse import
    shim = types.ModuleType("models.basic_conv1d")
    shim.create_head1d, shim.Flatten = _head, _Flatten
    saved = {k: sys.modules.get(k) for k in ("models", "models.basic_conv1d")}
    sys.modules["models"], sys.modules["models.basic_conv1d"] = types.ModuleType("models"), shim
    try:
        spec = importlib.util.spec_from_file_location("ptbxl_xresnet1d", PTBXL_BENCH_DIR / "code/models/xresnet1d.py")
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
    finally:
        for k, v in saved.items():
            if v is None:
                sys.modules.pop(k, None)
            else:
                sys.modules[k] = v
    return mod.xresnet1d101


class Classifier:
    def __init__(self, device: str | None = None):
        self.device = torch.device(device or ("cuda" if torch.cuda.is_available() else "cpu"))
        ckpt = torch.load(WEIGHTS, map_location=self.device, weights_only=True)
        self.labels = ckpt["codes"]  # ordem alfabética, a do MultiLabelBinarizer do treino original
        self.descriptions = pd.read_csv(ROOT / "data" / "ptbxl" / "scp_statements.csv", index_col=0).description.to_dict()
        self.model = _load_xresnet()(num_classes=len(self.labels), input_channels=12, kernel_size=5,
                                     ps_head=0.5, lin_ftrs_head=[128])
        self.model.load_state_dict(ckpt["model"], strict=True)
        self.model.to(self.device).eval()

    @torch.no_grad()
    def predict(self, signal_mv: np.ndarray) -> np.ndarray:
        """Retorna probabilidades (71,), na ordem de self.labels."""
        x = torch.from_numpy(preprocess(signal_mv)).float().to(self.device)
        return torch.sigmoid(self.model(x)).amax(0).cpu().numpy()

    def top(self, probs: np.ndarray, k: int = 8) -> list[tuple[str, float]]:
        idx = np.argsort(probs)[::-1][:k]
        return [(self.descriptions[self.labels[i]], float(probs[i])) for i in idx]
