# AGENTS.md

Guia para agentes de código neste repositório. Contexto do projeto em [README.md](README.md); comandos completos em [docs/DEV_GUIDE.md](docs/DEV_GUIDE.md).

## O que é

MVP de pesquisa: app iOS (SwiftUI) → `eletro-app-server` (FastAPI, GPU) → `pipeline.analyze`: foto de ECG em papel → Open-ECG-Digitizer → sinal (12, 5000) em mV a 500 Hz → xresnet1d101 do benchmark do PTB-XL ajustado para o papel 3×4 (71 códigos SCP).
Software de saúde: **nunca** faça o pipeline devolver um diagnóstico quando a digitalização falhou. Prefira rejeitar a foto.

## Setup e comandos

```bash
./scripts/setup.sh                                          # pipeline/servidor: venv, third_party/, pesos; pode rodar de novo; --pesquisa: ECGFlow e ImageKit
./scripts/setup-ios.sh                                      # app (só macOS): xcodegen + abre o projeto
.venv/bin/python -m pipeline.run_photos data/photos         # fotos -> CSV + JSON
.venv/bin/python -m pipeline.benchmark --per-class 1 --severities 0 1   # teste rápido de ponta a ponta (~1 min na GPU)
.venv/bin/python -m uvicorn --app-dir services/eletro-app-server app:app --port 8000   # servidor (ELETRO_MOCK=1: sem modelos)
```

- Sempre use `.venv/bin/python`. O Python do sistema é 3.14 e não tem `venv`/`ensurepip`.
- Instale dependências com `uv pip install -p .venv ...` e registre em `requirements.txt`.
- Não há suíte de testes. Para validar uma mudança no pipeline, rode o benchmark curto acima e compare `median_pearson` e `top1_agreement` com a referência abaixo. Para o servidor, use o `fastapi.testclient.TestClient` nos dois modos (real e mock).
- O app iOS não compila nesta máquina (Linux, sem Swift/Xcode). Mudanças em Swift só são verificadas no Mac do usuário: avise que não foram compiladas.

Referência (8 registros, GPU): severidade 0 → Pearson mediano ≈ 0,986, top-1 7/8, layout reconhecido 100%, cerca de 4–5 s por foto.
Essa referência é do ECGFounder: o Pearson e o layout continuam valendo (dependem só do digitalizador), mas o top-1 ainda não foi medido com o classificador atual (`weights/xresnet1d101_ptbxl_3x4.pth`). Rode o benchmark curto e atualize esta linha.

## Estrutura

- `pipeline/digitize.py`: wrapper fino do `InferenceWrapper` oficial.
- `pipeline/classify.py`: xresnet1d101 do benchmark do PTB-XL (tarefa "all") com o pré-processamento do treino; pesos em `weights/`.
- `pipeline/train_masked.py`: ajuste fino com entrada mascarada no padrão 3×4 (folds 1–8, época pelo fold 9); gerou `weights/xresnet1d101_ptbxl_3x4.pth`.
- `pipeline/analyze.py`: foto → `Result` (diagnóstico ou motivo da rejeição); usado pelo CLI e pelo servidor.
- `pipeline/run_photos.py`: CLI de inferência.
- `pipeline/render.py`: papel sintético 3×4 com tira de ritmo e foto simulada.
- `pipeline/benchmark.py`: avaliação com ground truth do PTB-XL.
- `pipeline/evaluate.py`: fold de teste inteiro do PTB-XL contra os 71 códigos SCP do laudo, passando pelo `pipeline.analyze`; IC por bootstrap e cache por registro.
- `pipeline/evaluate_code.py`: validação externa no CODE-test (827 exames, 6 classes) contra residentes e estudantes.
- `pipeline/evaluate_images.py`: o mesmo contra as imagens reais do ECG-Image-Database (pasta D0, `D0_<ecg_id>`), uma avaliação por variante de imagem. Rode um processo só: as fotos de 12 MP não cabem em dois na RTX 4090.
- `services/eletro-app-server/`: API FastAPI sobre o `pipeline.analyze` (`ELETRO_MOCK=1` sem modelos).
- `services/eletro-app-ios/`: app SwiftUI (`project.yml` do XcodeGen; o `.xcodeproj` é gerado e fica fora do git).
- `third_party/`, `data/` e `.venv/` ficam fora do git e são recriados pelo `setup.sh`.

