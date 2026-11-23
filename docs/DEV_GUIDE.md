# Guia de desenvolvimento

## Requisitos

- Linux ou macOS, Python 3.12 (o `uv` instala) e git
- [uv](https://docs.astral.sh/uv/): `curl -LsSf https://astral.sh/uv/install.sh | sh`
- GPU NVIDIA opcional. O código usa `cuda` se estiver disponível e `cpu` caso contrário (forçar com `--device cpu`)
- Cerca de 1 GB de disco para pesos e alguns GB para o venv (o PyTorch com CUDA é grande)

## Setup

Este guia é do pipeline e do servidor. Para só compilar o app iOS, use `./scripts/setup-ios.sh` no Mac
(ver [services/eletro-app-ios/README.md](../services/eletro-app-ios/README.md)).

```bash
./scripts/setup.sh
```

O script pode ser rodado de novo sem problema. Ele:

1. cria `.venv` (Python 3.12) e instala `requirements.txt`;
2. clona Open-ECG-Digitizer e ECGFounder em `third_party/`, fixados em commits testados;
3. baixa os pesos sem precisar de git-lfs:
   - `third_party/Open-ECG-Digitizer/weights/*.pt` (U-Net de segmentação e de nomes de derivação, cerca de 110 MB);
   - `third_party/ECGFounder/checkpoint/12_lead_ECGFounder.pth` (cerca de 370 MB, HuggingFace);
4. baixa os metadados do PTB-XL em `data/ptbxl/`. Os sinais são baixados sob demanda pelo benchmark.

Downloads interrompidos não ficam valendo: cada arquivo é baixado como `.part` e só é renomeado no fim, então basta
rodar de novo.

`./scripts/setup.sh --pesquisa` também prepara o que só os experimentos usam: ECGFlow (código e 6 modelos) e
ECG-Image-Kit, este num venv próprio `.venv-imagekit` (Python 3.10 e TensorFlow, cerca de 2 GB). O servidor não
precisa disso.

`third_party/` e `data/` ficam fora do git.

## Rodar em fotos

```bash
cp ~/minhas_fotos/*.jpg data/photos/
.venv/bin/python -m pipeline.run_photos data/photos --out data/output
```

Para cada imagem são gerados:
- `data/output/<nome>.csv`: sinal digitalizado em mV, 500 Hz, colunas I..V6. As células vazias são trechos que não aparecem no papel.
- `data/output/<nome>.json`: `status` (`ok` ou `rejected`), motivo da rejeição, layout detectado, `layout_cost`, cobertura por derivação e os principais diagnósticos.

Fotos com erro de digitalização, layout não reconhecido ou derivação faltando são **rejeitadas** e não recebem diagnóstico (o CSV não é gerado).

Dicas para a foto: papel plano, ocupando a maior parte do quadro, sem sombra forte, com inclinação abaixo de cerca de 45°, no formato padrão de 25 mm/s e 10 mm/mV.

## Servidor HTTP

```bash
.venv/bin/python -m uvicorn --app-dir services/eletro-app-server app:app --host 0.0.0.0 --port 8000
```

`ELETRO_MOCK=1` sobe sem modelos, com resposta fixa. Endpoints e formato da resposta em
[services/eletro-app-server/README.md](../services/eletro-app-server/README.md).

## Benchmark

Gera ECGs sintéticos a partir do PTB-XL (fold 10), renderiza em papel 3×4 com tira de ritmo, simula fotos com severidade de 0 (scanner) a 1 (foto ruim), digitaliza e compara:

```bash
.venv/bin/python -m pipeline.benchmark --per-class 10 --severities 0 0.5 1
```

Saídas em `data/benchmark/`:
- `results.csv`: uma linha por foto (Pearson, SNR, cobertura, layout, probabilidades);
- `summary.json`: resumo por severidade, incluindo a taxa de layout reconhecido, a concordância do diagnóstico principal e o AUROC por classe (sinal original vs. foto digitalizada).

O AUROC do "sinal original" é o teto: o que o ECGFounder acerta sem perda nenhuma. A diferença para o da "foto digitalizada" é o custo da foto e da digitalização.

## Uso em código

```python
from pipeline.analyze import Analyzer

analyze = Analyzer()
r = analyze("foto.jpg")    # r.status "ok" | "rejected", r.reason, r.top, r.signal_mv, r.to_dict()
```

Por etapa:

```python
from pipeline.digitize import Digitizer
from pipeline.classify import ECGFounder

dig, model = Digitizer(), ECGFounder()
d = dig("foto.jpg")                  # d.signal_mv: (12, 5000), d.layout, d.layout_cost
probs = model.predict(d.signal_mv)   # (150,) probabilidades sigmoid
print(model.top(probs))
```

## Detalhes do pipeline

- **Configuração do digitalizador:** é a `inference_wrapper.yml` oficial, mudando só `device`, caminhos absolutos e `lead_layouts_all.yml` (13 layouts). As outras configurações do repositório são para conjuntos de dados específicos. A `reduced`, por exemplo, só aceita as páginas divididas do hospital Ahus.
- **Saída:** `LeadIdentifier` com `target_num_samples=5000`, ou seja, 10 s a 500 Hz, em µV, convertido para mV no wrapper.
- **Pré-processamento do ECGFounder** (igual ao `dataset.py` oficial): NaN vira 0, filtro notch de 50 Hz, passa-banda de 0,67–40 Hz, remoção da linha de base por mediana e z-score global.

## Limitações conhecidas

- **Layout 3×4:** cada derivação tem só 2,5 s de sinal e os 7,5 s restantes viram zero. O ECGFounder foi treinado com 10 s completos, então a precisão cai. Use o benchmark para medir.
- **Impressão 12×1 de 10 s** é o formato ideal para o modelo, mas os traçados ficam menores e se sobrepõem mais. Ainda não foi medido.
- **Layouts fora da lista** (por exemplo, a foto de exemplo do repositório do digitalizador, `data/photos/sample_phone.png`) são rejeitados.
- O `benchmark.py` registra fotos com layout desconhecido como `ok=False`, mas ainda calcula as probabilidades delas.
- O digitalizador exige uma GPU com memória suficiente para `resample_size: 3000`. Na CPU funciona, mas é lento.
- Licença **CC BY-SA 4.0** do digitalizador: compartilhamento pela mesma licença e citação obrigatória (ver o README do repositório). Avaliar antes de qualquer uso comercial.
