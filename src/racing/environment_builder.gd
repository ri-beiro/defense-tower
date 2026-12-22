class_name EnvironmentBuilder
extends RefCounted
## Ambiente de cada um dos 24 mundos (data/worlds.json): céu próprio com estrelas nítidas, luz e
## névoa combinando, planetas com atmosfera, sol ou buraco negro, relevo, água e construções.

const PROP_COLS := {"Rock": "8a86b8", "RockDark": "5d5888", "Grass": "6fe07a", "Leaf": "4ccf7e", "Leaf2": "ff9ccf",
	"Trunk": "a8714f", "Crystal": "8ff0ff", "Metal": "e6eaf6", "Panel": "3d6bff", "Light": "ffe27a", "Paint": "ff6b6b"}

var tb: TrackBuilder
var track: TrackData
var root: Node3D
var sun: DirectionalLight3D
var env: Environment
var rng := RandomNumberGenerator.new()
var quality := "medium"
var bounds := Rect2()
var world: Dictionary = {}
var ter: TerrainBuilder
var scenery: SceneryBuilder
var th: Dictionary = {}
var sun_dir := Vector3.UP
static var _mesh_cache: Dictionary = {}


func build(t: TrackData, builder: TrackBuilder, parent: Node3D, q := "medium") -> void:
	track = t
	tb = builder
	quality = q
	rng.seed = hash(t.id)
	world = WorldData.of(t.id)
	var cs: Array = world.ground.get("cols", ["", String(world.get("rocks", {}).get("col", "8a86b8"))])
	th = {"rock": String(cs[1]), "crystal": String(world.road[3])}
	root = Node3D.new()
	root.name = "Environment"
	parent.add_child(root)
	_bounds()
	_sky_and_light(parent)
	for p in world.planets:
		_planet(p)
	if world.has("hole"):
		_black_hole(world.hole)
	ter = TerrainBuilder.new()
	ter.build(t, world, bounds, root, quality)
	tb.add_supports(ter)
	scenery = SceneryBuilder.new()
	scenery.build(t, tb, ter, world, root, quality)


func _bounds() -> void:
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	var d := 0.0
	while d < track.length:
		var p := track.curve.sample_baked(d)
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.z))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.z))
		d += 20.0
	bounds = Rect2(mn, mx - mn)


func _sky_and_light(parent: Node3D) -> void:
	var L: Dictionary = world.light
	var S: Dictionary = world.sky
	var F: Dictionary = world.fog
	var az := deg_to_rad(float(L.az))
	var el := deg_to_rad(float(L.elev))
	sun_dir = Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/world/space_sky.gdshader")
	sm.set_shader_parameter("panorama", load("res://assets/textures/sky/%s.jpg" % track.id))
	sm.set_shader_parameter("stars", float(S.stars))
	var sc := Color(String(L.col))
	var size := 0.026
	if world.has("sun"):
		sc = Color(String(world.sun[0]))
		size = float(world.sun[1]) / float(world.sun[2])
	sm.set_shader_parameter("sun_col", sc)
	sm.set_shader_parameter("sun_size", size)
	sm.set_shader_parameter("sun_dir", sun_dir)
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = float(L.amb) * 0.62
	env.ambient_light_sky_contribution = 0.45
	env.ambient_light_color = Color(String(L.amb_col))
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	env.tonemap_exposure = 1.02
	env.fog_enabled = true
	env.fog_light_color = Color(String(F.col))
	env.fog_density = float(F.density)
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.35
	env.fog_sun_scatter = 0.12
	env.glow_enabled = quality != "low"
	env.glow_intensity = 0.5
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.15
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.16
	env.adjustment_contrast = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(String(L.col))
	sun.light_energy = float(L.e)
	sun.light_specular = 0.35
	sun.rotation_degrees = Vector3(-maxf(float(L.elev), 32.0), 180.0 - float(L.az), 0)
	# sombras reais das naves na pista (média: 1 cascata curta; alta: 2 cascatas)
	sun.shadow_enabled = quality != "low"
	if quality == "high":
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 60.0
		sun.directional_shadow_split_1 = 0.25
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 30.0
	sun.shadow_blur = 1.4
	sun.shadow_opacity = 0.75
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	parent.add_child(sun)


# ───────────────────── corpos celestes ─────────────────────

func _sky_pos(dist: float, az: float, elev: float) -> Vector3:
	var c := bounds.get_center()
	var a := deg_to_rad(az)
	var e := deg_to_rad(elev)
	return Vector3(c.x, 0, c.y) + Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e)) * dist


