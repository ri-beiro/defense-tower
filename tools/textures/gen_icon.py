"""Ícone do app COSMO RACERS: foguete do conjunto de ícones do jogo sobre explosão de luz espacial.
Uso: python tools/blender/render_game_icons.py -- <pasta> 1024 rocket  (copiar para icon_ship.png)
     python3 tools/textures/gen_icon.py  → assets/ui/icon_192.png, icon_fg_432.png, icon_bg_432.png, icon_mono_432.png"""
import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
UI = os.path.join(ROOT, "assets", "ui")
SHIP = os.path.join(os.path.dirname(__file__), "icon_ship.png")


def background(S):
    """Raios de luz azul → violeta saindo do centro, faixa quadriculada, planeta com anel e estrelas."""
    k = 2
    W = S * k
    img = Image.new("RGB", (W, W))
    d = ImageDraw.Draw(img)
    for y in range(W):
        t = y / W
        d.line([(0, y), (W, y)], fill=(int(30 + 92 * t), int(76 - 52 * t), int(226 - 34 * t)))
    img = img.convert("RGBA")
    rays = Image.new("L", (W, W), 0)
    rd = ImageDraw.Draw(rays)
    c = W / 2
    n = 14
    for i in range(n):
        a = 2 * math.pi * i / n + 0.12
        b = a + math.pi / n
        R = W * 1.2
        rd.polygon([(c, c), (c + R * math.cos(a), c + R * math.sin(a)), (c + R * math.cos(b), c + R * math.sin(b))], fill=64)
    img = Image.composite(Image.new("RGBA", (W, W), (150, 214, 255, 255)), img, rays)
    glow = Image.new("L", (W, W), 0)
    ImageDraw.Draw(glow).ellipse([W * 0.16, W * 0.16, W * 0.84, W * 0.84], fill=215)
    img = Image.composite(Image.new("RGBA", (W, W), (120, 236, 255, 255)), img, glow.filter(ImageFilter.GaussianBlur(W * 0.11)))
    # faixa quadriculada em arco no canto de baixo
    ch = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    cd = ImageDraw.Draw(ch)
    cx, cy = W * 1.06, W * 1.12
    for j in range(3):
        r0, r1 = W * (0.44 + 0.066 * j), W * (0.44 + 0.066 * (j + 1))
        for i in range(24):
            a0, a1 = math.pi + math.pi * 0.62 * i / 24, math.pi + math.pi * 0.62 * (i + 1) / 24
            p = [(cx + r * math.cos(a0 + (a1 - a0) * q / 6), cy + r * math.sin(a0 + (a1 - a0) * q / 6)) for r, rng in ((r0, range(7)), (r1, range(6, -1, -1))) for q in rng]
            cd.polygon(p, fill=(255, 255, 255, 255) if (i + j) % 2 == 0 else (28, 26, 78, 255))
    sh = ch.split()[3].filter(ImageFilter.GaussianBlur(W * 0.015)).point(lambda v: int(v * 0.45))
    img.paste(Image.new("RGBA", (W, W), (10, 8, 50, 255)), (0, int(W * 0.012)), sh)
    img.alpha_composite(ch)
    d = ImageDraw.Draw(img)
    # planeta com anel
    px, py, r = W * 0.17, W * 0.2, W * 0.105
    ring = [px - r * 1.85, py - r * 0.5, px + r * 1.85, py + r * 0.5]
    lw = int(W * 0.022)
    d.arc(ring, 180, 360, fill=(255, 214, 92, 255), width=lw)
    d.ellipse([px - r, py - r, px + r, py + r], fill=(255, 92, 170, 255))
    d.ellipse([px - r * 0.78, py - r * 0.86, px + r * 0.3, py + r * 0.1], fill=(255, 150, 205, 255))
    d.arc(ring, 0, 180, fill=(255, 214, 92, 255), width=lw)
    rnd = random.Random(7)
    for _ in range(26):
        x, y = rnd.uniform(0, W), rnd.uniform(0, W * 0.95)
        r = rnd.choice([0.004, 0.006, 0.009]) * W
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 255, 235))
    return img.resize((S, S), Image.LANCZOS)


