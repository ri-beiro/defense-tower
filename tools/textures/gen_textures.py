"""Gera as texturas originais do jogo (asfalto, solos, publicidade fictícia, arquibancada, prédios).

Uso: python3 tools/textures/gen_textures.py  → assets/textures/*.png
Todas as marcas são fictícias, criadas para o COSMO RACERS.
"""
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
OUT = os.path.join(ROOT, "assets", "textures")
FONT_B = os.path.join(ROOT, "assets", "fonts", "TitilliumWeb-Black.ttf")
FONT_S = os.path.join(ROOT, "assets", "fonts", "TitilliumWeb-SemiBold.ttf")
rnd = np.random.default_rng(3)


KEEP = {"checker", "glow"}  # demais texturas eram da versão com carros (não usadas)


def save(img, name):
    if name not in KEEP:
        return
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name + ".png"), optimize=True)
    print(name, img.size)


def tile_noise(size, scales=((4, 0.5), (16, 0.3), (64, 0.2))):
    """Ruído fractal que fecha nas bordas (tileável)."""
    acc = np.zeros((size, size))
    for cells, amp in scales:
        g = rnd.random((cells, cells))
        g = np.tile(g, (2, 2))
        im = Image.fromarray((g * 255).astype(np.uint8)).resize((size * 2, size * 2), Image.BICUBIC)
        a = np.asarray(im, dtype=float)[size // 2: size // 2 + size, size // 2: size // 2 + size] / 255.0
        acc += a * amp
    return acc / sum(a for _, a in scales)


def colorize(n, c0, c1, speck=0.0, speck_col=(255, 255, 255)):
    c0 = np.array(c0, dtype=float)
    c1 = np.array(c1, dtype=float)
    img = c0[None, None, :] * (1 - n[..., None]) + c1[None, None, :] * n[..., None]
    if speck > 0:
        m = rnd.random(n.shape) < speck
        img[m] = img[m] * 0.4 + np.array(speck_col) * 0.6
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


def main():
    S = 256
    # asfalto (agregado fino + manchas)
    n = tile_noise(S, ((4, 0.35), (32, 0.25), (128, 0.4)))
    save(colorize(n, (40, 41, 45), (66, 67, 72), 0.012, (92, 92, 96)), "asphalt")
    save(colorize(tile_noise(S), (52, 92, 38), (96, 140, 58), 0.01, (140, 170, 80)), "grass")
    save(colorize(tile_noise(S, ((3, 0.5), (24, 0.3), (96, 0.2))), (188, 150, 98), (226, 196, 140), 0.01, (160, 120, 80)), "sand")
    save(colorize(tile_noise(S), (205, 214, 226), (246, 249, 255), 0.0), "snow")
    save(colorize(tile_noise(S, ((2, 0.4), (16, 0.3), (64, 0.3))), (110, 112, 116), (150, 152, 156), 0.015, (90, 90, 90)), "concrete")
    save(colorize(tile_noise(S, ((8, 0.3), (64, 0.7))), (120, 110, 98), (170, 160, 146), 0.05, (90, 80, 70)), "gravel")
    save(colorize(tile_noise(S), (150, 82, 52), (196, 120, 76), 0.01, (120, 60, 40)), "redrock")

    # zebra (kerb) vermelho/branco — 2 blocos por textura
    k = Image.new("RGB", (64, 128), (230, 230, 230))
    d = ImageDraw.Draw(k)
    d.rectangle([0, 0, 63, 63], fill=(210, 30, 30))
    save(k, "kerb")
    # xadrez da linha de chegada
    c = Image.new("RGB", (128, 128), (245, 245, 245))
    d = ImageDraw.Draw(c)
    for y in range(8):
        for x in range(8):
            if (x + y) % 2 == 0:
                d.rectangle([x * 16, y * 16, x * 16 + 15, y * 16 + 15], fill=(18, 18, 20))
    save(c, "checker")

    # placas de publicidade (marcas fictícias)
    ads = [
        ("VOLTARA", "ENERGIA", (255, 90, 20), (20, 20, 24)),
        ("NORDIX", "ÓLEOS DE PISTA", (240, 240, 240), (16, 60, 160)),
        ("KAYRO", "PNEUS", (255, 210, 0), (12, 12, 14)),
        ("SOLMAR", "BANCO", (255, 255, 255), (0, 140, 120)),
        ("ZENTRA", "SEGUROS", (20, 20, 24), (240, 200, 40)),
        ("ORBIVA", "TELECOM", (255, 255, 255), (120, 40, 200)),
        ("MAREVA", "ÁGUA MINERAL", (255, 255, 255), (0, 150, 220)),
        ("FERRAZUL", "AÇO", (230, 235, 240), (40, 60, 90)),
        ("TRIVOLT", "BATERIAS", (0, 230, 120), (18, 20, 22)),
        ("COSMO RACERS", "3D", (255, 255, 255), (200, 20, 30)),
    ]
    sheet = Image.new("RGB", (1024, 1280))
    for i, (brand, sub, fg, bg) in enumerate(ads):
        im = Image.new("RGB", (512, 128), bg)
        dd = ImageDraw.Draw(im)
        size = 78
        while True:
            fb = ImageFont.truetype(FONT_B, size)
            fs = ImageFont.truetype(FONT_S, 30)
            w = dd.textlength(brand, font=fb)
            ws = dd.textlength(sub, font=fs)
            if w + ws + 18 <= 476 or size <= 40:
                break
            size -= 4
        x0 = (512 - w - ws - 18) / 2
        dd.text((x0, 6), brand, font=fb, fill=fg)
        dd.text((x0 + w + 18, 52), sub, font=fs, fill=fg)
        dd.rectangle([0, 118, 511, 127], fill=fg)
        sheet.paste(im, ((i % 2) * 512, (i // 2) * 128))
    # linha extra: faixas de patrocinador da pista e "PORTÃO DE HABILIDADE"
    save(sheet.crop((0, 0, 1024, 640)), "ads")

    # arquibancada: assentos coloridos + público (pontos) — 256x256 tileável
    st = Image.new("RGB", (256, 256), (60, 62, 70))
    dd = ImageDraw.Draw(st)
    cols = [(220, 40, 40), (240, 240, 240), (30, 110, 220), (250, 200, 30), (40, 170, 90), (30, 30, 34), (255, 130, 40)]
    for row in range(16):
        y = row * 16
        dd.rectangle([0, y + 12, 255, y + 15], fill=(40, 42, 48))
        for xx in range(0, 256, 8):
            if random.random() < 0.82:
                col = random.choice(cols)
                dd.ellipse([xx + 1, y + 2, xx + 6, y + 7], fill=(int(col[0] * .9), int(col[1] * .9), int(col[2] * .9)))
                dd.rectangle([xx + 1, y + 7, xx + 6, y + 12], fill=col)
    save(st, "crowd")

    # fachada de prédio (janelas) + máscara de emissão para a noite
    for name, base, glass in (("facade", (120, 126, 138), (40, 56, 76)), ("facade2", (182, 172, 158), (52, 66, 80))):
        f = Image.new("RGB", (256, 256), base)
        e = Image.new("RGB", (256, 256), (0, 0, 0))
        dd = ImageDraw.Draw(f)
        de = ImageDraw.Draw(e)
        for yy in range(8):
            for xx in range(8):
                x0, y0 = xx * 32 + 5, yy * 32 + 6
                dd.rectangle([x0, y0, x0 + 21, y0 + 19], fill=glass)
                dd.line([x0, y0, x0 + 21, y0], fill=(150, 170, 190))
                if random.random() < 0.45:
                    warm = random.choice([(255, 214, 150), (255, 240, 200), (180, 220, 255)])
                    de.rectangle([x0 + 1, y0 + 1, x0 + 20, y0 + 18], fill=warm)
        save(f, name)
        save(e, name + "_emit")

    # gradiente do rastro de velocidade / brilho genérico
    g = Image.new("L", (64, 64))
    arr = np.zeros((64, 64))
    yy, xx = np.mgrid[0:64, 0:64]
    r = np.sqrt((xx - 31.5) ** 2 + (yy - 31.5) ** 2) / 32
    arr = np.clip(1 - r, 0, 1) ** 2
    a8 = Image.fromarray((arr * 255).astype(np.uint8))
    save(Image.merge("RGBA", (Image.new("L", (64, 64), 255),) * 3 + (a8,)), "glow")
    # fumaça/partícula macia
    sm = Image.fromarray((np.clip(1 - r, 0, 1) ** 1.2 * 255).astype(np.uint8))
    rgba = Image.merge("RGBA", (Image.new("L", (64, 64), 255),) * 3 + (sm.filter(ImageFilter.GaussianBlur(2)),))
    save(rgba, "smoke")


if __name__ == "__main__":
    random.seed(5)
    main()
