"""Artes da ficha da Google Play: ícone 512x512 e imagem de destaque 1024x500 (sem transparência).
Uso: python3 tools/store/gen_store_art.py [prints_dir]
  → docs/play-store/graficos/icone_512.png, destaque_1024x500.png
  → com prints_dir (capturas 1080x1920 do jogo): prints/NN_nome.png com faixa de legenda.
"""
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, os.path.join(ROOT, "tools", "textures"))
import gen_icon  # noqa: E402

OUT = os.path.join(ROOT, "docs", "play-store", "graficos")
FONT = os.path.join(ROOT, "assets", "fonts", "LilitaOne-Regular.ttf")
FONT_B = os.path.join(ROOT, "assets", "fonts", "Nunito-ExtraBold.ttf")

CAPTIONS = {
    "home": "Monte sua nave e dispute o Cosmos Prix",
    "race": "Corridas 3D em pistas flutuantes no espaço",
    "race2": "24 circuitos, cada um com seu cenário vivo",
    "race3": "Cartas de poder: míssil, escudo, impulso",
    "garage": "Sorteie e evolua 5 peças da nave",
    "drivers": "Recrute pilotos com habilidades únicas",
    "leagues": "Suba de liga e ganhe prêmios",
    "shop": "Ofertas do dia e presente grátis",
}


def text_center(d, cx, y, txt, font, fill, stroke=0, stroke_fill=(0, 0, 0)):
    w = d.textlength(txt, font=font)
    d.text((cx - w / 2, y), txt, font=font, fill=fill, stroke_width=stroke, stroke_fill=stroke_fill)


def wide_background(W, H, planet=True):
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=(int(30 + 70 * t), int(16 + 14 * t), int(100 - 10 * t)))
    neb = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    nd = ImageDraw.Draw(neb)
    nd.ellipse([W * -0.1, H * 0.35, W * 0.55, H * 1.4], fill=(255, 80, 200, 130))
    nd.ellipse([W * 0.45, H * -0.4, W * 1.15, H * 0.7], fill=(60, 200, 255, 120))
    img = Image.alpha_composite(img.convert("RGBA"), neb.filter(ImageFilter.GaussianBlur(H * 0.18)))
    d = ImageDraw.Draw(img)
    rnd = random.Random(7)
    for _ in range(int(W * 0.18)):
        x, y, r = rnd.uniform(0, W), rnd.uniform(0, H), rnd.choice([0.7, 1.0, 1.4, 2.2])
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 240, 230))
    # planeta com anel
    if not planet:
        return img
    cx, cy, r = W * 0.9, H * 0.22, H * 0.14
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 205, 90))
    d.ellipse([cx - r * 1.9, cy - r * 0.42, cx + r * 1.9, cy + r * 0.42], outline=(255, 240, 200), width=4)
    return img


def feature_graphic():
    W, H = 1024, 500
    img = wide_background(W, H)
    ship = gen_icon.foreground(520, 0.82)
    img.alpha_composite(ship, (W - 560, H // 2 - 250))
    d = ImageDraw.Draw(img)
    f1 = ImageFont.truetype(FONT, 104)
    f2 = ImageFont.truetype(FONT_B, 34)
    d.text((54, 120), "COSMO", font=f1, fill=(255, 255, 255), stroke_width=8, stroke_fill=(20, 12, 60))
    d.text((54, 222), "RACERS", font=f1, fill=(255, 214, 58), stroke_width=8, stroke_fill=(20, 12, 60))
    d.text((60, 352), "Corrida espacial 3D", font=f2, fill=(220, 240, 255), stroke_width=3, stroke_fill=(20, 12, 60))
    return img.convert("RGB")


def framed_shot(path, caption):
    """Print 1080x1920 do jogo com faixa de legenda no topo (texto em pt-BR)."""
    W, H = 1080, 1920
    shot = Image.open(path).convert("RGB").resize((W, H), Image.LANCZOS)
    band_h = 210
    canvas = wide_background(W, H, False).convert("RGB")
    canvas.paste(shot.resize((int(W * (H - band_h) / H), H - band_h), Image.LANCZOS), (int((W - W * (H - band_h) / H) / 2), band_h))
    d = ImageDraw.Draw(canvas)
    f = ImageFont.truetype(FONT, 62)
    words = caption.split()
    lines, cur = [], ""
    for w in words:
        test = (cur + " " + w).strip()
        if d.textlength(test, font=f) > W - 90:
            lines.append(cur)
            cur = w
        else:
            cur = test
    lines.append(cur)
    y = band_h / 2 - len(lines) * 38
    for ln in lines:
        text_center(d, W / 2, y, ln, f, (255, 255, 255), 5, (20, 12, 60))
        y += 76
    return canvas


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    icon = gen_icon.background(512)
    icon.alpha_composite(gen_icon.foreground(512, 0.86))
    icon.convert("RGB").save(os.path.join(OUT, "icone_512.png"))
    feature_graphic().save(os.path.join(OUT, "destaque_1024x500.png"))
    if len(sys.argv) > 1:
        src = sys.argv[1]
        dst = os.path.join(OUT, "prints")
        os.makedirs(dst, exist_ok=True)
        order = ["race", "home", "race2", "garage", "race3", "drivers", "leagues", "shop"]
        n = 0
        for key in order:
            p = os.path.join(src, key + ".png")
            if os.path.exists(p):
                n += 1
                framed_shot(p, CAPTIONS[key]).save(os.path.join(dst, "%02d_%s.jpg" % (n, key)), quality=90)
        print("prints:", n)
    print("ok")
