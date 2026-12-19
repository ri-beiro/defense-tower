import bpy, math, os, re, tempfile
from mathutils import Vector

GI = os.environ.get("GAME_ICONS_DIR", "game-icons")  # clone de github.com/game-icons/icons


def reset(res=512):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = 96
    sc.cycles.use_denoising = True
    try:
        sc.cycles.denoiser = 'OPENIMAGEDENOISE'
    except Exception:
        pass
    sc.render.film_transparent = True
    sc.render.resolution_x = res
    sc.render.resolution_y = res
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.view_settings.view_transform = 'Standard'
    sc.view_settings.look = 'None'
    sc.view_settings.exposure = 0.0
    sc.cycles.max_bounces = 8
    sc.cycles.transmission_bounces = 8
    w = bpy.data.worlds.new("W")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[0].color = (0.03, 0.035, 0.06, 1)
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = (1.0, 0.98, 0.95, 1)
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = -1.0
    mr.inputs["From Max"].default_value = 1.0
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], ramp.inputs[0])
    nt.links.new(ramp.outputs["Color"], bg.inputs[0])
    bg.inputs[1].default_value = 1.0
    # câmera ortográfica olhando para -Z
    cam = bpy.data.cameras.new("C")
    cam.type = 'ORTHO'
    cam.ortho_scale = 2.35
    co = bpy.data.objects.new("C", cam)
    sc.collection.objects.link(co)
    co.location = (0, 0, 10)
    sc.camera = co
    # luzes de estúdio: principal (cima-esquerda), contra-luz fria, preenchimento
    def area(name, loc, size, energy, col):
        l = bpy.data.lights.new(name, 'AREA')
        l.size = size
        l.energy = energy
        l.color = col
        o = bpy.data.objects.new(name, l)
        sc.collection.objects.link(o)
        o.location = loc
        d = Vector((0, 0, 0)) - Vector(loc)
        o.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
        return o
    area("key", (-3.0, 3.5, 6.0), 4.0, 700, (1.0, 0.96, 0.9))
    area("rim", (4.0, -1.5, 2.5), 3.0, 500, (0.55, 0.75, 1.0))
    area("fill", (1.5, -4.0, 5.0), 5.0, 250, (1.0, 1.0, 1.0))
    area("top", (0.0, 0.0, 8.0), 6.0, 150, (1.0, 1.0, 1.0))
    return sc


def mat(name, col, metal=0.0, rough=0.35, coat=0.0, trans=0.0, ior=1.45, emit=None, emit_str=0.0, spec=0.5):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*col, 1)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    p.inputs["Coat Weight"].default_value = coat
    p.inputs["Coat Roughness"].default_value = 0.05
    p.inputs["Transmission Weight"].default_value = trans
    p.inputs["IOR"].default_value = ior
    if emit:
        p.inputs["Emission Color"].default_value = (*emit, 1)
        p.inputs["Emission Strength"].default_value = emit_str
    return m


def srgb(h):
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)


def glyph(svg_rel, depth=0.12, bevel=0.035, size=1.6, material=None, src=None):
    """Importa um glifo SVG (game-icons.net) e extruda com chanfro arredondado."""
    if src is None:
        src = open(f"{GI}/{svg_rel}.svg").read().replace('<path d="M0 0h512v512H0z"/>', '')
    tmp = os.path.join(tempfile.gettempdir(), "glyph_tmp.svg")
    open(tmp, "w").write(src)
    before = set(bpy.data.objects)
    bpy.ops.import_curve.svg(filepath=tmp)
    obs = [o for o in bpy.data.objects if o not in before and o.type == 'CURVE']
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    bpy.ops.object.origin_set(type='ORIGIN_GEOMETRY', center='BOUNDS')
    o.location = (0, 0, 0)
    s = size / max(o.dimensions.x, o.dimensions.y)
    o.scale = (s, s, s)
    cu = o.data
    cu.dimensions = '2D'
    cu.fill_mode = 'BOTH'
    cu.extrude = depth / s
    cu.bevel_depth = bevel / s
    cu.bevel_resolution = 4
    cu.offset = 0.0
    cu.resolution_u = 12
    bpy.ops.object.convert(target='MESH')
    o = bpy.context.view_layer.objects.active
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
    if material:
        o.data.materials.clear()
        o.data.materials.append(material)
    return o