func _planet(p: Array) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = float(p[1])
	sm.height = float(p[1]) * 2.0
	sm.radial_segments = 48
	sm.rings = 24
	mi.mesh = sm
	mi.position = _sky_pos(float(p[2]), float(p[3]), float(p[4]))
	mi.rotation = Vector3(deg_to_rad(rng.randf_range(-20, 20)), rng.randf() * TAU, deg_to_rad(rng.randf_range(-15, 15)))
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/world/planet.gdshader")
	m.set_shader_parameter("surface", load("res://assets/textures/space/planet_%s.png" % p[0]))
	m.set_shader_parameter("tint", Color(String(p[6])))
	m.set_shader_parameter("atmo", Color(String(p[6])).lerp(Color("bfe8ff"), 0.5))
	# cor do céu na altura do planeta (véu de ar nos mundos claros)
	var hzz := Color(String(world.sky.hor)).lerp(Color(String(world.sky.mid)), smoothstep(4.0, 26.0, float(p[4])))
	m.set_shader_parameter("sky_col", hzz)
	m.set_shader_parameter("sun_dir", sun_dir)
	m.set_shader_parameter("sun_col", Color(String(world.light.col)))
	var day := clampf(1.0 - float(world.sky.stars), 0.0, 1.0)
	m.set_shader_parameter("haze", 0.10 + day * 0.42)
	m.set_shader_parameter("glow", 1.0 if p[0] == "lava" else 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# halo de atmosfera
	_halo(mi.position, float(p[1]) * 2.4, Color(String(p[6])).lerp(Color("bfe8ff"), 0.5), 0.28)
	if bool(p[5]):
		var ring := _ring_mesh(float(p[1]) * 1.35, float(p[1]) * 2.3)
		ring.position = mi.position
		ring.rotation = Vector3(deg_to_rad(68.0), rng.randf() * TAU, deg_to_rad(12.0))
		root.add_child(ring)


func _ring_mesh(r0: float, r1: float, tex_path := "res://assets/textures/space/ring.png", col := Color.WHITE, additive := false) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 72
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p00 := Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var p01 := Vector3(cos(a0) * r1, 0, sin(a0) * r1)
		var p10 := Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var p11 := Vector3(cos(a1) * r1, 0, sin(a1) * r1)
		st.set_normal(Vector3.UP)
		for v in [[p00, 0.0], [p01, 1.0], [p11, 1.0], [p00, 0.0], [p11, 1.0], [p10, 0.0]]:
			st.set_uv(Vector2(v[1], 0.5))
			st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(tex_path)
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _halo(pos: Vector3, size: float, col: Color, alpha: float) -> void:
	var s := Sprite3D.new()
	s.texture = load("res://assets/textures/glow.png")
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.pixel_size = size / 128.0
	s.modulate = Color(col, alpha)
	s.position = pos
	s.shaded = false
	s.transparent = true
	s.render_priority = -1
	root.add_child(s)


func _black_hole(p: Array) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "BlackHole"
	var q := QuadMesh.new()
	q.size = Vector2.ONE * float(p[0]) * 4.4
	mi.mesh = q
	mi.position = _sky_pos(float(p[1]), float(p[2]), float(p[3]))
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/world/black_hole.gdshader")
	m.set_shader_parameter("noise_tex", load("res://assets/textures/world_noise.png"))
	m.set_shader_parameter("cool", Color(String(world.sky.neb1)))
	m.render_priority = -2
	mi.material_override = m
	mi.extra_cull_margin = 4000.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


# ───────────────────── modelos do espaço (peças-assinatura) ─────────────────────

func _toon(cc: Color, emissive := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cc
	if emissive:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		return m
	m.roughness = 0.6
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.rim_enabled = true
	m.rim = 0.4
	m.rim_tint = 0.3
	return m


## Malha do GLB com materiais toon por nome (tintas do tema em rochas e cristais).
func _prop_mesh(name: String) -> Mesh:
	var key := "%s|%s" % [name, track.id]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var ps: PackedScene = load("res://assets/models/space/%s.glb" % name)
	var inst := ps.instantiate()
	var src: Mesh = null
	for ch in inst.get_children():
		if ch is MeshInstance3D:
			src = ch.mesh
			break
	inst.free()
	var mesh: Mesh = src.duplicate()
	for i in mesh.get_surface_count():
		var base := mesh.surface_get_material(i)
		var nm := base.resource_name if base else "Rock"
		var cc := Color(String(PROP_COLS.get(nm, "ffffff")))
		if nm == "Rock":
			cc = Color(String(th.get("rock", PROP_COLS.Rock)))
		elif nm == "RockDark":
			cc = Color(String(th.get("rock", PROP_COLS.Rock))).darkened(0.3)
		elif nm == "Crystal":
			cc = Color(String(th.get("crystal", PROP_COLS.Crystal)))
		var m := _toon(cc, nm == "Light")
		if nm == "Crystal":
			m.emission_enabled = true
			m.emission = cc
			m.emission_energy_multiplier = 0.45
		mesh.surface_set_material(i, m)
	_mesh_cache[key] = mesh
	return mesh
