# MuseV + MusePose + MuseTalk — Full-Body Gesturing Talking Avatar (RunPod)

Photo → full-body motion + gestures (MuseV) → optional pose control (MusePose) →
lip-sync (MuseTalk) → talking video. All MIT — free for commercial use.

> ⚠️ This is the most complex pipeline of everything we've built. The 3 models have
> **conflicting dependencies**, so each runs in its **own env**. MuseV is installed via
> its official **Docker image** (its pip install is notoriously painful). Expect to do
> a debugging pass on the first run — paste errors back and we fix them.

---

## STEP 1 — Create the RunPod pod FROM the MuseV image
When deploying the pod, set the **Custom Container Image** to:
```
anchorxia/musev:latest
```
- GPU: **RTX 4090 (24 GB)** or A100. (referencenet needs ~12 GB.)
- Disk: Container **40 GB** + Volume **60 GB** (3 model weight sets).
- This gives you MuseV preinstalled + working.

## STEP 2 — Get MuseV weights + this kit
In the pod's Web Terminal:
```bash
cd /workspace
# MuseV code is usually at /workspace/MuseV inside the image; if not:
[ -d MuseV ] || git clone https://github.com/TMElyralab/MuseV.git
# MuseV weights:
[ -d MuseV/checkpoints ] || git clone https://huggingface.co/TMElyralab/MuseV MuseV/checkpoints
# upload this kit folder here, then:
cd runpod_muse_trio
bash setup.sh        # adds MusePose + MuseTalk in isolated venvs (+ their weights)
```

## STEP 3 — Generate
Upload your **photo** (and a short **gesture clip** only if you want MusePose pose control).
```bash
# core path: MuseV motion + MuseTalk lips (photo only)
bash run.sh  my_photo.png  "Hello, I am your AI assistant."

# with MusePose pose control (needs a gesture video):
bash run.sh  my_photo.png  "Hello there"  gesture.mp4
```
Final video path prints at the end.

---

## What each tool does
| Tool | Role | Env |
|---|---|---|
| **MuseV** | photo → animated full-body video (motion + gestures), no driving video | the Docker image's own env |
| **MusePose** | optional: drive specific body poses from a video | `MusePose/.venv-mp` |
| **MuseTalk** | real-time lip-sync onto the video | `MuseTalk/.venv-mt` |
| **Piper** | text → voice | `.venv-tts` |

## For LIVE streaming later (your stated goal)
- MuseV/MusePose = **offline** clip generators (not real-time).
- **MuseTalk = the only live engine.** Plan: generate a **base loop** once (MuseV/MusePose),
  then MuseTalk + aiortc (`../realtime_avatar/`) lip-syncs it live and streams via WebRTC.
- So the video you make here doubles as the **base loop** for the live system.

## Honest limits
- Complex, multi-env pipeline — first run will likely need fixes (esp. MuseV configs).
- Not real-time. Quality is good-open-source; **hands** are the weak spot.
- MuseV's `text2video.py` task YAML schema must point at your image — `run.sh` writes one,
  but confirm against `MuseV/configs/tasks/example.yaml` if MuseV errors.
