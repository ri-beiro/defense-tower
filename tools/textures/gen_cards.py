"""Ilustrações originais dos cartões de circuito (uma por estilo), geradas proceduralmente.
Saída: assets/ui/cards/<estilo>.png (300x400). Uso: python3 tools/textures/gen_cards.py"""
import math, random
from PIL import Image, ImageDraw, ImageFilter

W, H = 300, 400
OUT = "assets/ui/cards/"

STYLES = {
    # céu topo, céu horizonte, chão
    "urbano":          ((70, 130, 210), (190, 220, 245), (90, 120, 80)),
    "costeiro":        ((40, 140, 230), (180, 225, 250), (120, 170, 90)),
    "montanha":        ((50, 120, 210), (200, 225, 245), (80, 140, 80)),
    "deserto":         ((90, 60, 150), (250, 150, 90), (200, 160, 100)),
    "moderno":         ((60, 110, 200), (210, 225, 250), (110, 150, 100)),
    "noturno":         ((10, 15, 45), (50, 50, 110), (30, 40, 50)),
    "tecnico":         ((90, 150, 220), (230, 235, 245), (95, 150, 85)),
    "alta_velocidade": ((240, 140, 70), (255, 210, 140), (150, 150, 90)),
}


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def sky(d, top, hor, hy):
    for y in range(hy):
        d.line([(0, y), (W, y)], fill=lerp(top, hor, y / hy))


def clouds(d, rnd, col=(255, 255, 255)):
    for _ in range(4):
        x, y = rnd.randint(-20, W), rnd.randint(20, 120)
        for k in range(5):
            r = rnd.randint(14, 26)
            d.ellipse([x + k * 18 - r, y - r * 0.6, x + k * 18 + r, y + r * 0.6], fill=col)


def mountains(d, rnd, hy, col, snow=False, h=150, n=4):
    for i in range(n):
        cx = rnd.randint(-40, W + 40)
        mh = rnd.randint(int(h * 0.5), h)
        mw = rnd.randint(110, 190)
        pts = [(cx - mw, hy), (cx, hy - mh), (cx + mw, hy)]
        d.polygon(pts, fill=col)
        d.polygon([(cx, hy - mh), (cx + mw, hy), (cx + mw * 0.2, hy)], fill=tuple(max(0, c - 25) for c in col))
        if snow:
            s = mh * 0.25
            d.polygon([(cx, hy - mh), (cx - mw * s / mh, hy - mh + s), (cx + mw * s / mh, hy - mh + s)], fill=(245, 248, 255))


def buildings(d, rnd, hy, night=False):
    x = -10
    while x < W:
        bw = rnd.randint(22, 48)
        bh = rnd.randint(50, 170)
        col = (40, 45, 75) if night else rnd.choice([(150, 165, 190), (120, 135, 165), (175, 185, 205)])
        d.rectangle([x, hy - bh, x + bw, hy], fill=col)
        for wy in range(hy - bh + 8, hy - 6, 12):
            for wx in range(x + 5, x + bw - 5, 9):
                if rnd.random() < (0.55 if night else 0.8):
                    wc = (255, 220, 120) if night else (200, 225, 250)
                    d.rectangle([wx, wy, wx + 4, wy + 6], fill=wc)
        x += bw + rnd.randint(2, 8)


def trees(d, rnd, hy, kind="round", n=10):
    for _ in range(n):
        x = rnd.randint(0, W)
        s = rnd.uniform(0.6, 1.2)
        base = hy + rnd.randint(2, 30)
        if kind == "pine":
            d.rectangle([x - 2, base - 8 * s, x + 2, base], fill=(90, 60, 40))
            d.polygon([(x, base - 46 * s), (x - 14 * s, base - 6 * s), (x + 14 * s, base - 6 * s)], fill=(40, 100, 60))
        elif kind == "palm":
            d.line([(x, base), (x + 6 * s, base - 50 * s)], fill=(120, 90, 60), width=4)
            for a in range(0, 360, 60):
                ex = x + 6 * s + math.cos(math.radians(a)) * 22 * s
                ey = base - 50 * s + math.sin(math.radians(a)) * 8 * s + 6
                d.line([(x + 6 * s, base - 50 * s), (ex, ey)], fill=(50, 140, 70), width=4)
        else:
            d.rectangle([x - 2, base - 12 * s, x + 2, base], fill=(100, 70, 45))
            d.ellipse([x - 13 * s, base - 40 * s, x + 13 * s, base - 10 * s], fill=(60, 130, 70))


