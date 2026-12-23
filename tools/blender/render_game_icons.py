"""Ícones do COSMO RACERS: um conjunto só, original, modelado e renderizado em 3D (Blender/Cycles).

Formas cheias e brilhantes, cor viva, uma ideia por ícone. O contorno escuro e a sombra entram
depois, em finish_game_icons.py.

Uso:  python tools/blender/render_game_icons.py -- <saida> [px] [icone...]
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_part_icons as P  # noqa: E402
from render_part_icons import ball, group, lathe, lin, material, mirror, mix, plate, smooth, spline, torus  # noqa: E402

FONT = os.path.join(P.ROOT, "assets", "fonts", "LilitaOne-Regular.ttf")
H = math.pi / 2
_m = {}


def C(hexa, rough=0.25, metal=0.0, coat=1.0, emit=0.0):
    k = (hexa, rough, metal, coat, emit)
    if k not in _m:
        _m[k] = material(hexa, lin(hexa), metal, rough, coat, emit)
    return _m[k]


def gold():
    return C("ffbe1f", 0.2, 0.35)


def gold2():
    return C("f08a00", 0.28, 0.25)


def steel():
    return C("e6ecf8", 0.2, 0.55)


def navy():
    return C("2b3560", 0.35, 0.1)


def white():
    return C("f7f9ff", 0.28)


def glow(h, e=0.9):
    return C(h, 0.3, 0.0, 0.5, e)


# ───────────────────────── formas ─────────────────────────

def chaikin(pts, it):
    for _ in range(it):
        q = []
        for i, a in enumerate(pts):
            b = pts[(i + 1) % len(pts)]
            q += [(a[0] * 0.75 + b[0] * 0.25, a[1] * 0.75 + b[1] * 0.25), (a[0] * 0.25 + b[0] * 0.75, a[1] * 0.25 + b[1] * 0.75)]
        pts = q
    return pts


def puff(pts, m, h=0.35, it=3, z=0.0, k=0.62, back=True, c=None):
    """Forma inflada (balão): o contorno encolhe em anéis até o centro, subindo em curva."""
    pts = chaikin(pts, it)
    n = len(pts)
    cx, cy = c or (sum(p[0] for p in pts) / n, sum(p[1] for p in pts) / n)
    vs, fs = [], []
    R = 14
    for s in ((1, -1) if back else (1,)):
        b0 = len(vs)
        for j in range(R + 1):
            t = j / R
            q = 1 - t
            zz = h * (1 - q ** (1 / k * 1.35)) ** k * s
            for (x, y) in pts:
                vs.append((cx + (x - cx) * q, cy + (y - cy) * q, z + zz))
        for j in range(R):
            for i in range(n):
                a, b = b0 + j * n + i, b0 + j * n + (i + 1) % n
                f = (a, b, b + n, a + n)
                fs.append(f if s > 0 else f[::-1])
    me = bpy.data.meshes.new("puff")
    me.from_pydata(vs, [], fs)
    me.update()
    o = bpy.data.objects.new("puff", me)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.0004)
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    o.select_set(False)
    o.data.materials.append(m)
    return smooth(o)


def soft(pts, r=0.2):
    """Arredonda só os cantos (raio r) e mantém os lados retos."""
    out = []
    n = len(pts)
    for i, p in enumerate(pts):
        a, b = pts[i - 1], pts[(i + 1) % n]
        da, db = math.dist(p, a), math.dist(p, b)
        ka, kb = min(r, da * 0.48) / da, min(r, db * 0.48) / db
        p0 = (p[0] + (a[0] - p[0]) * ka, p[1] + (a[1] - p[1]) * ka)
        p1 = (p[0] + (b[0] - p[0]) * kb, p[1] + (b[1] - p[1]) * kb)
        for j in range(9):
            t = j / 8
            out.append(tuple((1 - t) ** 2 * u + 2 * t * (1 - t) * v + t * t * w for u, v, w in zip(p0, p, p1)))
    return out


def star(n=5, r0=1.0, r1=0.52, rot=90.0):
    return [((r0 if i % 2 == 0 else r1) * math.cos(math.radians(rot + 180 * i / n)), (r0 if i % 2 == 0 else r1) * math.sin(math.radians(rot + 180 * i / n)))
            for i in range(2 * n)]


def rrect(w, h, r):
    """Retângulo arredondado de meia largura w e meia altura h."""
    out = []
    for (cx, cy, a0) in ((w - r, h - r, 0), (-w + r, h - r, 90), (-w + r, -h + r, 180), (w - r, -h + r, 270)):
        for i in range(9):
            a = math.radians(a0 + 90 * i / 8)
            out.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return out


def circle(r, n=48, cx=0.0, cy=0.0):
    return [(cx + r * math.cos(2 * math.pi * i / n), cy + r * math.sin(2 * math.pi * i / n)) for i in range(n)]


def slab(pts, m, thick=0.14, bevel=0.08, z=0.0):
    return plate(pts, m, thick, bevel, z, 0)


def move(pts, dx=0.0, dy=0.0, k=1.0, a=0.0):
    ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
    return [(dx + k * (x * ca - y * sa), dy + k * (x * sa + y * ca)) for x, y in pts]


def box(w, h, d, m, loc=(0, 0, 0), bevel=0.12):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.active_object
    o.scale = (w, h, d)
    bpy.ops.object.transform_apply(location=False, scale=True)
    o.data.materials.append(m)
    return smooth(o, bevel, 6)


def tube(pts, r, m, taper=None):
    cu = bpy.data.curves.new("t", "CURVE")
    cu.dimensions = "3D"
    s = cu.splines.new("POLY")
    s.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        s.points[i].co = (*p, 1) if len(p) == 3 else (*p, 0, 1)
        s.points[i].radius = taper(i / (len(pts) - 1)) if taper else 1.0
    cu.bevel_depth, cu.bevel_resolution, cu.use_fill_caps = r, 8, True
    o = bpy.data.objects.new("t", cu)
    bpy.context.scene.collection.objects.link(o)
    cu.materials.append(m)
    return o


def text(t, size, m, loc=(0, 0, 0), ext=0.05, bev=0.03):
    cu = bpy.data.curves.new("tx", "FONT")
    cu.body = t
    cu.font = bpy.data.fonts.load(FONT)
    cu.size, cu.extrude, cu.bevel_depth, cu.bevel_resolution = size, ext, bev, 4
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    o = bpy.data.objects.new("tx", cu)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    cu.materials.append(m)
    return o


def at(obs, loc=(0, 0, 0), rot=(0, 0, 0), k=1.0):
    g = group(obs)
    g.location, g.scale = loc, (k, k, k)
    g.rotation_euler = tuple(math.radians(a) for a in rot)
    return g


# ───────────────────────── objetos que se repetem ─────────────────────────

def helmet(shell="ff4438", stripe="f7f9ff", visor="16204a"):
    """Capacete de piloto: casco redondo, visor alto e largo (sem cara de careta), faixa e fones."""
    o = []
    s = ball(1.0, (0, 0, 0), C(shell, 0.18))
    s.scale = (1.0, 0.97, 1.02)
    o.append(s)
    b = ball(1.012, (0, 0, 0), C(stripe, 0.22))
    b.scale = (0.26, 0.985, 1.03)
    o.append(b)
    # moldura e visor na frente (rosto inteiro)
    r = ball(1.0, (0, -0.06, 0.18), C(stripe, 0.2))
    r.scale = (0.92, 0.68, 0.98)
    o.append(r)
    v = ball(1.0, (0, -0.06, 0.26), C(visor, 0.03, 0.1))
    v.scale = (0.875, 0.625, 0.955)
    o.append(v)
    for (x, y, k, rz) in ((-0.3, 0.18, 1.15, 0.42), (-0.6, -0.04, 0.45, 0.9)):
        g = ball(0.2, (x, y, 1.08 if k > 1 else 0.88), glow("a8ecff", 0.9))
        g.scale = (1.15 * k, 0.42 * k, 0.3)
        g.rotation_euler = (0, -0.3, rz)
        o.append(g)
    j = lathe(spline([(0.001, -1.06), (0.5, -1.06), (0.62, -1.0), (0.66, -0.9), (0.62, -0.78), (0.5, -0.7)]), C("ffc52e", 0.2, 0.2))
    o.append(j)
    for s in (-1, 1):
        e = ball(0.27, (s * 0.96, -0.06, 0.05), C("ffc52e", 0.2))
        e.scale = (0.6, 1, 1)
        o.append(e)
    return o


def rocket(body="f7f9ff", tip="ff4438", fins="ff4438", flame=True):
    o = [lathe(spline([(0.001, 1.25), (0.16, 1.18), (0.36, 0.88), (0.5, 0.42), (0.52, 0.0), (0.44, -0.42), (0.34, -0.62), (0.001, -0.62)]), C(body, 0.2)),
         lathe(spline([(0.001, 1.275), (0.17, 1.2), (0.375, 0.9), (0.455, 0.66), (0.4, 0.62), (0.001, 0.62)]), C(tip, 0.18)),
         lathe(spline([(0.001, -0.56), (0.36, -0.56), (0.42, -0.64), (0.38, -0.74), (0.001, -0.74)]), C("3a4576", 0.3, 0.3))]
    f = [(0.38, -0.02), (0.74, -0.22), (1.0, -0.62), (0.98, -0.86), (0.72, -0.76), (0.34, -0.5)]
    for p in (f, mirror(f)):
        o.append(plate(p, C(fins, 0.2), 0.08, 0.07))
    m = plate([(-0.09, -0.05), (0.09, -0.05), (0.09, -0.72), (-0.09, -0.72)], C(fins, 0.2), 0.05, 0.05, 0.48)
    o.append(m)
    o += [torus(0.225, 0.065, (0, 0.24, 0.5), (0, 0, 0), C("ffc52e", 0.2, 0.3)), ball(0.21, (0, 0.24, 0.44), C("29b6ff", 0.05, 0, 1, 0.25))]
    if flame:
        o += [puff([(-0.34, -0.7), (0.34, -0.7), (0.4, -1.0), (0.2, -1.34), (0, -1.62), (-0.2, -1.34), (-0.4, -1.0)], glow("ff7a1a"), 0.3, 3, -0.02),
              puff([(-0.2, -0.7), (0.2, -0.7), (0.23, -0.92), (0.1, -1.14), (0, -1.3), (-0.1, -1.14), (-0.23, -0.92)], glow("ffe25a", 1.0), 0.2, 3, 0.24)]
    return o


def cup(col=None, dark=None):
    g, d = col or gold(), dark or gold2()
    o = [lathe(spline([(0.001, 0.72), (0.6, 0.72), (0.74, 0.84), (0.79, 0.86), (0.79, 0.78), (0.74, 0.4), (0.58, 0.0), (0.32, -0.28), (0.15, -0.44), (0.14, -0.6), (0.3, -0.7), (0.4, -0.78), (0.001, -0.78)]), g),
         lathe(spline([(0.001, 0.71), (0.45, 0.73), (0.68, 0.8)]), d)]
    for s in (-1, 1):
        o.append(tube([(s * x, y, 0) for x, y in spline([(0.7, 0.66), (0.98, 0.68), (1.12, 0.46), (0.98, 0.14), (0.68, -0.04), (0.42, -0.1)], 10)], 0.095, g))
    o.append(box(1.02, 0.34, 0.8, navy(), (0, -0.96, 0), 0.1))
    o.append(slab(rrect(0.32, 0.085, 0.05), d, 0.02, 0.02, 0.42))
    o[-1].location.y = -0.96
    return o


def medal(disc, rim, r1, r2, face):
    """Medalha com fita em V e o miolo `face` (objetos já em z ≈ 0,3)."""
    o = []
    for s, c in ((-1, r1), (1, r1)):
        o.append(plate([(s * 1.06, 1.3), (s * 0.36, 1.3), (s * -0.2, 0.2), (s * 0.5, 0.1)], C(c, 0.35), 0.05, 0.04, -0.1 - 0.06 * s, 2))
        o.append(plate([(s * 0.82, 1.31), (s * 0.6, 1.31), (s * 0.04, 0.2), (s * 0.26, 0.16)], C(r2, 0.35), 0.06, 0.04, -0.08 - 0.06 * s, 1))
    d = lathe(spline([(0.001, 0.13), (0.62, 0.13), (0.7, 0.2), (0.82, 0.2), (0.88, 0.08), (0.88, -0.08), (0.8, -0.2), (0.001, -0.2)]), rim)
    d.rotation_euler = (H, 0, 0)
    d.location = (0, -0.42, 0.12)
    e = lathe([(0.001, 0.15), (0.63, 0.15), (0.64, 0.1)], disc)
    e.rotation_euler = (H, 0, 0)
    e.location = (0, -0.42, 0.12)
    return o + [d, e] + [at(face, (0, -0.42, 0.0))]


def flame(big="ff5a1a", mid="ffa51f", core="fff0a0"):
    a = [(0.02, 1.3), (0.38, 0.82), (0.5, 0.42), (0.72, 0.62), (0.92, 0.1), (0.86, -0.5), (0.48, -0.98), (0, -1.08), (-0.48, -0.98), (-0.86, -0.5), (-0.9, 0.02), (-0.62, 0.5), (-0.4, 0.28), (-0.34, 0.78)]
    b = [(0.02, 0.5), (0.3, 0.14), (0.56, -0.2), (0.54, -0.62), (0.28, -0.92), (0, -0.98), (-0.28, -0.92), (-0.55, -0.62), (-0.52, -0.16), (-0.2, 0.06)]
    c = [(0.02, -0.12), (0.26, -0.44), (0.26, -0.72), (0.0, -0.9), (-0.26, -0.72), (-0.24, -0.4)]
    return [puff(a, C(big, 0.22, 0, 1, 0.35), 0.42, 2, 0, c=(0, -0.35)), puff(b, C(mid, 0.22, 0, 1, 0.5), 0.3, 2, 0.26, c=(0, -0.45)), puff(c, glow(core, 0.95), 0.2, 2, 0.5, c=(0, -0.6))]


def planet(c1, c2, r=0.86):
    o = [ball(r, (0, 0, 0), C(c1, 0.24))]
    for (y, w) in ((0.36, 0.09), (-0.02, 0.13), (-0.42, 0.08)):
        t = torus(math.sqrt(r * r - y * y) * 0.985, w * 0.55, (0, y, 0), (H, 0, 0), C(c2, 0.28))
        t.scale = (1, 1, 1.6)
        o.append(t)
    return o


def crown(g=None):
    g = g or gold()
    o = [puff([(-0.98, 0.5), (-0.62, -0.06), (-0.5, -0.02), (-0.02, 0.86), (0.02, 0.86), (0.5, -0.02), (0.62, -0.06), (0.98, 0.5), (0.82, -0.62), (-0.82, -0.62)], g, 0.26, 2, 0, c=(0, -0.3)),
         slab(move(rrect(0.86, 0.17, 0.15), 0, -0.66), gold2(), 0.2, 0.1)]
    for x, y, r, c in ((-0.97, 0.56, 0.16, "ff4f7b"), (0, 0.9, 0.2, "2fd0ff"), (0.97, 0.56, 0.16, "ff4f7b")):
        o.append(ball(r, (x, y, 0), C(c, 0.08, 0, 1, 0.2)))
    for x, c in ((-0.48, "2fd0ff"), (0, "ff4f7b"), (0.48, "2fd0ff")):
        b = ball(0.12, (x, -0.66, 0.3), C(c, 0.08, 0, 1, 0.2))
        o.append(b)
    return o


def gem(c, light, r=1.0):
    """Lapidação brilhante vista de frente: mesa, coroa e pavilhão, com quinas suaves."""
    vs = [(-0.62, 0.72), (0.62, 0.72), (1.08, 0.2), (0, -1.02), (-1.08, 0.2)]
    m = [C(c, 0.05, 0.0, 1, 0.16), C(light, 0.05, 0.0, 1, 0.3), C("eafcff", 0.05, 0.0, 1, 0.45), C(mix_hex(c, "0a2a9c", 0.35), 0.05, 0.0, 1, 0.1)]
    z0 = 0.46
    T = [(-0.42, 0.52), (0.42, 0.52), (0.58, 0.2), (-0.58, 0.2)]
    faces = [
        ([(*T[0], z0), (*T[1], z0), (*T[2], z0), (*T[3], z0)], 2),
        ([(-0.62, 0.72, 0), (0.62, 0.72, 0), (*T[1], z0), (*T[0], z0)], 1),
        ([(0.62, 0.72, 0), (1.08, 0.2, 0), (*T[2], z0), (*T[1], z0)], 0),
        ([(-1.08, 0.2, 0), (-0.62, 0.72, 0), (*T[0], z0), (*T[3], z0)], 1),
        ([(*T[3], z0), (*T[2], z0), (0, -1.02, 0)], 0),
        ([(*T[2], z0), (1.08, 0.2, 0), (0, -1.02, 0)], 3),
        ([(-1.08, 0.2, 0), (*T[3], z0), (0, -1.02, 0)], 1),
        ([(-0.62, 0.72, 0), (-1.08, 0.2, 0), (0, -1.02, 0), (1.08, 0.2, 0), (0.62, 0.72, 0)], 3)]
    ix, V, F, mi = {}, [], [], []
    for f, k in faces:
        r_ = []
        for p in f:
            if p not in ix:
                ix[p] = len(V)
                V.append(p)
            r_.append(ix[p])
        F.append(r_)
        mi.append(k)
    me = bpy.data.meshes.new("gem")
    me.from_pydata(V, [], F)
    for x in m:
        me.materials.append(x)
    for p, k in zip(me.polygons, mi):
        p.material_index = k
    o = bpy.data.objects.new("gem", me)
    bpy.context.scene.collection.objects.link(o)
    b = o.modifiers.new("b", "BEVEL")
    b.width, b.segments = 0.045, 4
    return [o]


def mix_hex(a, b, k):
    return "".join("%02x" % int(int(a[i:i + 2], 16) * (1 - k) + int(b[i:i + 2], 16) * k) for i in (0, 2, 4))


# ───────────────────────── ícones ─────────────────────────

def i_hangar():
    s = steel()
    wr = [(-0.2, -0.95), (0.2, -0.95), (0.21, 0.42), (0.5, 0.62), (0.56, 1.0), (0.42, 1.24), (0.2, 1.3), (0.2, 0.92), (0, 0.8), (-0.2, 0.92), (-0.2, 1.3), (-0.42, 1.24), (-0.56, 1.0), (-0.5, 0.62), (-0.21, 0.42)]
    w = [plate(wr, s, 0.1, 0.09, 0.2, 2), slab(move(rrect(0.3, 0.62, 0.26), 0, -0.72), C("ff7a1a", 0.22), 0.13, 0.1, 0.2)]
    for y in (-0.42, -0.72, -1.02):
        w.append(slab(move(rrect(0.2, 0.05, 0.05), 0, y), C("c44a00", 0.3), 0.03, 0.02, 0.44))
    hx = [(0.52 * math.cos(math.radians(60 * i)), 0.52 * math.sin(math.radians(60 * i))) for i in range(6)]
    n = [plate(hx, gold(), 0.16, 0.08, 0, 2), slab(circle(0.2), navy(), 0.2, 0.04, 0.04)]
    return [at(w, (0.12, 0.05, 0), (0, 0, -42)), at(n, (-0.62, -0.42 + 0.95, 0.0), (0, 0, 12), 0.95)], (-14, 18, 0)


def i_pilots():
    return helmet(), (4, -20, 4)


def i_leagues():
    return cup() + [puff(move(star(5, 0.36, 0.2), 0, 0.28), white(), 0.12, 2, 0.66)], (10, -14, 0)


def i_cosmos_prix():
    c = at(crown(), (0.2, 1.0, 0.1), (0, 0, -14), 0.72)
    r = torus(1.32, 0.12, (0, 0, 0), (math.radians(74), math.radians(14), 0), C("ffd34d", 0.2))
    return planet("9a45ff", "c985ff", 0.92) + [r, c], (6, -10, 0)


def i_flag():
    o = [tube([(-0.86, -1.3, 0), (-0.86, 1.12, 0)], 0.09, C("ffc52e", 0.2, 0.3)), ball(0.19, (-0.86, 1.2, 0), C("ff4438", 0.18))]
    nx, ny = 4, 3
    vs, fs, mi = [], [], []
    U, V = nx * 8, ny * 8

    def pt(u, v, off):
        x = -0.8 + 1.95 * u
        w = 0.17 * math.sin(u * 5.4 + 0.3)
        return (x, 1.02 - 1.34 * v + w * 0.75 + 0.05 * u, w * 1.4 * u + off)
    for s in (0.05, -0.05):
        for j in range(V + 1):
            for i in range(U + 1):
                vs.append(pt(i / U, j / V, s))
    S = (U + 1) * (V + 1)
    for k in (0, 1):
        for j in range(V):
            for i in range(U):
                a = k * S + j * (U + 1) + i
                q = (a, a + U + 1, a + U + 2, a + 1)
                fs.append(q if k == 0 else q[::-1])
                mi.append((i // 8 + j // 8) % 2)
    rim = [(j * (U + 1), (j + 1) * (U + 1)) for j in range(V)] + [((j + 1) * (U + 1) + U, j * (U + 1) + U) for j in range(V)] + \
          [(i + 1, i) for i in range(U)] + [(V * (U + 1) + i, V * (U + 1) + i + 1) for i in range(U)]
    for a, b in rim:
        fs.append((a, b, b + S, a + S)[::-1])
        mi.append(1)
    me = bpy.data.meshes.new("f")
    me.from_pydata(vs, [], fs)
    me.materials.append(white())
    me.materials.append(C("232c55", 0.3))
    for p, m in zip(me.polygons, mi):
        p.material_index = m
        p.use_smooth = True
    f = bpy.data.objects.new("f", me)
    bpy.context.scene.collection.objects.link(f)
    return o + [f], (4, -16, -8)


def ticket_shape(w=1.15, h=0.66, r=0.2):
    p = rrect(w, h, 0.16)
    out = []
    for x, y in p:
        out.append((x, y))
    # furos laterais em meia-lua
    top = [q for q in out if q[1] > 0]
    bot = [q for q in out if q[1] <= 0]
    rt = [(w - r * math.sin(a), r * math.cos(a)) for a in [math.pi * i / 10 for i in range(11)]]
    lt = [(-w + r * math.sin(a), -r * math.cos(a)) for a in [math.pi * i / 10 for i in range(11)]]
    return top + lt[::-1][::1] + bot + rt[::-1]


def i_pass():
    t = ticket_shape()
    b = at([slab(t, C("ffc02e", 0.22, 0.2), 0.05, 0.05)], (0.12, 0.3, -0.22), (0, 0, 24))
    f = [slab(t, C("9b3dff", 0.2), 0.06, 0.06), slab(move(rrect(0.86, 0.44, 0.1), 0, 0), C("c04dff", 0.2), 0.03, 0.03, 0.1)]
    f.append(puff(star(5, 0.38, 0.21), gold(), 0.14, 2, 0.16))
    for s in (-1, 1):
        for y in (-0.28, 0, 0.28):
            f.append(ball(0.05, (s * 0.72, y, 0.14), white()))
    return [b, at(f, (0, -0.12, 0.1), (0, 0, 10))], (-8, 14, 0)


def i_missions():
    o = []
    for i, (r, c) in enumerate(((1.0, "ff3b46"), (0.76, "f7f9ff"), (0.52, "ff3b46"), (0.27, "f7f9ff"))):
        d = lathe(spline([(0.001, 0.13), (r - 0.09, 0.13), (r, 0.04), (r, -0.1), (r - 0.08, -0.16), (0.001, -0.16)]), C(c, 0.22))
        d.rotation_euler = (H, 0, 0)
        d.location.z = i * 0.045
        o.append(d)
    a = [tube([(0, 0, 0.2), (0.0, 0, 1.75)], 0.075, C("ffc52e", 0.2, 0.3)), ]
    for k in range(3):
        f = plate([(0.02, 0.95), (0.34, 1.2), (0.34, 1.75), (0.02, 1.5)], C("2f8bff", 0.2), 0.035, 0.035, 0, 1)
        f.rotation_euler = (H, 0, math.radians(120 * k + 30))
        a.append(f)
    return o + [at(a, (0, 0, 0.0), (-34, 36, 0))], (-4, 10, 0)


def i_circuits():
    r = torus(1.34, 0.2, (0, 0, 0), (H, 0, 0), C("39447a", 0.3))
    r.scale = (1, 1, 0.32)
    dash = []
    for i in range(14):
        a = 2 * math.pi * i / 14
        b = box(0.24, 0.03, 0.055, C("ffe45a", 0.3, 0, 1, 0.4), (1.34 * math.cos(a), 0.068, 1.34 * math.sin(a)), 0.012)
        b.rotation_euler = (0, -a + H, 0)
        dash.append(b)
    pin = [tube([(0, 0, 0), (0, 0.62, 0)], 0.05, white()), plate([(0.02, 0.62), (0.56, 0.44), (0.02, 0.24)], C("ff4438", 0.2), 0.03, 0.04, 0, 1)]
    return [at([r] + dash, (0, 0, 0), (24, 0, 0)), at(planet("1fb6ff", "7be3ff", 0.9), (0, 0, 0), (0, 0, 0)), at(pin, (0.1, 0.84, 0.15))], (0, 0, 14)


def i_settings():
    n = 8
    p = []
    for i in range(n):
        a0 = 360 / n * i
        for da, r in ((-15, 0.78), (-11, 1.06), (11, 1.06), (15, 0.78)):
            a = math.radians(a0 + da)
            p.append((r * math.cos(a), r * math.sin(a)))
    o = [plate(p, C("5b7dff", 0.22, 0.15), 0.16, 0.1, 0, 2), torus(0.56, 0.1, (0, 0, 0.24), (0, 0, 0), C("aebfff", 0.2)), slab(circle(0.42), C("202a5a", 0.3), 0.18, 0.04, 0.05),
         ball(0.27, (0, 0, 0.22), glow("5ff0ff", 0.6))]
    return o, (-18, 24, 10)


def i_lock():
    sh = tube([(x, y, 0) for x, y in spline([(-0.5, 0.0), (-0.5, 0.5), (-0.36, 0.92), (0, 1.08), (0.36, 0.92), (0.5, 0.5), (0.5, 0.0)], 10)], 0.15, steel())
    o = [sh, box(1.62, 1.26, 0.74, gold(), (0, -0.5, 0), 0.24), slab(move(rrect(0.6, 0.44, 0.2), 0, -0.5), gold2(), 0.02, 0.03, 0.37)]
    o += [slab(circle(0.17, 32, 0, -0.38), navy(), 0.03, 0.03, 0.43), plate([(-0.07, -0.4), (0.07, -0.4), (0.13, -0.82), (-0.13, -0.82)], navy(), 0.03, 0.03, 0.43, 1)]
    return o, (6, -20, 0)


def i_shop():
    b = [box(1.7, 1.55, 0.86, C("ff3f7f", 0.24), (0, -0.35, 0), 0.2), box(1.76, 0.2, 0.92, C("d11f63", 0.26), (0, 0.36, 0), 0.08)]
    for z in (0.3, -0.3):
        b.append(tube([(x, y, z) for x, y in spline([(-0.42, 0.3), (-0.42, 0.72), (-0.24, 1.0), (0.24, 1.0), (0.42, 0.72), (0.42, 0.3)], 8)], 0.075, C("ffc52e", 0.2, 0.3)))
    b.append(at(gem("25b8ff", "8fe9ff"), (0, -0.42, 0.46), (0, 0, 0), 0.44))
    return b, (10, -24, 4)


def i_cur_credits():
    o = []
    d = lathe(spline([(0.001, 0.14), (0.74, 0.14), (0.8, 0.24), (0.94, 0.25), (1.02, 0.14), (1.02, -0.14), (0.94, -0.25), (0.001, -0.25)]), gold())
    e = lathe([(0.001, 0.16), (0.76, 0.16), (0.765, 0.1)], C("ff9d0a", 0.22, 0.3))
    for x in (d, e):
        x.rotation_euler = (H, 0, 0)
        o.append(x)
    o.append(puff(star(5, 0.6, 0.33), C("fff0a8", 0.18, 0.2), 0.2, 2, 0.12))
    return o, (-16, 24, 0)


def i_cur_tokens():
    pts = []
    k = 0.72
    # quebra-cabeça: dois encaixes para fora (cima, direita) e dois para dentro
    def edge(a, b, out):
        ax, ay = a
        bx, by = b
        L = math.hypot(bx - ax, by - ay)
        tx, ty = (bx - ax) / L, (by - ay) / L
        nx, ny = ty * out, -tx * out
        prof = [(0.0, 0), (0.18, 0), (0.36, 0), (0.41, 0.03), (0.40, 0.09), (0.36, 0.16), (0.37, 0.24), (0.43, 0.3), (0.5, 0.32), (0.57, 0.3), (0.63, 0.24), (0.64, 0.16), (0.6, 0.09), (0.59, 0.03), (0.64, 0), (0.82, 0)]
        return [(ax + tx * L * t + nx * L * h, ay + ty * L * t + ny * L * h) for t, h in prof]
    q = [(-k, k), (k, k), (k, -k), (-k, -k)]
    # sentido horário: normal (ty, -tx) aponta para a esquerda do percurso = fora
    pts = edge(q[0], q[1], -1) + edge(q[1], q[2], -1) + edge(q[2], q[3], 1) + edge(q[3], q[0], 1)
    o = [plate(pts, C("ff8a1a", 0.2), 0.14, 0.09, 0, 1)]
    h = at(helmet("f7f9ff", "ff4438"), (0.02, 0.0, 0.42), (4, -14, 0), 0.5)
    return o + [h], (-14, 18, 6)


def i_cur_diamonds():
    return gem("16a8ff", "7fe6ff"), (-8, 12, 0)


def place(n, disc, rim, dark):
    return medal(C(disc, 0.22, 0.25), C(rim, 0.2, 0.35), "3b6dff", "f7f9ff", [text(str(n), 1.15, C(dark, 0.3), (0, 0.02, 0.26), 0.05, 0.03)]), (-10, 14, 0)


def i_place_1():
    return place(1, "ffb21a", "ffd24a", "7a3a00")


def i_place_2():
    return place(2, "b9c6e2", "e8eefb", "3a466e")


def i_place_3():
    return place(3, "e07a35", "ffa766", "5e2408")


def i_sports_medal():
    return medal(C("ffb21a", 0.22, 0.25), C("ffd24a", 0.2, 0.35), "ff3f6e", "f7f9ff", [puff(star(5, 0.5, 0.27), white(), 0.14, 2, 0.24)]), (-10, 14, 0)


def i_check():
    d = lathe(spline([(0.001, 0.2), (0.7, 0.2), (0.94, 0.1), (1.0, -0.04), (0.92, -0.2), (0.001, -0.22)]), C("22cf6a", 0.2))
    d.rotation_euler = (H, 0, 0)
    c = tube([(-0.5, 0.0, 0.3), (-0.16, -0.36, 0.3), (0.52, 0.42, 0.3)], 0.17, white())
    for p in ((-0.5, 0.0, 0.3), (-0.16, -0.36, 0.3), (0.52, 0.42, 0.3)):
        ball(0.17, p, white())
    balls = [x for x in bpy.data.objects if x.type == "MESH" and x is not d and x.parent is None]
    return [d, c] + balls, (-10, 14, 0)


def i_collision():
    o = [puff(star(9, 1.12, 0.66, 80), C("ff3d2e", 0.22, 0, 1, 0.2), 0.3, 2, 0), puff(star(9, 0.8, 0.5, 98), C("ff9a1f", 0.22, 0, 1, 0.4), 0.22, 2, 0.2), puff(star(8, 0.5, 0.3, 90), glow("fff2a0", 0.95), 0.18, 2, 0.4)]
    for x, y, r, c in ((1.0, 0.86, 0.13, "ffc52e"), (-1.06, 0.72, 0.1, "ff9a1f"), (0.96, -0.9, 0.1, "ff9a1f")):
        o.append(ball(r, (x, y, 0.1), C(c, 0.2, 0, 1, 0.3)))
    return o, (0, 0, 0)


def i_comet():
    def tail(w0, l, m, z):
        a = [(-0.0, w0), (0.6, w0 * 0.96), (l * 0.6, w0 * 0.72), (l, w0 * 0.42), (l * 0.8, w0 * 0.12), (l * 0.98, -w0 * 0.3), (l * 0.62, -w0 * 0.5), (0.5, -w0 * 0.96), (0, -w0)]
        return puff(a, m, 0.24, 2, z, c=(0.3, 0))
    t = [tail(0.6, 2.1, C("3a7bff", 0.22, 0, 1, 0.35), -0.1), tail(0.4, 1.5, C("62e0ff", 0.22, 0, 1, 0.6), 0.12), ball(0.66, (0, 0, 0.12), C("ffb52e", 0.2)), torus(0.4, 0.06, (-0.12, 0.1, 0.6), (0.2, -0.2, 0), C("e87a00", 0.3))]
    t.append(ball(0.12, (0.26, -0.28, 0.64), C("e87a00", 0.3)))
    return [at(t, (0, 0, 0), (0, 0, 42))], (0, 0, 0)


def i_crown():
    return crown(), (6, -14, -6)


def i_curve():
    """Seta gorda fazendo a curva sobre um pedaço de pista."""
    pts = [(1.0 * math.cos(math.radians(a)) + 0.0, 1.0 * math.sin(math.radians(a))) for a in range(214, 20, -8)]
    base = tube([(x, y, 0) for x, y in pts], 0.32, C("16c46a", 0.2))
    e = pts[-1]
    a = 20 - 90 + 6
    h = slab(soft(move([(-0.12, 0.92), (0.98, 0), (-0.12, -0.92)], e[0], e[1], 1.0, a), 0.28), C("16c46a", 0.2), 0.2, 0.12, 0)
    line = tube([(x, y, 0.3) for x, y in pts[2:-1]], 0.09, C("baffd6", 0.25, 0, 1, 0.4))
    tail = ball(0.32, (pts[0][0], pts[0][1], 0), C("16c46a", 0.2))
    return [base, h, line, tail], (-8, 10, 0)


def i_overtake():
    o = []
    ch = [(-0.62, 0.95), (-0.1, 0.95), (0.72, 0), (-0.1, -0.95), (-0.62, -0.95), (0.16, 0)]
    for i, (x, c, k) in enumerate(((-0.82, "2a66ff", 0.8), (0.0, "18a6ff", 0.95), (0.92, "57e4ff", 1.12))):
        o.append(slab(soft(move(ch, x, 0, k), 0.2), C(c, 0.2, 0, 1, 0.1 + 0.12 * i), 0.13, 0.1, 0.08 * i))
    return o, (0, -10, 0)


def i_fire():
    return flame(), (0, 0, 0)


def i_glowing_star():
    r = [plate(move([(-0.1, 1.0), (0.1, 1.0), (0.17, 1.42), (-0.17, 1.42)], 0, 0, 1, 72 * i + 36), C("c15bff", 0.2, 0, 1, 0.35), 0.06, 0.07, 0, 2) for i in range(5)]
    return r + [puff(star(5, 1.15, 0.62), gold(), 0.42, 2), puff(star(5, 0.62, 0.33), C("fff3b0", 0.2, 0, 1, 0.35), 0.16, 2, 0.32)], (0, 0, 0)


def i_bolt():
    b = [(0.42, 1.3), (-0.12, 1.3), (-0.86, -0.12), (-0.1, -0.12), (-0.42, -1.34), (0.96, 0.4), (0.2, 0.4)]
    return [slab(soft(b, 0.24), C("ffbe14", 0.18, 0.15, 1, 0.14), 0.2, 0.12, 0), slab(soft(move(P.scaled(b, 0.56, 0, 0.0), -0.02, 0.02), 0.12), C("fff0a0", 0.2, 0, 1, 0.45), 0.05, 0.05, 0.31)], (-6, 16, -4)


def i_package():
    o = [box(1.7, 1.3, 1.3, C("4a4fe8", 0.24), (0, -0.28, 0), 0.16), box(1.82, 0.46, 1.42, C("6d74ff", 0.22), (0, 0.5, 0), 0.16)]
    for x in (-0.56, 0.56):
        o += [box(0.24, 1.36, 1.38, gold(), (x, -0.28, 0), 0.06), box(0.26, 0.52, 1.5, gold(), (x, 0.5, 0), 0.08)]
    o += [slab(rrect(0.27, 0.32, 0.12), gold(), 0.06, 0.05, 0.74), ball(0.13, (0, 0.24, 0.84), glow("5ff0ff", 0.7))]
    o[-2].location.y = 0.22
    return o, (22, -28, 0)


def i_rocket():
    return [at(rocket(), (0, 0, 0), (0, 0, -42))], (0, 0, 0)


def shield_pts(k=1.0):
    r = [(0, 1.06), (0.42, 0.92), (0.92, 0.82), (0.96, 0.2), (0.78, -0.42), (0.4, -0.88), (0, -1.16)]
    return [(x * k, y * k) for x, y in r + [(-x, y) for x, y in reversed(r[1:-1])]]


def i_shield():
    return [plate(shield_pts(1.0), steel(), 0.13, 0.11, 0, 2), puff(shield_pts(0.8), C("1f86ff", 0.18), 0.22, 2, 0.16, back=False), puff(move(star(5, 0.4, 0.22), 0, 0.02), gold(), 0.14, 2, 0.36)], (-8, 16, 0)


def i_sparkles():
    s = lambda k: [(0, 1.0 * k), (0.25 * k, 0.25 * k), (1.0 * k, 0), (0.25 * k, -0.25 * k), (0, -1.0 * k), (-0.25 * k, -0.25 * k), (-1.0 * k, 0), (-0.25 * k, 0.25 * k)]
    return [puff(move(s(1.0), -0.2, -0.16), C("ffcf2e", 0.18, 0, 1, 0.3), 0.34, 2), puff(move(s(0.52), 0.78, 0.72), C("ff6ac8", 0.18, 0, 1, 0.3), 0.2, 2, 0.05), puff(move(s(0.4), 0.8, -0.78), C("5fe4ff", 0.18, 0, 1, 0.3), 0.17, 2, 0.05)], (0, 0, 0)


def i_star():
    return [puff(star(5, 1.1, 0.62), C("ffc61f", 0.18, 0.12, 1, 0.08), 0.44, 2)], (-8, 12, 6)


def i_stopwatch():
    d = lathe(spline([(0.001, 0.26), (0.78, 0.26), (0.98, 0.2), (1.04, 0), (0.98, -0.2), (0.001, -0.26)]), C("2f8bff", 0.2))
    f = lathe([(0.001, 0.29), (0.76, 0.29), (0.77, 0.2)], white())
    for x in (d, f):
        x.rotation_euler = (H, 0, 0)
    o = [d, f, box(0.42, 0.3, 0.36, C("ffc52e", 0.2, 0.3), (0, 1.14, 0), 0.08), at([box(0.3, 0.26, 0.3, C("ff4438", 0.2), (0, 1.16, 0), 0.08)], (0, 0, 0), (0, 0, -42))]
    for i in range(12):
        a = math.radians(30 * i)
        o.append(ball(0.055 if i % 3 else 0.085, (0.6 * math.cos(a), 0.6 * math.sin(a), 0.28), navy()))
    o += [tube([(0, 0, 0.34), (0.3, 0.4, 0.34)], 0.07, C("ff4438", 0.2)), tube([(0, 0, 0.34), (-0.06, 0.34, 0.34)], 0.07, navy()), ball(0.12, (0, 0, 0.36), navy())]
    return o, (-8, 14, 0)


def i_television():
    o = [box(2.2, 1.56, 0.7, C("ff8a1a", 0.22), (0, -0.12, 0), 0.26), slab(move(rrect(0.86, 0.56, 0.16), 0, -0.12), navy(), 0.03, 0.04, 0.35), slab(move(rrect(0.77, 0.47, 0.12), 0, -0.12), C("8a3dff", 0.12, 0, 1, 0.3), 0.03, 0.04, 0.39)]
    o.append(slab(soft(move([(-0.3, 0.4), (0.44, 0), (-0.3, -0.4)], 0, -0.12), 0.16), white(), 0.04, 0.05, 0.5))
    for s in (-1, 1):
        o += [tube([(0, 0.6, 0), (s * 0.46, 1.18, 0)], 0.06, steel()), ball(0.13, (s * 0.48, 1.2, 0), C("ff4438", 0.2)), box(0.32, 0.22, 0.4, C("d85c00", 0.3), (s * 0.62, -0.96, 0), 0.08)]
    return o, (6, -18, 0)


def i_warning():
    t = [(0, 1.12), (1.2, -0.92), (-1.2, -0.92)]
    return [plate(t, C("ff7a14", 0.2), 0.16, 0.12, 0, 3), plate(P.scaled(t, 0.74, 0, -0.26), C("ffc52e", 0.2, 0, 1, 0.15), 0.04, 0.05, 0.27, 3),
            plate([(-0.13, 0.4), (0.13, 0.4), (0.08, -0.26), (-0.08, -0.26)], navy(), 0.05, 0.05, 0.36, 2), ball(0.12, (0, -0.5, 0.4), navy())], (-6, 12, 0)


def i_gift():
    o = [box(1.66, 1.3, 1.4, C("ff4fa0", 0.24), (0, -0.46, 0), 0.14), box(1.86, 0.4, 1.6, C("ff74b8", 0.22), (0, 0.24, 0), 0.12)]
    g = gold()
    o += [box(0.4, 1.34, 1.46, g, (0, -0.46, 0), 0.05), box(0.42, 0.46, 1.68, g, (0, 0.24, 0), 0.08), box(1.72, 1.34, 0.4, g, (0, -0.46, 0), 0.05), box(1.94, 0.46, 0.42, g, (0, 0.24, 0), 0.08)]
    for s in (-1, 1):
        t = torus(0.34, 0.13, (s * 0.42, 0.72, 0), (0, 0, 0), g)
        t.scale = (1.15, 0.78, 1.5)
        t.rotation_euler = (0, 0, s * 0.42)
        o.append(t)
    o.append(ball(0.2, (0, 0.56, 0), g))
    return o, (20, -28, 0)


LEAGUES = {  # base, claro, aro, gema
    "bronze": ("a8541f", "b85a22", "f0975a", "ffe0bd"), "prata": ("6f7fa8", "7d90bd", "dde6f8", "ffffff"), "ouro": ("d97a00", "f08a00", "ffd23d", "fff6c4"),
    "platina": ("0f8f8a", "0fa39a", "9af0e2", "f2fffd"), "diamante": ("1259e0", "1a6dff", "86dcff", "f2fcff"), "elite": ("6a1fd6", "7a2cf0", "cf97ff", "ffe0fb"),
    "campeao": ("c4122e", "ff3d4f", "ffc52e", "fff2b0")}


def i_hand():
    """Luva apontando (o dedo que toca, no tutorial)."""
    w, k = C("f7f9ff", 0.3), C("ff8a1a", 0.22)
    o = [tube([(-0.3, 0.1, 0.1), (-0.3, 0.7, 0.12), (-0.3, 1.18, 0.1)], 0.235, w), ball(0.235, (-0.3, 1.2, 0.1), w)]   # indicador esticado
    for i, (x, y) in enumerate([(0.1, 0.3), (0.42, 0.22), (0.7, 0.06)]):                                              # dedos dobrados
        o += [tube([(x, y - 0.3, 0.2), (x, y, 0.3)], 0.2 - 0.015 * i, w), ball(0.2 - 0.015 * i, (x, y + 0.02, 0.3), w), ball(0.19 - 0.015 * i, (x, y - 0.32, 0.2), w)]
    palm = ball(1.0, (0.18, -0.36, 0.0), w)
    palm.scale = (0.7, 0.66, 0.34)
    o += [palm, tube([(-0.2, -0.5, 0.2), (-0.56, -0.2, 0.28), (-0.74, 0.12, 0.26)], 0.2, w), ball(0.2, (-0.75, 0.14, 0.26), w)]
    cuff = lathe(spline([(0.001, 0.2), (0.5, 0.2), (0.62, 0.12), (0.66, 0.0), (0.62, -0.12), (0.5, -0.2), (0.001, -0.2)]), k)
    cuff.scale = (1.0, 0.6, 1.0)
    cuff.location = (0.2, -1.0, 0.0)
    cuff.rotation_euler = (H, 0, 0)
    return [at(o + [cuff], (0, 0, 0), (0, 0, 22))], (-14, -10, 0)


def league(name):
    """Emblema da liga: escudo na cor da liga; asas, estrelas e coroa entram conforme a liga sobe."""
    base, light, rim, jewel = LEAGUES[name]
    n = list(LEAGUES).index(name)
    m = 0.3 if name in ("bronze", "prata", "ouro", "campeao") else 0.1
    o = [plate(shield_pts(1.0), C(rim, 0.2, m), 0.13, 0.11, 0, 2), puff(shield_pts(0.8), C(light, 0.2, m * 0.6), 0.18, 2, 0.16, back=False)]
    # setas de patente no escudo
    ch = [(-0.42, -0.14), (0, 0.2), (0.42, -0.14), (0.42, -0.4), (0, -0.06), (-0.42, -0.4)]
    if n < 3:
        for i in range(n + 1):
            o.append(plate(soft(move(ch, 0, 0.04 + 0.3 * n / 2 - 0.32 * i, 0.92), 0.09), C(jewel, 0.2, 0, 1, 0.2), 0.04, 0.045, 0.36, 0))
    elif n < 6:
        o.append(puff(move(star(5, 0.5, 0.28), 0, 0.04), C(jewel, 0.18, 0, 1, 0.25), 0.18, 2, 0.32))
    else:
        o.append(puff(move(star(5, 0.56, 0.31), 0, -0.02), gold(), 0.2, 2, 0.32))
    # asas
    for k in range(max(0, min(3, n - 1)) if n >= 2 else 0):
        L = 1.0 - 0.2 * k
        w = [(0.7, 0.56 - 0.4 * k), (0.95 + 0.62 * L, 0.98 - 0.42 * k), (0.95 + 0.72 * L, 0.74 - 0.42 * k), (0.72, 0.1 - 0.36 * k)]
        for s in (1, -1):
            o.append(plate([(s * x, y) for x, y in w], C(rim if k % 2 == 0 else light, 0.22, m), 0.05, 0.07, -0.1 - 0.05 * k, 2))
    if n >= 5:
        o.append(at(crown(), (0, 1.2, 0.06), (0, 0, 0), 0.5 if n == 6 else 0.4))
    return o, (-6, 10, 0)


ICONS = {"hangar": i_hangar, "pilots": i_pilots, "leagues": i_leagues, "cosmos_prix": i_cosmos_prix, "flag": i_flag, "pass": i_pass, "missions": i_missions,
         "circuits": i_circuits, "settings": i_settings, "lock": i_lock, "shop": i_shop, "cur_credits": i_cur_credits, "cur_tokens": i_cur_tokens, "cur_diamonds": i_cur_diamonds,
         "place_1": i_place_1, "place_2": i_place_2, "place_3": i_place_3, "medal": i_sports_medal, "check": i_check, "collision": i_collision, "comet": i_comet, "crown": i_crown,
         "curve": i_curve, "overtake": i_overtake, "fire": i_fire, "glowing_star": i_glowing_star, "bolt": i_bolt, "package": i_package, "rocket": i_rocket, "shield": i_shield,
         "sparkles": i_sparkles, "star": i_star, "stopwatch": i_stopwatch, "television": i_television, "warning": i_warning, "gift": i_gift, "hand": i_hand}
for _n in LEAGUES:
    ICONS["league_" + _n] = (lambda q: (lambda: league(q)))(_n)


def render(name, out, px, samples):
    sc = P.scene(px)
    _m.clear()
    sc.cycles.samples = samples
    sc.render.threads_mode, sc.render.threads = "FIXED", int(os.environ.get("THREADS", "2"))
    obs, rot = ICONS[name]()
    root = bpy.data.objects.new("root", None)
    sc.collection.objects.link(root)
    for o in obs:
        o.parent = root
    root.rotation_euler = tuple(math.radians(a) for a in rot)
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("c", cam)
    sc.collection.objects.link(co)
    co.location = (0, 0, 14)
    sc.camera = co
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    xs, ys = [], []
    for o in bpy.data.objects:
        if o.type in ("MESH", "CURVE", "FONT"):
            ev = o.evaluated_get(dg)
            me = ev.to_mesh()
            for v in me.vertices:
                p = ev.matrix_world @ v.co
                xs.append(p.x)
                ys.append(p.y)
            ev.to_mesh_clear()
    w = max(max(xs) - min(xs), max(ys) - min(ys))
    cam.ortho_scale = w * 1.13
    c = Vector(((max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2, 0))
    co.location.x, co.location.y = c.x, c.y
    k = w * w
    P.area(c + Vector((-0.8, 1.25, 1.6)) * w, w * 0.9, 62 * k, (1.0, 0.98, 0.94), c)   # chave: alto, à esquerda
    P.area(c + Vector((1.35, 0.3, -0.8)) * w, w * 0.8, 95 * k, (0.7, 0.84, 1.0), c)     # recorte azulado
    P.area(c + Vector((0.2, -1.5, 0.9)) * w, w * 1.2, 16 * k, (1.0, 0.72, 0.9), c)      # rebatida quente embaixo
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    out, px = os.path.abspath(a[0]), int(a[1]) if len(a) > 1 else 512
    os.makedirs(out, exist_ok=True)
    for n in a[2:] or list(ICONS):
        render(n, os.path.join(out, n + ".png"), px, int(os.environ.get("SAMPLES", "40")))
        print("RENDERED", n, flush=True)
