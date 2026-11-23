#!/usr/bin/env bash
# Gera e abre o projeto do app iOS. Não precisa do setup.sh, que prepara só o pipeline e o servidor.
set -euo pipefail
cd "$(dirname "$0")/../services/eletro-app-ios"

[ "$(uname)" = Darwin ] || { echo "O app iOS só compila no macOS, com Xcode."; exit 1; }
command -v xcodegen >/dev/null || { echo "Instale o XcodeGen: brew install xcodegen"; exit 1; }
xcodegen
open EletroApp.xcodeproj
