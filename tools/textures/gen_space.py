"""Gera as texturas espaciais originais do COSMO RACERS.

Uso: python3 tools/textures/gen_space.py  → assets/textures/space/*
  planet_<tipo>.png  superfícies de planeta (gas, rock, ice, lava, candy)
  ring.png           faixas de anel planetário (RGBA)
  holo_ads.png       painéis holográficos com marcas fictícias
(Os céus dos circuitos saem de gen_skies.py.) Tudo procedural (numpy + PIL); nenhuma imagem de terceiros.
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
OUT = os.path.join(ROOT, "assets", "textures", "space")
FONT_B = os.path.join(ROOT, "assets", "fonts", "TitilliumWeb-Black.ttf")
FONT_S = os.path.join(ROOT, "assets", "fonts", "TitilliumWeb-SemiBold.ttf")
rng = np.random.default_rng(7)


def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=float)


def fbm(h, w, beta=2.2, seed=0):
    """Ruído 1/f^beta via FFT (periódico nas duas direções), normalizado 0..1."""
    r = np.random.default_rng(seed)
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.fftfreq(w)[None, :] * (w / h)
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1.0
    spec = (r.normal(size=(h, w)) + 1j * r.normal(size=(h, w))) / f ** (beta / 2.0)
    spec[0, 0] = 0
    n = np.real(np.fft.ifft2(spec))
    n -= n.min()
    return n / n.max()


def save(img, name, q=88):
    os.makedirs(OUT, exist_ok=True)
    p = os.path.join(OUT, name)
    if name.endswith(".jpg"):
        img.convert("RGB").save(p, quality=q, optimize=True)
    else:
        img.save(p, optimize=True)
    print(name, img.size, os.path.getsize(p) // 1024, "KB")


# ───────────────────────── planetas ─────────────────────────

def planet_tex(kind, W=512, H=256):
    v = np.linspace(0, 1, H)[:, None]
    n = fbm(H, W, 3.3 if kind != "gas" else 2.6, abs(hash(kind)) % 999)
    if kind == "gas":
        warp = n * 0.12
        bands = np.sin((v + warp) * 34.0) * 0.5 + 0.5
        bands2 = np.sin((v + warp * 1.6) * 11.0) * 0.5 + 0.5
        c0, c1, c2 = hexc("f6c48a"), hexc("e0784e"), hexc("fff1d6")
        col = c0 * (1 - bands[..., None]) + c1 * bands[..., None]
        col = col * (1 - bands2[..., None] * 0.4) + c2 * bands2[..., None] * 0.4
        # grande tempestade
        yy, xx = np.mgrid[0:H, 0:W]
        e = ((xx - W * 0.3) / 38.0) ** 2 + ((yy - H * 0.62) / 16.0) ** 2
        col = np.where((e < 1)[..., None], hexc("d9534a") * 0.9 + 25, col)
    elif kind == "rock":
        t = np.clip((n - 0.5) * 3 + 0.5, 0, 1)
        col = hexc("8c6bd8") * (1 - t[..., None]) + hexc("c7a6ff") * t[..., None]
        m = fbm(H, W, 3.0, 5) > 0.7
        col[m] = col[m] * 0.75
    elif kind == "ice":
        t = np.clip((n - 0.4) * 2.5, 0, 1)
        col = hexc("7fd4ff") * (1 - t[..., None]) + hexc("f2fbff") * t[..., None]
        cap = np.clip((np.abs(v - 0.5) - 0.36) * 12, 0, 1)
        col = col * (1 - cap[..., None]) + 255 * cap[..., None]
    elif kind == "lava":
        t = np.clip(1 - np.abs(n - 0.5) * 14, 0, 1) ** 0.6
        col = hexc("3a2440") * (1 - t[..., None]) + hexc("ffb03a") * t[..., None]
    else:  # candy: rosa com manchas menta
        t = (n > 0.55).astype(float)
        t = np.asarray(Image.fromarray((t * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2)), dtype=float)[..., None] / 255
        col = hexc("ff8fc8") * (1 - t) + hexc("8ff0d0") * t
    img = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8))
    save(img, f"planet_{kind}.png")


def ring_tex():
    W = 512
    u = np.linspace(0, 1, W)
    n = fbm(8, W, 1.4, 3)[0]
    a = (0.35 + 0.65 * n) * np.clip(np.sin(u * np.pi) * 1.6, 0, 1)
    a *= 0.6 + 0.4 * (np.sin(u * 60) > -0.3)
    a[(u > 0.55) & (u < 0.6)] *= 0.15
    col = np.stack([255 * np.ones(W), 230 - 40 * n, 200 - 60 * u, 255 * a], -1)
    img = Image.fromarray(np.clip(np.repeat(col[None], 8, 0), 0, 255).astype(np.uint8), "RGBA")
    save(img, "ring.png")


def holo_ads():
    brands = [
        ("NEBULITE", "COMBUSTÍVEL ESTELAR", (90, 230, 255)), ("ASTROPOP", "REFRI GALÁCTICO", (255, 120, 200)),
        ("ORBIVA", "TELECOM", (180, 140, 255)), ("ZIPZAP", "TELEPORTE", (255, 214, 58)),
        ("LUMIKA", "CRISTAIS", (120, 255, 200)), ("MOONMILK", "SORVETE LUNAR", (255, 250, 240)),
        ("KOMETA", "PEÇAS", (255, 150, 80)), ("VOIDEX", "ESCUDOS", (120, 200, 255)),
        ("STARBUN", "LANCHES", (255, 190, 90)), ("COSMO RACERS", "LIGA OFICIAL", (255, 214, 58)),
    ]
    sheet = Image.new("RGBA", (1024, 640), (0, 0, 0, 0))
    for i, (b, s, c) in enumerate(brands):
        im = Image.new("RGBA", (512, 128), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        d.rounded_rectangle([6, 6, 505, 121], 26, fill=(12, 16, 48, 200), outline=c + (255,), width=6)
        size = 70
        while True:
            fb = ImageFont.truetype(FONT_B, size)
            if d.textlength(b, font=fb) < 440 or size < 36:
                break
            size -= 4
        fs = ImageFont.truetype(FONT_S, 24)
        w = d.textlength(b, font=fb)
        d.text(((512 - w) / 2, 2), b, font=fb, fill=c + (255,))
        ws = d.textlength(s, font=fs)
        d.text(((512 - ws) / 2, 86), s, font=fs, fill=(235, 240, 255, 255))
        sheet.paste(im, ((i % 2) * 512, (i // 2) * 128))
    save(sheet, "holo_ads.png")


if __name__ == "__main__":
    for k in ("gas", "rock", "ice", "lava", "candy"):
        planet_tex(k)
    ring_tex()
    holo_ads()
