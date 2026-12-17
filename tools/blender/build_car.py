"""Gera o monoposto original do APEX RUSH 3D em peças modulares (GLB).

Uso (Blender como módulo Python):
    python tools/blender/build_car.py assets/models/car

Saída — cinco variantes visuais por categoria (tier 0..4, ligadas aos níveis das peças):
    chassis_<t>.glb  carroceria (monocoque, bico, sidepods, assoalho, halo, piloto, suspensão)
    engine_<t>.glb   cobertura do motor (airbox, barbatana, escapamentos, entradas de ar)
    wheel_<t>.glb    roda completa (pneu + aro + disco), eixo ao longo de X, centrada na origem
    fwing_<t>.glb    asa dianteira
    rwing_<t>.glb    asa traseira

Coordenadas no Blender: +Y é a frente do carro, +Z para cima; a origem fica no chão,
no meio do entre-eixos. O exportador glTF converte para Y para cima / frente -Z (Godot).
Materiais com nomes fixos que o jogo recolore: Paint, Paint2, Carbon, Tire, Rim, Chrome,
Visor, Helmet, Glow.
"""
import math
import os
import sys

import bpy  # noqa: E402 (bpy precisa vir antes de bmesh)
import bmesh
from mathutils import Vector

OUT = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "assets/models/car"
os.makedirs(OUT, exist_ok=True)

FRONT_AXLE = 1.78
REAR_AXLE = -1.62
TRACK_F = 0.80  # meia bitola (centro do pneu)
TRACK_R = 0.78
WHEEL_R_F = 0.355
WHEEL_R_R = 0.37


# ───────────────────────────── utilidades ─────────────────────────────

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()


MATS = {}
MAT_DEF = {
    "Paint": ((0.85, 0.08, 0.05, 1), 0.55, 0.22),
    "Paint2": ((0.95, 0.95, 0.95, 1), 0.35, 0.3),
    "Carbon": ((0.035, 0.037, 0.042, 1), 0.3, 0.42),
    "Tire": ((0.03, 0.03, 0.032, 1), 0.0, 0.82),
    "Rim": ((0.55, 0.56, 0.6, 1), 0.9, 0.25),
    "Chrome": ((0.85, 0.85, 0.88, 1), 1.0, 0.12),
    "Visor": ((0.05, 0.08, 0.12, 1), 0.6, 0.06),
    "Helmet": ((0.95, 0.85, 0.1, 1), 0.2, 0.3),
    "Glow": ((1.0, 0.45, 0.1, 1), 0.0, 0.4),
    "Brake": ((0.25, 0.22, 0.2, 1), 0.7, 0.5),
}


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
    if name == "Glow":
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


def smooth(ob, subdiv=0, angle=40):
    if subdiv:
        md = ob.modifiers.new("sub", "SUBSURF")
        md.levels = subdiv
        md.render_levels = subdiv
    for p in ob.data.polygons:
        p.use_smooth = True
    try:
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.shade_auto_smooth(angle=math.radians(angle))
        ob.select_set(False)
    except Exception:
        pass
    return ob


def bevel(ob, width=0.01, segs=2):
    md = ob.modifiers.new("bev", "BEVEL")
    md.width = width
    md.segments = segs
    md.limit_method = "ANGLE"
    return ob


def superellipse(hw, z0, z1, n=2.6, seg=28, flat_bottom=0.0):
    """Seção transversal (lista de (x, z)) com base levemente achatada."""
    pts = []
    zc = (z0 + z1) / 2
    hh = (z1 - z0) / 2
    for i in range(seg):
        a = 2 * math.pi * i / seg
        c, s = math.cos(a), math.sin(a)
        x = hw * math.copysign(abs(c) ** (2 / n), c)
        z = zc + hh * math.copysign(abs(s) ** (2 / n), s)
        if s < 0 and flat_bottom:
            z = zc + (z - zc) * (1 - flat_bottom) - hh * flat_bottom
        pts.append((x, z))
    return pts


