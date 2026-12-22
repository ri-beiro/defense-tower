"""Céus originais dos 24 mundos + ruídos do relevo.

Uso: python3 -I tools/textures/gen_skies.py [id ...]
  data/worlds.json → assets/textures/sky/<id>.jpg (equirretangular 2048x1024, sem emenda e sem
  "beliscão" no zênite: o ruído é amostrado em 3D sobre a esfera) e assets/textures/world_noise.png
  (R = manchas suaves, G = rachaduras, B = grão, A = ondas) usado pelos shaders do relevo e da água.
Tudo procedural (numpy + PIL); nenhuma imagem de terceiros.
"""
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "textures", "sky")
W, H = 2048, 1024


def hexc(h):
    c = np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
    return c ** 2.2                       # mistura em luz linear (degradês limpos)


def volume(seed, n=48):
    return np.random.default_rng(seed).random((n, n, n)).astype(np.float32)


def noise3(vol, p):
    n = vol.shape[0]
    i = np.floor(p).astype(np.int32)
    f = (p - i).astype(np.float32)
    f = f * f * f * (f * (f * 6 - 15) + 10)
    i0 = i % n
    i1 = (i + 1) % n
    x0, y0, z0 = i0[..., 0], i0[..., 1], i0[..., 2]
    x1, y1, z1 = i1[..., 0], i1[..., 1], i1[..., 2]
    fx, fy, fz = f[..., 0], f[..., 1], f[..., 2]
    a = vol[x0, y0, z0] * (1 - fx) + vol[x1, y0, z0] * fx
    b = vol[x0, y1, z0] * (1 - fx) + vol[x1, y1, z0] * fx
    c = vol[x0, y0, z1] * (1 - fx) + vol[x1, y0, z1] * fx
    d = vol[x0, y1, z1] * (1 - fx) + vol[x1, y1, z1] * fx
    return (a * (1 - fy) + b * fy) * (1 - fz) + (c * (1 - fy) + d * fy) * fz


def fbm(vol, p, octv=5, gain=0.52):
    s, a, t = 0.0, 1.0, 0.0
    for o in range(octv):
        s = s + a * noise3(vol, p * 2.03 ** o + 7.7 * o)
        t += a
        a *= gain
    return s / t


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def sky(args):
    wid, w = args
    s, L = w["sky"], w["light"]
    seed = sum(ord(c) * (i + 3) for i, c in enumerate(wid))
    rng = np.random.default_rng(seed)
    v, u = np.mgrid[0:H, 0:W].astype(np.float32)
    lon = (u + 0.5) / W * 2 * np.pi - np.pi          # 0 = -Z; +90° = +X (convenção do Godot)
    lat = np.pi / 2 - (v + 0.5) / H * np.pi
    d = np.stack([np.sin(lon) * np.cos(lat), np.sin(lat), -np.cos(lon) * np.cos(lat)], -1)
    el = np.sin(lat)
    vol = volume(seed)
    # base: abaixo → horizonte → meio → topo
    top, mid, hor, low = (hexc(s[k]) for k in ("top", "mid", "hor", "low"))
    t1 = ss(0.0, 0.34, el)[..., None]
    t2 = ss(0.22, 0.95, el)[..., None]
    c = hor * (1 - t1) + mid * t1
    c = c * (1 - t2) + top * t2
    b = ss(0.0, 0.42, -el)[..., None]
    c = np.where(el[..., None] < 0, hor * (1 - b) + low * b, c)
    void = w["ground"]["kind"] == "void"
    # direção do sol: clarão largo no céu, mais forte perto do horizonte
    az, e = np.radians(L["az"]), np.radians(L["elev"])
    sd = np.array([np.sin(az) * np.cos(e), np.sin(e), -np.cos(az) * np.cos(e)])
    ca = np.clip(d @ sd, -1, 1)
    sun = hexc(L["col"])
    glow = 0.55 * np.exp((ca - 1) * 5) + 0.9 * np.exp((ca - 1) * 40)
    day = float(np.mean(hor)) ** 0.5
    c = c + (sun * glow[..., None]) * (0.05 + 0.62 * day) * (1.0 - 0.45 * min(1.0, s["neb"]))
    # nebulosa: ruído torcido por ruído, com filamentos claros e poeira escura
    amt = s["neb"]
    if amt > 0:
        warp = np.stack([fbm(vol, d * 1.6 + k * 11.3, 3) for k in (1, 2, 3)], -1) - 0.5
        q = d * 1.7 + warp * 1.25
        n1 = fbm(vol, q + 3.1, 6, 0.56)
        n2 = fbm(vol, q * 1.3 + 21.7, 6, 0.56)
        fil = 1 - np.abs(2 * fbm(vol, q * 1.5 + 41.0, 5) - 1)      # filamentos
        # faixa galáctica inclinada
        ax = rng.normal(size=3) * [1, 0.35, 1]
        ax = ax / np.linalg.norm(ax)
        band = np.exp(-((d @ ax) / 0.33) ** 2)
        m1 = ss(0.45, 0.88, n1 + band * 0.20) ** 1.25
        m2 = ss(0.47, 0.90, n2 + band * 0.17) ** 1.25
        fade = 1.0 if void else ss(0.0, 0.45, el)
        a1, a2 = hexc(s["neb1"]), hexc(s["neb2"])
        neb = a1 * (m1 * (0.62 + 0.45 * fil ** 6))[..., None] + a2 * (m2 * (0.62 + 0.4 * fil ** 6))[..., None]
        core = (m1 * m2 * band)[..., None] * (0.5 * a1 + 0.5) * 1.3
        dust = ss(0.55, 0.8, fbm(vol, q * 1.3 + 77.0, 5)) * band
        fd = np.asarray(fade)[..., None] if not np.isscalar(fade) else fade
        c = c * (1 - 0.55 * amt * (dust[..., None] * fd)) + (neb + core) * amt * 1.0 * fd
    # nuvens de atmosfera: camadas esticadas que se achatam no horizonte, luz do lado do sol
    ca_amt = s["clouds"]
    if ca_amt > 0:
        ee = np.maximum(el, 0.0) + 0.10
        p = np.stack([d[..., 0] / ee, d[..., 2] / ee, np.full_like(ee, 5.0)], -1) * 0.85
        wv = np.stack([fbm(vol, p * 0.7 + 5.0, 3), fbm(vol, p * 0.7 + 15.0, 3), np.zeros_like(ee)], -1) - 0.5
        n = fbm(vol, p + wv * 1.5, 6)
        nl = fbm(vol, p + wv * 1.5 + np.array([sd[0], sd[2], 0]) * 0.22, 4)
        cov = ss(0.60 - 0.13 * ca_amt, 0.80 - 0.10 * ca_amt, n) * ss(0.015, 0.10, el) * (1 - ss(0.62, 0.95, el))
        lit = np.clip(0.62 + (n - nl) * 3.0 + 0.35 * np.clip(ca, 0, 1) ** 3, 0.25, 1.25)[..., None]
        cc = hexc(s["cloud"])
        shade = cc * 0.45 + mid * 0.35 + hor * 0.2
        cl = shade * (1 - np.clip(lit, 0, 1)) + (cc * 0.8 + sun * 0.25) * lit
        cov = (cov * min(1.0, 0.45 + 0.5 * ca_amt))[..., None]
        c = c * (1 - cov) + cl * cov
    # véu claro rente ao horizonte (ar) — liga o relevo distante ao céu
    if not void:
        hz = np.exp(-np.abs(el) / 0.045)[..., None] * 0.45
        c = c * (1 - hz) + (hor * 1.02) * hz
    c = c / (1 + np.maximum(c - 0.85, 0) * 0.55)
    img = np.clip(c, 0, 1) ** (1 / 2.2) * 255 + rng.normal(scale=0.8, size=c.shape)   # pontilhado contra faixas
    os.makedirs(OUT, exist_ok=True)
    f = os.path.join(OUT, wid + ".jpg")
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(f, quality=90, optimize=True)
    return wid, os.path.getsize(f) // 1024


