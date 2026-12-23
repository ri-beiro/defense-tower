"""Naves dos rivais do COSMO RACERS: 14 modelos originais, cada um com silhueta própria.

Uso (Blender como módulo Python):
    python tools/blender/build_rivals.py assets/models/rivals            # GLBs + data/ships.json
    python tools/blender/build_rivals.py --preview <pasta> [modelo...]   # imagens de conferência
    python tools/blender/build_rivals.py --thumbs <pasta> [piloto...]    # miniaturas (finish_game_icons.py)

Mesmas convenções de build_ship.py (+Y frente, +Z cima, materiais com nome fixo trocados no jogo).
Cada nave é uma malha só, para a corrida com 8 (ou 16) naves continuar leve no celular.
"""
import json
import math
import os
import sys

import bpy
import bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_ship as K  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
R90 = math.radians(90)


# ───────────────────────── formas ─────────────────────────

def spline(keys, n):
    """Interpola as estações (Catmull-Rom) para o casco sair liso com poucos pontos de controle."""
    out = []
    m = len(keys) - 1
    for i in range(n + 1):
        u = i / n * m
        k = min(int(u), m - 1)
        t = u - k
        p0, p1, p2, p3 = keys[max(k - 1, 0)], keys[k], keys[k + 1], keys[min(k + 2, m)]
        out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
                         for a, b, c, d in zip(p0, p1, p2, p3)))
    return out


def body(keys, mats=("Paint", "Paint2", "Dark"), pick=None, n=2.3, rings=22, seg=28, x=0.0, caps=(True, True)):
    st = [(y, max(hw, 0.02), z0, max(z1, z0 + 0.03)) for (y, hw, z0, z1) in spline(keys, rings)]
    for front in (True, False):
        if not caps[1 if front else 0]:
            continue
        # bico e traseira arredondados: calota tangente ao casco (continua a mesma inclinação)
        (y, hw, z0, z1), p = (st[-1], st[-2]) if front else (st[0], st[1])
        d = 1 if front else -1
        th = math.atan(max(0.0, min(1.6, (p[1] - hw) / max(abs(y - p[0]), 1e-4))))
        ro, zc, hh = hw / math.cos(th), (z0 + z1) / 2, (z1 - z0) / 2
        cap = []
        for i in range(1, 6):
            q = th + (1.5 - th) * i / 5
            k = math.cos(q) / math.cos(th)
            cap.append((y + d * ro * (1.0 if front else .3) * (math.sin(q) - math.sin(th)), hw * k, zc - hh * k, zc + hh * k))
        st = st + cap if front else cap[::-1] + st
    def rel(px, py, pz):
        # posição relativa à seção (u, v em -1..1): listras seguem as linhas da malha, sem serrilhado
        i = min(range(len(st)), key=lambda j: abs(st[j][0] - py))
        _y, hw, z0, z1 = st[i]
        return pick(py, (px - x) / hw, (pz - (z0 + z1) / 2) / max((z1 - z0) / 2, .01))
    return K.smooth(K.new_obj("body", K.loft(st, seg=seg, n=n, mat_of=rel if pick else None, xoff=x), list(mats)))


def tips(rs, axis, ci):
    """Fecha a ponta de uma asa/aleta em meia elipse larga (nada pontudo)."""
    big = max(r[ci] for r in rs)
    lim = max(0.24, big * 0.24)
    while len(rs) > 4 and rs[-1][ci] < lim:
        rs = rs[:-1]
    a, b = rs[-2], rs[-1]
    d = b[axis] - a[axis]
    k = b[ci] * 0.55 / math.hypot(*(q - o for o, q in zip(a[:ci], b[:ci]))) if abs(d) > 1e-6 else 0
    for t in (0.35, 0.65, 0.87, 0.98):
        p = [q + (q - o) * k * t for o, q in zip(a, b)]
        w = math.sqrt(1 - t * t)
        p[ci] = b[ci] * w
        p[ci + 1] = b[ci + 1] * (0.35 + 0.65 * w)
        rs = rs + [tuple(p)]
    return rs