def loft(name, stations, seg=28, n=2.6, mat_of=None, cap=True, xoff=0.0, flat_bottom=0.35):
    """stations: lista de (y, meia-largura, z_base, z_topo). mat_of(y, x, z) -> índice do material."""
    bm = bmesh.new()
    rings = []
    for (y, hw, z0, z1) in stations:
        ring = [bm.verts.new((xoff + x, y, z)) for (x, z) in superellipse(hw, z0, z1, n, seg, flat_bottom)]
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            f = bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap:
        for ring, rev in ((rings[0], False), (rings[-1], True)):
            c = sum((v.co for v in ring), Vector()) / len(ring)
            cv = bm.verts.new(c)
            for i in range(seg):
                j = (i + 1) % seg
                tri = (ring[i], ring[j], cv) if not rev else (ring[j], ring[i], cv)
                bm.faces.new(tri)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if mat_of:
        for f in bm.faces:
            c = f.calc_center_median()
            f.material_index = mat_of(c.y, c.x, c.z)
    return bm


def box(name, size, loc, mats=("Carbon",), rot=(0, 0, 0), bev=0.01):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    ob = new_obj(name, bm, mats)
    ob.location = loc
    ob.rotation_euler = rot
    if bev:
        bevel(ob, bev, 2)
    return ob


def tube(name, pts, r, m="Carbon", res=6):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 1
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for p, c in zip(sp.points, pts):
        p.co = (c[0], c[1], c[2], 1)
    ob = bpy.data.objects.new(name, cu)
    bpy.context.collection.objects.link(ob)
    cu.materials.append(mat(m))
    return ob


def airfoil(name, span, chord, thick, loc, aoa=0.0, m="Carbon", seg=10, taper=1.0):
    """Perfil aerodinâmico extrudado em X (envergadura)."""
    bm = bmesh.new()
    prof = []
    for i in range(seg + 1):
        t = i / seg
        # NACA-like: espessura máxima a 30% da corda
        yt = 5 * thick * (0.2969 * math.sqrt(t) - 0.126 * t - 0.3516 * t * t + 0.2843 * t ** 3 - 0.1015 * t ** 4)
        prof.append((t, yt))
    upper = [(c, z) for c, z in prof]
    lower = [(c, -z * 0.55) for c, z in reversed(prof[1:-1])]
    loop = upper + lower
    rings = []
    for sx in (-span / 2, span / 2):
        ring = []
        for c, z in loop:
            k = taper if sx > 0 else 1.0
            cy = -c * chord * k
            ring.append(bm.verts.new((sx, cy, z * chord)))
        rings.append(ring)
    n = len(loop)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj(name, bm, [m])
    ob.location = loc
    ob.rotation_euler = (math.radians(aoa), 0, 0)
    smooth(ob, 0, 50)
    return ob


def plate(name, w, h, d, loc, m="Carbon", rot=(0, 0, 0)):
    return box(name, (w, h, d), loc, (m,), rot, bev=min(w, h, d) * 0.3)


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    real = []
    for o in objs:
        if o.type == "CURVE":
            bpy.context.view_layer.objects.active = o
            o.select_set(True)
            bpy.ops.object.convert(target="MESH")
            o = bpy.context.view_layer.objects.active
            o.select_set(False)
        real.append(o)
    for o in real:
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        for md in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=md.name)
        o.select_set(False)
    for o in real:
        o.select_set(True)
    bpy.context.view_layer.objects.active = real[0]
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


# ───────────────────────────── carroceria ─────────────────────────────

CHASSIS = [
    # tier: (bico mais fino/baixo, largura sidepod, undercut, barbatana de livery, detalhes)
    dict(nose=1.0, pod_w=0.2, pod_h=0.4, undercut=0.0, pod_len=1.0),
    dict(nose=0.92, pod_w=0.195, pod_h=0.41, undercut=0.25, pod_len=1.05),
    dict(nose=0.86, pod_w=0.19, pod_h=0.42, undercut=0.45, pod_len=1.1),
    dict(nose=0.8, pod_w=0.185, pod_h=0.43, undercut=0.6, pod_len=1.15),
    dict(nose=0.74, pod_w=0.18, pod_h=0.44, undercut=0.75, pod_len=1.2),
]