def tile_noise():
    n = 512

    def f1(beta, seed):
        r = np.random.default_rng(seed)
        fy = np.fft.fftfreq(n)[:, None]
        fx = np.fft.fftfreq(n)[None]
        f = np.hypot(fx, fy)
        f[0, 0] = 1
        z = np.real(np.fft.ifft2((r.normal(size=(n, n)) + 1j * r.normal(size=(n, n))) / f ** (beta / 2) * (f > 1 / n * 0.9)))
        lo, hi = np.percentile(z, [1, 99])
        return np.clip((z - lo) / (hi - lo), 0, 1)

    # rachaduras: distância F2-F1 de Voronoi periódico, com bordas entortadas por ruído
    r = np.random.default_rng(5)
    pts = r.random((46, 2)) * n
    yy, xx = np.mgrid[0:n, 0:n].astype(float)
    wx, wy = (f1(3.0, 8) - 0.5) * 60, (f1(3.0, 9) - 0.5) * 60
    D = []
    for px, py in pts:
        dx = np.abs(((xx + wx - px) + n / 2) % n - n / 2)
        dy = np.abs(((yy + wy - py) + n / 2) % n - n / 2)
        D.append(np.hypot(dx, dy))
    D = np.sort(np.array(D), 0)
    crack = np.clip((D[1] - D[0]) / 26, 0, 1)
    img = np.stack([f1(3.4, 1), crack, f1(1.6, 3), f1(2.6, 4)], -1)
    p = os.path.join(ROOT, "assets", "textures", "world_noise.png")
    Image.fromarray((img * 255).astype(np.uint8), "RGBA").save(p, optimize=True)
    print("world_noise.png", os.path.getsize(p) // 1024, "KB")


if __name__ == "__main__":
    worlds = json.load(open(os.path.join(ROOT, "data", "worlds.json")))
    ids = sys.argv[1:] or list(worlds)
    if not sys.argv[1:]:
        tile_noise()
    with ProcessPoolExecutor(4) as ex:
        for r in ex.map(sky, [(i, worlds[i]) for i in ids]):
            print(*r, "KB")