def road(d, hy, night=False):
    # pista em perspectiva com zebras vermelho/branco
    asphalt = (55, 58, 66) if not night else (35, 38, 48)
    vx = W * 0.5
    d.polygon([(vx - 8, hy), (vx + 8, hy), (W * 0.98, H), (W * 0.02, H)], fill=asphalt)
    n = 14
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        y0 = hy + (H - hy) * t0 ** 1.6
        y1 = hy + (H - hy) * t1 ** 1.6
        for side in (-1, 1):
            xa0 = vx + side * (8 + (W * 0.48 - 8) * t0 ** 1.6)
            xa1 = vx + side * (8 + (W * 0.48 - 8) * t1 ** 1.6)
            w0, w1 = 4 + 18 * t0 ** 1.6, 4 + 18 * t1 ** 1.6
            col = (220, 40, 40) if i % 2 == 0 else (245, 245, 245)
            d.polygon([(xa0, y0), (xa1, y1), (xa1 + side * w1, y1), (xa0 + side * w0, y0)], fill=col)
        if i % 2 == 0:
            d.polygon([(vx - 1 - 3 * t0, y0), (vx + 1 + 3 * t0, y0), (vx + 1 + 3 * t1, y1), (vx - 1 - 3 * t1, y1)], fill=(235, 235, 235))


def make(style, seed):
    rnd = random.Random(seed)
    top, hor, ground = STYLES[style]
    night = style == "noturno"
    im = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im)
    hy = 230
    sky(d, top, hor, hy)
    if night:
        for _ in range(60):
            x, y = rnd.randint(0, W), rnd.randint(0, 170)
            d.point((x, y), fill=(255, 255, 255))
        d.ellipse([220, 40, 250, 70], fill=(245, 240, 220))
    elif style in ("deserto", "alta_velocidade"):
        d.ellipse([W * 0.5 - 40, hy - 70, W * 0.5 + 40, hy + 10], fill=(255, 230, 160))
    else:
        clouds(d, rnd)
    d.rectangle([0, hy, W, H], fill=ground)
    if style == "montanha":
        mountains(d, rnd, hy, (110, 125, 150), snow=True, h=170, n=3)
        d.rectangle([0, hy, W, H], fill=ground)
        trees(d, rnd, hy, "pine", 16)
    elif style == "costeiro":
        d.rectangle([0, hy - 30, W, hy], fill=(40, 120, 190))
        for i in range(8):
            y = hy - 28 + i * 4
            d.line([(rnd.randint(0, W), y), (rnd.randint(0, W), y)], fill=(150, 210, 240))
        mountains(d, rnd, hy - 30, (120, 150, 120), h=50, n=2)
        trees(d, rnd, hy, "palm", 8)
    elif style == "deserto":
        for i in range(3):
            cx = rnd.randint(0, W)
            d.ellipse([cx - 160, hy - 40 + i * 6, cx + 160, hy + 40], fill=(215, 160, 95))
        d.rectangle([0, hy, W, H], fill=ground)
        trees(d, rnd, hy, "palm", 4)
    elif style in ("urbano", "noturno"):
        buildings(d, rnd, hy, night)
    elif style == "moderno":
        buildings(d, rnd, hy - 10, False)
        d.rectangle([0, hy - 10, W, hy], fill=(180, 190, 205))
        trees(d, rnd, hy, "round", 8)
    elif style == "tecnico":
        mountains(d, rnd, hy, (120, 160, 120), h=80, n=4)
        d.rectangle([0, hy, W, H], fill=ground)
        trees(d, rnd, hy, "round", 14)
    else:  # alta velocidade
        mountains(d, rnd, hy, (180, 120, 100), h=60, n=3)
        d.rectangle([0, hy, W, H], fill=ground)
    road(d, hy, night)
    # vinheta suave inferior para o texto
    grad = Image.new("L", (1, H))
    for y in range(H):
        grad.putpixel((0, y), int(max(0, (y - 250) / 150) * 170))
    shade = Image.new("RGB", (W, H), (10, 14, 28))
    im = Image.composite(shade, im, grad.resize((W, H)))
    im = im.filter(ImageFilter.SMOOTH)
    im.save(OUT + style + ".png")


for i, s in enumerate(STYLES):
    make(s, 100 + i)
print("ok", len(STYLES))
