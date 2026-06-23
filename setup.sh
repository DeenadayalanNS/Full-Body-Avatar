#!/bin/bash
# ============================================================================
# setup.sh — add MusePose + MuseTalk (isolated venvs) inside the MuseV pod
# ============================================================================
# Run INSIDE a RunPod pod launched from the MuseV image (anchorxia/musev:latest).
# MuseV itself is already in that image; this adds the other two tools + weights.
#   cd runpod_muse_trio && bash setup.sh
# ============================================================================
set -e
cd "$(dirname "$0")"
KIT="$(pwd)"
WS="$(cd .. && pwd)"   # typically /workspace

echo "==================== system deps ===================="
apt-get update -qq || true
apt-get install -y -qq git git-lfs wget ffmpeg python3.10 python3.10-venv python3.10-dev > /dev/null || true
git lfs install || true

echo "==================== clone repos ===================="
cd "$WS"
[ -d MuseV ]    || git clone https://github.com/TMElyralab/MuseV.git
[ -d MusePose ] || git clone https://github.com/TMElyralab/MusePose.git
[ -d MuseTalk ] || git clone https://github.com/TMElyralab/MuseTalk.git
# MuseV weights
[ -d MuseV/checkpoints ] && [ -n "$(ls -A MuseV/checkpoints 2>/dev/null)" ] || \
    git clone https://huggingface.co/TMElyralab/MuseV MuseV/checkpoints

# ============================================================================
echo "==================== MusePose venv ===================="
cd "$WS/MusePose"
python3.10 -m venv .venv-mp
PIP=.venv-mp/bin/pip ; MIM=.venv-mp/bin/mim
$PIP install -q "pip<24.1" wheel setuptools
$PIP install -q torch==2.0.1 torchvision==0.15.2 torchaudio==2.0.2 --index-url https://download.pytorch.org/whl/cu118
$PIP install -q xformers==0.0.20
$PIP install -q diffusers==0.27.2 transformers==4.33.1 accelerate==0.29.3 omegaconf==2.2.3 \
    einops==0.4.1 decord==0.6.0 av==11.0.0 imageio==2.33.0 imageio-ffmpeg==0.4.9 \
    ffmpeg-python==0.2.0 scikit-image==0.21.0 scikit-learn==1.3.2 open-clip-torch==2.20.0 \
    moviepy==1.0.3 torchdiffeq==0.2.3 torchmetrics==1.2.1 torchsde==0.2.6 ftfy regex wget
$PIP install -q --no-build-isolation git+https://github.com/openai/CLIP.git || echo "clip skipped"
$PIP install -q --no-cache-dir -U openmim
$MIM install mmengine ; $MIM install "mmcv==2.0.1" ; $MIM install "mmdet==3.1.0"
$PIP install -q chumpy==0.70 --no-build-isolation
$MIM install "mmpose==1.1.0"
$PIP install -q "numpy==1.26.4" "opencv-python==4.8.1.78" "opencv-contrib-python==4.8.1.78"
.venv-mp/bin/python -c "import torch,mmpose,diffusers; print('MusePose venv OK |',torch.__version__,'| cuda',torch.cuda.is_available())"
.venv-mp/bin/python downloading_weights.py

# ============================================================================
echo "==================== MuseTalk venv ===================="
cd "$WS/MuseTalk"
python3.10 -m venv .venv-mt
PIP=.venv-mt/bin/pip ; MIM=.venv-mt/bin/mim
$PIP install -q -U pip wheel
$PIP install -q torch==2.0.1 torchvision==0.15.2 torchaudio==2.0.2 --index-url https://download.pytorch.org/whl/cu118
$PIP install -q -r requirements.txt
$PIP install -q --no-cache-dir -U openmim
$MIM install mmengine ; $MIM install "mmcv==2.0.1" ; $MIM install "mmdet==3.1.0"
$PIP install -q chumpy==0.70 --no-build-isolation
$MIM install "mmpose==1.1.0"
$PIP install -q gdown "numpy==1.23.5" "opencv-python==4.9.0.80"
.venv-mt/bin/python -c "import torch,mmpose,diffusers; print('MuseTalk venv OK |',torch.__version__,'| cuda',torch.cuda.is_available())"
.venv-mt/bin/python "$KIT/dl_musetalk.py" "$WS/MuseTalk/models"

# ============================================================================
echo "==================== Piper TTS venv ===================="
cd "$KIT"
python3.10 -m venv .venv-tts
.venv-tts/bin/pip install -q -U pip
.venv-tts/bin/pip install -q piper-tts
.venv-tts/bin/python -m piper.download_voices en_US-amy-medium || echo "fetch voice manually"

echo ""
echo "=================================================================="
echo " SETUP COMPLETE (MuseV from image + MusePose + MuseTalk + Piper)."
echo " Run:  bash run.sh  YOUR_PHOTO.png  \"text to speak\"  [gesture.mp4]"
echo "=================================================================="
