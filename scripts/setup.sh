#!/usr/bin/env bash
# Prepara o pipeline e o servidor (Linux com GPU): venv, repositórios de terceiros, pesos e dados.
# Baixa vários GB. O app iOS não precisa disto: use scripts/setup-ios.sh no Mac.
# Uso: ./scripts/setup.sh [--pesquisa]   (--pesquisa: também ECGFounder, ECGFlow e ECG-Image-Kit, para os experimentos)
set -euo pipefail
cd "$(dirname "$0")/.."

DIGITIZER_REV=97a15087d4abcda843da8c58ee74b1d8f47e6f9a
PTBXL_BENCH_REV=cdbf4e66d7e57d9b6a2657b6024716212b8d0afa
ECGFOUNDER_REV=04edac702b61c91face519774ddcc0cd712fef23
ECGFLOW_REV=0dfeffef62e86a05a5081faa1f7cc3dcffda11a7
ECGFLOW_TIMM_REV=7ef6fe87fd0d2204a8a3c1fedf5e93e12eaffb31
IMAGEKIT_REV=27b90f56896c9fc78b05a83ca14844ea2637aa0b

PESQUISA=0
[ "${1:-}" = "--pesquisa" ] && PESQUISA=1

command -v uv >/dev/null || { echo "Instale o uv: curl -LsSf https://astral.sh/uv/install.sh | sh"; exit 1; }
[ -d .venv ] || uv venv -p 3.12 .venv
uv pip install -p .venv -r requirements.txt

mkdir -p third_party
clone() {  # clone <url> <dir> <rev>
  [ -d "third_party/$2" ] || git clone -q "$1" "third_party/$2"
  # depois de mudar um *_REV, o commit novo ainda não existe no clone local
  git -C "third_party/$2" cat-file -e "$3^{commit}" 2>/dev/null || git -C "third_party/$2" fetch -q origin
  git -C "third_party/$2" checkout -q "$3"
}
fetch() {  # fetch <url> <destino>: baixa em .part e só renomeia no fim, para um download interrompido não ficar valendo
  [ -s "$2" ] && return
  mkdir -p "$(dirname "$2")"
  curl -fL --retry 3 --progress-bar -o "$2.part" "$1"
  mv "$2.part" "$2"
}

clone https://github.com/Ahus-AIM/Open-ECG-Digitizer.git Open-ECG-Digitizer "$DIGITIZER_REV"
# Classificador: xresnet1d101 do benchmark do PTB-XL; os pesos (23 MB) vêm no próprio git.
clone https://github.com/helme/ecg_ptbxl_benchmarking.git ecg_ptbxl_benchmarking "$PTBXL_BENCH_REV"

# Pesos do digitalizador ficam no git-lfs: o clone traz só o ponteiro (< 1 MB), então baixa direto.
for f in unet_weights_07072025.pt lead_name_unet_weights_07072025.pt; do
  dst="third_party/Open-ECG-Digitizer/weights/$f"
  [ -f "$dst" ] && [ "$(wc -c < "$dst")" -lt 1000000 ] && rm "$dst"
  fetch "https://media.githubusercontent.com/media/Ahus-AIM/Open-ECG-Digitizer/$DIGITIZER_REV/weights/$f" "$dst"
done

# Metadados do PTB-XL (os sinais são baixados sob demanda pelo benchmark).
mkdir -p data/photos
for f in ptbxl_database.csv scp_statements.csv; do
  fetch "https://physionet-open.s3.amazonaws.com/ptb-xl/1.0.3/$f" "data/ptbxl/$f"
done

if [ "$PESQUISA" = 1 ]; then
  # ECGFounder: classificador anterior (150 rótulos), usado nos resultados do pôster.
  clone https://github.com/PKUDigitalHealth/ECGFounder.git ECGFounder "$ECGFOUNDER_REV"
  fetch https://huggingface.co/PKUDigitalHealth/ECGFounder/resolve/main/12_lead_ECGFounder.pth \
    third_party/ECGFounder/checkpoint/12_lead_ECGFounder.pth
  # ECGFlow (1dViT ajustado no PTB-XL): candidato de comparação com o ECGFounder.
  clone https://github.com/4dm-labs/ecgflow.git ecgflow "$ECGFLOW_REV"
  clone https://github.com/4dm-labs/pytorch-image-models-ecgflow.git pytorch-image-models-ecgflow "$ECGFLOW_TIMM_REV"
  for v in ssl_mimic_ft_ptbxl ptbxl; do
    for t in diag rhythm form; do
      r=1dvit_base_patch50_5000.$v-$t
      for f in config.json model.safetensors train_args.yaml; do
        fetch "https://huggingface.co/4dm-labs/$r/resolve/main/$f" "third_party/ecgflow/weights/$r/$f"
      done
    done
  done
  # ECG-Image-Kit (mini-dataset de imagens): exige Python 3.10 e TF 2.14, por isso tem venv próprio.
  clone https://github.com/alphanumericslab/ecg-image-kit.git ecg-image-kit "$IMAGEKIT_REV"
  if [ ! -d .venv-imagekit ]; then
    uv venv -q -p 3.10 .venv-imagekit
    # ignora o requests==2.21 fixado pelo kit (de 2018); o resto segue as versões dele
    grep -v "^requests==" third_party/ecg-image-kit/codes/ecg-image-generator/requirements.txt \
      | uv pip install -q -p .venv-imagekit -r - requests
  fi
fi

echo "OK. GPU: $(.venv/bin/python -c 'import torch; print(torch.cuda.is_available())')"
