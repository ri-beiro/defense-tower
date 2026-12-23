"""Acabamento dos ícones: cor mais viva, contorno escuro arredondado, filete de luz e sombra.

Uso: python3 finish_game_icons.py <pasta_renders> <pasta_saida> [tamanho=256] [contorno=0.026]
"""
import os
import sys

from PIL import Image, ImageChops, ImageEnhance, ImageFilter

src, dst = sys.argv[1], sys.argv[2]
size = int(sys.argv[3]) if len(sys.argv) > 3 else 256
rel = float(sys.argv[4]) if len(sys.argv) > 4 else 0.026
os.makedirs(dst, exist_ok=True)


def grow(a, r):
    """Dilata a máscara em r px com borda redonda e lisa."""
    b = a
    n = max(1, round(r / 3))
    for _ in range(n):
        b = b.filter(ImageFilter.GaussianBlur(r / n)).point(lambda v: min(255, int(max(0, v - 20) * 5.2)))
    return b.filter(ImageFilter.GaussianBlur(0.9))


for f in sorted(os.listdir(src)):
    if not f.endswith(".png"):
        continue
    im = Image.open(os.path.join(src, f)).convert("RGBA")
    w, h = im.size
    pad = int(w * 0.05)
    big = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
    big.paste(im, (pad, pad))
    im = big
    w, h = im.size
    a = im.split()[3]
    rgb = im.convert("RGB")
    rgb = ImageEnhance.Color(rgb).enhance(1.16)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.06)
    line = grow(a, w * rel)
    # contorno: azul-noite com um pouco da cor do próprio ícone
    tint = im.resize((1, 1), Image.BOX).getpixel((0, 0))
    k = max(1, tint[3]) / 255
    base = tuple(int(8 + min(255, c / k if k else 0) * 0.1) for c in tint[:3])
    base = (base[0], base[1], min(60, base[2] + 18))
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sh = ImageChops.offset(line, 0, int(h * 0.022)).filter(ImageFilter.GaussianBlur(w * 0.014)).point(lambda v: int(v * 0.55))
    out.paste(Image.new("RGBA", (w, h), (2, 4, 18, 255)), (0, 0), sh)
    o2 = Image.new("RGBA", (w, h), (*base, 0))
    o2.putalpha(line)
    out = Image.alpha_composite(out, o2)
    # filete de luz no alto da forma
    top = ImageChops.subtract(a, ImageChops.offset(a, 0, int(h * 0.012)))
    lit = Image.composite(Image.new("RGB", (w, h), (255, 255, 255)), rgb, top.filter(ImageFilter.GaussianBlur(1.2)).point(lambda v: int(v * 0.38)))
    body = lit.convert("RGBA")
    body.putalpha(a)
    out = Image.alpha_composite(out, body)
    out.resize((size, size), Image.LANCZOS).save(os.path.join(dst, f), optimize=True)
print("ok", len(os.listdir(dst)))
