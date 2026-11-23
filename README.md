<img src="assets/icon.svg" width="64" height="64" alt="">

# eletro-app

App iOS que fotografa um ECG em papel, digitaliza o traçado e roda um modelo de diagnóstico com pesos abertos.

> **Status:** protótipo de pesquisa do pipeline em Python. O app iOS ainda não existe.
> **Não é um dispositivo médico** e não deve ser usado para decisões clínicas.

## Pipeline

```
foto → Open-ECG-Digitizer → sinal 12 derivações (mV, 500 Hz, 10 s) → ECGFounder → 150 rótulos
```

| Etapa | Projeto | Licença |
|---|---|---|
| Digitalização | [Open-ECG-Digitizer](https://github.com/Ahus-AIM/Open-ECG-Digitizer) (U-Net + correção de perspectiva, 13 layouts) | CC BY-SA 4.0 |
| Diagnóstico | [ECGFounder](https://github.com/PKUDigitalHealth/ECGFounder) (treinado em mais de 10 milhões de ECGs, 150 rótulos; NEJM AI 2025) | MIT |
| Avaliação | [PTB-XL](https://physionet.org/content/ptb-xl/1.0.3/) renderizado em papel + foto simulada | CC BY 4.0 |

O formato de saída do digitalizador é o mesmo de entrada do ECGFounder (12 × 5000, mesma ordem de derivações).
Ressalva: no layout 3×4, cada derivação aparece só em 2,5 s, e o resto da entrada é preenchido com zero.
Ver [limitações](docs/DEV_GUIDE.md#limitações-conhecidas).

## Estrutura

```
pipeline/
  digitize.py     wrapper do Open-ECG-Digitizer (imagem -> sinal)
  classify.py     ECGFounder com o pré-processamento oficial
  run_photos.py   CLI: fotos -> CSV do sinal + JSON de diagnósticos
  render.py       gera ECG sintético em papel e simula foto de celular
  benchmark.py    avaliação ponta a ponta com ground truth do PTB-XL
scripts/setup.sh  ambiente, repositórios de terceiros e pesos
docs/DEV_GUIDE.md como rodar
```

## Início rápido

```bash
./scripts/setup.sh
.venv/bin/python -m pipeline.run_photos data/photos
```

Detalhes em [docs/DEV_GUIDE.md](docs/DEV_GUIDE.md).
