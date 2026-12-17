"""Gera os objetos de cenário espacial do COSMO RACERS (estilo cartoon low-poly), em GLB.

Uso:  python tools/blender/build_space_props.py assets/models/space
      python tools/blender/build_space_props.py --preview /tmp/props.png

Saída: rock_0..2 (asteroides), island_0..1 (ilhas flutuantes com árvores redondas),
crystal_0 (aglomerado de cristais), station_0 (estação orbital), buoy_0 (boia de sinalização).
Materiais nomeados (o jogo aplica materiais toon por nome): Rock, RockDark, Grass, Leaf, Leaf2,
Trunk, Crystal, Metal, Panel, Light, Paint.
"""
import math
import os
import random
import sys

import bpy  # noqa: E402
import bmesh
from mathutils import Vector, noise, Matrix

COLS = {
    "Rock": (0.55, 0.47, 0.62, 1), "RockDark": (0.35, 0.3, 0.42, 1), "Grass": (0.45, 0.85, 0.45, 1),
    "Leaf": (0.35, 0.78, 0.5, 1), "Leaf2": (1.0, 0.6, 0.75, 1), "Trunk": (0.55, 0.36, 0.25, 1),
    "Crystal": (0.5, 0.9, 1.0, 1), "Metal": (0.82, 0.85, 0.92, 1), "Panel": (0.2, 0.35, 0.8, 1),
    "Light": (1.0, 0.9, 0.5, 1), "Paint": (1.0, 0.45, 0.35, 1),
}
MATS = {}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()


def mat(name):
    if name not in MATS:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = COLS[name]
        MATS[name] = m
    return MATS[name]


def obj(name, bm, mats, smooth=False):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    for m in mats:
        me.materials.append(mat(m))
    for p in me.polygons:
        p.use_smooth = smooth
    return o


def blob(name, r, loc, m, seed, rough=0.35, sub=2, scale=(1, 1, 1), smooth=False):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    off = Vector((seed * 7.1, seed * 3.3, seed * 1.7))
    for v in bm.verts:
        n = noise.noise(v.co * (1.6 / r) + off)
        v.co *= 1.0 + rough * n
        v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
    o = obj(name, bm, [m] if isinstance(m, str) else m, smooth)
    o.location = loc
    return o


def cone(name, r1, r2, h, loc, m, seg=10, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=h)
    o = obj(name, bm, [m], smooth)
    o.location = loc
    return o


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o


def export(o, path):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True, export_yup=True)
    print("ok", path)


# ───────────────────────── objetos ─────────────────────────

def rock(i):
    random.seed(10 + i)
    shapes = [(1, 1, 0.8), (1.3, 0.9, 0.75), (0.9, 1.1, 1.0)]
    main = blob("rock", 1.0, (0, 0, 0), "Rock", i * 3 + 1, 0.42, 2, shapes[i])
    parts = [main]
    # crateras (pequenas bolhas escuras afundadas)
    for k in range(3):
        a = random.uniform(0, math.tau)
        b = random.uniform(-0.6, 0.8)
        d = Vector((math.cos(a) * math.cos(b), math.sin(a) * math.cos(b), math.sin(b))) * 0.86
        parts.append(blob(f"cr{k}", 0.22, tuple(d * Vector(shapes[i])), "RockDark", i + k, 0.1, 1, (1, 1, 0.45)))
        parts[-1].rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return join(parts, "Rock")


def tree(x, y, z, s, leaf, seed):
    t = [cone("trunk", 0.12 * s, 0.08 * s, 1.1 * s, (x, y, z + 0.55 * s), "Trunk", 8)]
    t.append(blob("leaf", 0.75 * s, (x, y, z + 1.45 * s), leaf, seed, 0.12, 2, (1, 1, 0.9), True))
    if seed % 2 == 0:
        t.append(blob("leaf2", 0.45 * s, (x + 0.35 * s, y, z + 1.95 * s), leaf, seed + 5, 0.1, 2, smooth=True))
    return t


def island(i):
    random.seed(30 + i)
    parts = []
    # base de rocha em cone invertido + tampo de grama arredondado
    base = blob("base", 1.0, (0, 0, -1.6), ["Rock", "RockDark"], i + 4, 0.3, 3, (4.2, 3.6, 2.6))
    for p in base.data.polygons:
        p.material_index = 1 if p.center.z < -0.5 else 0
    for v in base.data.vertices:
        if v.co.z > 0:
            v.co.z *= 0.25
        else:
            k = min(1.0, -v.co.z / 2.6)
            v.co.x *= 1.0 - 0.75 * k
            v.co.y *= 1.0 - 0.75 * k
    parts.append(base)
    top = blob("top", 1.0, (0, 0, 0.55), "Grass", i + 9, 0.08, 3, (4.4, 3.8, 0.55), True)
    parts.append(top)
    for k in range(3 + i):
        a = k * 2.3 + i
        r = random.uniform(0.6, 2.6)
        parts += tree(math.cos(a) * r, math.sin(a) * r * 0.8, 0.85, random.uniform(0.9, 1.4), "Leaf" if k % 3 else "Leaf2", k + i)
    for k in range(2):
        a = random.uniform(0, math.tau)
        parts.append(blob(f"pebble{k}", 0.35, (math.cos(a) * 3.3, math.sin(a) * 2.8, 0.8), "Rock", k, 0.3, 1))
    # rochinhas flutuando sob a ilha
    for k in range(2):
        parts.append(blob(f"float{k}", 0.5, (random.uniform(-2, 2), random.uniform(-1.5, 1.5), -5.2 - k * 1.3), "Rock", k + 20, 0.4, 1))
    return join(parts, "Island")