def build_chassis(t):
    p = CHASSIS[t]
    nz = p["nose"]
    st = [
        (2.92, 0.06, 0.15 * nz + 0.03, 0.24 * nz + 0.04),
        (2.62, 0.1, 0.13, 0.28 * nz + 0.06),
        (2.25, 0.14, 0.11, 0.36),
        (1.85, 0.18, 0.09, 0.43),
        (1.35, 0.24, 0.075, 0.51),
        (0.95, 0.29, 0.07, 0.55),
        (0.45, 0.31, 0.07, 0.54),
        (0.0, 0.32, 0.07, 0.58),
        (-0.55, 0.3, 0.08, 0.62),
        (-1.05, 0.24, 0.1, 0.55),
        (-1.55, 0.17, 0.14, 0.44),
        (-2.0, 0.12, 0.18, 0.36),
        (-2.25, 0.09, 0.2, 0.32),
    ]

    def mat_body(y, x, z):
        # faixa central no topo do bico e da tampa traseira = Paint2 (livery)
        if z > 0.2 and abs(x) < 0.05 and y > 1.0:
            return 1
        if z < 0.12:
            return 2  # base em carbono
        return 0

    parts = []
    body = new_obj("body", loft("body", st, 32, 2.4, mat_body, flat_bottom=0.5), ["Paint", "Paint2", "Carbon"])
    parts.append(smooth(body, 1, 35))
    # sidepods (um de cada lado), com undercut crescente por tier
    for s in (-1, 1):
        L = p["pod_len"]
        uc = p["undercut"]
        pod = [
            (0.95, p["pod_w"] * 0.85, 0.12 + 0.06 * uc, p["pod_h"] - 0.02),
            (0.75, p["pod_w"], 0.10 + 0.08 * uc, p["pod_h"]),
            (0.2, p["pod_w"] * 1.02, 0.09 + 0.06 * uc, p["pod_h"] - 0.01),
            (-0.4 * L, p["pod_w"] * 0.85, 0.1 + 0.03 * uc, p["pod_h"] - 0.08),
            (-0.95 * L, p["pod_w"] * 0.45, 0.12, 0.3),
            (-1.25 * L, p["pod_w"] * 0.2, 0.14, 0.22),
        ]

        def mat_pod(y, x, z, s=s):
            if y > 0.9:
                return 2  # boca da entrada de ar
            if z > p["pod_h"] - 0.06 and y < 0.6:
                return 1
            return 0

        ob = new_obj(f"pod{s}", loft(f"pod{s}", pod, 24, 2.8, mat_pod, xoff=s * (0.3 + p["pod_w"] * 0.55), flat_bottom=0.3),
                     ["Paint", "Paint2", "Carbon"])
        parts.append(smooth(ob, 1, 35))
        # entrada de ar escura (recuo)
        parts.append(box(f"inlet{s}", (p["pod_w"] * 1.3, 0.04, p["pod_h"] * 0.5), (s * (0.3 + p["pod_w"] * 0.55), 0.97, p["pod_h"] * 0.62), ("Carbon",), bev=0.015))
    # assoalho com bordas e difusor
    parts.append(box("floor", (1.45, 2.9, 0.035), (0, -0.25, 0.055), ("Carbon",), bev=0.01))
    for s in (-1, 1):
        parts.append(box(f"floorEdge{s}", (0.04, 2.5, 0.06), (s * 0.72, -0.25, 0.08), ("Carbon",), bev=0.01))
    for i in range(4):
        x = -0.36 + i * 0.24
        parts.append(box(f"diff{i}", (0.02, 0.5, 0.18), (x, -1.9, 0.14), ("Carbon",), (math.radians(-14), 0, 0), bev=0.005))
    # cockpit (borda + piloto + halo)
    rim = loft("cockpitRim", [(1.12, 0.22, 0.48, 0.6), (0.8, 0.27, 0.48, 0.64), (0.35, 0.25, 0.48, 0.63), (0.15, 0.16, 0.5, 0.6)], 20, 2.2, lambda y, x, z: 0, cap=True)
    parts.append(smooth(new_obj("cockpit", rim, ["Carbon"]), 1))
    helmet = bmesh.new()
    bmesh.ops.create_uvsphere(helmet, u_segments=20, v_segments=14, radius=0.13)
    for v in helmet.verts:
        v.co.y *= 1.12
    hob = new_obj("helmet", helmet, ["Helmet", "Visor"])
    for f in hob.data.polygons:
        c = f.center
        if c.y > 0.05 and -0.03 < c.z < 0.06:
            f.material_index = 1
    hob.location = (0, 0.55, 0.69)
    parts.append(smooth(hob))
    parts.append(tube("halo", [(-0.27, 0.3, 0.6), (-0.26, 0.55, 0.78), (-0.15, 0.82, 0.83), (0, 0.9, 0.84), (0.15, 0.82, 0.83), (0.26, 0.55, 0.78), (0.27, 0.3, 0.6)], 0.025, "Carbon"))
    parts.append(tube("haloPillar", [(0, 0.9, 0.84), (0, 1.12, 0.58)], 0.03, "Carbon"))
    # retrovisores
    for s in (-1, 1):
        parts.append(tube(f"mirrorArm{s}", [(s * 0.3, 1.05, 0.56), (s * 0.43, 1.05, 0.66)], 0.012, "Carbon"))
        parts.append(box(f"mirror{s}", (0.13, 0.04, 0.06), (s * 0.46, 1.05, 0.68), ("Paint",), bev=0.012))
    # suspensão (braços em carbono até as rodas)
    for (ay, tw, r) in ((FRONT_AXLE, TRACK_F, WHEEL_R_F), (REAR_AXLE, TRACK_R, WHEEL_R_R)):
        for s in (-1, 1):
            hub = (s * (tw - 0.12), ay, r)
            for dy, z in ((0.22, 0.2), (-0.22, 0.2), (0.18, 0.4), (-0.18, 0.4)):
                parts.append(tube(f"arm{ay}{s}{dy}{z}", [(s * 0.2, ay + dy, z), (hub[0], hub[1], hub[2] + (z - 0.3) * 0.6)], 0.014, "Carbon"))
    # luz de chuva traseira
    parts.append(box("rainlight", (0.12, 0.03, 0.05), (0, -2.27, 0.3), ("Glow",), bev=0.005))
    # número/patch Paint2 no bico
    parts.append(box("noseBadge", (0.12, 0.2, 0.01), (0, 2.05, 0.452), ("Paint2",), (math.radians(-9), 0, 0), bev=0.004))
    return join(parts, f"chassis_{t}")


