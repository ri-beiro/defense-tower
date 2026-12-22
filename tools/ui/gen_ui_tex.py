"""Gera as texturas próprias da interface (originais, sem material de terceiros).

Uso: python3 -I tools/ui/gen_ui_tex.py   (na raiz do projeto; precisa de numpy e Pillow)
Saída em assets/ui/tex/:
  nebula.png     nuvens para o fundo dos menus (R, G = duas nuvens; B = faixas do planeta). Repete nos dois eixos.
  panel_hex.png  malha hexagonal para painéis (9-patch: margem 28, centro 64x56 repetível)
  btn_stripe.png faixas diagonais para botões e cabeçalho (9-patch: margem 18, centro 48x48 repetível)
"""
import os

import numpy as np
from PIL import Image

OUT = "assets/ui/tex"
rng = np.random.default_rng(7)


def cloud(h, w, power, lo=1.0):
    """Ruído 1/f no domínio da frequência: repete sem emenda."""
    fy = np.fft.fftfreq(h)[:, None] * h
    fx = np.fft.fftfreq(w)[None, :] * h / 2      # nuvens um pouco esticadas na vertical
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1
    amp = np.where(f < lo, 0, f ** -power)
    a = np.fft.ifft2(amp * np.exp(2j * np.pi * rng.random((h, w)))).real
    lo_, hi = np.percentile(a, [1, 99])
    return np.clip((a - lo_) / (hi - lo_), 0, 1)


def warp(img, dx, dy, k):
    h, w = img.shape
    yy, xx = np.mgrid[0:h, 0:w]
    y = (yy + (dy - 0.5) * k).astype(int) % h
    x = (xx + (dx - 0.5) * k).astype(int) % w
    return img[y, x]


def blur(a, n):
    for _ in range(n):
        a = (a * 2 + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 6
    return a


def nebula():
    h, w = 1024, 512
    chans = []
    for i in range(2):
        base = cloud(h, w, 2.15, 1.5)
        w1, w2 = cloud(h, w, 2.6), cloud(h, w, 2.6)
        c = blur(warp(base, w1, w2, 190), 8)
        ridge = 1 - np.abs(2 * blur(warp(cloud(h, w, 2.2, 2), w2, w1, 180), 10) - 1)
        c = np.clip(c * 0.95 + ridge ** 2 * 0.08 - 0.22, 0, 1)
        chans.append(c ** 1.35)
    # superfície do planeta: faixas horizontais distorcidas (gigante gasoso)
    band = cloud(h, w, 1.5, 3).mean(1, keepdims=True)
    band = (band - band.min()) / np.ptp(band)
    dust = blur(warp(np.repeat(band, w, 1), chans[0], cloud(h, w, 2.4), 90), 4) * 0.75 + blur(cloud(h, w, 1.8, 3), 3) * 0.25
    chans.append(dust)
    Image.fromarray((np.dstack(chans) * 255).astype(np.uint8), "RGB").save(f"{OUT}/nebula.png", optimize=True)


def ninepatch(cw, ch, m, fn, name, fade):
    """fn(x, y) -> alfa 0..1; desenhada em 4x e reduzida (bordas nítidas e suaves)."""
    ss = 4
    w, h = cw + 2 * m, ch + 2 * m
    yy, xx = np.mgrid[0:h * ss, 0:w * ss] / ss
    a = fn(xx, yy)
    d = np.minimum(np.minimum(xx, w - xx), np.minimum(yy, h - yy))
    a = a * np.clip((d - fade[0]) / (fade[1] - fade[0]), 0, 1)
    a = a.reshape(h, ss, w, ss).mean((1, 3))
    img = np.full((h, w, 4), 255, np.uint8)
    img[..., 3] = np.clip(a * 255, 0, 255)
    Image.fromarray(img, "RGBA").save(f"{OUT}/{name}.png", optimize=True)


def hexa(px, py):
    """Malha de hexágonos com período (px, py): linha fina clara + preenchimento bem leve em alguns."""
    def f(x, y):
        def cell(cx, cy):
            dx = np.abs((x - cx + px / 2) % px - px / 2) / (px / 2)
            dy = np.abs((y - cy + py / 2) % py - py / 2) / (py / 2)
            return np.maximum(dx, dx * 0.5 + dy * 1.5)   # 1 = borda do hexágono
        d = np.minimum(cell(0, 0), cell(px / 2, py / 2))
        line = np.clip((d - 0.90) / 0.06, 0, 1)
        inner = np.clip((0.9 - d) / 0.9, 0, 1) * 0.16
        return line * 0.85 + inner
    return f


def stripes(x, y):
    t = ((x + y) % 24) / 24
    return np.clip(np.minimum(t, 0.5 - t) * 24 / 0.8, 0, 1)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    nebula()
    ninepatch(64, 56, 28, hexa(32, 56), "panel_hex", (4, 22))
    ninepatch(48, 48, 18, stripes, "btn_stripe", (1, 6))
