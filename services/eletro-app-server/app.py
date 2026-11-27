"""API HTTP do pipeline: foto de ECG -> resultado do pipeline.analyze.

Uso (na raiz do repo):
    .venv/bin/python -m uvicorn --app-dir services/eletro-app-server app:app --host 0.0.0.0 --port 8000
    ELETRO_MOCK=1 ...  # resposta fixa, sem modelos nem GPU (desenvolvimento do app iOS)
"""

import os
import sys
import tempfile
import threading
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, HTTPException, Query, UploadFile

if sys.version_info < (3, 10):
    sys.exit("eletro-app-server precisa de Python 3.10+ (o python3 do macOS é 3.9; use `uv venv -p 3.12`).")

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

MOCK = os.environ.get("ELETRO_MOCK") == "1"
MAX_BYTES = 15 * 1024 * 1024
MAGIC = {b"\xff\xd8\xff": ".jpg", b"\x89PNG\r\n\x1a\n": ".png"}
DISCLAIMER = "Resultado experimental de pesquisa. Não é um dispositivo médico e não substitui a avaliação de um médico."

state: dict = {}
# um único modelo na GPU: as requisições são processadas uma de cada vez
lock = threading.Lock()


@asynccontextmanager
async def lifespan(_: FastAPI):
    if not MOCK:
        from pipeline.analyze import Analyzer  # importa torch e third_party/, desnecessário no mock
        state["analyzer"] = Analyzer(os.environ.get("ELETRO_DEVICE"))
    yield
    state.clear()


app = FastAPI(title="eletro-app-server", lifespan=lifespan)


@app.get("/health")
def health() -> dict:
    analyzer = state.get("analyzer")
    return {"status": "ok", "mock": MOCK, "versions": analyzer.versions if analyzer else {}}


@app.post("/v1/analyze")
def analyze(image: UploadFile, signal: bool = False,
            mock_reason: str | None = Query(None, description="só no mock: simula uma rejeição")) -> dict:
    data = image.file.read(MAX_BYTES + 1)
    if len(data) > MAX_BYTES:
        raise HTTPException(413, f"imagem maior que {MAX_BYTES // 2**20} MB")
    # foto do usuário é dado não confiável: aceita só JPEG/PNG pela assinatura, não pelo nome ou content-type
    suffix = next((ext for magic, ext in MAGIC.items() if data.startswith(magic)), None)
    if suffix is None:
        raise HTTPException(415, "envie JPEG ou PNG")

    if MOCK:
        return {**_mock_result(mock_reason), "disclaimer": DISCLAIMER}

    # a foto é dado de saúde: fica só no arquivo temporário, apagado ao sair do bloco
    with tempfile.NamedTemporaryFile(suffix=suffix) as f:
        f.write(data)
        f.flush()
        with lock:
            result = state["analyzer"](f.name)
    return {**result.to_dict(with_signal=signal), "disclaimer": DISCLAIMER}


def _mock_result(reason: str | None) -> dict:
    # formato idêntico ao Result.to_dict(); valores de uma foto real do registro 10196 do PTB-XL
    leads = ["I", "II", "III", "aVR", "aVL", "aVF", "V1", "V2", "V3", "V4", "V5", "V6"]
    base = {
        "status": "ok", "reason": None, "detail": None,
        "layout": "standard_3x4_with_r1", "layout_cost": 0.243,
        "coverage": {lead: 1.0 if lead == "II" else 0.25 for lead in leads},
        "top": [],
        "versions": {"pipeline": "mock", "digitizer": "mock", "classifier": "mock"},
        "signal_mv": None,
    }
    if reason:
        return {**base, "status": "rejected", "reason": reason,
                **({"layout": "Unknown layout"} if reason == "unknown_layout" else {})}
    top = [("atrial fibrillation", 0.998), ("anteroseptal myocardial infarction", 0.789), ("abnormal QRS", 0.753),
           ("non-specific ST depression", 0.53), ("low amplitude T-waves", 0.401),
           ("lateral myocardial infarction", 0.382), ("non-diagnostic T abnormalities", 0.362),
           ("digitalis-effect", 0.361)]
    return {**base, "top": [{"label": lbl, "prob": p} for lbl, p in top]}
