"""Download MuseTalk weights precisely. Usage: python dl_musetalk.py <models_dir>"""
import os, sys, shutil, urllib.request
from huggingface_hub import hf_hub_download

M = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.getcwd(), "models")


def get(repo, fn, dst):
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    p = hf_hub_download(repo_id=repo, filename=fn)
    shutil.copy(p, dst)
    print("OK", dst)


get("TMElyralab/MuseTalk", "musetalkV15/unet.pth",            f"{M}/musetalkV15/unet.pth")
get("TMElyralab/MuseTalk", "musetalkV15/musetalk.json",       f"{M}/musetalkV15/musetalk.json")
get("stabilityai/sd-vae-ft-mse", "config.json",               f"{M}/sd-vae/config.json")
get("stabilityai/sd-vae-ft-mse", "diffusion_pytorch_model.bin", f"{M}/sd-vae/diffusion_pytorch_model.bin")
get("openai/whisper-tiny", "config.json",                     f"{M}/whisper/config.json")
get("openai/whisper-tiny", "pytorch_model.bin",               f"{M}/whisper/pytorch_model.bin")
get("openai/whisper-tiny", "preprocessor_config.json",        f"{M}/whisper/preprocessor_config.json")
get("yzd-v/DWPose", "dw-ll_ucoco_384.pth",                    f"{M}/dwpose/dw-ll_ucoco_384.pth")

os.makedirs(f"{M}/face-parse-bisent", exist_ok=True)
import gdown
gdown.download(id="154JgKpzCPW82qINcVieuPH3fZ2e0P812",
               output=f"{M}/face-parse-bisent/79999_iter.pth", quiet=False)
urllib.request.urlretrieve("https://download.pytorch.org/models/resnet18-5c106cde.pth",
                           f"{M}/face-parse-bisent/resnet18-5c106cde.pth")
print("MuseTalk weights DONE ->", M)