def crystal():
    random.seed(77)
    parts = [blob("base", 1.0, (0, 0, -0.2), "Rock", 3, 0.35, 2, (1.6, 1.4, 0.6))]
    for k in range(6):
        h = random.uniform(1.4, 3.2)
        r = random.uniform(0.25, 0.45)
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=r, radius2=r, depth=h)
        top = [v for v in bm.verts if v.co.z > 0]
        c = bm.verts.new((0, 0, h / 2 + r * 1.6))
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if len(f.verts) == 6 and f.calc_center_median().z > 0], context="FACES_ONLY")
        top.sort(key=lambda v: math.atan2(v.co.y, v.co.x))
        for a in range(6):
            bm.faces.new((top[a], top[(a + 1) % 6], c))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        o = obj(f"c{k}", bm, ["Crystal"])
        a = k * 1.05
        o.location = (math.cos(a) * 0.6 * (k > 0), math.sin(a) * 0.5 * (k > 0), h / 2 - 0.1)
        o.rotation_euler = (math.sin(a) * 0.35 * (k > 0), -math.cos(a) * 0.35 * (k > 0), 0)
        parts.append(o)
    return join(parts, "Crystal")


def station():
    parts = []
    parts.append(cone("hub", 3.0, 3.0, 6.0, (0, 0, 0), "Metal", 24))
    parts.append(blob("domeT", 3.0, (0, 0, 3.0), "Panel", 1, 0.0, 3, (1, 1, 0.55), True))
    parts.append(blob("domeB", 3.0, (0, 0, -3.0), "Metal", 2, 0.0, 3, (1, 1, 0.45), True))
    # anel habitável
    bm = bmesh.new()
    seg, sides, R, r = 48, 10, 11.0, 1.3
    vs = []
    for i in range(seg):
        a = math.tau * i / seg
        ring = []
        for j in range(sides):
            b = math.tau * j / sides
            ring.append(bm.verts.new(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * 1.3 * math.sin(b))))
        vs.append(ring)
    for i in range(seg):
        for j in range(sides):
            a, b = vs[i], vs[(i + 1) % seg]
            f = bm.faces.new((a[j], b[j], b[(j + 1) % sides], a[(j + 1) % sides]))
            f.material_index = 1 if (j in (0, 9) and i % 3 != 0) else 0
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    parts.append(obj("ring", bm, ["Paint", "Light"], True))
    for k in range(4):
        a = k * math.pi / 2
        sp = cone(f"spoke{k}", 0.45, 0.45, 8.0, (math.cos(a) * 6.5, math.sin(a) * 6.5, 0), "Metal", 8)
        sp.rotation_euler = (math.pi / 2, 0, a + math.pi / 2)
        parts.append(sp)
    # painéis solares
    for s in (-1, 1):
        mast = cone(f"mast{s}", 0.3, 0.3, 9.0, (0, 0, s * 7.5), "Metal", 8)
        parts.append(mast)
        for k in (-1, 1):
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=1.0)
            o = obj(f"panel{s}{k}", bm, ["Panel"])
            o.scale = (7.0, 2.6, 0.15)
            o.location = (k * 4.3, 0, s * 10.5)
            parts.append(o)
    # antena com luz
    parts.append(cone("ant", 0.12, 0.05, 4.0, (0, 0, 6.6), "Metal", 6))
    parts.append(blob("beacon", 0.4, (0, 0, 8.7), "Light", 1, 0.0, 2, smooth=True))
    return join(parts, "Station")


def buoy():
    parts = [cone("disc", 0.7, 0.5, 0.35, (0, 0, 0), "Metal", 16),
             blob("glow", 0.42, (0, 0, 0.45), "Light", 1, 0.0, 2, smooth=True),
             cone("fin", 0.12, 0.02, 0.8, (0, 0, -0.55), "Paint", 8)]
    return join(parts, "Buoy")


BUILD = [("rock_0", lambda: rock(0)), ("rock_1", lambda: rock(1)), ("rock_2", lambda: rock(2)),
         ("island_0", lambda: island(0)), ("island_1", lambda: island(1)), ("crystal_0", crystal),
         ("station_0", station), ("buoy_0", buoy)]

if __name__ == "__main__":
    if "--preview" in sys.argv:
        out = sys.argv[sys.argv.index("--preview") + 1]
        reset()
        for k, (nm, fn) in enumerate(BUILD):
            o = fn()
            sc = 0.25 if nm.startswith("station") else (1.0 if nm.startswith("island") else 2.0)
            o.scale = (sc, sc, sc)
            o.location = ((k % 4) * 12 - 18, (k // 4) * 14, 0)
        scn = bpy.context.scene
        scn.render.engine = "CYCLES"
        scn.cycles.samples = 16
        scn.render.resolution_x, scn.render.resolution_y = 1000, 600
        bpy.ops.object.light_add(type="SUN")
        bpy.context.object.data.energy = 4
        bpy.context.object.rotation_euler = (0.7, 0.3, 0.5)
        w = bpy.data.worlds.new("w")
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs[0].default_value = (0.2, 0.22, 0.4, 1)
        scn.world = w
        bpy.ops.object.camera_add(location=(0, -40, 26))
        cam = bpy.context.object
        cam.rotation_euler = (Vector((0, 7, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
        scn.camera = cam
        scn.render.filepath = out
        bpy.ops.render.render(write_still=True)
        sys.exit(0)
    outdir = sys.argv[-1]
    os.makedirs(outdir, exist_ok=True)
    for nm, fn in BUILD:
        reset()
        export(fn(), os.path.join(outdir, nm + ".glb"))
