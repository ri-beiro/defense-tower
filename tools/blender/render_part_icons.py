"""Ícones das melhorias da nave: um por categoria e por nível (5 × 13), modelados em 3D.

Formas cheias e arredondadas, legíveis em 60 px. O modelo ganha peças a cada tier (1-2, 3-5, 6-8,
9-11, 12-13) e a cor é a do nível (igual a ShipStats.LEVEL_COLORS, a mesma pintura da nave). O
casco usa o próprio modelo da nave (assets/models/ship/hull_<tier>.glb).

Uso:  python tools/blender/render_part_icons.py -- <saida> [px] [cat[:nivel]...]
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CATS = ["thruster", "hull", "wings", "shield", "reactor"]
COLORS = ["98a3b4", "c6d2e4", "6ab8ff", "2f7bff", "2546c8", "45de8e", "13b56b", "0e9a8c",
          "bd8cff", "8a45ff", "d23cff", "ffc233", "ff7a1a"]
TIER_START = [1, 3, 6, 9, 12]


def tier(lv):
    return sum(1 for s in TIER_START if lv >= s) - 1


def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)


def mix(a, b, k):
    return tuple(x * (1 - k) + y * k for x, y in zip(a, b))


def scene(px):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 40
    if os.environ.get("THREADS"):
        sc.render.threads_mode, sc.render.threads = "FIXED", int(os.environ["THREADS"])
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 5
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = px
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("W")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    # estúdio: teto claro, horizonte com faixa de luz, chão escuro (reflexos bonitos na pintura)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sp = nt.nodes.new("ShaderNodeSeparateXYZ")
    rp = nt.nodes.new("ShaderNodeValToRGB")
    e = rp.color_ramp.elements
    e[0].position, e[0].color = 0.30, (0.05, 0.06, 0.12, 1)
    e[1].position, e[1].color = 0.95, (1.0, 1.0, 1.0, 1)
    for pos, c in ((0.5, 0.16), (0.58, 0.75), (0.68, 0.32)):
        n = rp.color_ramp.elements.new(pos)
        n.color = (c * 0.9, c * 0.96, c * 1.1, 1)
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = -1
    nt.links.new(tc.outputs["Generated"], sp.inputs[0])
    nt.links.new(sp.outputs["Z"], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], rp.inputs[0])
    nt.links.new(rp.outputs["Color"], nt.nodes["Background"].inputs[0])
    nt.nodes["Background"].inputs[1].default_value = 0.85
    return sc


def area(loc, size, energy, col, target):
    l = bpy.data.lights.new("a", "AREA")
    l.size, l.energy, l.color = size, energy, col
    o = bpy.data.objects.new("a", l)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (target - Vector(loc)).to_track_quat("-Z", "Y").to_euler()


def material(name, col, metal=0.0, rough=0.3, coat=0.6, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*col, 1)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    p.inputs["Coat Weight"].default_value = coat
    p.inputs["Coat Roughness"].default_value = 0.06
    if emit > 0:
        p.inputs["Emission Color"].default_value = (*col, 1)
        p.inputs["Emission Strength"].default_value = emit
    return m


def torus(R, r, loc, rot, m):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=72, minor_segments=14, location=loc, rotation=rot)
    o = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    o.data.materials.append(m)
    return o


def ball(r, loc, m):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=40, ring_count=20, location=loc)
    o = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    o.data.materials.append(m)
    return o


def smooth(o, bevel=0.0, seg=5):
    if bevel > 0:
        m = o.modifiers.new("b", "BEVEL")
        m.width, m.segments, m.limit_method = bevel, seg, "ANGLE"
        m.angle_limit = math.radians(35)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def lathe(prof, m, seg=72):
    """Gira o perfil [(raio, y)] em torno do eixo Y (curva suave entre os pontos)."""
    vs, fs = [], []
    n = len(prof)
    for r, y in prof:
        for i in range(seg):
            a = 2 * math.pi * i / seg
            vs.append((math.cos(a) * r, y, math.sin(a) * r))
    for j in range(n - 1):
        for i in range(seg):
            k = (i + 1) % seg
            fs.append((j * seg + i, (j + 1) * seg + i, (j + 1) * seg + k, j * seg + k))
    me = bpy.data.meshes.new("l")
    me.from_pydata(vs, [], fs)
    o = bpy.data.objects.new("l", me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(m)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    o.select_set(False)
    return smooth(o)


def spline(pts, k=8):
    """Catmull-Rom: passa pelos pontos sem quinas."""
    out = []
    n = len(pts)
    for i in range(n - 1):
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, n - 1)]
        for j in range(k):
            t = j / k
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
                             for a, b, c, d in zip(p0, p1, p2, p3)))
    out.append(pts[-1])
    return out


def plate(pts, m, thick=0.1, bevel=0.05, z=0.0, it=3):
    """Chapa grossa de contorno arredondado (Chaikin) com borda abaulada, no plano XY."""
    for _ in range(it):
        q = []
        for i, a in enumerate(pts):
            b = pts[(i + 1) % len(pts)]
            q += [(a[0] * 0.75 + b[0] * 0.25, a[1] * 0.75 + b[1] * 0.25), (a[0] * 0.25 + b[0] * 0.75, a[1] * 0.25 + b[1] * 0.75)]
        pts = q
    cu = bpy.data.curves.new("p", "CURVE")
    cu.dimensions, cu.fill_mode = "2D", "BOTH"
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        sp.points[i].co = (p[0], p[1], 0, 1)
    sp.use_cyclic_u = True
    cu.extrude, cu.bevel_depth, cu.bevel_resolution = thick, bevel, 5
    cu.offset = -bevel
    o = bpy.data.objects.new("p", cu)
    bpy.context.scene.collection.objects.link(o)
    o.location.z = z
    cu.materials.append(m)
    return o


def mirror(pts):
    return [(-x, y) for x, y in reversed(pts)]


def scaled(pts, k, cx=0.0, cy=0.0):
    return [(cx + (x - cx) * k, cy + (y - cy) * k) for x, y in pts]


# ───────────────────────── peças ─────────────────────────

def engine(M, k=1.0, x=0.0, y=0.0, z=0.0, rings=1, flame=1.0):
    """Motor-foguete: corpo gordinho, bocal metálico, garganta acesa e chama."""
    body = lathe(spline([(0.001, 0.98), (0.2, 0.95), (0.4, 0.8), (0.5, 0.52), (0.5, 0.2), (0.42, -0.02)]), M["Paint"])
    collar = lathe(spline([(0.36, 0.06), (0.47, 0.04), (0.5, -0.04), (0.46, -0.12), (0.34, -0.14)]), M["Metal"])
    bell = lathe(spline([(0.34, -0.1), (0.4, -0.2), (0.5, -0.34), (0.58, -0.5), (0.6, -0.56), (0.54, -0.57), (0.46, -0.42), (0.3, -0.2), (0.001, -0.14)]), M["Dark"])
    lip = torus(0.575, 0.045, (0, -0.55, 0), (math.pi / 2, 0, 0), M["Metal"])
    obs = [body, collar, bell, lip]
    fl = lathe(spline([(0.001, -0.2), (0.36, -0.36), (0.47, -0.56), (0.44, -0.74), (0.34, -0.96 * flame), (0.18, -1.12 * flame), (0.001, -1.17 * flame)]), M["Flame"])
    co = lathe(spline([(0.001, -0.2), (0.24, -0.4), (0.29, -0.62), (0.21, -0.82), (0.1, -0.92 * flame), (0.001, -0.95 * flame)]), M["Core"])
    co.location.z = 0.3
    obs += [fl, co]
    for i in range(rings):
        obs.append(torus(0.5 - 0.004 * i, 0.04, (0, 0.44 - 0.2 * i, 0), (math.pi / 2, 0, 0), M["Trim"] if i else M["Paint2"]))
    port = ball(0.13, (0, 0.62, 0.42), M["Glass"])
    port.scale = (1, 1, 0.6)
    obs.append(port)
    g = group(obs)
    g.location, g.scale = (x, y, z), (k,) * 3
    return g


def group(obs):
    g = bpy.data.objects.new("g", None)
    bpy.context.scene.collection.objects.link(g)
    for o in obs:
        o.parent = g
    return g


def thruster(t, sub, M):
    fin = [(0.36, 0.3), (0.62, 0.12), (0.98, -0.3), (0.98, -0.52), (0.72, -0.44), (0.4, -0.14)]
    if t == 0:
        g = [engine(M, 1.0)]
    elif t == 1:
        g = [engine(M, 1.0, rings=2)] + [plate(p, M["Paint2"], 0.05, 0.05) for p in (fin, mirror(fin))]
    elif t == 2:
        g = [engine(M, 0.86, -0.5, 0, rings=2), engine(M, 0.86, 0.5, 0, rings=2)]
    elif t == 3:
        g = [engine(M, 0.62, -0.84, -0.16, -0.15), engine(M, 0.62, 0.84, -0.16, -0.15), engine(M, 1.0, rings=3)]
    else:
        big = scaled(fin, 1.35)
        g = [plate(p, M["Paint2"], 0.05, 0.05, -0.3) for p in (big, mirror(big))]
        g += [engine(M, 0.66, -0.88, -0.1, -0.1, 2, 1.15), engine(M, 0.66, 0.88, -0.1, -0.1, 2, 1.15), engine(M, 1.05, rings=3, flame=1.15)]
    return g, (-24, -28, -30)


def wing(t, sub, M):
    a = [(0.02, 0.34), (0.5, 0.2), (1.12, -0.2), (1.3, -0.46), (1.08, -0.5), (0.6, -0.3), (0.02, -0.26)]
    g = []
    def pair(pts, m, thick, z):
        pts = [(x * 0.92, y * 1.45) for x, y in pts]
        for p in (pts, mirror(pts)):
            g.append(plate(p, m, thick, 0.055, z))
    if t >= 3:
        pair([(0.05, 0.62), (0.45, 0.58), (0.98, 0.32), (1.2, 0.06), (0.9, 0.06), (0.4, 0.2), (0.05, 0.2)], M["Paint2"], 0.04, -0.16)
    if t >= 2:
        pair([(0.05, -0.3), (0.4, -0.34), (0.82, -0.62), (0.96, -0.86), (0.7, -0.84), (0.3, -0.66), (0.05, -0.62)], M["Paint2"], 0.04, -0.12)
    pair(a, M["Paint"], 0.07, 0.0)
    # faixa clara acompanhando o bordo de ataque
    pair([(0.26, 0.14), (0.52, 0.09), (0.98, -0.22), (1.06, -0.32), (0.92, -0.32), (0.52, -0.06), (0.26, 0.0)], M["White"], 0.04, 0.07)
    for sx in (-1, 1):
        if t >= 1:
            pod = lathe(spline([(0.001, 0.34), (0.08, 0.28), (0.11, 0.05), (0.09, -0.2), (0.001, -0.26)]), M["Metal"])
            pod.location = (sx * 1.09, -0.5, 0.06)
            g.append(pod)
        g.append(ball(0.075 if t < 1 else 0.1, (sx * 1.09, -0.5 + (0.3 if t >= 1 else 0), 0.1), M["Energy"]))
        if t >= 4:
            wl = plate([(0, 0), (0.12, 0.42), (0.22, 0.42), (0.2, 0)], M["Paint"], 0.03, 0.03)
            wl.location = (sx * 1.1 - 0.1, -0.44, 0.12)
            g.append(wl)
    # nó central
    hub = lathe(spline([(0.001, 0.6), (0.13, 0.48), (0.22, 0.2), (0.22, -0.2), (0.16, -0.44), (0.001, -0.5)]), M["Metal"] if t < 4 else M["Paint2"])
    g.append(hub)
    gem = ball(0.13, (0, 0.06, 0.2), M["Energy"])
    gem.scale = (0.8, 1.5, 0.7)
    g.append(gem)
    return g, (-28, 14, 26)


def shield(t, sub, M):
    o = [(0, 0.98), (0.3, 0.9), (0.62, 0.78), (0.82, 0.74), (0.84, 0.2), (0.74, -0.3), (0.46, -0.72), (0, -1.05), (-0.46, -0.72), (-0.74, -0.3), (-0.84, 0.2), (-0.82, 0.74), (-0.62, 0.78), (-0.3, 0.9)]
    g = [plate(o, M["Metal"] if t < 4 else M["Paint2"], 0.1, 0.07, 0.0, 2), plate(scaled(o, 0.8, 0, -0.02), M["Paint"], 0.08, 0.06, 0.12, 2)]
    if t >= 1:
        # metade clara: dá volume e lê bem pequeno
        h = [(x, y) for x, y in scaled(o, 0.62, 0, -0.03) if x >= 0]
        g.append(plate([(0, 0.55)] + [p for p in h if 0 < p[0]] + [(0, -0.62)], M["Light"], 0.03, 0.03, 0.24, 1))
    if t >= 3:
        for sx in (-1, 1):
            for i, (ln, y) in enumerate(((0.66, 0.5), (0.56, 0.16), (0.42, -0.16))):
                pts = [(0.62, y - 0.02), (0.72 + ln * 0.5, y + 0.26), (0.7 + ln, y + 0.5), (0.74 + ln * 0.8, y + 0.1), (0.7, y - 0.3)]
                g.append(plate(pts if sx > 0 else mirror(pts), M["Metal"] if i % 2 else M["Paint2"], 0.04, 0.04, -0.1 - 0.02 * i, 2))
    star = []
    n, ro, ri = (4, 0.36, 0.13) if t < 2 else (5, 0.4, 0.19)
    for i in range(n * 2):
        a = math.pi / 2 + math.pi * i / n
        r = ro if i % 2 == 0 else ri
        star.append((math.cos(a) * r, math.sin(a) * r - 0.02))
    g.append(plate(star, M["White"] if t < 4 else M["Energy"], 0.05, 0.045, 0.3, 1))
    if t == 2 or t == 4:
        g.append(torus(1.0, 0.055, (0, -0.1, 0.12), (math.radians(66), 0.0, 0.3), M["Energy"]))
    if sub >= 2 and t < 4:
        g.append(torus(0.98, 0.05, (0, -0.1, 0.12), (math.radians(70), 0.0, -0.4), M["Energy"]))
    return g, (-10, -22, 0)


def reactor(t, sub, M):
    core = 0.42 + 0.03 * t
    g = [ball(core, (0, 0, 0), M["Energy"]), ball(core * 0.62, (0, 0, core * 0.6), M["Core"])]
    glass = lathe(spline([(0.001, 0.72), (0.4, 0.66), (0.62, 0.4), (0.68, 0), (0.62, -0.4), (0.4, -0.66), (0.001, -0.72)]), M["Clear"])
    g.append(glass)
    cap = spline([(0.001, 1.0), (0.3, 0.98), (0.52, 0.86), (0.62, 0.62), (0.56, 0.5), (0.36, 0.48), (0.001, 0.48)])
    g.append(lathe(cap, M["Paint"]))
    g.append(lathe([(r, -y) for r, y in cap], M["Paint"]))
    for sy in (1, -1):
        g.append(torus(0.6, 0.05, (0, 0.56 * sy, 0), (math.pi / 2, 0, 0), M["Metal"]))
        if t >= 1:
            g.append(lathe(spline([(0.001, 1.22 * sy), (0.15, 1.2 * sy), (0.2, 1.08 * sy), (0.2, 0.94 * sy)]), M["Metal"]))
    n = [3, 4, 4, 5, 6][t]
    for i in range(n):
        a = 2 * math.pi * (i + 0.25) / n
        bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.055, depth=1.1, location=(math.cos(a) * 0.68, 0, math.sin(a) * 0.68), rotation=(math.pi / 2, 0, 0))
        o = smooth(bpy.context.active_object)
        o.data.materials.append(M["Metal"] if t < 4 else M["Paint2"])
        g.append(o)
    for i in range(min(2, (1 if t >= 1 else 0) + (1 if t >= 3 or sub >= 2 else 0))):
        g.append(torus(0.9 + 0.07 * i, 0.05, (0, 0, 0), (math.radians([64, 118][i]), 0, math.radians([24, -28][i])), M["Energy"] if i == 0 else M["Metal"]))
    if t >= 4:
        for sy in (1, -1):
            g.append(torus(0.36, 0.05, (0, 0.96 * sy, 0), (math.pi / 2, 0, 0), M["Energy"]))
    return g, (22, -10, 16)


def hull(t, sub, M):
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets/models/ship", f"hull_{t}.glb"))
    obs = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in obs:
        o.parent = None
        for s in o.material_slots:
            s.material = M.get(s.material.name.split(".")[0] if s.material else "", M["Paint"])
    g = group(obs)
    g.scale = (0.5,) * 3
    # três quartos de frente, visto de cima: bico para baixo à direita
    az, el = math.radians(148), math.radians(36)
    d = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
    right = Vector((0, 0, 1)).cross(d).normalized()
    return [g], Matrix((right, d.cross(right), d))


BUILD = {"thruster": thruster, "hull": hull, "wings": wing, "shield": shield, "reactor": reactor}


def flame_mat(name, c0, c1, y0, y1, s):
    """Emissão em degradê ao longo do eixo Y do objeto."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    tc, sp, mr, rp = (nt.nodes.new(n) for n in ("ShaderNodeTexCoord", "ShaderNodeSeparateXYZ", "ShaderNodeMapRange", "ShaderNodeValToRGB"))
    mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = y1, y0
    rp.color_ramp.elements[0].color, rp.color_ramp.elements[1].color = (*c1, 1), (*c0, 1)
    nt.links.new(tc.outputs["Object"], sp.inputs[0])
    nt.links.new(sp.outputs["Y"], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], rp.inputs[0])
    nt.links.new(rp.outputs["Color"], p.inputs["Emission Color"])
    p.inputs["Base Color"].default_value = (0, 0, 0, 1)
    p.inputs["Emission Strength"].default_value = s
    p.inputs["Specular IOR Level"].default_value = 0.0
    return m


