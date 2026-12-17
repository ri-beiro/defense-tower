"""Ilustrações originais dos cartões de setor espacial (uma por tema), geradas proceduralmente.
Requer os céus de tools/textures/gen_space.py. Saída: assets/ui/cards/<estilo>.png (300x400).
Uso: python3 tools/textures/gen_cards.py"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

W, H = 300, 400
ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
SPACE = os.path.join(ROOT, "assets", "textures", "space")
OUT = os.path.join(ROOT, "assets", "ui", "cards")

# planeta (textura, raio, x, y, tinta), cor do deque, cor da borda luminosa, extras
STYLES = {
    "urbano": ("ice", 120, 230, 90, (170, 200, 255), (59, 76, 147), (79, 227, 255), "station"),
    "costeiro": ("ice", 110, 70, 110, (150, 240, 255), (47, 111, 143), (111, 242, 224), "ring"),
    "montanha": ("rock", 95, 220, 80, (255, 255, 255), (90, 74, 134), (255, 155, 208), "rocks"),
    "deserto": ("gas", 130, 210, 120, (255, 255, 255), (122, 63, 90), (255, 179, 71), "sun"),
    "moderno": ("candy", 100, 80, 90, (255, 255, 255), (74, 47, 128), (255, 106, 213), "ring"),
    "noturno": ("lava", 60, 230, 70, (255, 255, 255), (42, 35, 80), (162, 123, 255), "hole"),
    "tecnico": ("rock", 105, 220, 100, (143, 255, 224), (47, 106, 106), (125, 255, 207), "crystals"),
    "velocidade": ("gas", 115, 70, 100, (160, 192, 255), (53, 80, 160), (255, 210, 58), "hoops"),
}


def planet(img, tex, r, cx, cy, tint):
    t = Image.open(os.path.join(SPACE, f"planet_{tex}.png")).convert("RGB").resize((r * 2, r * 2))
    t = Image.blend(t, Image.new("RGB", t.size, tint), 0.25)
    m = Image.new("L", (r * 2, r * 2), 0)
    ImageDraw.Draw(m).ellipse([0, 0, r * 2 - 1, r * 2 - 1], fill=255)
    # sombreamento cartoon: lado da sombra mais escuro em duas faixas
    sh = Image.new("L", (r * 2, r * 2), 0)
    ImageDraw.Draw(sh).ellipse([int(r * 0.55), int(r * 0.35), int(r * 2.6), int(r * 2.4)], fill=95)
    sh = sh.filter(ImageFilter.GaussianBlur(r * 0.06))
    t = Image.composite(Image.new("RGB", t.size, (20, 10, 50)), t, sh)
    glow = Image.new("RGBA", (r * 3, r * 3), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([r * 0.4, r * 0.4, r * 2.6, r * 2.6], fill=tint + (110,))
    glow = glow.filter(ImageFilter.GaussianBlur(r * 0.18))
    img.alpha_composite(glow, (int(cx - r * 1.5), int(cy - r * 1.5)))
    img.paste(t, (cx - r, cy - r), m)


def ring(d, cx, cy, r, col):
    for k in range(6):
        rr = r * (1.25 + k * 0.08)
        d.ellipse([cx - rr * 1.6, cy - rr * 0.35, cx + rr * 1.6, cy + rr * 0.35], outline=col + (170 - k * 20,), width=3)


def track(img, deck, edge):
    """Pista flutuante em perspectiva, curvando para o horizonte."""
    d = ImageDraw.Draw(img)
    pts_l, pts_r = [], []
    for i in range(40):
        t = i / 39
        y = H - t * 170
        cx = W * 0.5 + math.sin(t * 2.2) * 70 * t
        half = 150 * (1 - t) ** 1.4 + 6
        pts_l.append((cx - half, y))
        pts_r.append((cx + half, y))
    # casco por baixo
    under = [(x, y + 18 * (1 - i / 39) + 3) for i, (x, y) in enumerate(pts_l)]
    under_r = [(x, y + 18 * (1 - i / 39) + 3) for i, (x, y) in enumerate(pts_r)]
    d.polygon(under + under_r[::-1], fill=(235, 240, 255, 255))
    d.polygon(pts_l + pts_r[::-1], fill=deck + (255,))
    # bordas e linhas de faixa
    for side in (pts_l, pts_r):
        d.line(side, fill=edge + (255,), width=6)
    for lane in (1 / 3, 2 / 3):
        for i in range(0, 38, 3):
            a = [pts_l[i][k] + (pts_r[i][k] - pts_l[i][k]) * lane for k in (0, 1)]
            b = [pts_l[i + 1][k] + (pts_r[i + 1][k] - pts_l[i + 1][k]) * lane for k in (0, 1)]
            d.line([tuple(a), tuple(b)], fill=(240, 248, 255, 255), width=max(1, int(4 * (1 - i / 39)) + 1))


def ship(d, x, y, s, col):
    d.ellipse([x - 22 * s, y - 12 * s, x + 22 * s, y + 12 * s], fill=col, outline=(20, 16, 50), width=3)
    d.polygon([(x - 18 * s, y + 2 * s), (x - 40 * s, y + 10 * s), (x - 16 * s, y + 10 * s)], fill=(250, 250, 255), outline=(20, 16, 50))
    d.polygon([(x + 18 * s, y + 2 * s), (x + 40 * s, y + 10 * s), (x + 16 * s, y + 10 * s)], fill=(250, 250, 255), outline=(20, 16, 50))
    d.ellipse([x - 10 * s, y - 20 * s, x + 10 * s, y - 2 * s], fill=(150, 230, 255), outline=(20, 16, 50), width=2)
    d.ellipse([x - 8 * s, y + 4 * s, x + 8 * s, y + 14 * s], fill=(255, 220, 120))


def card(style):
    tex, r, px, py, tint, deck, edge, extra = STYLES[style]
    sky = Image.open(os.path.join(SPACE, f"sky_{style}.jpg")).convert("RGBA")
    sky = sky.crop((700, 180, 1100, 713)).resize((W, H))
    img = sky.copy()
    rnd = random.Random(style)
    d = ImageDraw.Draw(img)
    if extra == "sun":
        g = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(g).ellipse([20, 20, 150, 150], fill=(255, 200, 110, 230))
        img.alpha_composite(g.filter(ImageFilter.GaussianBlur(14)))
        d.ellipse([45, 45, 125, 125], fill=(255, 236, 170))
    if extra == "hole":
        g = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        gd = ImageDraw.Draw(g)
        gd.ellipse([30, 60, 200, 230], fill=(140, 80, 255, 180))
        img.alpha_composite(g.filter(ImageFilter.GaussianBlur(20)))
        for k in range(8):
            d.ellipse([20 + k * 2, 125 - k, 210 - k * 2, 165 + k], outline=(255, 170, 90, 200 - k * 20), width=3)
        d.ellipse([85, 115, 145, 175], fill=(6, 2, 14))
    planet(img, tex, r if extra != "hole" else 40, px, py, tint)
    d = ImageDraw.Draw(img)
    if extra == "ring":
        ring(d, px, py, r * 0.9, (255, 240, 220))
    if extra in ("rocks", "crystals", "station", "hoops"):
        for _ in range(9):
            x, y, s = rnd.randint(0, W), rnd.randint(150, 250), rnd.randint(6, 18)
            if extra == "rocks":
                d.polygon([(x + math.cos(a) * s * rnd.uniform(0.7, 1.2), y + math.sin(a) * s * rnd.uniform(0.7, 1.2)) for a in [k * 1.05 for k in range(6)]],
                          fill=(150, 130, 200), outline=(60, 40, 100))
            elif extra == "crystals":
                d.polygon([(x, y - s * 2), (x + s * 0.5, y), (x - s * 0.5, y)], fill=(140, 255, 225), outline=(30, 90, 100))
            elif extra == "hoops":
                d.ellipse([x - s, y - s * 1.3, x + s, y + s * 1.3], outline=edge + (255,), width=3)
        if extra == "station":
            d.ellipse([30, 150, 110, 180], outline=(255, 120, 110), width=7)
            d.ellipse([60, 152, 80, 178], fill=(230, 235, 250))
    track(img, deck, edge)
    d = ImageDraw.Draw(img)
    ship(d, W * 0.5, H - 70, 1.4, (232, 52, 63))
    # vinheta suave
    v = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(v).rectangle([0, 0, W - 1, H - 1], outline=(10, 14, 40, 160), width=14)
    img.alpha_composite(v.filter(ImageFilter.GaussianBlur(10)))
    img.convert("RGB").save(os.path.join(OUT, f"{style}.png"), optimize=True)
    print("card", style)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for st in STYLES:
        card(st)