# ───────────────────────────── motor / tampa ─────────────────────────────

def build_engine(t):
    parts = []
    hb = 0.95 + 0.04 * t  # altura do airbox
    st = [
        (0.42, 0.11, 0.55, 0.75),
        (0.2, 0.16, 0.5, hb),
        (-0.15, 0.17, 0.5, hb - 0.04),
        (-0.6, 0.15, 0.5, 0.82),
        (-1.1, 0.1, 0.45, 0.66),
        (-1.6, 0.06, 0.38, 0.5),
    ]

    def m(y, x, z):
        return 1 if z > hb - 0.08 and y < 0.1 else 0

    cover = new_obj("cover", loft("cover", st, 24, 2.3, m, flat_bottom=0.6), ["Paint", "Paint2"])
    parts.append(smooth(cover, 1, 35))
    # boca do airbox
    parts.append(box("intake", (0.16 + 0.02 * t, 0.05, 0.13), (0, 0.33, hb - 0.12), ("Carbon",), bev=0.02))
    # barbatana (tiers 1+)
    if t >= 1:
        fin = bmesh.new()
        h = 0.12 + 0.05 * t
        vs = [fin.verts.new(v) for v in ((-0.006, -0.1, hb - 0.03), (-0.006, -1.55, 0.5), (-0.006, -1.55, 0.5 + h), (-0.006, -0.5, hb + 0.02))]
        vs2 = [fin.verts.new((0.006, v.co.y, v.co.z)) for v in vs]
        fin.faces.new(vs)
        fin.faces.new(list(reversed(vs2)))
        for i in range(4):
            j = (i + 1) % 4
            fin.faces.new((vs[i], vs2[i], vs2[j], vs[j]))
        bmesh.ops.recalc_face_normals(fin, faces=fin.faces)
        parts.append(new_obj("fin", fin, ["Paint2"]))
    # escapamentos
    n_ex = 1 if t < 2 else 2 if t < 4 else 3
    for i in range(n_ex):
        x = (i - (n_ex - 1) / 2) * 0.09
        parts.append(tube(f"ex{i}", [(x, -2.0, 0.45), (x, -2.32, 0.45)], 0.035 + 0.004 * t, "Chrome"))
        parts.append(tube(f"exg{i}", [(x, -2.31, 0.45), (x, -2.33, 0.45)], 0.026 + 0.004 * t, "Glow"))
    # entradas de ar laterais / guelras (tiers 2+)
    if t >= 2:
        for s in (-1, 1):
            for k in range(t):
                parts.append(box(f"gill{s}{k}", (0.012, 0.12, 0.025), (s * 0.14, -0.7 - k * 0.09, 0.72 - k * 0.03), ("Carbon",), bev=0.004))
    # tier 3+: bocal cromado e anel luminoso no airbox; tier 4: aletas turbo brilhantes
    if t >= 3:
        parts.append(tube("intakeRing", [(-0.1, 0.36, hb - 0.12), (0.1, 0.36, hb - 0.12)], 0.012, "Chrome"))
        parts.append(box("glowStrip", (0.02, 0.6, 0.012), (0, -0.4, hb - 0.0), ("Glow",), (math.radians(-6), 0, 0), bev=0.004))
    if t >= 4:
        for s in (-1, 1):
            parts.append(box(f"turboVent{s}", (0.03, 0.22, 0.05), (s * 0.16, -1.05, 0.62), ("Glow",), bev=0.01))
    return join(parts, f"engine_{t}")


