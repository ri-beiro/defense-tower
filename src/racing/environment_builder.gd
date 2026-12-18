class_name EnvironmentBuilder
extends RefCounted
## Ambiente espacial de cada setor: céu panorâmico do tema, luz da estrela, planetas com anéis,
## sol/buraco negro, asteroides, ilhas flutuantes, cristais, estações e boias (MultiMesh:
## uma draw call por tipo). Estilo cartoon (materiais toon com borda iluminada).

const LIGHTING := {
	# elevação/azimute da estrela, cor, energia, energia do céu, ambiente
	"manha": {"elev": 32.0, "az": 60.0, "sun": Color("f2f6ff"), "e": 1.25, "sky": 0.92, "amb": 0.72},
	"meio_dia": {"elev": 60.0, "az": 20.0, "sun": Color("ffffff"), "e": 1.35, "sky": 0.95, "amb": 0.75},
	"tarde": {"elev": 34.0, "az": -50.0, "sun": Color("ffe9cf"), "e": 1.3, "sky": 0.92, "amb": 0.72},
	"por_do_sol": {"elev": 14.0, "az": -80.0, "sun": Color("ffb27a"), "e": 1.25, "sky": 0.95, "amb": 0.7},
	"nublado": {"elev": 45.0, "az": 30.0, "sun": Color("e6dcff"), "e": 1.0, "sky": 0.95, "amb": 0.8},
	"noite": {"elev": 40.0, "az": 120.0, "sun": Color("b9c6ff"), "e": 0.9, "sky": 0.85, "amb": 0.7},
}

## Por tema: planetas [textura, raio, distância, azimute, elevação, anel?, tinta], objetos e cor da névoa
const THEMES := {
	"urbano": {"planets": [["ice", 420.0, 2000.0, 40.0, 14.0, false, "9fc8ff"], ["rock", 90.0, 1400.0, -70.0, 22.0, false, "c0c8ff"]],
		"props": {"station_0": 3, "rock": 80, "buoy_0": 24}, "rock": "8a86b8", "fog": "2f58b8"},
	"costeiro": {"planets": [["ice", 520.0, 2200.0, -30.0, 10.0, true, "8ff0ff"], ["candy", 70.0, 1300.0, 80.0, 25.0, false, "ffffff"]],
		"props": {"island": 16, "rock": 50, "buoy_0": 16}, "rock": "8fa8c8", "fog": "1f9fc0"},
	"montanha": {"planets": [["rock", 480.0, 2100.0, 20.0, 18.0, false, "ffffff"], ["gas", 140.0, 1700.0, -110.0, 30.0, true, "e0c0ff"]],
		"props": {"rock": 320, "island": 6}, "rock": "9a84c8", "fog": "6a4290"},
	"deserto": {"planets": [["gas", 560.0, 2200.0, 50.0, 12.0, true, "ffffff"]], "sun": ["ffd27a", 260.0, 2300.0, -60.0, 16.0],
		"props": {"rock": 110, "crystal_0": 10, "buoy_0": 12}, "rock": "c88a6a", "crystal": "ffc070", "fog": "ff7a4a"},
	"moderno": {"planets": [["candy", 380.0, 2000.0, -40.0, 16.0, true, "ffffff"], ["ice", 80.0, 1300.0, 70.0, 28.0, false, "ffb0f0"]],
		"props": {"station_0": 2, "island": 8, "hoop": 14, "rock": 50}, "rock": "a08ac8", "fog": "c84dc8"},
	"noturno": {"planets": [["lava", 120.0, 1500.0, 70.0, 20.0, false, "ffffff"]], "hole": [420.0, 2300.0, -20.0, 14.0],
		"props": {"rock": 90, "crystal_0": 8, "buoy_0": 20}, "rock": "5a4a7a", "crystal": "b38aff", "fog": "22144a"},
	"tecnico": {"planets": [["rock", 420.0, 2100.0, 30.0, 16.0, true, "8fffe0"], ["candy", 60.0, 1300.0, -80.0, 26.0, false, "ffffff"]],
		"props": {"crystal_0": 26, "island": 6, "rock": 60}, "rock": "6aa8a0", "crystal": "7dffe0", "fog": "2bc3a0"},
	"velocidade": {"planets": [["gas", 500.0, 2200.0, -20.0, 12.0, true, "9fc0ff"], ["ice", 90.0, 1400.0, 90.0, 26.0, false, "ffffff"]],
		"props": {"hoop": 18, "rock": 70, "island": 6, "buoy_0": 20}, "rock": "8a9ac8", "fog": "4a8cff"},
}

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
var th: Dictionary = {}
static var _mesh_cache: Dictionary = {}


