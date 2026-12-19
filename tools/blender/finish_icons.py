# Pós-processo dos ícones renderizados: sombra suave de contato embaixo e redução para 256 px.
# Uso: python3 finish_icons.py <pasta_renders> <pasta_saida>
import sys, os
from PIL import Image, ImageFilter, ImageChops

src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst, exist_ok=True)
for f in sorted(os.listdir(src)):
    if not f.endswith(".png"):
        continue
    im = Image.open(os.path.join(src, f)).convert("RGBA")
    w, h = im.size
    a = im.split()[3]
    sh = ImageChops.offset(a, 0, int(h * 0.025)).filter(ImageFilter.GaussianBlur(w * 0.018))
    sh = sh.point(lambda v: int(v * 0.5))
    base = Image.new("RGBA", im.size, (0, 0, 0, 0))
    base.paste(Image.new("RGBA", im.size, (2, 4, 16, 255)), (0, 0), sh)
    out = Image.alpha_composite(base, im)
    out.resize((256, 256), Image.LANCZOS).save(os.path.join(dst, f), optimize=True)
    print("ok", f)
