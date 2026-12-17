"""Ícone do app COSMO RACERS: nave (render do tools/blender/build_ship.py --icon) sobre fundo espacial.
Uso: python3 tools/textures/gen_icon.py  → assets/ui/icon_192.png, icon_fg_432.png, icon_bg_432.png"""
import os
import random

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
UI = os.path.join(ROOT, "assets", "ui")
SHIP = os.path.join(os.path.dirname(__file__), "icon_ship.png")


def background(S):
    img = Image.new("RGB", (S, S))
    d = ImageDraw.Draw(img)
    for y in range(S):
        t = y / S
        d.line([(0, y), (S, y)], fill=(int(40 + 60 * t), int(20 + 10 * t), int(110 - 20 * t)))
    neb = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    nd = ImageDraw.Draw(neb)
    nd.ellipse([S * 0.05, S * 0.45, S * 0.85, S * 1.1], fill=(255, 90, 200, 120))
    nd.ellipse([S * 0.4, S * -0.1, S * 1.2, S * 0.5], fill=(70, 200, 255, 110))
    img = Image.alpha_composite(img.convert("RGBA"), neb.filter(ImageFilter.GaussianBlur(S * 0.12)))
    d = ImageDraw.Draw(img)
    rnd = random.Random(4)
    for _ in range(int(S * 0.25)):
        x, y, r = rnd.uniform(0, S), rnd.uniform(0, S), rnd.choice([0.6, 0.8, 1.2, 2.0]) * S / 432
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 240, 230))
    # planeta com anel no canto
    cx, cy, r = S * 0.82, S * 0.2, S * 0.13
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 205, 90))
    d.ellipse([cx - r * 1.9, cy - r * 0.42, cx + r * 1.9, cy + r * 0.42], outline=(255, 240, 200), width=max(2, int(S * 0.012)))
    return img


def foreground(S, scale=0.78):
    ship = Image.open(SHIP).convert("RGBA")
    bbox = ship.getbbox()
    ship = ship.crop(bbox)
    k = S * scale / max(ship.size)
    ship = ship.resize((int(ship.width * k), int(ship.height * k)), Image.LANCZOS)
    fg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    # contorno cartoon escuro + brilho do propulsor
    a = ship.split()[3]
    outline = Image.new("RGBA", ship.size, (14, 10, 40, 255))
    pad = int(S * 0.02)
    big = Image.new("RGBA", (ship.width + pad * 2, ship.height + pad * 2), (0, 0, 0, 0))
    am = Image.new("L", big.size, 0)
    am.paste(a, (pad, pad))
    am = am.filter(ImageFilter.MaxFilter(pad * 2 // 2 * 2 + 1))
    big.paste(outline.resize(big.size), (0, 0), am)
    big.alpha_composite(ship, (pad, pad))
    x = (S - big.width) // 2
    y = (S - big.height) // 2
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([S * 0.18, S * 0.18, S * 0.55, S * 0.5], fill=(120, 230, 255, 150))
    fg.alpha_composite(glow.filter(ImageFilter.GaussianBlur(S * 0.08)))
    fg.alpha_composite(big, (x, y))
    return fg


if __name__ == "__main__":
    bg = background(432)
    bg.convert("RGB").save(os.path.join(UI, "icon_bg_432.png"))
    fg = foreground(432, 0.62)   # zona segura do ícone adaptativo
    fg.save(os.path.join(UI, "icon_fg_432.png"))
    full = background(192)
    full.alpha_composite(foreground(192, 0.86))
    full.convert("RGB").save(os.path.join(UI, "icon_192.png"))
    big = background(512)
    big.alpha_composite(foreground(512, 0.86))
    big.convert("RGB").save(os.path.join(UI, "icon_512.png"))
    print("icons ok")