def foreground(S, scale=0.78):
    """Foguete com contorno grosso e sombra (mesmo acabamento dos ícones do jogo)."""
    k = 2
    W = S * k
    ship = Image.open(SHIP).convert("RGBA")
    ship = ship.crop(ship.getbbox())
    q = W * scale / max(ship.size)
    ship = ship.resize((int(ship.width * q), int(ship.height * q)), Image.LANCZOS)
    a = ship.split()[3]
    rgb = ImageEnhance.Color(ship.convert("RGB")).enhance(1.18)
    ship = rgb.convert("RGBA")
    ship.putalpha(a)
    lay = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    lay.paste(ship, ((W - ship.width) // 2, (W - ship.height) // 2))
    m = lay.split()[3]
    line = m
    for _ in range(3):
        line = line.filter(ImageFilter.GaussianBlur(W * 0.0085)).point(lambda v: min(255, int(max(0, v - 20) * 5.2)))
    out = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    sh = ImageChops.offset(line, 0, int(W * 0.022)).filter(ImageFilter.GaussianBlur(W * 0.02)).point(lambda v: int(v * 0.5))
    out.paste(Image.new("RGBA", (W, W), (12, 8, 60, 255)), (0, 0), sh)
    o2 = Image.new("RGBA", (W, W), (24, 18, 70, 0))
    o2.putalpha(line)
    out = Image.alpha_composite(Image.alpha_composite(out, o2), lay)
    return out.resize((S, S), Image.LANCZOS)


def monochrome(S, scale=0.60):
    """Ícone temático do Android 13+: silhueta branca do foguete com os recortes internos (o sistema
    pinta com a cor do papel de parede)."""
    W = S * 2
    ship = Image.open(SHIP).convert("RGBA")
    ship = ship.crop(ship.getbbox())
    q = W * scale / max(ship.size)
    ship = ship.resize((int(ship.width * q), int(ship.height * q)), Image.LANCZOS)
    a = ship.split()[3].point(lambda v: 255 if v > 110 else 0)
    # recortes: os limites entre as cores do foguete viram traços vazados
    n = max(1, int(W * 0.005))
    edges = Image.new("L", ship.size, 0)
    for ch in ship.convert("RGB").filter(ImageFilter.GaussianBlur(W * 0.004)).split():
        g = ImageChops.difference(ImageChops.offset(ch, n, 0), ImageChops.offset(ch, -n, 0))
        h = ImageChops.difference(ImageChops.offset(ch, 0, n), ImageChops.offset(ch, 0, -n))
        edges = ImageChops.lighter(edges, ImageChops.lighter(g, h))
    inner = a.filter(ImageFilter.GaussianBlur(W * 0.008)).point(lambda v: 255 if v > 240 else 0)
    cut = ImageChops.multiply(edges.point(lambda v: 255 if v > 74 else 0), inner)
    cut = cut.filter(ImageFilter.GaussianBlur(W * 0.004)).point(lambda v: 255 if v > 110 else 0)
    m = ImageChops.subtract(a, cut)
    m = m.filter(ImageFilter.GaussianBlur(W * 0.003)).point(lambda v: max(0, min(255, int((v - 96) * 4))))
    lay = Image.new("L", (W, W), 0)
    lay.paste(m, ((W - m.width) // 2, (W - m.height) // 2))
    out = Image.new("RGBA", (W, W), (255, 255, 255, 0))
    out.putalpha(lay)
    return out.resize((S, S), Image.LANCZOS)


if __name__ == "__main__":
    monochrome(432).save(os.path.join(UI, "icon_mono_432.png"))
    bg = background(432)
    bg.convert("RGB").save(os.path.join(UI, "icon_bg_432.png"))
    fg = foreground(432, 0.62)   # zona segura do ícone adaptativo
    fg.save(os.path.join(UI, "icon_fg_432.png"))
    full = background(192)
    full.alpha_composite(foreground(192, 0.86))
    full.convert("RGB").save(os.path.join(UI, "icon_192.png"))
    # ícone de 512 px da loja: tools/store/gen_store_art.py
    print("icons ok")