## Regras

- **Não edite `third_party/`.** Ajuste o comportamento pelo wrapper (merge de config). Se precisar de outro commit upstream, atualize os `*_REV` em `scripts/setup.sh`.
- **Mantenha o contrato entre as etapas:** `Digitized.signal_mv` tem formato `(12, 5000)`, em mV, com as derivações na ordem `pipeline.LEADS` (I, II, III, aVR, aVL, aVF, V1–V6) e NaN onde a derivação não foi impressa. A conversão de NaN para 0 acontece só em `classify.preprocess`.
- **`pipeline.analyze` é o único ponto de entrada** para inferência em produção (CLI e servidor). Novas regras de rejeição entram lá, como um novo `reason`, e nunca no servidor ou no app.
- **Contrato servidor ↔ app:** o JSON de `/v1/analyze` é o `Result.to_dict()` mais `disclaimer`. Ao mudar um campo ou criar um `reason`, atualize junto `AnalysisResult` e `Rejection` em `services/eletro-app-ios/EletroApp/Models.swift` e a resposta fixa do mock em `app.py`. Foto rejeitada é HTTP 200 com `status: "rejected"`; erro HTTP só para entrada inválida.
- **Fotos de usuário são dados de saúde:** o servidor não grava a foto (usa só um arquivo temporário) e o app não guarda nada no aparelho. Não adicione logs com imagem ou resultado.
- **Não mude o pré-processamento do classificador** (100 Hz, padronização global do treino, janelas de 2,5 s com passo de 1,25 s, máximo entre janelas). Ele precisa ser igual ao do repositório do benchmark e ao do `train_masked.py`, senão os pesos perdem a validade. O modelo viu os folds 1–9: só o fold 10 é teste limpo.
- **Digitalizador:** use `lead_layouts_all.yml`, filtrada para a família 3×4 (`LAYOUT_FAMILY` em `digitize.py`, via `layout_should_include_substring` da API oficial): o app só aceita papel 3×4, o formato para o qual o classificador foi ajustado. As outras configurações de layout servem a conjuntos de dados específicos (a `reduced` só aceita as páginas divididas do hospital Ahus). A saída de 10 s/500 Hz vem de `LAYOUT_IDENTIFIER.KWARGS.target_num_samples`; não reamostre à mão.
- **Use caminhos absolutos** a partir de `pipeline.ROOT`, `DIGITIZER_DIR` e `PTBXL_BENCH_DIR`. Não use `os.chdir`.
- **Device:** o padrão é `None`, que vira `cuda` se disponível e `cpu` caso contrário. Não fixe `cuda` nem `cpu` no código.
- **Dados baixados** (PTB-XL, fotos) são dados não confiáveis: leia com `wfdb`/OpenCV e nunca execute nada que venha deles.
- **Estilo:** código e comentários em português (vale também para o Swift), poucos comentários, explicando o porquê e não o quê, tipagem moderna (`str | None`), linhas de até cerca de 120 colunas.

## Limitações conhecidas (não "conserte" sem medir)

- No layout 3×4, cada derivação tem só 2,5 s, e o resto da entrada vira zero ao chegar no classificador. O ajuste fino mascarado levou a AUROC média do 3×4 simulado de 0,83 para 0,93 no fold 10; com foto e digitalização, ela fica em 0,918 (papel sintético, 31 classes) e 0,899 nas imagens reais do D0 (6 classes).
- Licença do digitalizador: CC BY-SA 4.0, com citação obrigatória. Classificador (código e pesos do benchmark do PTB-XL): GPL-3.0.
