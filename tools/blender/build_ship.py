"""Gera a nave original do COSMO RACERS em peças modulares (GLB), estilo cartoon arredondado.

Uso (Blender como módulo Python):
    python tools/blender/build_ship.py assets/models/ship
    python tools/blender/build_ship.py --preview /tmp/ship.png <tier>

Saída — cinco variantes visuais por categoria (tier 0..4, ligadas aos níveis das peças):
    hull_<t>.glb      casco (fuselagem, cabine de vidro, capacete do piloto)
    thruster_<t>.glb  propulsores traseiros (bocais com brilho)
    wings_<t>.glb     asas
    shield_<t>.glb    emissores do escudo defletor (energia ciano)
    reactor_<t>.glb   reator (núcleo de energia)

Coordenadas no Blender: +Y é a frente, +Z para cima; a origem fica sob o centro da nave
(base do casco em z=0). O exportador glTF converte para Y para cima / frente -Z (Godot).
Materiais com nomes fixos que o jogo substitui por materiais cartoon: Paint, Paint2, Dark,
Metal, Glass, Helmet, Visor, Glow, Energy.
"""
import math
import os
import sys

import bpy  # noqa: E402 (bpy precisa vir antes de bmesh)
import bmesh
from mathutils import Vector, Matrix

OUT = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") and "--preview" not in sys.argv else "assets/models/ship"

MATS = {}
MAT_DEF = {
    "Paint": ((0.9, 0.2, 0.25, 1), 0.1, 0.35),
    "Paint2": ((0.98, 0.96, 0.92, 1), 0.1, 0.35),
    "Dark": ((0.12, 0.13, 0.2, 1), 0.2, 0.5),
    "Metal": ((0.7, 0.74, 0.82, 1), 0.7, 0.3),
    "Glass": ((0.45, 0.85, 1.0, 1), 0.0, 0.05),
    "Helmet": ((1.0, 0.85, 0.2, 1), 0.1, 0.3),
    "Visor": ((0.08, 0.1, 0.2, 1), 0.5, 0.1),
    "Glow": ((1.0, 0.6, 0.15, 1), 0.0, 0.4),
    "Energy": ((0.3, 0.95, 1.0, 1), 0.0, 0.4),
}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()


def mat(name):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    col, metal, rough = MAT_DEF[name]
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = col
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    if name in ("Glow", "Energy"):
        bsdf.inputs["Emission Color"].default_value = col
        bsdf.inputs["Emission Strength"].default_value = 3.0
    MATS[name] = m
    return m


def new_obj(name, bm, mats):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    for mn in mats:
        me.materials.append(mat(mn))
    return ob


def smooth(ob, subdiv=0):
    if subdiv:
        md = ob.modifiers.new("sub", "SUBSURF")
        md.levels = subdiv
        md.render_levels = subdiv
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def bevel(ob, width=0.02, segs=2):
    md = ob.modifiers.new("bev", "BEVEL")
    md.width = width
    md.segments = segs
    md.limit_method = "ANGLE"
    return ob


def section(hw, z0, z1, n=2.4, seg=24):
    pts = []
    zc, hh = (z0 + z1) / 2, (z1 - z0) / 2
    for i in range(seg):
        a = 2 * math.pi * i / seg
        c, s = math.cos(a), math.sin(a)
        pts.append((hw * math.copysign(abs(c) ** (2 / n), c), zc + hh * math.copysign(abs(s) ** (2 / n), s)))
    return pts


def loft(stations, seg=24, n=2.4, mat_of=None, xoff=0.0):
    """stations: (y, meia-largura, z_base, z_topo). Extremidades fechadas em ponta arredondada."""
    bm = bmesh.new()
    rings = []
    for (y, hw, z0, z1) in stations:
        rings.append([bm.verts.new((xoff + x, y, z)) for (x, z) in section(max(hw, 0.004), z0, z1, n, seg)])
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((a[i], a[j], b[j], b[i]))
    for ring, rev in ((rings[0], False), (rings[-1], True)):
        c = sum((v.co for v in ring), Vector()) / len(ring)
        cv = bm.verts.new(c)
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((ring[i], ring[j], cv) if not rev else (ring[j], ring[i], cv))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if mat_of:
        for f in bm.faces:
            c = f.calc_center_median()
            f.material_index = mat_of(c.x, c.y, c.z)
    return bm


