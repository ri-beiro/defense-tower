"""Arte da tela de carregamento: captura da corrida (câmera de pôster, modo QA --qa-hero)
+ logotipo COSMO RACERS desenhado com a fonte do jogo (Titillium Web, OFL).
Uso: python3 gen_splash.py <captura.png> <saida.png>"""
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

src, out = sys.argv[1], sys.argv[2]
W, H = 720, 1280
im = Image.open(src).convert("RGB").resize((W, H), Image.LANCZOS)
# escurece de leve o topo (logo) e a base (barra de carregamento)
grad = Image.new("L", (1, H))
for y in range(H):
    t = y / H
    a = 0
    if t < 0.32:
        a = int(110 * (1 - t / 0.32))
    elif t > 0.72:
        a = int(190 * ((t - 0.72) / 0.28))
    grad.putpixel((0, y), a)
shade = Image.new("RGB", (W, H), (6, 10, 30))
im = Image.composite(shade, im, grad.resize((W, H)))
font = ImageFont.truetype("assets/fonts/TitilliumWeb-Black.ttf", 92)


def word(text, fill):
    w = int(font.getlength(text)) + 40
    layer = Image.new("RGBA", (w, 140), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.text((14, 0), text, font=font, fill=fill)
    # itálico (cisalhamento)
    return layer.transform(layer.size, Image.AFFINE, (1, 0.22, -30, 0, 1, 0), Image.BICUBIC)


a = word("COSMO", (245, 247, 255, 255))
b = word("RACERS", (255, 210, 58, 255))
logo = Image.new("RGBA", (a.width + b.width - 30, 140), (0, 0, 0, 0))
logo.alpha_composite(a, (0, 0))
logo.alpha_composite(b, (a.width - 30, 0))
shadow = Image.new("RGBA", logo.size, (0, 0, 0, 0))
shadow.putalpha(logo.getchannel("A").point(lambda v: int(v * 0.75)))
shadow = shadow.filter(ImageFilter.GaussianBlur(7))
x = (W - logo.width) // 2
y = 170
base = im.convert("RGBA")
base.alpha_composite(shadow, (x + 4, y + 10))
base.alpha_composite(logo, (x, y))
small = ImageFont.truetype("assets/fonts/TitilliumWeb-Bold.ttf", 30)
d = ImageDraw.Draw(base)
t = "CORRIDA ESPACIAL"
d.text(((W - small.getlength(t)) / 2, y + 124), t, font=small, fill=(170, 220, 255, 235))
base.convert("RGB").save(out, optimize=True)
print("ok", out)