def wing(st, m="Paint", side=0, seg=14, n=2.2):
    """Asa por estações ao longo da envergadura: (x, y_centro, corda, espessura, z). side 0 = as duas."""
    objs = []
    for s in ((1, -1) if side == 0 else (side,)):
        bm = bmesh.new()
        rs = []
        for (x, y, c, t, z) in tips(spline(st, max(6, (len(st) - 1) * 3)), 0, 2):
            r = []
            for i in range(seg):
                a = 2 * math.pi * i / seg
                ca, sa = math.cos(a), math.sin(a)
                r.append(bm.verts.new((s * x, y + max(c, 0.03) * 0.5 * math.copysign(abs(ca) ** (2 / n), ca),
                                       z + max(t, 0.015) * 0.5 * math.copysign(abs(sa) ** (2 / n), sa))))
            rs.append(r)
        for a, b in zip(rs, rs[1:]):
            for i in range(seg):
                j = (i + 1) % seg
                bm.faces.new((a[i], a[j], b[j], b[i]))
        bm.faces.new(rs[0])
        bm.faces.new(rs[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        objs.append(K.smooth(K.new_obj("wing", bm, [m])))
    return objs


def fin(st, m="Paint2", x=0.0, lean=0.0, both=False):
    """Aleta vertical por estações: (z, y_centro, corda, espessura). lean = inclinação para fora (x por z)."""
    objs = []
    for s in ((1, -1) if both else (1,)):
        bm = bmesh.new()
        rs = []
        z0 = st[0][0]
        for (z, y, c, t) in tips(spline(st, max(6, (len(st) - 1) * 3)), 0, 2):
            rs.append([bm.verts.new((s * (x + (z - z0) * lean) + max(t, 0.015) * 0.5 * math.sin(2 * math.pi * i / 14),
                                     y + max(c, 0.03) * 0.5 * math.cos(2 * math.pi * i / 14), z)) for i in range(14)])
        for a, b in zip(rs, rs[1:]):
            for i in range(14):
                j = (i + 1) % 14
                bm.faces.new((a[i], a[j], b[j], b[i]))
        bm.faces.new(rs[0])
        bm.faces.new(rs[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        objs.append(K.smooth(K.new_obj("fin", bm, [m])))
    return objs


def ball(r, loc, m, sc=(1, 1, 1), seg=16, rings=9):
    return K.sphere("b", r, loc, m, sc, seg, rings)


def pilot(y, z, k=1.0, x=0.0, long=1.45, rim="Paint2"):
    """Cabine de vidro com o piloto (capacete e viseira) e o aro."""
    r = K.torus("rim", 0.62 * k, 0.065 * k, (x, y, z), rim, seg=32)
    r.scale = (0.84, long * 0.92, 1.0)
    return [ball(0.48 * k, (x, y, z + 0.03), "Glass", (0.98, long, 0.82), 22, 12),
            ball(0.27 * k, (x, y - 0.05, z + 0.15 * k), "Helmet"),
            ball(0.2 * k, (x, y + 0.12 * k, z + 0.17 * k), "Visor", (1.05, 0.7, 0.6)), r]


def engine(x, y, z, r, ln=0.8, m="Dark", ring="Metal"):
    """Motor: carenagem em gota, aro grosso e miolo aceso. y = boca (traseira)."""
    o = [body([(y, r * 0.98, z - r, z + r), (y + ln * 0.25, r * 1.12, z - r * 1.12, z + r * 1.12),
               (y + ln * 0.7, r * 0.95, z - r * 0.95, z + r * 0.95), (y + ln, r * 0.45, z - r * 0.4, z + r * 0.4)], (m,), None, 2.0, 7, 20, x, (False, True)),
         K.torus("ring", r * 0.92, r * 0.17, (x, y, z), ring, (R90, 0, 0), 26),
         K.cyl("glow", r * 0.82, 0.07, (x, y + .02, z), "Glow", "Y", 16)]
    ENG.append([round(x, 3), round(r, 3), round(z, 3), round(y, 3)])
    return o


def lamp(x, y, z, r=0.1, m="Energy", both=True, sc=(1, 1, 1)):
    return [ball(r, (s * x, y, z), m, sc, 12, 8) for s in ((1, -1) if both else (1,))]


ENG = []


# ───────────────────────── modelos ─────────────────────────

def manta():
    """Asa voadora larga, dorso liso e cauda dupla."""
    o = [body([(-1.55, .42, .3, .62), (-1.0, .8, .16, .86), (0.2, .82, .12, .92), (1.2, .62, .16, .72), (1.95, .3, .26, .5), (2.1, .16, .3, .46)],
              pick=lambda y, u, v: 2 if v < -.66 else (1 if abs(u) < 0.30 and v > 0 and y > .7 else 0))]
    o += wing([(.45, .1, 2.5, .42, .42), (1.0, -.15, 1.9, .3, .42), (1.6, -.6, 1.15, .17, .5), (2.0, -1.0, .55, .1, .64), (2.12, -1.15, .2, .05, .7)])
    o += wing([(1.5, -.02, .22, .2, .5), (1.85, -.5, .2, .16, .6), (2.1, -1.0, .14, .1, .72)], "Paint2")
    o += fin([(.7, -1.15, .8, .13), (1.05, -1.4, .6, .1), (1.35, -1.62, .3, .06)], "Paint2", .62, .35, True)
    o += pilot(.45, .82, .95, long=1.6)
    for s in (-1, 1):
        o += engine(s * .4, -1.75, .46, .29, .9)
    return o + lamp(1.0, .72, .5, .09, "Energy", True, (1.6, 1, .8)), (2.05, .68, 1.1)


def besouro():
    """Carapaça redonda com emenda no meio, olhões e motor único enorme."""
    o = [body([(-1.5, .35, .3, .7), (-1.05, .86, .14, 1.12), (-.2, 1.02, .1, 1.3), (.6, .9, .12, 1.12), (1.2, .62, .16, .8), (1.6, .2, .3, .55)],
              pick=lambda y, u, v: 2 if v < -.66 else (1 if y > .75 or abs(u) < 0.13 else 0), n=2.15)]
    for s in (-1, 1):  # bolinhas da carapaça
        for (y, x, z, r) in ((-.75, .5, 1.08, .17), (-.1, .66, 1.12, .2), (.45, .42, 1.12, .13)):
            o.append(ball(r, (s * x, y, z), "Paint2", (1, 1, .42)))
        o.append(ball(.24, (s * .46, 1.32, .52), "Energy", (.9, .8, .9)))
        o.append(K.torus("eye", .23, .05, (s * .46, 1.3, .52), "Metal", (R90 - .2, 0, -s * .3), 22))
    o += wing([(.8, -.2, .95, .2, .36), (1.35, -.35, .7, .14, .3), (1.62, -.45, .3, .08, .28)], "Paint2")
    o += pilot(.52, 1.02, .82, long=1.2, rim="Metal")
    o += engine(0, -1.85, .62, .5, .9)
    return o, (1.55, .3, .4)


def catamara():
    """Dois cascos compridos unidos por uma ponte com a cabine."""
    o = []
    for s in (-1, 1):
        o.append(body([(-1.7, .2, .2, .62), (-1.1, .33, .08, .76), (.4, .32, .06, .7), (1.6, .24, .12, .52), (2.1, .14, .2, .44)],
                      pick=lambda y, u, v: 2 if v < -.66 else (1 if y > 1.35 else 0), x=s * .98, seg=20))
        o += engine(s * .98, -1.85, .42, .3, .7)
    o += fin([(.6, -1.15, .75, .12), (1.0, -1.35, .55, .1), (1.3, -1.5, .25, .05)], "Paint2", .98, .12, True)
    o.append(body([(-.85, .3, .4, .78), (-.3, .52, .34, 1.0), (.45, .5, .32, .96), (1.1, .22, .4, .7), (1.3, .05, .5, .6)],
                  pick=lambda y, u, v: 1 if v < -.35 else 0))
    o += wing([(0.0, .05, 1.0, .2, .52), (.6, .05, .85, .18, .46), (1.0, .0, .95, .16, .4)], "Paint2")
    o += wing([(0.0, -1.1, .42, .12, .62), (.98, -1.15, .42, .12, .6)], "Dark")
    o += pilot(.2, .86, .82)
    return o + lamp(.98, 2.0, .34, .11), (1.25, .55, 1.3)


def disco():
    """Prato arredondado com aro de luz e cúpula no centro."""
    def rnd(prof, m):
        bm = bmesh.new()
        seg = 40
        rs = [[bm.verts.new((r * math.cos(2 * math.pi * i / seg), r * math.sin(2 * math.pi * i / seg) * 1.08, z)) for i in range(seg)] for (r, z) in prof]
        for a, b in zip(rs, rs[1:]):
            for i in range(seg):
                bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
        bm.faces.new(rs[0])
        bm.faces.new(rs[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return K.smooth(K.new_obj("d", bm, [m]))
    o = [rnd([(.5, .1), (1.0, .2), (1.45, .36), (1.52, .42)], "Dark"),
         rnd([(1.52, .41), (1.68, .44), (1.72, .52), (1.66, .6), (1.5, .64)], "Paint2"),
         rnd([(1.52, .63), (1.3, .76), (.95, .88), (.6, .93), (.4, .94)], "Paint")]
    for i in range(10):
        a = 2 * math.pi * (i + .5) / 10
        o.append(ball(.095, (math.cos(a) * 1.28, math.sin(a) * 1.38, .77), "Energy", (1, 1, .55), 12, 8))
    o += wing([(1.45, -.5, .8, .16, .5), (1.85, -.85, .5, .12, .62), (2.02, -1.05, .22, .06, .74)], "Paint")
    o += pilot(.1, .92, 1.05, long=1.08)
    for s in (-1, 0, 1):
        o += engine(s * .58, -1.72 + abs(s) * .1, .46, .28 if s == 0 else .23, .7)
    return o, (1.95, .7, 1.0)


def agulha():
    """Dardo comprido de pista: bico longo, asa delta atrás e canards."""
    o = [body([(-1.7, .34, .2, .74), (-1.0, .48, .12, .86), (0, .42, .12, .82), (1.2, .27, .16, .58), (2.2, .17, .2, .46), (2.55, .12, .23, .43)],
              pick=lambda y, u, v: 2 if v < -.66 else (1 if y > 1.75 or (abs(u) < 0.19 and v > 0) else 0))]
    o += wing([(.3, -.7, 1.9, .24, .36), (.9, -1.05, 1.25, .16, .34), (1.45, -1.4, .6, .1, .32), (1.6, -1.5, .25, .05, .32)])
    o += wing([(.2, 1.35, .5, .1, .42), (.62, 1.2, .32, .07, .46), (.78, 1.12, .14, .04, .48)], "Paint2")
    o += fin([(.7, -1.2, .95, .13), (1.15, -1.5, .6, .1), (1.5, -1.75, .25, .05)], "Paint2")
    o += pilot(-.05, .72, .8, long=1.75)
    o += engine(0, -1.95, .48, .38, .9)
    return o + lamp(.5, -.4, .5, .09, "Energy", True, (.7, 2.6, .8)), (1.6, .35, 1.6)


def tubarao():
    """Focinho rombudo, guelras, nadadeira dorsal e cauda em meia-lua."""
    o = [body([(-1.75, .13, .42, .72), (-1.1, .4, .26, .86), (-.1, .7, .12, 1.04), (.9, .66, .12, .96), (1.5, .48, .18, .78), (1.85, .26, .3, .6)],
              pick=lambda y, u, v: 1 if v < -.42 else 0, n=2.1)]
    o += fin([(.92, -.55, 1.0, .16), (1.25, -.85, .72, .12), (1.6, -1.15, .32, .06)], "Paint")
    o += fin([(.6, -1.55, .55, .12), (1.0, -1.8, .46, .1), (1.42, -2.1, .2, .05)], "Paint")
    o += fin([(.6, -1.55, .5, .12), (.35, -1.75, .4, .1), (.08, -1.98, .18, .05)], "Paint")
    o += wing([(.5, .3, 1.0, .2, .36), (1.1, -.1, .7, .14, .26), (1.55, -.5, .32, .07, .2)])
    for s in (-1, 1):
        for i in range(3):
            o.append(ball(.13, (s * (.69 - .015 * i), .62 - i * .2, .56), "Dark", (.25, .35, 1.25), 10, 8))
        o.append(ball(.12, (s * .5, 1.42, .66), "Visor", (.6, 1, .9)))
        o.append(ball(.05, (s * .56, 1.47, .7), "Energy", (.7, 1, 1), 8, 6))
        o += engine(s * .52, -1.45, .5, .24, .95)
    o += pilot(.42, .9, .84)
    return o, (1.5, .22, .7)


def vespa():
    """Tórax pequeno, cintura fina, abdômen listrado e quatro asas arredondadas."""
    o = [body([(-1.7, .16, .36, .66), (-1.35, .44, .18, .86), (-.75, .6, .1, 1.0), (-.2, .4, .2, .8), (.15, .24, .32, .68), (.6, .46, .2, .88), (1.2, .44, .2, .82), (1.55, .22, .32, .64)],
              pick=lambda y, u, v: 2 if (y < -.05 and int((y + 2.2) / .3) % 2 == 0) else (1 if y > 1.25 else 0), n=2.05, rings=22)]
    o += wing([(.25, .35, .5, .1, .78), (.95, .15, .85, .09, 1.05), (1.6, -.15, .8, .08, 1.3), (1.95, -.35, .3, .04, 1.42)], "Paint2")
    o += wing([(.25, .15, .45, .1, .5), (.8, -.2, .7, .09, .42), (1.35, -.55, .6, .08, .36), (1.6, -.72, .22, .04, .34)], "Paint2")
    o += pilot(.8, .78, .8, long=1.2, rim="Metal")
    for s in (-1, 1):
        o.append(K.cyl("ant", .025, .55, (s * .2, 1.75, .8), "Dark", "Y", 8))
        o.append(ball(.08, (s * .2, 2.04, .8), "Energy", (1, 1, 1), 10, 8))
        o += engine(s * .5, -1.5, .4, .24, .8)
    return o, (1.85, 1.38, .4)


def martelo():
    """Barra frontal larga com faróis, pescoço curto e bloco de motores."""
    o = [body([(-1.55, .55, .16, .84), (-.9, .72, .1, .98), (-.1, .56, .12, .9), (.8, .36, .2, .72), (1.5, .32, .24, .62), (1.8, .12, .32, .54)],
              pick=lambda y, u, v: 2 if v < -.66 else (1 if abs(u) < 0.27 and v > 0 else 0), n=2.8)]
    o += wing([(0.0, 1.45, .8, .32, .44), (.7, 1.42, .72, .28, .44), (1.2, 1.31, .62, .3, .44)])
    for s in (-1, 1):
        o.append(body([(.8, .1, .3, .56), (1.0, .2, .22, .66), (1.45, .22, .2, .68), (1.75, .12, .3, .58)], ("Paint2",), None, 2.0, 8, 16, s * 1.45))
        o.append(ball(.17, (s * 1.45, 1.82, .44), "Energy", (1, .75, 1)))
        o += engine(s * .42, -1.75, .52, .36, .85)
    o += wing([(.6, -.95, .85, .2, .4), (1.05, -1.15, .6, .14, .4), (1.32, -1.28, .28, .07, .4)], "Paint2")
    o += fin([(.8, -1.0, .6, .12), (1.1, -1.2, .46, .1), (1.32, -1.35, .2, .05)], "Paint", .48, .2, True)
    o += pilot(.1, .82, .84)
    return o, (1.5, .44, -.9)


def bumerangue():
    """Meia-lua com as pontas para a frente e corpo pequeno no centro."""
    o = [body([(-1.5, .3, .26, .72), (-.9, .52, .14, .92), (-.1, .5, .14, .9), (.7, .34, .2, .7), (1.05, .18, .3, .56)],
              pick=lambda y, u, v: 2 if v < -.66 else 0)]
    o += wing([(.2, -.75, 1.35, .32, .46), (.9, -.45, 1.0, .24, .46), (1.5, .15, .75, .18, .48), (1.85, .95, .6, .14, .5), (1.95, 1.4, .3, .08, .52)], "Paint")
    o += wing([(1.62, .62, .2, .17, .5), (1.82, 1.15, .22, .15, .52), (1.92, 1.5, .16, .1, .53)], "Paint2")
    o += fin([(.75, -1.05, .8, .14), (1.15, -1.3, .55, .1), (1.45, -1.48, .22, .05)], "Paint2")
    o += pilot(-.05, .8, .84)
    for s in (-1, 1):
        o += engine(s * .86, -1.22, .48, .25, .8)
    o += engine(0, -1.72, .48, .32, .7)
    return o + lamp(1.0, -.02, .57, .08, "Energy", True, (2.2, 1, .6)), (1.9, .55, -1.2)


def bigorna():
    """Cargueiro bruto: caixa arredondada, para-choque, tanques e dois escapes altos."""
    o = [body([(-1.6, .72, .14, 1.0), (-1.2, .86, .08, 1.12), (0, .88, .06, 1.1), (.9, .82, .08, .92), (1.45, .7, .12, .74), (1.65, .55, .2, .62)],
              pick=lambda y, u, v: 2 if v < -.66 else 0, n=3.6)]
    o.append(body([(1.5, .95, .16, .46), (1.62, 1.05, .12, .5), (1.86, 1.02, .14, .48), (1.95, .8, .2, .42)], ("Metal",), None, 3.2, 8, 22))
    for s in (-1, 1):
        o.append(body([(-1.2, .12, .24, .56), (-1.0, .26, .12, .68), (.1, .26, .12, .68), (.32, .12, .24, .56)], ("Paint2",), None, 2.0, 10, 18, s * 1.08))
        o.append(body([(-1.35, .03, .8, .92), (-1.1, .06, .78, .94), (.5, .06, .74, .88), (.95, .03, .72, .82)], ("Paint2",), None, 2.0, 8, 10, s * .84))
        for y in (-.85, -.05):
            o.append(K.torus("cinta", .265, .035, (s * 1.08, y, .4), "Dark", (R90, 0, 0), 22))
        o.append(K.cyl("esc", .1, .75, (s * .62, -1.0, 1.35), "Metal", "Z", 14))
        o.append(K.torus("escb", .1, .035, (s * .62, -1.0, 1.72), "Dark", (0, 0, 0), 18))
        o.append(ball(.15, (s * .5, 1.55, .66), "Energy", (1, .5, .8)))
        o += engine(s * .42, -1.8, .56, .38, .7)
    o += pilot(.5, .98, .95, long=1.15, rim="Metal")
    return o, (1.3, .5, 1.1)


def anel():
    """Flecha que atravessa um grande anel de energia."""
    o = [body([(-1.7, .3, .3, .82), (-.9, .46, .2, .98), (0, .46, .18, .94), (1.1, .34, .2, .72), (1.8, .19, .26, .56), (2.1, .13, .29, .51)],
              pick=lambda y, u, v: 2 if v < -.66 else (1 if y > 1.45 else 0))]
    t = K.torus("anel", 1.18, .13, (0, -.75, .62), "Paint2", (R90, 0, 0), 56)
    t.scale = (1.12, 1, .82)
    e = K.torus("luz", 1.18, .055, (0, -.6, .62), "Energy", (R90, 0, 0), 56)
    e.scale = (1.14, 1, .84)
    o += [t, e]
    for a in (90, 210, 330):
        ax, az = math.cos(math.radians(a)), math.sin(math.radians(a))
        b = K.cyl("haste", .07, .95, (ax * .78, -.75, .62 + az * .62), "Paint", "Z", 12)
        b.rotation_euler = (0, math.atan2(ax, az), 0)
        b.scale = (1, 2.2, .85)
        o.append(b)
    o += wing([(.25, .9, .75, .14, .4), (.8, .6, .5, .1, .36), (1.12, .4, .22, .05, .34)])
    o += pilot(.25, .84, .82, long=1.6)
    o += engine(0, -1.95, .56, .37, .85)
    return o, (1.3, .62, .75)


def foguete():
    """Foguete retrô: gota gorda, janelas redondas e três aletas."""
    o = [body([(-1.5, .4, .24, .94), (-.8, .7, .06, 1.24), (.2, .74, .06, 1.26), (1.1, .52, .18, 1.0), (1.65, .3, .34, .8), (1.9, .18, .43, .69)],
              pick=lambda y, u, v: 1 if y > 1.15 or -1.25 < y < -.95 else 0, n=2.0)]
    o += wing([(.45, -1.0, .95, .2, .42), (.95, -1.3, .8, .16, .22), (1.35, -1.62, .55, .1, .08), (1.48, -1.75, .22, .05, .04)], "Paint2")
    o += fin([(1.05, -.95, .95, .18), (1.45, -1.25, .75, .14), (1.85, -1.6, .4, .07)], "Paint2")
    for s in (-1, 1):
        for y in (-.35, .2):
            o.append(ball(.14, (s * .71, y, .74), "Visor", (.35, 1, 1), 14, 10))
            o.append(K.torus("jan", .15, .04, (s * .72, y, .74), "Metal", (0, R90, 0), 20))
    o += pilot(.55, 1.06, .8, long=1.25, rim="Metal")
    o += engine(0, -1.85, .59, .44, .8)
    return o, (1.45, .1, 1.7)


def tridente():
    """Três proas: a cabine no centro e dois ferrões laterais acesos."""
    o = [body([(-1.55, .42, .2, .84), (-.9, .62, .12, .98), (0, .5, .14, .92), (1.0, .3, .22, .66), (1.55, .16, .3, .56)],
              pick=lambda y, u, v: 2 if v < -.66 else (1 if abs(u) < 0.21 and v > 0 else 0))]
    o += wing([(.3, -.8, 1.4, .3, .44), (.9, -.75, 1.25, .24, .42), (1.25, -.7, 1.2, .24, .42)])
    for s in (-1, 1):
        o.append(body([(-1.35, .14, .28, .6), (-.8, .25, .16, .7), (.6, .22, .18, .64), (1.6, .15, .26, .54), (1.9, .12, .29, .51)],
                      pick=lambda y, u, v: 1 if y > .7 else 0, x=s * 1.22, seg=18))
        o.append(K.torus("lz", .21, .045, (s * 1.22, .72, .41), "Energy", (R90, 0, 0), 22))
        o += engine(s * 1.22, -1.5, .44, .23, .6)
    o += fin([(.8, -1.05, .7, .13), (1.15, -1.3, .5, .1), (1.4, -1.48, .22, .05)], "Paint2", .34, .4, True)
    o += pilot(.1, .82, .84)
    o += engine(0, -1.8, .52, .36, .8)
    return o, (1.35, .44, 1.2)


def sidecar():
    """Assimétrica: casco principal de um lado e módulo com antena do outro."""
    o = [body([(-1.7, .34, .22, .84), (-1.0, .54, .1, 1.0), (.1, .52, .1, .96), (1.1, .4, .14, .76), (1.75, .2, .26, .58)],
              pick=lambda y, u, v: 2 if v < -.66 else (1 if u < 0 and abs(v) < .22 else 0), x=-.4)]
    o.append(body([(-1.15, .16, .24, .64), (-.7, .36, .1, .8), (.2, .36, .1, .78), (.75, .14, .24, .6)],
                  pick=lambda y, u, v: 2 if v < -.66 else 0, mats=("Paint2", "Paint", "Dark"), x=.98, seg=20))
    o += wing([(-.1, -.3, 1.0, .18, .44), (.5, -.3, .85, .16, .42), (.95, -.3, .9, .16, .42)], "Dark", 1)
    o += wing([(.75, -.6, 1.05, .2, .4), (1.25, -.95, .65, .14, .4), (1.55, -1.15, .28, .07, .42)], "Paint", -1)
    o.append(K.cyl("mastro", .035, .5, (.98, -.3, 1.0), "Metal", "Z", 10))
    d = ball(.3, (.98, -.22, 1.3), "Metal", (1, .35, 1))
    d.rotation_euler = (-.35, 0, .3)
    o += [d, ball(.09, (.98, -.06, 1.34), "Energy", (1, 1, 1), 10, 8), ball(.13, (.98, .72, .42), "Energy", (1, .6, 1))]
    o += pilot(.15, .84, .86, x=-.4)
    o += engine(-.4, -1.95, .52, .4, .9) + engine(.98, -1.35, .45, .25, .6)
    o += fin([(.8, -1.25, .75, .13), (1.2, -1.5, .5, .1), (1.5, -1.68, .22, .05)], "Paint2", -.4)
    return o, (1.4, .42, 1.0)


MODELS = [("manta", "Manta", manta), ("besouro", "Besouro", besouro), ("catamara", "Catamarã", catamara), ("disco", "Disco", disco),
          ("agulha", "Agulha", agulha), ("tubarao", "Tubarão", tubarao), ("vespa", "Vespa", vespa), ("martelo", "Martelo", martelo),
          ("bumerangue", "Bumerangue", bumerangue), ("bigorna", "Bigorna", bigorna), ("anel", "Anel", anel), ("foguete", "Foguete", foguete),
          ("tridente", "Tridente", tridente), ("sidecar", "Sidecar", sidecar)]


def build(fn):
    K.reset()
    ENG.clear()
    objs, tip = fn()
    ob = K.join(objs, "Ship")
    # normais suaves sem borrar quinas de aros e carenagens
    bpy.context.view_layer.objects.active = ob
    me = ob.data
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    return ob, tip, [list(e) for e in ENG], tris


COLS = {"manta": "3b6fd8", "besouro": "e8343f", "catamara": "ff6a2b", "disco": "7a3fb0", "agulha": "1f8a4c", "tubarao": "4a7f9e", "vespa": "f2b51c",
        "martelo": "0b7bc4", "bumerangue": "d81b60", "bigorna": "c2571a", "anel": "00a08f", "foguete": "e23b3b", "tridente": "5a4fd0", "sidecar": "3fa845"}


def preview(out, name, front):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 12
    sc.cycles.use_denoising = True
    sc.render.threads_mode, sc.render.threads = "FIXED", 2
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = 420, 320
    bpy.ops.object.light_add(type="SUN", rotation=(math.radians(35), math.radians(20), 0.5))
    bpy.context.object.data.energy = 3.2
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.32, .4, .62, 1)
    sc.world = w
    c = tuple((int(COLS[name][i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4))
    if "Paint" in K.MATS:
        K.MATS["Paint"].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*c, 1)
    bpy.ops.object.camera_add(location=(4.2, 6.4, 3.6) if front else (0.9, -7.0, 3.5))
    cam = bpy.context.object
    cam.rotation_euler = (Vector((0, 0.05, 0.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 52
    sc.camera = cam
    sc.render.filepath = f"{out}/{name}_{'f' if front else 'b'}.png"
    bpy.ops.render.render(write_still=True)


def thumb(out, d, px=320):
    """Miniatura da nave do piloto, na cor da equipe (tela de sorteio da corrida)."""
    import render_part_icons as P
    sc = P.scene(px)
    sc.cycles.samples = 24
    sc.render.threads_mode, sc.render.threads = "FIXED", int(os.environ.get("THREADS", "2"))
    K.MATS.clear()
    ENG.clear()
    objs, _tip = dict((m[0], m[2]) for m in MODELS)[d["ship"]]()
    ob = K.join(objs, "Ship")
    tc = P.lin(d["team_color"][1:])
    if max(tc) < 0.06:
        tc = P.mix(tc, (1, 1, 1), 0.06)
    dark = max(int(d["team_color"][i:i + 2], 16) for i in (1, 3, 5)) < 128
    look = {"Paint": (tc, 0.0, 0.22, 1.0, 0.0), "Paint2": (P.mix(tc, (1, 1, 1), 0.55) if dark else P.lin("f4f4f4"), 0.0, 0.25, 1.0, 0.0), "Dark": (P.lin("2b3252"), 0.3, 0.35, 0.5, 0.0),
            "Metal": (P.lin("dfe6f4"), 0.7, 0.2, 0.6, 0.0), "Glass": (P.lin("48c8ff"), 0.0, 0.05, 1.0, 0.25), "Helmet": (P.lin(d["helmet"][1:]), 0.0, 0.2, 1.0, 0.0),
            "Visor": (P.lin("141a34"), 0.0, 0.05, 1.0, 0.0), "Glow": (P.lin("ffe9a8"), 0.0, 0.3, 0.0, 1.0), "Energy": (P.lin("7ff0ff"), 0.0, 0.3, 0.0, 0.8)}
    for i, m in enumerate(ob.data.materials):
        c, mt, ro, co, em = look[m.name.split(".")[0]]
        ob.data.materials[i] = P.material("t" + m.name, c, mt, ro, co, em)
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("c", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    dv = Vector((-5.2, 6.4, 5.0)).normalized()
    co.rotation_euler = (-dv).to_track_quat("-Z", "Y").to_euler()
    bpy.context.view_layer.update()
    R = co.rotation_euler.to_matrix().transposed()
    q = [R @ v.co for v in ob.data.vertices]
    x0, x1, y0, y1 = min(p.x for p in q), max(p.x for p in q), min(p.y for p in q), max(p.y for p in q)
    w = max(x1 - x0, y1 - y0)
    cam.ortho_scale = w * 1.1
    c = R.transposed() @ Vector(((x0 + x1) / 2, (y0 + y1) / 2, 0))
    co.location = c + dv * 14
    k = w * w
    P.area(c + Vector((-0.3, 0.5, 1.8)) * w, w, 60 * k, (1, 0.98, 0.94), c)
    P.area(c + Vector((1.4, 0.6, 0.4)) * w, w * 0.8, 40 * k, (0.7, 0.84, 1), c)
    P.area(c + Vector((-1.6, 0.9, 0.5)) * w, w * 1.2, 34 * k, (1, 0.9, 0.95), c)
    sc.render.filepath = os.path.join(os.path.abspath(out), d["id"] + ".png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    a = [x for x in sys.argv[1:] if x != "--"]
    if a and a[0] == "--thumbs":
        os.makedirs(a[1], exist_ok=True)
        for d in json.load(open(os.path.join(ROOT, "data", "drivers.json")))["drivers"]:
            if not a[2:] or d["id"] in a[2:]:
                thumb(a[1], d)
                print("THUMB", d["id"], flush=True)
        sys.exit(0)
    if a and a[0] == "--preview":
        want = a[2:] or [m[0] for m in MODELS]
        for (mid, _n, fn) in MODELS:
            if mid in want:
                for fr in (True, False):
                    ob, tip, eng, tris = build(fn)
                    preview(a[1], mid, fr)
                print("PREVIEW", mid, tris, "tris")
        sys.exit(0)
    out = a[0]
    os.makedirs(out, exist_ok=True)
    info = []
    for (mid, nm, fn) in MODELS:
        ob, tip, eng, tris = build(fn)
        # cabe na faixa da pista: as mais largas são estreitadas (metade da correção vai no tamanho todo)
        sx = min(1.0, 3.55 / ob.dimensions.x)
        su = (1 + sx) / 2
        ob.scale = (sx, su, su)
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.transform_apply(scale=True)
        tip = (tip[0] * sx, tip[1] * su, tip[2] * su)
        eng = [[e[0] * sx, e[1] * su, e[2] * su, e[3] * su] for e in eng]
        K.export(ob, os.path.join(out, mid + ".glb"))
        # eixos do Godot: y = altura, z = -frente
        info.append({"id": mid, "name": nm, "tip": [round(v, 3) for v in tip],
                     "nozzles": [{"x": round(e[0], 3), "r": round(e[1], 3), "y": round(e[2], 3), "z": round(-e[3], 3)} for e in eng], "tris": tris})
    json.dump({"version": 1, "ships": info}, open(os.path.join(ROOT, "data", "ships.json"), "w"), ensure_ascii=False, indent=1)
    print("ok", len(info), "naves", sum(i["tris"] for i in info) // len(info), "tris em média")