def sphere(name, r, loc, m, scale=(1, 1, 1), seg=20, rings=12):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r)
    for v in bm.verts:
        v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
    ob = new_obj(name, bm, [m] if isinstance(m, str) else m)
    ob.location = loc
    return smooth(ob)


def cyl(name, r, depth, loc, m, axis="Y", seg=20, r2=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=depth)
    rot = {"Y": Matrix.Rotation(math.radians(90), 4, "X"), "X": Matrix.Rotation(math.radians(90), 4, "Y"), "Z": Matrix.Identity(4)}[axis]
    bmesh.ops.transform(bm, matrix=rot, verts=bm.verts)
    ob = new_obj(name, bm, [m] if isinstance(m, str) else m)
    ob.location = loc
    return smooth(bevel(ob, min(r, depth) * 0.12, 2))


def torus(name, R, r, loc, m, rot=(0, 0, 0), seg=40):
    bm = bmesh.new()
    verts = []
    sides = 10
    for i in range(seg):
        a = 2 * math.pi * i / seg
        ring = []
        for j in range(sides):
            b = 2 * math.pi * j / sides
            x = (R + r * math.cos(b)) * math.cos(a)
            y = (R + r * math.cos(b)) * math.sin(a)
            z = r * math.sin(b)
            ring.append(bm.verts.new((x, y, z)))
        verts.append(ring)
    for i in range(seg):
        for j in range(sides):
            a, b = verts[i], verts[(i + 1) % seg]
            bm.faces.new((a[j], b[j], b[(j + 1) % sides], a[(j + 1) % sides]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj(name, bm, [m])
    ob.location = loc
    ob.rotation_euler = rot
    return smooth(ob)


def slab(name, outline, thick, z, m, subdiv=1):
    """Placa plana (asas/aletas) a partir de um contorno (x, y), extrudada em Z e arredondada."""
    bm = bmesh.new()
    top = [bm.verts.new((x, y, z + thick / 2)) for (x, y) in outline]
    bot = [bm.verts.new((x, y, z - thick / 2)) for (x, y) in outline]
    bm.faces.new(top)
    bm.faces.new(list(reversed(bot)))
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((top[i], bot[i], bot[j], top[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj(name, bm, [m] if isinstance(m, str) else m)
    bevel(ob, thick * 0.45, 2)
    return smooth(ob, subdiv)


def fin(name, pts_yz, thick, x, m):
    """Aleta vertical (contorno no plano YZ)."""
    bm = bmesh.new()
    a = [bm.verts.new((x - thick / 2, y, z)) for (y, z) in pts_yz]
    b = [bm.verts.new((x + thick / 2, y, z)) for (y, z) in pts_yz]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    n = len(pts_yz)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj(name, bm, [m])
    bevel(ob, thick * 0.45, 2)
    return smooth(ob, 1)


def mirror_x(ob):
    md = ob.modifiers.new("mir", "MIRROR")
    md.use_axis[0] = True
    return ob


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        for md in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=md.name)
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return ob


def export(ob, path):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_texcoords=True, export_normals=True)
    print("ok", path)


# ───────────────────────────── casco ─────────────────────────────
# Fuselagem gordinha (cartoon) com cabine de vidro, piloto de capacete e listras.

HULL = [
    dict(len=3.7, w=0.66, h=0.78, nose=0.55, stripe=False, fin=0, strake=False, trim=False),
    dict(len=4.0, w=0.66, h=0.78, nose=0.45, stripe=True, fin=0, strake=False, trim=False),
    dict(len=4.2, w=0.64, h=0.76, nose=0.35, stripe=True, fin=1, strake=True, trim=False),
    dict(len=4.4, w=0.66, h=0.76, nose=0.28, stripe=True, fin=1, strake=True, trim=True),
    dict(len=4.6, w=0.7, h=0.8, nose=0.22, stripe=True, fin=2, strake=True, trim=True),
]


def build_hull(t):
    p = HULL[t]
    L, W, H = p["len"], p["w"], p["h"]
    y0 = -L * 0.45
    y1 = L * 0.55
    st = []
    n = 14
    for i in range(n + 1):
        u = i / n
        y = y0 + (y1 - y0) * u
        # perfil: traseira arredondada, corpo cheio, bico afinando (mais pontudo nos tiers altos)
        if u < 0.12:
            k = math.sin(u / 0.12 * math.pi / 2) * 0.85 + 0.15
        elif u > 0.6:
            v = (u - 0.6) / 0.4
            k = max(0.02, (1 - v ** (1.2 + (1 - p["nose"]) * 1.6)) ** 0.7)
        else:
            k = 1.0
        hw = W * k
        z0 = 0.12 + (1 - k) * 0.18
        z1 = 0.12 + H * (0.55 + 0.45 * k) if u <= 0.6 else 0.12 + H * (0.35 + 0.65 * k)
        st.append((y, hw, z0, max(z0 + 0.03, z1)))

    def mo(x, y, z):
        if z < 0.2:
            return 2  # Dark (barriga)
        if p["stripe"] and abs(x) < 0.13 and z > 0.5:
            return 1  # Paint2 (listra central)
        if p["trim"] and 0.32 < z < 0.4:
            return 1
        return 0

    bm = loft(st, seg=28, n=2.3, mat_of=mo)
    hull = new_obj("hull", bm, ["Paint", "Paint2", "Dark"])
    smooth(hull, 1)
    objs = [hull]
    # cabine de vidro + piloto (capacete com viseira)
    cy = L * 0.06
    objs.append(sphere("canopy", 0.5, (0, cy, 0.62 + H * 0.2), "Glass", scale=(0.95, 1.55, 0.78), seg=24, rings=14))
    objs.append(sphere("helmet", 0.27, (0, cy - 0.05, 0.78 + H * 0.2), "Helmet", seg=18, rings=12))
    objs.append(sphere("visor", 0.2, (0, cy + 0.12, 0.8 + H * 0.2), "Visor", scale=(1.05, 0.7, 0.6), seg=16, rings=10))
    # anel da cabine
    objs.append(torus("rim", 0.66, 0.06, (0, cy, 0.56 + H * 0.2), "Paint2" if t >= 1 else "Metal", rot=(0, 0, 0)))
    objs[-1].scale = (0.82, 1.4, 1.0)
    if p["fin"] >= 1:
        objs.append(fin("fin", [(y0 + 0.25, 0.85), (y0 + 0.95, 0.85), (y0 + 0.4, 1.55 + 0.1 * t), (y0 + 0.1, 1.5 + 0.1 * t)], 0.07, 0.0, "Paint2"))
    if p["fin"] >= 2:
        for s in (-1, 1):
            objs.append(fin(f"fin{s}", [(y0 + 0.35, 0.8), (y0 + 0.9, 0.8), (y0 + 0.5, 1.3), (y0 + 0.3, 1.28)], 0.06, s * 0.42, "Paint"))
            objs[-1].rotation_euler = (0, math.radians(-14 * s), 0)
    if p["strake"]:
        for s in (-1, 1):
            objs.append(sphere(f"intake{s}", 0.18, (s * (W - 0.02), y1 * 0.2, 0.42), "Paint2", scale=(0.7, 2.2, 0.8), seg=14, rings=8))
            objs.append(sphere(f"intakeD{s}", 0.11, (s * (W + 0.02), y1 * 0.2 + 0.32, 0.42), "Dark", scale=(0.6, 0.6, 0.7), seg=12, rings=6))
    if p["trim"]:
        objs.append(sphere("nosetip", 0.12, (0, y1 - 0.08, 0.3 + 0.08), "Paint2", scale=(1, 1.3, 0.8), seg=14, rings=8))
    return join(objs, "Hull")


# ───────────────────────────── propulsores ─────────────────────────────

def nozzle(name, r, length, x, y, z, housing="Paint"):
    parts = []
    parts.append(cyl(name + "_h", r, length, (x, y + length / 2, z), housing, "Y", 20, r * 0.82))
    parts.append(torus(name + "_r", r * 0.92, r * 0.16, (x, y, z), "Metal", rot=(math.radians(90), 0, 0)))
    parts.append(cyl(name + "_g", r * 0.78, 0.06, (x, y - 0.01, z), "Glow", "Y", 18))
    return parts


THR = [
    [(0.0, 0.34, 0.45)],
    [(-0.32, 0.27, 0.42), (0.32, 0.27, 0.42)],
    [(-0.36, 0.33, 0.42), (0.36, 0.33, 0.42)],
    [(0.0, 0.36, 0.5), (-0.5, 0.26, 0.36), (0.5, 0.26, 0.36)],
    [(-0.28, 0.32, 0.55), (0.28, 0.32, 0.55), (-0.66, 0.24, 0.32), (0.66, 0.24, 0.32)],
]


def build_thruster(t):
    L = HULL[t]["len"]
    yb = -L * 0.45 - 0.12
    objs = []
    for (x, r, z) in THR[t]:
        objs += nozzle(f"n{x}", r, 0.75 + 0.1 * t, x, yb, z, "Paint" if t % 2 == 0 else "Paint2")
    if t >= 2:
        # carenagem ligando os bocais
        objs.append(sphere("cowl", 0.5, (0, yb + 0.55, 0.42), "Dark", scale=(1.1 + 0.15 * t, 0.9, 0.6), seg=18, rings=10))
    if t >= 4:
        for s in (-1, 1):
            objs.append(fin(f"tf{s}", [(yb + 0.1, 0.2), (yb + 0.8, 0.2), (yb + 0.35, -0.2), (yb + 0.05, -0.18)], 0.05, s * 0.66, "Paint2"))
    return join(objs, "Thruster")


# ───────────────────────────── asas ─────────────────────────────

def wing_outline(root_x, span, root_c, tip_c, sweep, y_mid):
    """Contorno de uma asa direita (x>0), arredondado na ponta."""
    tip_x = root_x + span
    pts = [(root_x, y_mid + root_c / 2), (tip_x, y_mid - sweep + tip_c / 2),
           (tip_x + 0.06, y_mid - sweep), (tip_x, y_mid - sweep - tip_c / 2), (root_x, y_mid - root_c / 2)]
    return pts


WINGS = [
    dict(span=0.65, rc=1.1, tc=0.45, sweep=0.35, z=0.36, dihedral=4, double=False, pods=False),
    dict(span=0.85, rc=1.2, tc=0.42, sweep=0.55, z=0.36, dihedral=6, double=False, pods=False),
    dict(span=1.05, rc=1.5, tc=0.35, sweep=0.8, z=0.34, dihedral=5, double=False, pods=False),
    dict(span=1.0, rc=1.3, tc=0.38, sweep=0.7, z=0.3, dihedral=-4, double=True, pods=False),
    dict(span=1.25, rc=1.55, tc=0.4, sweep=0.75, z=0.34, dihedral=8, double=True, pods=True),
]


def build_wings(t):
    p = WINGS[t]
    W = HULL[t]["w"]
    objs = []
    rx = W * 0.75
    ym = -0.35
    for s in (1, -1):
        ol = wing_outline(rx, p["span"], p["rc"], p["tc"], p["sweep"], ym)
        if s < 0:
            ol = [(-x, y) for (x, y) in reversed(ol)]
        w = slab(f"w{s}", ol, 0.13, p["z"], ["Paint"])
        w.rotation_euler = (0, math.radians(-p["dihedral"] * s), 0)
        objs.append(w)
        # faixa clara na ponta
        tip = rx + p["span"]
        tol = [(tip - 0.3, ym - p["sweep"] + p["tc"] / 2 + 0.05), (tip + 0.07, ym - p["sweep"] + p["tc"] / 2 + 0.02),
               (tip + 0.07, ym - p["sweep"] - p["tc"] / 2 - 0.02), (tip - 0.3, ym - p["sweep"] - p["tc"] / 2 - 0.08)]
        if s < 0:
            tol = [(-x, y) for (x, y) in reversed(tol)]
        st = slab(f"wt{s}", tol, 0.15, p["z"], ["Paint2"], 0)
        st.rotation_euler = w.rotation_euler
        objs.append(st)
        if p["double"]:
            ol2 = wing_outline(rx * 0.9, p["span"] * 0.6, p["rc"] * 0.6, p["tc"] * 0.8, p["sweep"] * 0.6, ym + 0.75)
            if s < 0:
                ol2 = [(-x, y) for (x, y) in reversed(ol2)]
            w2 = slab(f"w2{s}", ol2, 0.1, p["z"] + 0.32, ["Paint2"])
            w2.rotation_euler = (0, math.radians(-10 * s), 0)
            objs.append(w2)
        if p["pods"]:
            objs.append(cyl(f"pod{s}", 0.13, 0.9, (s * (tip + 0.08), ym - p["sweep"], p["z"] + 0.1), "Dark", "Y", 14))
            objs.append(sphere(f"podg{s}", 0.11, (s * (tip + 0.08), ym - p["sweep"] - 0.47, p["z"] + 0.1), "Glow", seg=12, rings=8))
    return join(objs, "Wings")


# ───────────────────────────── escudo ─────────────────────────────

def build_shield(t):
    L = HULL[t]["len"]
    yb = -L * 0.45
    objs = []
    if t == 0:
        objs.append(cyl("ant", 0.03, 0.5, (0.2, yb + 0.6, 1.05), "Metal", "Z", 8))
        objs.append(sphere("orb", 0.09, (0.2, yb + 0.6, 1.32), "Energy", seg=12, rings=8))
    elif t == 1:
        for s in (-1, 1):
            objs.append(fin(f"sf{s}", [(yb + 0.3, 0.7), (yb + 0.9, 0.7), (yb + 0.55, 1.15), (yb + 0.4, 1.15)], 0.05, s * 0.38, "Metal"))
            objs.append(sphere(f"so{s}", 0.1, (s * 0.38, yb + 0.48, 1.2), "Energy", seg=12, rings=8))
    elif t == 2:
        objs.append(torus("halo", 0.62, 0.055, (0, yb + 0.15, 0.62), "Energy", rot=(math.radians(90), 0, 0)))
        for s in (-1, 1):
            objs.append(cyl(f"st{s}", 0.04, 0.45, (s * 0.5, yb + 0.35, 0.62), "Metal", "Y", 8))
    elif t == 3:
        for s in (-1, 1):
            objs.append(sphere(f"cap{s}", 0.17, (s * 0.72, -0.2, 0.62), "Metal", scale=(0.8, 2.6, 0.8), seg=14, rings=8))
            objs.append(torus(f"band{s}", 0.15, 0.035, (s * 0.72, -0.2, 0.62), "Energy", rot=(math.radians(90), 0, 0), seg=20))
            objs.append(torus(f"band2{s}", 0.13, 0.03, (s * 0.72, -0.55, 0.62), "Energy", rot=(math.radians(90), 0, 0), seg=20))
    else:
        objs.append(torus("halo", 0.7, 0.06, (0, yb + 0.1, 0.62), "Energy", rot=(math.radians(90), 0, 0)))
        objs.append(torus("halo2", 0.52, 0.045, (0, yb + 0.45, 0.62), "Energy", rot=(math.radians(90), 0, 0)))
        for s in (-1, 1):
            objs.append(sphere(f"o{s}", 0.11, (s * 0.7, yb + 0.1, 0.62), "Paint2", seg=12, rings=8))
    return join(objs, "Shield")


# ───────────────────────────── reator ─────────────────────────────

def build_reactor(t):
    L = HULL[t]["len"]
    H = HULL[t]["h"]
    y = -L * 0.2
    z = 0.12 + H * 0.98
    objs = []
    if t == 0:
        objs.append(sphere("dome", 0.26, (0, y, z), "Metal", scale=(1, 1.2, 0.55), seg=16, rings=8))
        objs.append(sphere("core", 0.1, (0, y, z + 0.12), "Energy", seg=12, rings=8))
    elif t == 1:
        objs.append(cyl("hous", 0.24, 0.3, (0, y, z + 0.08), "Metal", "Z", 18))
        objs.append(torus("band", 0.25, 0.04, (0, y, z + 0.1), "Energy", seg=24))
    elif t == 2:
        objs.append(cyl("base", 0.3, 0.12, (0, y, z), "Dark", "Z", 18))
        objs.append(sphere("core", 0.2, (0, y, z + 0.25), "Energy", seg=16, rings=10))
        for i in range(3):
            a = 2 * math.pi * i / 3
            objs.append(cyl(f"rib{i}", 0.03, 0.42, (math.cos(a) * 0.22, y + math.sin(a) * 0.22, z + 0.22), "Paint2", "Z", 8))
    elif t == 3:
        objs.append(cyl("base", 0.34, 0.16, (0, y, z), "Dark", "Z", 20))
        objs.append(sphere("core", 0.25, (0, y, z + 0.3), "Energy", seg=18, rings=10))
        objs.append(torus("ring", 0.32, 0.045, (0, y, z + 0.3), "Paint2", rot=(math.radians(70), 0, 0), seg=28))
        for s in (-1, 1):
            objs.append(fin(f"v{s}", [(y - 0.3, z), (y + 0.2, z), (y - 0.1, z + 0.3), (y - 0.3, z + 0.28)], 0.04, s * 0.3, "Metal"))
    else:
        objs.append(cyl("base", 0.36, 0.14, (0, y, z), "Dark", "Z", 20))
        objs.append(torus("ring", 0.36, 0.05, (0, y, z + 0.1), "Paint2", seg=28))
        # cristal (octaedro alongado)
        bm = bmesh.new()
        pts = [(0, 0, 0.42), (0, 0, -0.22), (0.2, 0, 0.1), (-0.2, 0, 0.1), (0, 0.2, 0.1), (0, -0.2, 0.1)]
        vs = [bm.verts.new(p) for p in pts]
        for a, b in ((2, 4), (4, 3), (3, 5), (5, 2)):
            bm.faces.new((vs[0], vs[a], vs[b]))
            bm.faces.new((vs[1], vs[b], vs[a]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        cr = new_obj("crystal", bm, ["Energy"])
        cr.location = (0, y, z + 0.42)
        objs.append(cr)
    return join(objs, "Reactor")


BUILDERS = (("hull", build_hull), ("thruster", build_thruster), ("wings", build_wings), ("shield", build_shield), ("reactor", build_reactor))


def preview(path, tier, icon=False):
    reset()
    for nm, fn in BUILDERS:
        fn(tier)
    scn = bpy.context.scene
    scn.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "CYCLES"
    if scn.render.engine == "CYCLES":
        scn.cycles.samples = 16
        scn.cycles.device = "CPU"
    scn.render.resolution_x, scn.render.resolution_y = 800, 560
    bpy.ops.object.light_add(type="SUN", location=(3, 3, 6))
    bpy.context.object.data.energy = 4
    bpy.context.object.rotation_euler = (math.radians(40), math.radians(20), math.radians(30))
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.25, 0.3, 0.5, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    scn.world = world
    if icon:
        # ícone: nave vindo em direção à câmera, fundo transparente, cores vivas
        for ob in bpy.data.objects:
            if ob.type == "MESH":
                for sl in ob.material_slots:
                    if sl.material and sl.material.name == "Paint":
                        sl.material.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.95, 0.12, 0.18, 1)
        scn.render.film_transparent = True
        scn.view_settings.view_transform = "Standard"
        scn.render.resolution_x, scn.render.resolution_y = 640, 640
        bpy.ops.object.camera_add(location=(3.2, 6.8, 3.3))
        cam = bpy.context.object
        d = Vector((0, -0.2, 0.55)) - cam.location
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = 50
        scn.camera = cam
        scn.render.filepath = path
        bpy.ops.render.render(write_still=True)
        return
    bpy.ops.object.camera_add(location=(5.0, -5.5, 3.4))
    cam = bpy.context.object
    d = Vector((0, 0, 0.5)) - cam.location
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 38
    scn.camera = cam
    scn.render.filepath = path
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    if "--preview" in sys.argv:
        i = sys.argv.index("--preview")
        preview(sys.argv[i + 1], int(sys.argv[i + 2]), "--icon" in sys.argv)
        sys.exit(0)
    os.makedirs(OUT, exist_ok=True)
    for t in range(5):
        for nm, fn in BUILDERS:
            reset()
            ob = fn(t)
            export(ob, os.path.join(OUT, f"{nm}_{t}.glb"))