def render(cat, lv, out, px):
    sc = scene(px)
    t = tier(lv)
    sub = lv - TIER_START[t]
    base = lin(COLORS[lv - 1])
    W, K = (1, 1, 1), (0, 0, 0)
    M = {
        "Paint": material("Paint", base, metal=0.25 if lv >= 12 else 0.0, rough=0.22, coat=1.0),
        "Paint2": material("Paint2", lin("f3f5fb") if cat == "hull" else mix(base, K, 0.5), rough=0.28, coat=0.8),
        "Trim": material("Trim", mix(base, K, 0.6), rough=0.3),
        "Light": material("Light", mix(base, W, 0.3), rough=0.25, coat=1.0),
        "White": material("White", lin("eef2fb"), rough=0.3, coat=0.6),
        "Dark": material("Dark", lin("2b3252"), metal=0.6, rough=0.32),
        "Metal": material("Metal", lin("dfe6f4") if lv < 12 else lin("ffe3a0"), metal=1.0, rough=0.2),
        "Glass": material("Glass", lin("3cc4ff"), rough=0.04, coat=1.0, emit=0.2),
        "Helmet": material("Helmet", lin("ffcc33"), rough=0.2),
        "Visor": material("Visor", lin("141a34"), rough=0.05, coat=1.0),
        "Glow": material("Glow", mix(base, W, 0.35), rough=0.3, emit=0.9),
        "Energy": material("Energy", mix(base, lin("6ff2ff"), 0.45) if lv < 12 else lin("fff0a8"), rough=0.2, coat=1.0, emit=0.85),
        "Core": material("Core", mix(mix(base, lin("6ff2ff"), 0.4), W, 0.7), emit=1.0),
        "Flame": flame_mat("Flame", lin("ffb52e"), lin("ff4a12"), -0.4, -1.25, 1.0),
    }
    if cat == "thruster":
        M["Core"] = flame_mat("CoreF", lin("fffbe0"), lin("ffc63a"), -0.4, -1.0, 1.0)
        if lv >= 9:
            M["Flame"] = flame_mat("FlameB", lin("7fe9ff"), lin("2f6bff"), -0.4, -1.4, 1.0)
            M["Core"] = flame_mat("CoreB", lin("ffffff"), lin("9ff0ff"), -0.4, -1.0, 1.0)
    clear = material("Clear", mix(base, W, 0.6), rough=0.02, coat=1.0)
    clear.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.16
    M["Clear"] = clear
    obs, rot = BUILD[cat](t, sub, M)
    root = bpy.data.objects.new("root", None)
    sc.collection.objects.link(root)
    for o in obs:
        o.parent = root
    root.rotation_euler = rot.to_euler() if isinstance(rot, Matrix) else tuple(math.radians(a) for a in rot)
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("c", cam)
    sc.collection.objects.link(co)
    co.location = (0, 0, 12)
    sc.camera = co
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    xs, ys = [], []
    for o in bpy.data.objects:
        if o.type in ("MESH", "CURVE"):
            ev = o.evaluated_get(dg)
            me = ev.to_mesh()
            for v in me.vertices:
                p = ev.matrix_world @ v.co
                xs.append(p.x)
                ys.append(p.y)
            ev.to_mesh_clear()
    w = max(max(xs) - min(xs), max(ys) - min(ys))
    cam.ortho_scale = w * 1.08
    c = Vector(((max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2, 0))
    co.location.x, co.location.y = c.x, c.y
    k = w * w
    area(c + Vector((-0.9, 1.2, 1.7)) * w, w * 1.1, 40 * k, (1.0, 0.97, 0.92), c)
    area(c + Vector((1.3, 0.5, -0.9)) * w, w * 0.9, 90 * k, mix((0.5, 0.75, 1.0), base, 0.3), c)
    area(c + Vector((1.2, -0.9, 1.6)) * w, w * 1.4, 10 * k, (0.8, 0.86, 1.0), c)
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    out, px = a[0], int(a[1]) if len(a) > 1 else 256
    os.makedirs(out, exist_ok=True)
    jobs = []
    for s in a[2:] or CATS:
        c, _, l = s.partition(":")
        jobs += [(c, int(l))] if l else [(c, n) for n in range(1, 14)]
    for c, l in jobs:
        render(c, l, os.path.abspath(os.path.join(out, f"{c}_{l:02d}.png")), px)
        print("RENDERED", c, l, flush=True)
