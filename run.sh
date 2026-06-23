#!/bin/bash
# ============================================================================
# run.sh — photo + text -> full-body talking video (MusePose + MuseTalk)
# ============================================================================
# Usage:
#   bash run.sh  PHOTO.png  "text to speak"            # uses a demo gesture clip
#   bash run.sh  PHOTO.png  "text"  gesture.mp4        # your own gesture/driving video
#   bash run.sh  PHOTO.png  "text"  ""  768            # bigger resolution (more VRAM)
# ============================================================================
set -e
cd "$(dirname "$0")"
KIT="$(pwd)"
WS="$(cd .. && pwd)"

PHOTO="$(readlink -f "${1:?Usage: run.sh PHOTO.png \"text\" [gesture.mp4] [size]}")"
TEXT="${2:-Hello, I am your AI assistant.}"
GEST="${3:-}"
SIZE="${4:-512}"
[ -z "$GEST" ] && GEST="$(ls "$WS"/MusePose/assets/videos/*.mp4 | head -1)"
GEST="$(readlink -f "$GEST")"

echo "######## 1/3  MusePose: animating your photo (${SIZE}px) ########"
cd "$WS/MusePose"
MPY=.venv-mp/bin/python
mkdir -p assets/poses/align configs
"$MPY" pose_align.py --imgfn_refer "$PHOTO" --vidfn "$GEST" \
    --outfn_align_pose_video assets/poses/align/_a.mp4 --outfn assets/poses/align/_v.mp4
cat > configs/_run.yaml <<EOF
pretrained_base_model_path: './pretrained_weights/sd-image-variations-diffusers'
pretrained_vae_path: './pretrained_weights/sd-vae-ft-mse'
image_encoder_path: './pretrained_weights/image_encoder'
denoising_unet_path: './pretrained_weights/MusePose/denoising_unet.pth'
reference_unet_path: './pretrained_weights/MusePose/reference_unet.pth'
pose_guider_path: './pretrained_weights/MusePose/pose_guider.pth'
motion_module_path: './pretrained_weights/MusePose/motion_module.pth'
inference_config: './configs/inference_v2.yaml'
weight_dtype: 'fp16'
test_cases:
  "$PHOTO":
    - "assets/poses/align/_a.mp4"
EOF
"$MPY" test_stage_2.py --config configs/_run.yaml -W "$SIZE" -H "$SIZE" --cfg 3.5 --steps 20 --skip 1
BASE="$WS/MusePose/$(find output -name '*_3.5_20_1.mp4' -printf '%T@ %p\n' | sort -n | tail -1 | cut -d' ' -f2-)"
echo "   base loop -> $BASE"

echo "######## 2/3  Piper TTS: making the voice ########"
cd "$KIT"
printf '%s' "$TEXT" | .venv-tts/bin/piper --model en_US-amy-medium.onnx --output_file /tmp/raw.wav
ffmpeg -y -v error -i /tmp/raw.wav -ar 16000 -ac 1 /tmp/speech.wav

echo "######## 3/3  MuseTalk: lip-sync ########"
cd "$WS/MuseTalk"
mkdir -p configs/inference
cat > configs/inference/_run.yaml <<EOF
task_0:
 video_path: "$BASE"
 audio_path: "/tmp/speech.wav"
 bbox_shift: 0
EOF
.venv-mt/bin/python -m scripts.inference --inference_config configs/inference/_run.yaml \
    --result_dir results/out --unet_model_path models/musetalkV15/unet.pth \
    --unet_config models/musetalkV15/musetalk.json --version v15 \
    --use_float16 --batch_size 8 --ffmpeg_path /usr/bin
FINAL="$WS/MuseTalk/$(find results/out -name '*.mp4' -printf '%T@ %p\n' | sort -n | tail -1 | cut -d' ' -f2-)"

echo ""
echo "=================================================================="
echo " ✅ FINAL VIDEO:  $FINAL"
echo "=================================================================="
