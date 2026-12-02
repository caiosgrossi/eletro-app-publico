<img src="assets/icon.svg" width="64" height="64" alt="">

# eletro-app

App iOS que fotografa um ECG em papel, digitaliza o traçado e roda um modelo de diagnóstico com pesos abertos.

> **Status:** MVP de pesquisa. O pipeline, o servidor e o app iOS funcionam de ponta a ponta; o app ainda não foi
> compilado em aparelho e os limiares de rejeição são provisórios.
> **Não é um dispositivo médico** e não deve ser usado para decisões clínicas.

## Arquitetura

```
app iOS ──foto JPEG──▶ eletro-app-server (GPU) ──▶ pipeline.analyze ──▶ achados ou motivo da rejeição
(scanner VisionKit)    POST /v1/analyze

pipeline: foto → Open-ECG-Digitizer → sinal 12 derivações (mV, 500 Hz, 10 s) → xresnet1d101 (PTB-XL) → 71 códigos SCP
```

O app e o servidor são serviços separados. O digitalizador tem muito processamento fora da rede neural e licença
CC BY-SA, o que torna inviável rodá-lo no aparelho por enquanto. No servidor, digitalizador e classificador rodam no
mesmo processo.

**Rejeição de foto:** o pipeline nunca devolve diagnóstico quando a digitalização falha. Hoje ele rejeita fotos com erro
de digitalização, com layout não reconhecido ou com alguma derivação de cobertura abaixo de 10% (limiar provisório,
a calibrar com o benchmark).

| Etapa | Projeto | Licença |
|---|---|---|
| Digitalização | [Open-ECG-Digitizer](https://github.com/Ahus-AIM/Open-ECG-Digitizer) (U-Net + correção de perspectiva; só os layouts 3×4) | CC BY-SA 4.0 |
| Diagnóstico | xresnet1d101 do [benchmark do PTB-XL](https://github.com/helme/ecg_ptbxl_benchmarking) (Strodthoff et al., IEEE JBHI 2021; 71 códigos SCP), ajustado com entrada mascarada no 3×4 (`weights/`) | GPL-3.0 |
| Avaliação | [PTB-XL](https://physionet.org/content/ptb-xl/1.0.3/) renderizado em papel + foto simulada | CC BY 4.0 |

O digitalizador entrega 12 × 5000 (500 Hz); o classificador reduz para 100 Hz e avalia janelas de 2,5 s, como no treino.
Ressalva: no layout 3×4, cada derivação aparece só em 2,5 s, e o resto da entrada é preenchido com zero.
Ver [limitações](docs/DEV_GUIDE.md#limitações-conhecidas).

## Estrutura

```
pipeline/
  digitize.py     wrapper do Open-ECG-Digitizer (imagem -> sinal)
  classify.py     classificador do benchmark do PTB-XL com o pré-processamento do treino
  analyze.py      foto -> Result (achados ou motivo da rejeição); usado pelo CLI e pelo servidor
  run_photos.py   CLI: fotos -> CSV do sinal + JSON do resultado
  render.py       gera ECG sintético em papel e simula foto de celular
  benchmark.py    avaliação ponta a ponta com ground truth do PTB-XL
services/
  eletro-app-server/  API FastAPI sobre o pipeline.analyze (modo mock sem modelos)
  eletro-app-ios/     app SwiftUI: scanner, envio, resultado (projeto gerado pelo XcodeGen)
scripts/setup.sh      pipeline e servidor: ambiente, repositórios de terceiros e pesos
scripts/setup-ios.sh  app: gera e abre o projeto do Xcode
docs/DEV_GUIDE.md como rodar
```

## Início rápido

Cada serviço tem o próprio setup; não rode o `setup.sh` só para compilar o app.

**App iOS** (Mac com Xcode 15+): não baixa modelos nem Python.

```bash
brew install xcodegen
./scripts/setup-ios.sh      # gera e abre o EletroApp.xcodeproj
```

Para testar no simulador sem GPU, suba o servidor em modo mock no próprio Mac: veja
[services/eletro-app-ios/README.md](services/eletro-app-ios/README.md).

**Pipeline e servidor** (Linux com GPU NVIDIA): baixa vários GB (PyTorch, repositórios de terceiros, pesos, PTB-XL).

```bash
./scripts/setup.sh
.venv/bin/python -m pipeline.run_photos data/photos      # linha de comando
.venv/bin/python -m uvicorn --app-dir services/eletro-app-server app:app --host 0.0.0.0 --port 8000   # servidor
```

Endpoints do servidor em [services/eletro-app-server/README.md](services/eletro-app-server/README.md) e o resto em
[docs/DEV_GUIDE.md](docs/DEV_GUIDE.md).

## Licença

Copyright (C) 2026 Caio Souza Grossi, Giovanna Lara Viana e Artur Xavier.

Este repositório é distribuído sob a [GPL-3.0](LICENSE), porque os pesos em `weights/` derivam dos do benchmark do
PTB-XL, que são GPL-3.0. Os componentes de terceiros mantêm as próprias licenças (tabela acima): o Open-ECG-Digitizer é
CC BY-SA 4.0, com citação obrigatória, e os exemplos do LITFL usados no app são CC BY-NC-SA 4.0
([EXEMPLOS-LITFL.md](services/eletro-app-ios/EXEMPLOS-LITFL.md)).