func build(t: TrackData, builder: TrackBuilder, parent: Node3D, q := "medium") -> void:
	track = t
	tb = builder
	quality = q
	rng.seed = hash(t.id)
	th = THEMES.get(t.style, THEMES.urbano)
	root = Node3D.new()
	root.name = "Environment"
	parent.add_child(root)
	_bounds()
	_sky_and_light(parent)
	for p in th.planets:
		_planet(p)
	if th.has("sun"):
		_star(th.sun)
	if th.has("hole"):
		_black_hole(th.hole)
	var mult := 1.0 if quality == "high" else (0.75 if quality == "medium" else 0.45)
	var props: Dictionary = th.props
	for k in props:
		var n := int(ceil(float(props[k]) * (mult if k in ["rock", "buoy_0"] else 1.0)))
		match k:
			"rock":
				_scatter(["rock_0", "rock_1", "rock_2"], n, 22.0, Vector2(1.2, 7.0), Vector2(-55, 45), true)
			"island":
				_scatter(["island_0", "island_1"], n, 40.0, Vector2(1.6, 3.2), Vector2(-40, 18), false)
			"crystal_0":
				_scatter(["crystal_0"], n, 26.0, Vector2(1.5, 4.0), Vector2(-35, 15), true)
			"station_0":
				_scatter(["station_0"], n, 120.0, Vector2(1.4, 2.4), Vector2(-20, 60), false, 500.0)
			"buoy_0":
				_buoys(n)
			"hoop":
				_hoops(n)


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
	var L: Dictionary = LIGHTING.get(track.lighting, LIGHTING.tarde)
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = load("res://assets/textures/space/sky_%s.jpg" % track.style)
	sky_mat.energy_multiplier = L.sky
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = L.amb
	env.ambient_light_sky_contribution = 0.6
	env.ambient_light_color = Color("c8d0ff")
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.tonemap_exposure = 0.98
	env.fog_enabled = true
	env.fog_light_color = Color(String(th.fog)).lerp(Color("0b1030"), 0.35)
	env.fog_density = 0.0006
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.2
	env.glow_enabled = quality != "low"
	env.glow_intensity = 0.4
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = L.sun
	sun.light_energy = L.e
	sun.rotation_degrees = Vector3(-float(L.elev), float(L.az), 0)
	# sombras reais das naves na pista (média: 1 cascata curta; alta: 2 cascatas)
	sun.shadow_enabled = quality != "low"
	if quality == "high":
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 60.0
		sun.directional_shadow_split_1 = 0.25
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 30.0
	sun.shadow_blur = 2.4
	sun.shadow_opacity = 0.82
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
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/space/planet_%s.png" % p[0])
	m.albedo_color = Color(String(p[6]))
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.rim_enabled = true
	m.rim = 1.0
	m.rim_tint = 0.0
	m.disable_fog = true
	m.emission_enabled = true
	m.emission = Color(String(p[6])) * 0.12
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# halo de atmosfera
	_halo(mi.position, float(p[1]) * 2.5, Color(String(p[6])).lerp(Color("bfe8ff"), 0.5), 0.35)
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


func _star(p: Array) -> void:
	var pos := _sky_pos(float(p[2]), float(p[3]), float(p[4]))
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = float(p[1])
	sm.height = float(p[1]) * 2.0
	mi.mesh = sm
	mi.position = pos
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(String(p[0])).lightened(0.3)
	m.disable_fog = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	_halo(pos, float(p[1]) * 5.0, Color(String(p[0])), 0.8)
	_halo(pos, float(p[1]) * 9.0, Color(String(p[0])).lerp(Color("ff6a6a"), 0.4), 0.35)


