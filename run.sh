#!/bin/bash
# ============================================================================
# run.sh — photo -> MuseV motion -> [MusePose] -> MuseTalk lip-sync -> video
# ============================================================================
# Usage:
#   bash run.sh  PHOTO.png  "text to speak"               # MuseV + MuseTalk
#   bash run.sh  PHOTO.png  "text to speak"  gesture.mp4  # + MusePose pose control
# ============================================================================
set -e
cd "$(dirname "$0")"
KIT="$(pwd)" ; WS="$(cd .. && pwd)"

PHOTO="$(readlink -f "${1:?Usage: run.sh PHOTO.png \"text\" [gesture.mp4]}")"
TEXT="${2:-Hello, I am your AI assistant.}"
GEST="${3:-}"

# ------------------------------------------------------------------ 1) MuseV
echo "######## 1) MuseV: animating your photo (motion + gestures) ########"
cd "$WS/MuseV"
mkdir -p configs/tasks output
# NOTE: confirm this schema against MuseV/configs/tasks/example.yaml if MuseV errors.
cat > configs/tasks/_run.yaml <<EOF
- name: "avatar"
  condition_images: "$PHOTO"
  prompt: "a person, natural full-body motion, subtle hand gestures, high quality"
  height: 512
  width: 512
  img_length_ratio: 1.0
EOF
python scripts/inference/text2video.py \
    --sd_model_name majicmixRealv6Fp16 \
    --unet_model_name musev_referencenet \
    --referencenet_model_name musev_referencenet \
    --ip_adapter_model_name musev_referencenet \
    -test_data_path ./configs/tasks/_run.yaml \
    --output_dir ./output --time_size 12 --fps 12
MOTION="$WS/MuseV/$(find output -name '*.mp4' -printf '%T@ %p\n' | sort -n | tail -1 | cut -d' ' -f2-)"
echo "   MuseV motion -> $MOTION"

# ----------------------------------------------------- 2) MusePose (optional)
if [ -n "$GEST" ]; then
  echo "######## 2) MusePose: applying gesture/pose control ########"
  GEST="$(readlink -f "$GEST")"
  cd "$WS/MusePose" ; MPY=.venv-mp/bin/python
  mkdir -p assets/poses/align configs
  $MPY pose_align.py --imgfn_refer "$PHOTO" --vidfn "$GEST" \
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
  $MPY test_stage_2.py --config configs/_run.yaml -W 512 -H 512 --cfg 3.5 --steps 20 --skip 1
  MOTION="$WS/MusePose/$(find output -name '*_3.5_20_1.mp4' -printf '%T@ %p\n' | sort -n | tail -1 | cut -d' ' -f2-)"
  echo "   MusePose motion -> $MOTION"
fi

# -------------------------------------------------------------- 3) Piper TTS
echo "######## 3) Piper TTS: making the voice ########"
cd "$KIT"
printf '%s' "$TEXT" | .venv-tts/bin/piper --model en_US-amy-medium.onnx --output_file /tmp/raw.wav
ffmpeg -y -v error -i /tmp/raw.wav -ar 16000 -ac 1 /tmp/speech.wav

# ----------------------------------------------------------- 4) MuseTalk lips
echo "######## 4) MuseTalk: lip-sync ########"
cd "$WS/MuseTalk" ; mkdir -p configs/inference
cat > configs/inference/_run.yaml <<EOF
task_0:
 video_path: "$MOTION"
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
