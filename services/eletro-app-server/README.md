# eletro-app-server

API HTTP que recebe a foto do ECG e devolve o resultado do `pipeline.analyze`. Roda numa máquina com GPU.

```bash
# na raiz do repo, depois do ./scripts/setup.sh
.venv/bin/python -m uvicorn --app-dir services/eletro-app-server app:app --host 0.0.0.0 --port 8000
# sem modelos nem GPU, com resposta fixa (para desenvolver o app iOS)
ELETRO_MOCK=1 .venv/bin/python -m uvicorn --app-dir services/eletro-app-server app:app --port 8000
```

| Variável | Efeito |
|---|---|
| `ELETRO_MOCK=1` | não carrega modelos; `/v1/analyze` devolve um resultado fixo de exemplo |
| `ELETRO_DEVICE` | força o device (`cuda`, `cpu`); padrão: `cuda` se disponível |

## Endpoints

- `GET /health`: `{"status": "ok", "mock": bool, "versions": {...}}`
- `POST /v1/analyze` (multipart, campo `image`, JPEG ou PNG até 15 MB)
  - `?signal=true` inclui `signal_mv` (12 × 5000 em mV, `null` onde a derivação não foi impressa)
  - `?mock_reason=unknown_layout` (só no mock) simula uma rejeição
  - 200 com `status: "ok"` (principais diagnósticos em `top` e os 71 códigos SCP em `scores`) ou
    `status: "rejected"` (`reason`: `digitization_error`, `unknown_layout`, `missing_leads`). Foto rejeitada não é erro HTTP: o app mostra o motivo e pede outra foto.
  - 413 para imagem grande demais e 415 para formato não suportado (o iOS deve converter HEIC para JPEG).

```bash
curl -F image=@foto.jpg localhost:8000/v1/analyze
```

A foto não é gravada: ela fica em um arquivo temporário apagado ao fim da requisição. As requisições são processadas
uma de cada vez, porque há um só modelo na GPU (cerca de 5–9 s por foto, com o dewarping).