def disc(radius=1.05, depth=0.16, material=None, sides=96, z=-0.2, rounded_square=False):
    if rounded_square:
        bpy.ops.mesh.primitive_cube_add(size=2 * radius * 0.86)
        o = bpy.context.active_object
        o.scale.z = depth / (2 * radius * 0.86) * 2
        bpy.ops.object.transform_apply(scale=True)
        m = o.modifiers.new("b", 'BEVEL')
        m.width = radius * 0.32
        m.segments = 10
        m.limit_method = 'NONE'
    else:
        bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=depth)
        o = bpy.context.active_object
        m = o.modifiers.new("b", 'BEVEL')
        m.width = depth * 0.45
        m.segments = 6
        m.limit_method = 'ANGLE'
    o.location.z = z
    bpy.ops.object.shade_smooth()
    if material:
        o.data.materials.append(material)
    return o


def tilt(objs, rx=-14, ry=10, rz=0):
    for o in objs:
        o.rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


# ───────────────────────── materiais especiais ─────────────────────────

def badge_mat(name, light, dark):
    """Face do medalhão: degradê radial (claro no centro → escuro na borda) com verniz."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    vm = nt.nodes.new("ShaderNodeVectorMath")
    vm.operation = 'LENGTH'
    off = nt.nodes.new("ShaderNodeVectorMath")
    off.operation = 'ADD'
    off.inputs[1].default_value = (0.25, -0.3, 0.0)  # centro de luz deslocado para cima-esquerda
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (*srgb(light), 1)
    ramp.color_ramp.elements[1].position = 1.25
    ramp.color_ramp.elements[1].color = (*srgb(dark), 1)
    nt.links.new(tc.outputs["Object"], off.inputs[0])
    nt.links.new(off.outputs[0], vm.inputs[0])
    nt.links.new(vm.outputs["Value"], ramp.inputs[0])
    nt.links.new(ramp.outputs["Color"], p.inputs["Base Color"])
    p.inputs["Roughness"].default_value = 0.3
    p.inputs["Coat Weight"].default_value = 1.0
    p.inputs["Coat Roughness"].default_value = 0.04
    return m


GOLD = lambda: mat("gold", srgb("ffc53a"), metal=1.0, rough=0.24)
SILVER = lambda: mat("silver", srgb("dfe6f2"), metal=1.0, rough=0.18)
WHITE = lambda: mat("white", srgb("c4cde0"), metal=0.0, rough=0.5, coat=0.0)
CREAM = lambda: mat("cream", srgb("e8c98a"), metal=0.0, rough=0.5, coat=0.0)
PEACH = lambda: mat("peach", srgb("ffa35c"), metal=0.0, rough=0.4, coat=0.3)
## base cinza média para peças: guarda o sombreado depois de tingida com a cor do nível
PARTW = lambda: mat("partw", srgb("b9c3d8"), metal=0.0, rough=0.32, coat=0.8)

MENU = {
    # nome: (svg, face clara, face escura, material do glifo, aro)
    "hangar": ("lorc/auto-repair", "ffae4a", "b5420a", SILVER, "gold"),
    "pilots": ("delapouite/astronaut-helmet", "52c8ff", "0f47a8", SILVER, "gold"),
    "leagues": ("delapouite/trophy-cup", "5a86ff", "1a2a94", GOLD, "gold"),
    "cosmos_prix": ("delapouite/laurels-trophy", "b25cff", "40108a", GOLD, "gold"),
    "missions": ("skoll/bullseye", "ff6a5a", "9c1022", GOLD, "gold"),
    "pass": ("delapouite/ticket", "ff5cbc", "8e0c58", GOLD, "gold"),
    "circuits": ("lorc/ringed-planet", "36dccf", "0a5a72", PEACH, "gold"),
    "shop": ("delapouite/shopping-bag", "45e086", "0a6e36", GOLD, "gold"),
    "settings": ("lorc/cog", "9aa8c8", "353f5c", SILVER, "silver"),
    "lock": ("lorc/padlock", "6b7590", "232a3e", SILVER, "silver"),
    "flag": ("delapouite/checkered-flag", "4f6fd6", "16205a", WHITE, "silver"),
}

PARTS = {
    "part_thruster": "lorc/jetpack",
    "part_hull": "delapouite/starfighter",
    "part_wings": "delapouite/spiky-wing",
    "part_shield": "lorc/energy-shield",
    "part_reactor": "sbed/reactor",
}


def menu_icon(name, out):
    svg, light, dark, gm, rim = MENU[name]
    reset(512)
    face = badge_mat("face_" + name, light, dark)
    rimm = GOLD() if rim == "gold" else SILVER()
    g = glyph(svg, depth=0.12, bevel=0.022, size=1.12, material=gm())
    g.location.z = 0.06
    d = disc(0.95, 0.2, face, z=-0.12)
    r = disc(1.06, 0.2, rimm, z=-0.16)
    tilt([g, d, r], -12, 9)
    render(out)


def part_icon(name, out):
    reset(512)
    g = glyph(PARTS[name], depth=0.16, bevel=0.03, size=1.7, material=WHITE())
    tilt([g], -16, 12)
    render(out)


def coin_icon(out):
    reset(512)
    gold = GOLD()
    bpy.ops.mesh.primitive_cylinder_add(vertices=96, radius=0.95, depth=0.26)
    c = bpy.context.active_object
    m = c.modifiers.new("b", 'BEVEL'); m.width = 0.07; m.segments = 6; m.limit_method = 'ANGLE'
    bpy.ops.object.shade_smooth()
    c.data.materials.append(gold)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.8, minor_radius=0.055, major_segments=96, minor_segments=16)
    t = bpy.context.active_object
    t.location.z = 0.13
    bpy.ops.object.shade_smooth()
    t.data.materials.append(gold)
    face = mat("face", srgb("ffcf4a"), metal=1.0, rough=0.32)
    g = glyph("lorc/rocket", depth=0.06, bevel=0.018, size=1.0, material=mat("emb", srgb("ffd968"), metal=1.0, rough=0.18))
    g.location.z = 0.14
    tilt([c, t, g], -30, 14)
    render(out)


def diamond_icon(out):
    reset(512)
    import bmesh
    me = bpy.data.meshes.new("gem")
    bm = bmesh.new()
    n = 8
    tab_r, gir_r = 0.52, 0.95
    top_z, gir_z, bot_z = 0.38, 0.0, -1.0
    top = [bm.verts.new((tab_r * math.cos(2 * math.pi * i / n + math.pi / n), tab_r * math.sin(2 * math.pi * i / n + math.pi / n), top_z)) for i in range(n)]
    mid = [bm.verts.new((gir_r * math.cos(2 * math.pi * i / (2 * n)), gir_r * math.sin(2 * math.pi * i / (2 * n)), gir_z)) for i in range(2 * n)]
    tip = bm.verts.new((0, 0, bot_z))
    bm.faces.new(top)
    for i in range(n):
        a, b = top[i], top[(i + 1) % n]
        m0, m1, m2 = mid[2 * i], mid[2 * i + 1], mid[(2 * i + 2) % (2 * n)]
        bm.faces.new((a, m1, b))
        bm.faces.new((a, m0, m1)) if i == 0 or True else None
        bm.faces.new((b, m1, m2))
    for i in range(2 * n):
        bm.faces.new((mid[i], tip, mid[(i + 1) % (2 * n)]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    o = bpy.data.objects.new("gem", me)
    bpy.context.scene.collection.objects.link(o)
    gm = mat("gem", srgb("19b8ff"), metal=0.0, rough=0.05, coat=1.0, trans=0.0, ior=2.2,
             emit=srgb("0a7cff"), emit_str=0.25)
    o.data.materials.append(gm)
    for poly in o.data.polygons:
        poly.use_smooth = False
    o.rotation_euler = (math.radians(-62), math.radians(0), math.radians(12))
    o.scale = (1.0, 1.0, 1.0)
    o.location = (0, 0.2, 0)
    render(out)


def puzzle_icon(out):
    reset(512)
    bpy.ops.mesh.primitive_cube_add(size=1.2)
    b = bpy.context.active_object
    b.scale.z = 0.22
    bpy.ops.object.transform_apply(scale=True)

    def cyl(x, y, r, op):
        bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=r, depth=0.6 if op == 'DIFFERENCE' else 0.264, location=(x, y, 0))
        k = bpy.context.active_object
        mod = b.modifiers.new(op, 'BOOLEAN')
        mod.operation = op
        mod.object = k
        bpy.context.view_layer.objects.active = b
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(k)
    cyl(0, 0.78, 0.24, 'UNION')
    cyl(0.78, 0, 0.24, 'UNION')
    cyl(-0.6, 0, 0.22, 'DIFFERENCE')
    cyl(0, -0.6, 0.22, 'DIFFERENCE')
    m = b.modifiers.new("bv", 'BEVEL'); m.width = 0.06; m.segments = 5; m.limit_method = 'ANGLE'
    for poly in b.data.polygons:
        poly.use_smooth = True
    b.data.materials.clear()
    b.data.materials.append(mat("pz", srgb("2ed66c"), metal=0.0, rough=0.2, coat=1.0))
    for poly in b.data.polygons:
        poly.material_index = 0
    b.rotation_euler = (math.radians(-30), math.radians(16), math.radians(-8))
    b.location = (-0.08, -0.05, 0)
    b.scale = (1.05, 1.05, 1.05)
    render(out)


def ingots_icon(out):
    reset(512)
    import bmesh
    steel = mat("alloy", srgb("5b8cff"), metal=1.0, rough=0.28)
    copper = mat("copper", srgb("ff9a5a"), metal=1.0, rough=0.25)

    def ingot(loc, matl, rz=0.0):
        me = bpy.data.meshes.new("ing")
        bm = bmesh.new()
        L, W, H, t = 0.62, 0.3, 0.3, 0.72
        vs = [(-L, -W, 0), (L, -W, 0), (L, W, 0), (-L, W, 0),
              (-L * t, -W * t, H), (L * t, -W * t, H), (L * t, W * t, H), (-L * t, W * t, H)]
        v = [bm.verts.new(p) for p in vs]
        for f in [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]:
            bm.faces.new([v[i] for i in f])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        o = bpy.data.objects.new("ing", me)
        bpy.context.scene.collection.objects.link(o)
        mod = o.modifiers.new("b", 'BEVEL'); mod.width = 0.04; mod.segments = 4
        o.data.materials.append(matl)
        o.location = loc
        o.rotation_euler.z = rz
        for poly in o.data.polygons:
            poly.use_smooth = True
        return o
    a = ingot((0.0, -0.31, 0), steel)
    b = ingot((0.0, 0.31, 0), steel)
    c = ingot((0.0, 0.0, 0.3), copper)
    grp = bpy.data.objects.new("grp", None)
    bpy.context.scene.collection.objects.link(grp)
    for o in (a, b, c):
        o.parent = grp
    grp.rotation_euler = (math.radians(-48), 0, math.radians(-20))
    grp.location = (0, 0.05, 0)
    grp.scale = (1.25, 1.25, 1.25)
    render(out)


def token_icon(out):
    reset(512)
    rimm = SILVER()
    face = badge_mat("tokface", "ff5a7a", "7a0a3a")
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=1.0, depth=0.24)
    h = bpy.context.active_object
    m = h.modifiers.new("b", 'BEVEL'); m.width = 0.09; m.segments = 6; m.limit_method = 'ANGLE'
    bpy.ops.object.shade_smooth()
    h.data.materials.append(rimm)
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.84, depth=0.26)
    f = bpy.context.active_object
    m = f.modifiers.new("b", 'BEVEL'); m.width = 0.05; m.segments = 5; m.limit_method = 'ANGLE'
    bpy.ops.object.shade_smooth()
    f.data.materials.append(face)
    f.location.z = 0.02
    g = glyph("delapouite/astronaut-helmet", depth=0.08, bevel=0.018, size=0.95, material=SILVER())
    g.location.z = 0.16
    for o in (h, f, g):
        o.rotation_euler = (math.radians(-22), math.radians(12), math.radians(0))
    h.rotation_euler.z = f.rotation_euler.z = math.radians(30)
    render(out)


# ───────────── peças da nave: modelos 3D próprios, arredondados (recebem a cor do nível) ─────────────

def _smooth(o, bevel=0.0, seg=5):
    if bevel > 0:
        m = o.modifiers.new("bv", 'BEVEL'); m.width = bevel; m.segments = seg; m.limit_method = 'ANGLE'
    for p in o.data.polygons:
        p.use_smooth = True
    sub = o.modifiers.new("sub", 'SUBSURF'); sub.levels = 2; sub.render_levels = 2


def _add(o, m):
    o.data.materials.clear()
    o.data.materials.append(m)
    return o


def _glow():
    return mat("glow", srgb("ffffff"), rough=0.3, emit=srgb("fff2c8"), emit_str=4.0)


def _group(objs, rot, loc=(0, 0, 0), scale=1.0):
    grp = bpy.data.objects.new("grp", None)
    bpy.context.scene.collection.objects.link(grp)
    for o in objs:
        o.parent = grp
    grp.rotation_euler = tuple(math.radians(a) for a in rot)
    grp.location = loc
    grp.scale = (scale, scale, scale)
    return grp


def part_thruster(out):
    reset(512)
    body = PARTW()
    dark = mat("dark", srgb("2a3350"), metal=1.0, rough=0.3)
    # corpo cilíndrico arredondado
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.42, depth=0.9, location=(0, 0, 0.25))
    c = _add(bpy.context.active_object, body); _smooth(c, 0.12)
    # sino do bocal (cone aberto, liso)
    bpy.ops.mesh.primitive_cone_add(vertices=48, radius1=0.62, radius2=0.36, depth=0.55, location=(0, 0, -0.45))
    b = _add(bpy.context.active_object, body); _smooth(b, 0.08)
    # anéis metálicos escuros
    rings = []
    for z in (0.5, 0.05):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.43, minor_radius=0.05, location=(0, 0, z), major_segments=64)
        r = _add(bpy.context.active_object, dark); bpy.ops.object.shade_smooth(); rings.append(r)
    # núcleo brilhante dentro do bocal
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.3, location=(0, 0, -0.62), segments=48, ring_count=24)
    g = _add(bpy.context.active_object, _glow()); bpy.ops.object.shade_smooth()
    g.scale.z = 0.45
    _group([c, b, g] + rings, (-70, 0, -35), (0, 0.05, 0), 1.25)
    render(out)


def part_hull(out):
    reset(512)
    body = PARTW()
    glass = mat("glass", srgb("7fdcff"), rough=0.03, coat=1.0, emit=srgb("2aa8ff"), emit_str=0.5)
    dark = mat("dark", srgb("2a3350"), metal=1.0, rough=0.3)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.5, segments=64, ring_count=32)
    h = _add(bpy.context.active_object, body)
    h.scale = (1.0, 2.0, 0.62)
    bpy.ops.object.shade_smooth()
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.3, location=(0, 0.25, 0.22), segments=64, ring_count=32)
    d = _add(bpy.context.active_object, glass)
    d.scale = (1.0, 1.45, 0.8)
    bpy.ops.object.shade_smooth()
    bpy.ops.mesh.primitive_torus_add(major_radius=0.5, minor_radius=0.045, major_segments=96, location=(0, 0, 0))
    r = _add(bpy.context.active_object, dark)
    r.scale = (1.0, 2.0, 1.0)
    bpy.ops.object.shade_smooth()
    bpy.ops.mesh.primitive_cone_add(vertices=48, radius1=0.26, radius2=0.12, depth=0.35, location=(0, -1.0, 0))
    n = _add(bpy.context.active_object, dark); _smooth(n, 0.05)
    n.rotation_euler.x = math.radians(90)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.14, location=(0, -1.12, 0), segments=32, ring_count=16)
    gl = _add(bpy.context.active_object, _glow()); bpy.ops.object.shade_smooth()
    _group([h, d, r, n, gl], (-38, 0, -52), (0.05, 0.05, 0), 0.95)
    render(out)


def part_wings(out):
    reset(512)
    import bmesh
    body = PARTW()
    # perfil de asa curva (enflechada, pontas arredondadas pelo subsurf)
    pts = [(0.0, 0.5), (0.4, 0.45), (1.0, 0.05), (1.08, -0.35), (0.75, -0.42), (0.0, -0.3)]
    wings = []
    for side in (1, -1):
        me = bpy.data.meshes.new("w")
        bm = bmesh.new()
        vs = [bm.verts.new((x * side, y, 0)) for x, y in pts]
        f = bm.faces.new(vs if side > 0 else list(reversed(vs)))
        ext = bmesh.ops.extrude_face_region(bm, geom=[f])
        for v in [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]:
            v.co.z += 0.18
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        o = bpy.data.objects.new("w", me)
        bpy.context.scene.collection.objects.link(o)
        _add(o, body)
        _smooth(o, 0.05, 4)
        wings.append(o)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.3, location=(0, 0.02, 0.07), segments=48, ring_count=24)
    c = _add(bpy.context.active_object, mat("dark", srgb("2a3350"), metal=1.0, rough=0.3))
    c.scale = (0.8, 1.5, 0.55)
    bpy.ops.object.shade_smooth()
    _group(wings + [c], (-38, 18, 28), (0, 0.02, 0), 1.08)
    render(out)


def part_shield(out):
    reset(512)
    import bmesh
    body = PARTW()
    bubble = mat("bubble", srgb("8fe9ff"), rough=0.05, coat=1.0, trans=0.0, emit=srgb("39c6ff"), emit_str=0.6)
    # escudo arredondado (contorno suave) + bolha de energia na frente
    pts = []
    for i in range(40):
        t = i / 40.0 * 2 * math.pi
        x = math.sin(t) * 0.8
        y = math.cos(t) * 0.75 if math.cos(t) > 0 else math.cos(t) * 1.05
        x *= 1.0 if math.cos(t) > 0 else (0.75 + 0.25 * (1 + math.cos(t)))
        pts.append((x, y + 0.1))
    me = bpy.data.meshes.new("s")
    bm = bmesh.new()
    vs = [bm.verts.new((x, y, 0)) for x, y in pts]
    f = bm.faces.new(vs)
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.z += 0.22
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    s = bpy.data.objects.new("s", me)
    bpy.context.scene.collection.objects.link(s)
    _add(s, body)
    m = s.modifiers.new("bv", 'BEVEL'); m.width = 0.09; m.segments = 6
    for p in s.data.polygons:
        p.use_smooth = True
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.42, location=(0, 0.05, 0.22), segments=64, ring_count=32)
    b = _add(bpy.context.active_object, bubble)
    b.scale = (0.75, 0.75, 0.4)
    bpy.ops.object.shade_smooth()
    bpy.ops.mesh.primitive_torus_add(major_radius=0.34, minor_radius=0.05, major_segments=64, location=(0, 0.05, 0.26))
    t = _add(bpy.context.active_object, mat("dark", srgb("2a3350"), metal=1.0, rough=0.3)); bpy.ops.object.shade_smooth()
    _group([s, b, t], (-24, 14, 0), (0, 0, 0), 1.05)
    render(out)


def part_reactor(out):
    reset(512)
    body = PARTW()
    core = mat("core", srgb("ffffff"), rough=0.2, emit=srgb("9fe8ff"), emit_str=5.0)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.42, segments=64, ring_count=32)
    c = _add(bpy.context.active_object, core); bpy.ops.object.shade_smooth()
    rings = []
    for rot in ((0, 0, 0), (90, 0, 0), (0, 90, 0)):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.82, minor_radius=0.09, major_segments=96, minor_segments=24)
        r = _add(bpy.context.active_object, body); bpy.ops.object.shade_smooth()
        r.rotation_euler = tuple(math.radians(a) for a in rot)
        rings.append(r)
    _group([c] + rings, (-32, 24, 18), (0, 0, 0), 1.0)
    render(out)


PARTS_3D = {"part_thruster": part_thruster, "part_hull": part_hull, "part_wings": part_wings,
            "part_shield": part_shield, "part_reactor": part_reactor}


CURRENCY = {"cur_credits": coin_icon, "cur_diamonds": diamond_icon, "cur_fragments": puzzle_icon,
            "cur_materials": ingots_icon, "cur_tokens": token_icon}

if __name__ == "__main__":
    import sys
    out_dir = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "."
    names = sys.argv[sys.argv.index("--") + 2:] if "--" in sys.argv else []
    for n in names:
        p = f"{out_dir}/{n}.png"
        if n in MENU:
            menu_icon(n, p)
        elif n in PARTS_3D:
            PARTS_3D[n](p)
        elif n in CURRENCY:
            CURRENCY[n](p)
        print("RENDERED", n)