# ───────────────────────────── rodas ─────────────────────────────

def lathe(name, profile, seg, mats_fn=None, mats=("Tire",)):
    """Revolve um perfil (r, x) em torno do eixo X."""
    bm = bmesh.new()
    rings = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        ring = [bm.verts.new((x, r * math.cos(a), r * math.sin(a))) for (r, x) in profile]
        rings.append(ring)
    n = len(profile)
    for i in range(seg):
        a, b = rings[i], rings[(i + 1) % seg]
        for k in range(n - 1):
            f = bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
            if mats_fn:
                f.material_index = mats_fn(k)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_obj(name, bm, list(mats))


WHEEL_TIER = [
    dict(spokes=5, rim="Rim", deep=0.04, band=False),
    dict(spokes=7, rim="Rim", deep=0.05, band=True),
    dict(spokes=10, rim="Carbon", deep=0.06, band=True),
    dict(spokes=12, rim="Chrome", deep=0.06, band=True),
    dict(spokes=14, rim="Chrome", deep=0.07, band=True, glow=True),
]


def build_wheel(t, r=0.36, w=0.36):
    p = WHEEL_TIER[t]
    parts = []
    hw = w / 2
    ri = r * 0.64  # raio do aro
    # pneu com ombros arredondados; faixa colorida lateral (Paint2) nos tiers com band
    prof = [(ri, -hw + 0.01), (r - 0.085, -hw + 0.002), (r - 0.07, -hw), (r - 0.05, -hw), (r - 0.012, -hw + 0.015), (r, -hw + 0.05),
            (r, hw - 0.05), (r - 0.012, hw - 0.015), (r - 0.05, hw), (r - 0.07, hw), (r - 0.085, hw - 0.002), (ri, hw - 0.01)]
    # faixa fina colorida no flanco (Paint2) a partir do tier 1
    band = lambda k: 1 if p["band"] and k in (1, 9) else 0
    tire = lathe("tire", prof, 40, band, ("Tire", "Paint2"))
    parts.append(smooth(tire, 0, 50))
    # aro (taça) e cubo
    rim_prof = [(ri, hw - 0.01), (ri * 0.96, hw - 0.02), (ri * 0.96, -hw + 0.02), (ri, -hw + 0.01)]
    parts.append(smooth(lathe("barrel", rim_prof, 32, None, (p["rim"],)), 0, 50))
    face_x = hw - p["deep"]
    disc = [(0.06, face_x + 0.02), (0.06, face_x), (ri * 0.95, face_x - 0.01)]
    parts.append(smooth(lathe("face", disc, 32, None, (p["rim"],)), 0, 50))
    for i in range(p["spokes"]):
        a = 2 * math.pi * i / p["spokes"]
        c, s = math.cos(a), math.sin(a)
        parts.append(tube(f"spoke{i}", [(face_x + 0.01, 0.05 * c, 0.05 * s), (face_x - 0.005, ri * 0.93 * c, ri * 0.93 * s)], 0.011 + 0.002 * (5 - min(t, 4)) * 0.5, p["rim"]))
    parts.append(tube("nut", [(face_x + 0.03, 0, 0), (face_x + 0.06, 0, 0)], 0.035, "Chrome"))
    # disco de freio visível por trás dos raios
    parts.append(tube("brake", [(-0.02, 0, 0), (0.02, 0, 0)], ri * 0.8, "Glow" if p.get("glow") else "Brake"))
    return join(parts, f"wheel_{t}")


