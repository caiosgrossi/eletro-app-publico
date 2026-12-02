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
2. clona Open-ECG-Digitizer e o benchmark do PTB-XL (`ecg_ptbxl_benchmarking`, com os pesos do classificador) em
   `third_party/`, fixados em commits testados;
3. baixa os pesos do digitalizador sem precisar de git-lfs: `third_party/Open-ECG-Digitizer/weights/*.pt` (U-Net de
   segmentação e de nomes de derivação, cerca de 110 MB). Os pesos ajustados do classificador já vêm no repositório,
   em `weights/`;
4. baixa os metadados do PTB-XL em `data/ptbxl/`. Os sinais são baixados sob demanda pelo benchmark.

Downloads interrompidos não ficam valendo: cada arquivo é baixado como `.part` e só é renomeado no fim, então basta
rodar de novo.

`./scripts/setup.sh --pesquisa` também prepara o que só os experimentos antigos usam: ECGFounder, ECGFlow (código e
6 modelos) e ECG-Image-Kit, este num venv próprio `.venv-imagekit` (Python 3.10 e TensorFlow, cerca de 2 GB). O servidor não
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

O AUROC do "sinal original" é o teto: o que o classificador acerta sem perda nenhuma. A diferença para o da "foto digitalizada" é o custo da foto e da digitalização.

## Avaliações completas

Cada uma retoma de onde parou (cache por registro em `data/experiments/<nome>/cache/`) e grava `summary.json` e
`per_class.csv`. Só o fold 10 do PTB-XL é teste limpo: o classificador viu os folds 1–9.

```bash
.venv/bin/python -m pipeline.evaluate --severities 0 1 --name fold10          # fold 10 em papel sintético
.venv/bin/python -m pipeline.evaluate_images --fold 10 --name d0_fold10        # imagens reais (D0)
.venv/bin/python -m pipeline.evaluate_code --severities 0 1 --name code_test   # CODE-test
```

- `evaluate.py`: o fold 10 inteiro (2.198 registros) renderizado em papel 3×4 e fotografado em simulação, contra os 71
  códigos SCP do laudo, com IC por bootstrap de registros.
- `evaluate_images.py`: a pasta D0 do [ECG-Image-Database](https://arxiv.org/abs/2409.16612) em `data/` (cada registro
  do PTB-XL impresso e capturado de 10 formas). Rode um processo só: as fotos de 12 MP não cabem em dois na RTX 4090.
- `evaluate_code.py`: o [CODE-test](https://doi.org/10.5281/zenodo.3765780) (CC BY 4.0) em `data/code-test/`
  (`ecg_tracings.hdf5` e `annotations/`). O limiar de cada classe é o que maximiza o F1 no fold 9 do PTB-XL.

## Uso em código

```python
from pipeline.analyze import Analyzer

analyze = Analyzer()
r = analyze("foto.jpg")    # r.status "ok" | "rejected", r.reason, r.top, r.signal_mv, r.to_dict()
```

Por etapa:

```python
from pipeline.digitize import Digitizer
from pipeline.classify import Classifier

dig, model = Digitizer(), Classifier()
d = dig("foto.jpg")                  # d.signal_mv: (12, 5000), d.layout, d.layout_cost
probs = model.predict(d.signal_mv)   # (71,) probabilidades sigmoid, na ordem de model.labels (códigos SCP)
print(model.top(probs))
```

## Detalhes do pipeline

- **Configuração do digitalizador:** é a `inference_wrapper.yml` oficial, mudando `device`, caminhos absolutos e `lead_layouts_all.yml` (13 layouts), da qual o wrapper só considera os da família 3×4 (`LAYOUT_FAMILY`). O wrapper também liga o dewarping (desligado na config do repositório) e refaz o sinal com a tira de ritmo sempre em DII: o digitalizador não lê o rótulo da tira e, no D0, trocava aVF por DII em cerca de 40% das fotos. Foto de outro formato não tem para onde ir: o digitalizador tenta encaixá-la num 3×4, e a cobertura das derivações a rejeita. As outras configurações do repositório são para conjuntos de dados específicos. A `reduced`, por exemplo, só aceita as páginas divididas do hospital Ahus.
- **Saída:** `LeadIdentifier` com `target_num_samples=5000`, ou seja, 10 s a 500 Hz, em µV, convertido para mV no wrapper.
- **Classificador:** xresnet1d101 da tarefa "all" (`output/exp0`), treinado nos folds 1–9 do PTB-XL 1.0.1 e ajustado por `pipeline.train_masked` (folds 1–8, 80% dos exemplos mascarados como o papel 3×4) em `weights/xresnet1d101_ptbxl_3x4.pth`; a procedência e as AUROCs estão no `.json` ao lado. Só o fold 10 é teste limpo.
- **Retreinar:** `python -m pipeline.train_masked --name <nome>` (o cache de 1 GB a 100 Hz em `data/ptbxl/x100.npy` é gerado na primeira vez a partir de `ptb-xl-1.0.3/records500`); cerca de 4 s por época numa RTX 4090/5090.
- **Pré-processamento** (igual ao do treino): NaN vira 0, redução de 500 para 100 Hz (`resample_poly`), padronização com a média e o desvio global do treino (`standard_scaler.pkl`), janelas de 2,5 s com passo de 1,25 s e máximo entre janelas. Com os pesos originais, reproduz a AUROC média publicada (0,925) no fold 10.

## Limitações conhecidas

- **Layout 3×4:** cada derivação tem só 2,5 s de sinal e os 7,5 s restantes viram zero. Com os pesos do benchmark, a AUROC média no fold 10 cai de 0,935 para 0,830; o ajuste fino mascarado (`train_masked.py`) a leva a 0,931.
- **Ajustes do digitalizador** (dewarping, tira em DII) foram decididos olhando imagens do fold 10, o mesmo usado para medi-los.
- **Fora do PTB-XL**, o classificador perde: no CODE-test, o F1 médio fica em 0,66, abaixo de residentes e estudantes (ver o README).
- **Só papel 3×4.** Outros formatos (12×1, 6×2) não são aceitos: o digitalizador tenta encaixá-los num 3×4 e a foto é rejeitada.
- O `benchmark.py` registra fotos com layout desconhecido como `ok=False`, mas ainda calcula as probabilidades delas.
- O digitalizador exige uma GPU com memória suficiente para `resample_size: 3000`. Na CPU funciona, mas é lento.
- Licença **CC BY-SA 4.0** do digitalizador: compartilhamento pela mesma licença e citação obrigatória (ver o README do repositório). Avaliar antes de qualquer uso comercial.
