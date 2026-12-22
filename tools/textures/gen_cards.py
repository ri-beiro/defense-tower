"""Cartões dos circuitos: recorta fotos tiradas do próprio jogo (uma por circuito).
Fotos: rode a corrida com --qa-nohud --qa-shots=<pasta>/<id> (ver src/core/qa_autoplay.gd).
Uso: python3 -I tools/textures/gen_cards.py <pasta> [id=indice ...] → assets/ui/cards/<id>.jpg (384x512)"""
import glob
import os
import sys

from PIL import Image, ImageEnhance

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "ui", "cards")
base, pick = sys.argv[1], dict(a.split("=") for a in sys.argv[2:])
for d in sorted(glob.glob(os.path.join(base, "*", ""))):
    cid = os.path.basename(d[:-1])
    fs = sorted(glob.glob(d + "*.png"))
    im = Image.open(fs[int(pick.get(cid, 2)) % len(fs)]).convert("RGB")
    h = int(im.width * 4 / 3)
    y = int(im.height * 0.10)
    im = im.crop((0, y, im.width, y + h)).resize((384, 512), Image.LANCZOS)
    im = ImageEnhance.Color(im).enhance(1.08)
    im.save(os.path.join(OUT, cid + ".jpg"), quality=88)
    print(cid)