# ───────────────────────────── asas ─────────────────────────────

def build_fwing(t):
    parts = []
    span = 1.72 + 0.04 * t
    y0 = 2.62 + 0.02 * t
    n_el = 2 + min(t, 3)
    for i in range(n_el):
        parts.append(airfoil(f"fe{i}", span - i * 0.1, 0.26 - i * 0.03, 0.1, (0, y0 - i * 0.16, 0.08 + i * 0.045), aoa=-6 - i * 6, m="Paint" if i == n_el - 1 else "Carbon"))
    for s in (-1, 1):
        ep = bmesh.new()
        h = 0.2 + 0.03 * t
        L = 0.62 + 0.04 * t
        vs = [ep.verts.new(v) for v in ((0, y0 + 0.12, 0.05), (0, y0 - L, 0.05), (0, y0 - L, 0.05 + h), (0, y0 - 0.1, 0.05 + h * 0.7))]
        vs2 = [ep.verts.new((0.012, v.co.y, v.co.z)) for v in vs]
        ep.faces.new(vs)
        ep.faces.new(list(reversed(vs2)))
        for i in range(4):
            j = (i + 1) % 4
            ep.faces.new((vs[i], vs2[i], vs2[j], vs[j]))
        bmesh.ops.recalc_face_normals(ep, faces=ep.faces)
        o = new_obj(f"ep{s}", ep, ["Paint2" if t >= 2 else "Carbon"])
        o.location = (s * span / 2 - (0.012 if s > 0 else 0), 0, 0)
        parts.append(o)
    # pilares até o bico
    for s in (-1, 1):
        parts.append(box(f"pyl{s}", (0.015, 0.22, 0.12), (s * 0.06, y0 - 0.12, 0.17), ("Carbon",), bev=0.004))
    if t >= 4:
        parts.append(box("fwGlow", (span * 0.9, 0.012, 0.012), (0, y0 + 0.02, 0.1), ("Glow",), bev=0.003))
    return join(parts, f"fwing_{t}")


