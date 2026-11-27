# eletro-app-ios

App SwiftUI (iOS 17+): escaneia o ECG em papel, envia para o [eletro-app-server](../eletro-app-server/README.md) e mostra
os achados ou o motivo da rejeição. Não guarda fotos nem resultados no aparelho.

## Rodar

Precisa de Mac com Xcode 15+ e do [XcodeGen](https://github.com/yonaskolb/XcodeGen), que gera o `.xcodeproj` a partir
do `project.yml` (o `.xcodeproj` fica fora do git). **Não rode o `scripts/setup.sh`**: ele prepara só o servidor.

```bash
brew install xcodegen
./scripts/setup-ios.sh   # na raiz do repo; rode de novo ao criar/remover arquivos ou mudar o project.yml
```

Para rodar no iPhone, preencha `DEVELOPMENT_TEAM` no `project.yml` com o seu Team ID (Xcode > Settings > Accounts) e
rode `xcodegen` de novo. Com conta gratuita, o app instalado expira em 7 dias. O bundle id
`br.ufmg.dcc.eletro.app` precisa ser único na Apple; se o Xcode reclamar, troque no `project.yml`.

## Servidor

Ajuste a URL na engrenagem do app (botão "Testar conexão").

| Cenário | Servidor | URL no app |
|---|---|---|
| Simulador, sem GPU | mock no próprio Mac (abaixo) | `http://localhost:8000` |
| iPhone na mesma Wi-Fi | servidor com `--host 0.0.0.0` | `http://<ip-do-servidor>:8000` |
| iPhone em qualquer rede | servidor + `tailscale serve --bg 8000` na máquina da GPU | `https://<maquina>.<tailnet>.ts.net` |

Mock no Mac, rodando da raiz do repo (não precisa de modelos nem do `setup.sh`):

```bash
# o python3 do macOS é 3.9; o servidor precisa de 3.10+, então o venv sai do uv (brew install uv)
uv venv -p 3.12 /tmp/eletro-mock && uv pip install -p /tmp/eletro-mock fastapi uvicorn python-multipart
ELETRO_MOCK=1 /tmp/eletro-mock/bin/python -m uvicorn --app-dir services/eletro-app-server app:app --host 0.0.0.0
```

O app só aceita HTTP em endereços locais (`NSAllowsLocalNetworking`); fora da rede local, use HTTPS.

## Estrutura

- `ContentView.swift`: fluxo captura → análise → resultado.
- `DocumentScanner.swift`: scanner de documentos do VisionKit, que recorta o papel e corrige a perspectiva. Só funciona
  no aparelho; no simulador use "Escolher da galeria".
- `APIClient.swift`: chamadas ao servidor e preparo da imagem (JPEG 0,9, orientação corrigida, lado maior ≤ 4032 px).
- `Models.swift`: espelho do `Result` do `pipeline/analyze.py` e textos de rejeição.
- `ResultView.swift`: resultado com anéis (probabilidade crua do modelo) e lista dos 71 rótulos SCP com busca.
- `RotuloView.swift`: detalhe de um rótulo: o que é, onde aparece e imagens de livro-texto em seções, com zoom.
- `Anel.swift`: anel de probabilidade e linhas reaproveitadas nas telas.
- `Aneis.swift`: quais códigos viram anéis na tela de resultado (provisório) e formato da porcentagem.
- `Rotulos.swift`: catálogo dos 71 códigos SCP com nome em português e inglês, sigla, resumo e figuras.
- `SettingsView.swift`: servidor, idioma dos rótulos e créditos.
- `Assets.xcassets`: imagens de ECG do LITFL usadas nos rótulos (licença à parte, veja [EXEMPLOS-LITFL.md](EXEMPLOS-LITFL.md)).