func _black_hole(p: Array) -> void:
	var pos := _sky_pos(float(p[1]), float(p[2]), float(p[3]))
	var r := float(p[0])
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r * 0.45
	sm.height = r * 0.9
	mi.mesh = sm
	mi.position = pos
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("05020c")
	m.disable_fog = true
	mi.material_override = m
	root.add_child(mi)
	_halo(pos, r * 2.4, Color("ff9a4a"), 0.55)
	_halo(pos, r * 4.0, Color("8a4bff"), 0.35)
	for i in 2:
		var ring := _ring_mesh(r * (0.55 + i * 0.1), r * (1.4 + i * 0.35), "res://assets/textures/space/ring.png", Color("ffb070") if i == 0 else Color("b07bff"), true)
		ring.position = pos
		ring.rotation = Vector3(deg_to_rad(78.0 - i * 6.0), deg_to_rad(20.0), deg_to_rad(8.0 + i * 5.0))
		root.add_child(ring)


# ───────────────────── objetos espalhados ─────────────────────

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
	var key := "%s|%s" % [name, track.style]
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


func _random_spot(min_clear: float, height: Vector2, far := 260.0) -> Vector3:
	for _try in 30:
		var x := rng.randf_range(bounds.position.x - far, bounds.end.x + far)
		var z := rng.randf_range(bounds.position.y - far, bounds.end.y + far)
		var n := tb.nearest(x, z, 3)
		if n.x < min_clear:
			continue
		# perto da pista fica mais próximo da altura dela; longe, espalha mais
		var spread := clampf(n.x / 150.0, 0.25, 1.0)
		return Vector3(x, n.y + rng.randf_range(height.x, height.y) * spread, z)
	return Vector3.INF


func _scatter(names: Array, count: int, clear: float, scl: Vector2, height: Vector2, tumble: bool, far := 260.0) -> void:
	for nm in names:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _prop_mesh(nm)
		var xs: Array[Transform3D] = []
		for i in int(ceil(float(count) / names.size())):
			var s := rng.randf_range(scl.x, scl.y)
			var p := _random_spot(clear + s * 2.0, height, far)
			if p == Vector3.INF:
				continue
			var b := Basis(Vector3.UP, rng.randf() * TAU)
			if tumble:
				b = Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
			else:
				b = b * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12))
			xs.append(Transform3D(b.scaled(Vector3.ONE * s), p))
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


## Boias luminosas flutuando ao lado da pista (ritmo visual de velocidade).
func _buoys(n: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _prop_mesh("buoy_0")
	var step := track.length / maxf(1.0, float(n))
	var xs: Array[Transform3D] = []
	var d := step * 0.5
	var i := 0
	while d < track.length:
		var f := track.frame(d)
		var side := -1.0 if i % 2 == 0 else 1.0
		xs.append(Transform3D(f.basis.scaled(Vector3.ONE * 1.6), f.origin + f.basis.x * (TrackBuilder.RAIL_OUT + 5.5 + rng.randf() * 4.0) * side + f.basis.y * rng.randf_range(-1.0, 3.0)))
		d += step
		i += 1
	mm.instance_count = xs.size()
	for k in xs.size():
		mm.set_instance_transform(k, xs[k])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Aros de néon flutuando ao lado da pista (moderno / alta velocidade).
func _hoops(n: int) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = 4.2
	tm.outer_radius = 4.8
	tm.rings = 32
	tm.ring_segments = 8
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = tm
	var step := track.length / maxf(1.0, float(n))
	var xs: Array[Transform3D] = []
	var d := step * 0.3
	while d < track.length:
		var f := track.frame(d)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var b := f.basis * Basis(Vector3.RIGHT, PI * 0.5)
		xs.append(Transform3D(b, f.origin + f.basis.x * (TrackBuilder.RAIL_OUT + 12.0 + rng.randf() * 10.0) * side + f.basis.y * rng.randf_range(2.0, 10.0)))
		d += step
	mm.instance_count = xs.size()
	var cols := [Color(String(th.fog)).lightened(0.4), Color("ffd23a"), Color("5ff3ff")]
	for k in xs.size():
		mm.set_instance_transform(k, xs[k])
		mm.set_instance_color(k, cols[k % cols.size()])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
