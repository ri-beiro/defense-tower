# Gera ícones estilo "jogo" a partir dos SVGs do game-icons.net (CC BY 3.0):
# preenchimento em degradê com relevo (borda clara em cima, escura em baixo), contorno
# escuro arredondado e sombra suave. Uso: gen.py <raiz_svgs> <pasta_saida>
import sys, io, cairosvg
from PIL import Image, ImageFilter, ImageChops, ImageDraw
root, out = sys.argv[1], sys.argv[2]
W = 512
OUTLINE = (14, 18, 42)

ICONS = {
    # nome: (svg, cor base)   cor None = branco tingível (peças)
    "hangar": ("lorc/auto-repair", "ff9f1c"),
    "pilots": ("delapouite/astronaut-helmet", "53c7ff"),
    "leagues": ("delapouite/trophy-cup", "ffc233"),
    "cosmos_prix": ("delapouite/laurels-trophy", "ffb340"),
    "missions": ("lorc/scroll-unfurled", "ff6a5c"),
    "pass": ("delapouite/ticket", "ff6fb5"),
    "circuits": ("lorc/ringed-planet", "a98bff"),
    "settings": ("lorc/cog", "cfd8ea"),
    "lock": ("lorc/padlock", "c3cbdb"),
    "shop": ("delapouite/shop", "3fe08f"),
    "flag": ("delapouite/checkered-flag", "eef3ff"),
    "part_thruster": ("lorc/jetpack", None),
    "part_hull": ("delapouite/starfighter", None),
    "part_wings": ("delapouite/spiky-wing", None),
    "part_shield": ("lorc/energy-shield", None),
    "part_reactor": ("sbed/reactor", None),
}


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def mask_for(svg_path, size, pad_top):
    svg = open(svg_path).read().replace('<path d="M0 0h512v512H0z"/>', '')
    png = cairosvg.svg2png(bytestring=svg.encode(), output_width=size, output_height=size)
    g = Image.open(io.BytesIO(png)).convert('RGBA').split()[3]
    m = Image.new('L', (W, W), 0)
    m.paste(g, ((W - size) // 2, pad_top))
    return m


def dilate(m, r):
    b = m.filter(ImageFilter.GaussianBlur(r * 0.55))
    return b.point(lambda v: 255 if v > 10 else int(v * 25.5))


def make(svg, base):
    m = mask_for(f'{root}/{svg}.svg', 372, 52)
    col = hexc(base) if base else (255, 255, 255)
    light = mix(col, (255, 255, 255), 0.38) if base else (255, 255, 255)
    dark = mix(col, (0, 0, 0), 0.32) if base else (176, 186, 206)
    # degradê vertical claro → base → escuro
    grad = Image.new('RGB', (1, W))
    for y in range(W):
        t = (y - 52) / 372.0
        t = min(max(t, 0.0), 1.0)
        c = mix(light, col, min(t * 1.8, 1.0)) if t < 0.55 else mix(col, dark, (t - 0.55) / 0.45)
        grad.putpixel((0, y), c)
    grad = grad.resize((W, W))
    # relevo: borda de cima clara, borda de baixo escura
    up = ImageChops.offset(m, 0, 9)
    down = ImageChops.offset(m, 0, -9)
    hi = ImageChops.subtract(m, up).filter(ImageFilter.GaussianBlur(2))
    lo = ImageChops.subtract(m, down).filter(ImageFilter.GaussianBlur(2))
    fill = grad.copy()
    fill.paste(Image.new('RGB', (W, W), mix(col, (255, 255, 255), 0.8)), (0, 0), hi.point(lambda v: int(v * 0.85)))
    fill.paste(Image.new('RGB', (W, W), mix(col, (0, 0, 0), 0.5)), (0, 0), lo.point(lambda v: int(v * 0.7)))
    # brilho: elipse suave no terço superior, só dentro do glifo
    gl = Image.new('L', (W, W), 0)
    ImageDraw.Draw(gl).ellipse((60, 20, 452, 230), fill=70)
    gl = ImageChops.multiply(gl.filter(ImageFilter.GaussianBlur(30)), m)
    fill.paste(Image.new('RGB', (W, W), (255, 255, 255)), (0, 0), gl)
    # contorno + sombra
    ol = dilate(m, 16)
    sh = ImageChops.offset(ol, 0, 14).filter(ImageFilter.GaussianBlur(9)).point(lambda v: int(v * 0.5))
    img = Image.new('RGBA', (W, W), (0, 0, 0, 0))
    img.paste(Image.new('RGBA', (W, W), (0, 0, 0, 255)), (0, 0), sh)
    img.paste(Image.new('RGBA', (W, W), OUTLINE + (255,)), (0, 0), ol)
    fl = fill.convert('RGBA')
    fl.putalpha(m)
    img = Image.alpha_composite(img, fl)
    return img.resize((256, 256), Image.LANCZOS)


names = sys.argv[3:] or list(ICONS)
for n in names:
    svg, base = ICONS[n]
    make(svg, base).save(f'{out}/{n}.png')
    print('ok', n)
