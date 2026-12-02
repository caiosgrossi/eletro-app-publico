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
No papel 3×4, cada derivação aparece só em 2,5 s e o resto da entrada vira zero. Os pesos de `weights/` foram ajustados
com entrada mascarada como o papel, e por isso o classificador perde pouco nesse formato. Ver
[limitações](docs/DEV_GUIDE.md#limitações-conhecidas).

## Resultados

Medidos no fold 10 do PTB-XL, que o classificador nunca viu (AUROC média):

| Entrada | AUROC | Fonte |
|---|---|---|
| Sinal completo de 10 s, pesos do benchmark | 0,935 | `train_masked.py` (`weights/*.json`) |
| Recorte 3×4 do sinal, pesos do benchmark | 0,830 | `train_masked.py` (`weights/*.json`) |
| Recorte 3×4 do sinal, pesos ajustados | 0,931 | `train_masked.py` (`weights/*.json`) |
| Foto simulada → app, 31 classes (severidade 0 / 1) | 0,918 / 0,908 | `evaluate.py` |
| Imagens reais do ECG-Image-Database → app, 6 classes (1.100 imagens) | 0,899 (sinal original: 0,926) | `evaluate_images.py` |

Na validação externa (CODE-test, 827 exames do Brasil, `evaluate_code.py`), o app ordena bem os exames (AUROC média
0,977), mas, no limiar escolhido no PTB-XL, seu F1 médio (0,66) fica abaixo do de residentes e estudantes
(0,82–0,86).

## Estrutura

```
pipeline/
  digitize.py     wrapper do Open-ECG-Digitizer (imagem -> sinal)
  classify.py     classificador do benchmark do PTB-XL com o pré-processamento do treino
  analyze.py      foto -> Result (achados ou motivo da rejeição); usado pelo CLI e pelo servidor
  run_photos.py   CLI: fotos -> CSV do sinal + JSON do resultado
  render.py       gera ECG sintético em papel e simula foto de celular
  benchmark.py    teste rápido de ponta a ponta com ground truth do PTB-XL
  train_masked.py ajuste fino do classificador com entrada mascarada no 3×4
  evaluate.py     fold 10 do PTB-XL inteiro em papel sintético, contra os laudos
  evaluate_images.py  imagens reais do ECG-Image-Database (pasta D0)
  evaluate_code.py    validação externa no CODE-test, contra residentes e estudantes
weights/          pesos ajustados do classificador (GPL-3.0) e a procedência deles
services/
  eletro-app-server/  API FastAPI sobre o pipeline.analyze (modo mock sem modelos)
  eletro-app-ios/     app SwiftUI: scanner, envio, resultado (projeto gerado pelo XcodeGen)
scripts/setup.sh      pipeline e servidor: ambiente, repositórios de terceiros e pesos
scripts/setup-ios.sh  app: gera e abre o projeto do Xcode
docs/DEV_GUIDE.md     como rodar e avaliar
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