def build_rwing(t):
    parts = []
    span = 0.92 + 0.03 * t
    y0 = -2.05 - 0.02 * t
    z0 = 0.8 + 0.03 * t
    parts.append(airfoil("main", span, 0.3 + 0.02 * t, 0.12, (0, y0, z0), aoa=-10, m="Paint"))
    n_flap = 1 if t < 2 else 2
    for i in range(n_flap):
        parts.append(airfoil(f"flap{i}", span, 0.16, 0.1, (0, y0 - 0.22 - i * 0.1, z0 + 0.09 + i * 0.08), aoa=-26 - i * 10, m="Carbon" if i == 0 else "Paint2"))
    for s in (-1, 1):
        parts.append(plate(f"rep{s}", 0.018, 0.46, 0.3 + 0.025 * t, (s * (span / 2 + 0.009), y0 - 0.12, z0 + 0.02), "Paint2" if t >= 1 else "Carbon"))
    # pilar central (tier >= 3: "pescoço de cisne" duplo)
    if t >= 3:
        for s in (-1, 1):
            parts.append(tube(f"swan{s}", [(s * 0.05, -1.9, 0.36), (s * 0.05, -2.0, z0 + 0.08), (s * 0.05, y0 - 0.1, z0 + 0.1)], 0.018, "Carbon"))
    else:
        parts.append(box("pylon", (0.03, 0.18, z0 - 0.3), (0, y0 + 0.05, (z0 + 0.3) / 2), ("Carbon",), bev=0.006))
    # asa de viga inferior (tier >= 2)
    if t >= 2:
        parts.append(airfoil("beam", span * 0.7, 0.16, 0.1, (0, y0 + 0.05, 0.42), aoa=-8, m="Carbon"))
    if t >= 4:
        parts.append(box("rwGlow", (span * 0.95, 0.012, 0.012), (0, y0 + 0.01, z0 + 0.02), ("Glow",), bev=0.003))
    return join(parts, f"rwing_{t}")


# ───────────────────────────── pré-visualização ─────────────────────────────

def preview(path, tier, cam_loc=(4.6, -5.2, 2.6)):
    """Monta o carro completo e renderiza com Cycles (só para revisão)."""
    reset()
    objs = [build_chassis(tier), build_engine(tier), build_fwing(tier), build_rwing(tier)]
    w = build_wheel(tier)
    for (y, x, r, flip) in ((FRONT_AXLE, TRACK_F, WHEEL_R_F, False), (REAR_AXLE, TRACK_R, WHEEL_R_R, False)):
        for s in (-1, 1):
            c = w.copy()
            c.data = w.data
            bpy.context.collection.objects.link(c)
            c.location = (s * x, y, r)
            c.scale = (s, r / 0.36, r / 0.36)
    bpy.data.objects.remove(w)
    scn = bpy.context.scene
    scn.render.engine = "CYCLES"
    scn.cycles.samples = 24
    scn.cycles.device = "CPU"
    scn.render.resolution_x, scn.render.resolution_y = 960, 600
    bpy.ops.object.light_add(type="SUN", location=(3, 3, 6))
    bpy.context.object.data.energy = 4
    bpy.context.object.rotation_euler = (math.radians(40), math.radians(20), math.radians(30))
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.55, 0.62, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.8
    scn.world = world
    bpy.ops.mesh.primitive_plane_add(size=30)
    bpy.ops.object.camera_add(location=cam_loc)
    cam = bpy.context.object
    d = Vector((0, 0.1, 0.35)) - cam.location
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 40
    scn.camera = cam
    scn.render.filepath = path
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    if "--preview" in sys.argv:
        i = sys.argv.index("--preview")
        preview(sys.argv[i + 1], int(sys.argv[i + 2]), tuple(float(v) for v in sys.argv[i + 3].split(',')) if len(sys.argv) > i + 3 else (4.6, -5.2, 2.6))
        sys.exit(0)
    for t in range(5):
        for fn, nm in ((build_chassis, "chassis"), (build_engine, "engine"), (build_fwing, "fwing"), (build_rwing, "rwing"), (build_wheel, "wheel")):
            reset()
            ob = fn(t)
            export(ob, os.path.join(OUT, f"{nm}_{t}.glb"))
