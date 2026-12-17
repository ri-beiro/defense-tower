"""Gera as texturas espaciais originais do COSMO RACERS.

Uso: python3 tools/textures/gen_space.py  → assets/textures/space/*
  sky_<estilo>.jpg   panoramas equirretangulares 2048x1024 (fecham na horizontal)
  planet_<tipo>.png  superfícies de planeta (gas, rock, ice, lava, candy)
  ring.png           faixas de anel planetário (RGBA)
  arrow.png          seta de curva (holograma)
  holo_ads.png       painéis holográficos com marcas fictícias
Tudo procedural (numpy + PIL); nenhuma imagem de terceiros.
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


# ───────────────────────── céus ─────────────────────────
SKIES = {
    # topo, horizonte, base, nebulosa A, nebulosa B, densidade de estrelas
    "urbano": ("0b1640", "2f58b8", "140b3a", "4fc3ff", "8a5cff", 1.0),
    "costeiro": ("062544", "1f9fc0", "05203a", "6ff2e0", "3b8bff", 0.9),
    "montanha": ("1a1030", "6a4290", "140a26", "c08bff", "ff9bd0", 1.0),
    "deserto": ("2a0b30", "ff7a4a", "3a0d2a", "ffb347", "ff4f7a", 0.7),
    "moderno": ("1a0a40", "c84dc8", "0e0830", "ff6ad5", "43e8ff", 0.9),
    "noturno": ("03020a", "22144a", "05030f", "7b3cff", "ff8a3c", 1.6),
    "tecnico": ("06202a", "2bc3a0", "071a24", "7dffcf", "5ab0ff", 1.0),
    "velocidade": ("0a1a50", "4a8cff", "0b1036", "9ad0ff", "ffd0f5", 1.2),
}


def sky(style, W=2048, H=1024):
    top, hor, bot, na, nb, dens = SKIES[style]
    v = np.linspace(0, 1, H)[:, None]
    # gradiente vertical (horizonte em v=0.5)
    up = np.clip((0.5 - v) / 0.5, 0, 1) ** 0.7
    dn = np.clip((v - 0.5) / 0.5, 0, 1) ** 0.6
    col = hexc(hor)[None, None, :] * (1 - up - dn)[..., None] + hexc(top) * up[..., None] + hexc(bot) * dn[..., None]
    col = np.broadcast_to(col, (H, W, 3)).copy()
    # nebulosas: duas camadas de ruído coloridas, mais fortes perto do horizonte
    seed = abs(hash(style)) % 1000
    n1 = fbm(H, W, 3.6, seed)
    n2 = fbm(H, W, 3.2, seed + 1)
    band = np.exp(-((v - 0.48) / 0.28) ** 2)
    a1 = np.clip((n1 - 0.45) * 2.4, 0, 1) ** 1.6 * band * 0.75
    a2 = np.clip((n2 - 0.5) * 2.6, 0, 1) ** 1.8 * (0.35 + 0.65 * band) * 0.6
    col = col * (1 - a1[..., None]) + hexc(na) * a1[..., None]
    col = col + hexc(nb) * a2[..., None] * 0.7
    # brilho suave das nuvens (cartoon): realce nas bordas da nebulosa
    rim = np.clip(1 - np.abs(n1 - 0.55) * 14, 0, 1) * band * 0.25
    col += 255 * rim[..., None] * 0.35
    img = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.5))
    # estrelas
    d = ImageDraw.Draw(img)
    count = int(2600 * dens)
    for _ in range(count):
        x = rng.integers(0, W)
        y = int(rng.beta(1.2, 1.2) * H)
        b = rng.random()
        c = tuple(int(255 - rng.random() * 60 * k) for k in (0.3, 0.6, 0.1)) if rng.random() < 0.7 else (255, 240, 200)
        if b > 0.985:
            r = 2.5
            d.ellipse([x - r, y - r, x + r, y + r], fill=c)
            d.line([x - 8, y, x + 8, y], fill=c, width=1)
            d.line([x, y - 8, x, y + 8], fill=c, width=1)
        elif b > 0.9:
            d.ellipse([x - 1.2, y - 1.2, x + 1.2, y + 1.2], fill=c)
        else:
            a = 0.35 + b * 0.6
            p = img.getpixel((int(x), int(min(H - 1, y))))
            d.point((x, y), fill=tuple(int(p[i] * (1 - a) + c[i] * a) for i in range(3)))
    glow = img.filter(ImageFilter.GaussianBlur(3))
    img = Image.blend(img, Image.fromarray(np.maximum(np.asarray(img), np.asarray(glow))), 0.5)
    save(img, f"sky_{style}.jpg")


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


def arrow_tex():
    S = 128
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([4, 4, S - 4, S - 4], 22, fill=(20, 24, 60, 210), outline=(255, 255, 255, 255), width=6)
    pts = [(40, 26), (86, 64), (40, 102), (40, 82), (62, 64), (40, 46)]
    d.polygon(pts, fill=(255, 214, 58, 255))
    save(img, "arrow.png")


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
    for st in SKIES:
        sky(st)
    for k in ("gas", "rock", "ice", "lava", "candy"):
        planet_tex(k)
    ring_tex()
    arrow_tex()
    holo_ads()
