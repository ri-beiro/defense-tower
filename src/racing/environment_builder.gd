class_name EnvironmentBuilder
extends RefCounted
## Ambiente de cada circuito: céu e luz por horário, névoa, terreno com relevo que acompanha
## a pista, mar (costeiro), montanhas ao fundo, prédios (urbano/noturno), vegetação e rochas
## instanciadas (MultiMesh: uma draw call por tipo), postes iluminados à noite.

const LIGHTING := {
	# sol (elevação, azimute), cor do sol, energia, céu topo, horizonte, chão, ambiente, névoa
	"manha": {"elev": 28.0, "az": 60.0, "sun": Color("fff1dc"), "e": 1.25, "top": Color("3d7fd6"), "hor": Color("bcd6ee"), "amb": 0.55, "fog": Color("c6d9ea")},
	"meio_dia": {"elev": 62.0, "az": 20.0, "sun": Color("ffffff"), "e": 1.45, "top": Color("2f6fd0"), "hor": Color("b5d3f0"), "amb": 0.6, "fog": Color("c9def0")},
	"tarde": {"elev": 34.0, "az": -50.0, "sun": Color("ffe7c4"), "e": 1.3, "top": Color("3b78c8"), "hor": Color("dcd2c0"), "amb": 0.55, "fog": Color("d8d2c6")},
	"por_do_sol": {"elev": 9.0, "az": -80.0, "sun": Color("ff9a4a"), "e": 1.15, "top": Color("2c3e78"), "hor": Color("ff8a50"), "amb": 0.45, "fog": Color("e0906a")},
	"nublado": {"elev": 45.0, "az": 30.0, "sun": Color("d8dde4"), "e": 0.7, "top": Color("6c7682"), "hor": Color("aab2bb"), "amb": 0.75, "fog": Color("9ea6af")},
	"noite": {"elev": 40.0, "az": 120.0, "sun": Color("8fa8ff"), "e": 0.28, "top": Color("03050c"), "hor": Color("16203a"), "amb": 0.35, "fog": Color("0d1424")},
}

const PROPS := {
	"urbano": [["CommonTree_3", 0.5, 1.0], ["Bush_1", 0.6, 1.2]],
	"noturno": [["Bush_2", 0.6, 1.2], ["CommonTree_3", 0.3, 1.0]],
	"costeiro": [["PalmTree_1", 1.0, 1.2], ["PalmTree_3", 0.8, 1.1], ["Rock_1", 0.4, 2.5], ["Bush_2", 0.4, 1.4]],
	"montanha": [["PineTree_1", 1.0, 1.4], ["PineTree_3", 0.9, 1.3], ["Rock_3", 0.5, 3.0], ["BirchTree_1", 0.3, 1.2]],
	"montanha_neve": [["PineTree_Snow_1", 1.0, 1.4], ["Rock_Snow_2", 0.6, 3.0]],
	"deserto": [["Cactus_1", 0.8, 1.6], ["Cactus_3", 0.6, 1.5], ["Rock_1", 0.7, 3.5], ["Rock_3", 0.5, 4.0]],
	"moderno": [["CommonTree_1", 0.8, 1.2], ["Bush_1", 0.6, 1.3], ["BirchTree_1", 0.4, 1.2]],
	"tecnico": [["CommonTree_1", 0.7, 1.2], ["CommonTree_Autumn_2", 0.5, 1.2], ["Rock_3", 0.3, 2.5], ["Bush_2", 0.5, 1.3]],
	"velocidade": [["CommonTree_3", 0.6, 1.2], ["Bush_1", 0.5, 1.3]],
}

var tb: TrackBuilder
var track: TrackData
var root: Node3D
var sun: DirectionalLight3D
var env: Environment
var rng := RandomNumberGenerator.new()
var night := false
var snow := false
var quality := "medium"
var bounds := Rect2()


func build(t: TrackData, builder: TrackBuilder, parent: Node3D, q := "medium") -> void:
	track = t
	tb = builder
	quality = q
	rng.seed = hash(t.id)
	night = t.lighting == "noite"
	snow = t.id == "passo_nevado"
	root = Node3D.new()
	root.name = "Environment"
	parent.add_child(root)
	_bounds()
	_sky_and_light(parent)
	_terrain()
	match t.style:
		"costeiro":
			_water(-9.0)
		"montanha":
			_mountains(true)
		"deserto":
			_mountains(false)
		"urbano", "noturno":
			_buildings()
		"moderno":
			_buildings(0.35)
	_props()
	if night or t.style == "noturno":
		_lamps()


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
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = L.top
	sky_mat.sky_horizon_color = L.hor
	sky_mat.ground_horizon_color = L.hor.darkened(0.15)
	sky_mat.ground_bottom_color = L.hor.darkened(0.6)
	sky_mat.sun_angle_max = 8.0
	sky_mat.sky_curve = 0.12
	if night:
		sky_mat.sky_energy_multiplier = 0.4
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = L.amb
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.tonemap_exposure = 1.05 if not night else 1.2
	env.fog_enabled = true
	env.fog_light_color = L.fog
	env.fog_density = 0.0016 if track.lighting != "nublado" else 0.003
	env.fog_sky_affect = 0.25
	env.fog_aerial_perspective = 0.4
	env.glow_enabled = quality != "low"
	env.glow_intensity = 0.7 if night else 0.35
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = L.sun
	sun.light_energy = L.e
	sun.rotation_degrees = Vector3(-float(L.elev), float(L.az), 0)
	sun.shadow_enabled = quality != "low"
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_blur = 1.5
	parent.add_child(sun)


# ───────────────────── terreno ─────────────────────

func height_at(x: float, z: float) -> float:
	var n := tb.nearest(x, z, 3)
	var dist := n.x
	var road_h := n.y
	var far_h := _far_height(x, z)
	if dist == INF:
		return far_h
	var near_h := road_h - 0.35
	var t := smoothstep(TrackBuilder.EDGE + TrackBuilder.RUNOFF, TrackBuilder.WALL_OFF + 60.0, dist)
	return lerpf(near_h, far_h + road_h * 0.6, t)


func _far_height(x: float, z: float) -> float:
	var amp := 3.0
	match track.style:
		"montanha": amp = 16.0
		"deserto": amp = 6.0
		"costeiro": amp = 4.0
		"urbano", "noturno", "velocidade": amp = 0.8
	var h := sin(x * 0.011 + 1.3) * cos(z * 0.013 + 0.4) * amp + sin(x * 0.031 + z * 0.027) * amp * 0.35
	if track.style == "costeiro":
		# ilha: o terreno desce para o mar longe da pista
		var c := bounds.get_center()
		var r := Vector2(x, z).distance_to(c) / (maxf(bounds.size.x, bounds.size.y) * 0.5)
		h -= smoothstep(0.85, 1.35, r) * 26.0
	return h


func _terrain() -> void:
	var margin := 380.0
	var x0 := bounds.position.x - margin
	var z0 := bounds.position.y - margin
	var w := bounds.size.x + margin * 2.0
	var h := bounds.size.y + margin * 2.0
	var cell := 18.0 if quality != "low" else 26.0
	var nx := int(ceil(w / cell))
	var nz := int(ceil(h / cell))
	var heights := PackedFloat32Array()
	heights.resize((nx + 1) * (nz + 1))
	for j in nz + 1:
		for i in nx + 1:
			heights[j * (nx + 1) + i] = height_at(x0 + i * cell, z0 + j * cell)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nz:
		for i in nx:
			var p00 := Vector3(x0 + i * cell, heights[j * (nx + 1) + i], z0 + j * cell)
			var p10 := Vector3(x0 + (i + 1) * cell, heights[j * (nx + 1) + i + 1], z0 + j * cell)
			var p01 := Vector3(x0 + i * cell, heights[(j + 1) * (nx + 1) + i], z0 + (j + 1) * cell)
			var p11 := Vector3(x0 + (i + 1) * cell, heights[(j + 1) * (nx + 1) + i + 1], z0 + (j + 1) * cell)
			for v in [p00, p10, p11, p00, p11, p01]:
				st.set_uv(Vector2(v.x, v.z) * 0.08)
				st.add_vertex(v)
	st.generate_normals()
	var gname: String = TrackBuilder.STYLE_GROUND.get(track.style, "grass")
	if snow:
		gname = "snow"
	elif track.id == "canion_ferrugem":
		gname = "redrock"
	var m := TrackBuilder.mat_tex(gname, Vector3.ONE, 0.95)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


func _water(level: float) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6000, 6000)
	mi.mesh = pm
	mi.position = Vector3(bounds.get_center().x, level, bounds.get_center().y)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("1b6d9a") if track.lighting != "por_do_sol" else Color("2a4f72")
	m.metallic = 0.3
	m.roughness = 0.08
	m.specular = 0.8
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


func _mountains(green: bool) -> void:
	var c := bounds.get_center()
	var R := maxf(bounds.size.x, bounds.size.y) * 0.5 + 900.0
	var col := Color("51634a") if green else Color("b8895c")
	if snow:
		col = Color("8c96a6")
	if track.id == "canion_ferrugem":
		col = Color("a4512c")
	var m := TrackBuilder.solid(col, 0.0, 1.0)
	var cap := TrackBuilder.solid(Color("f4f7fb"), 0.0, 0.8)
	for i in 22:
		var a := TAU * i / 22.0 + rng.randf_range(-0.1, 0.1)
		var r := R + rng.randf_range(-150, 250)
		var hgt := rng.randf_range(160, 420) * (1.0 if green else 0.45)
		var rad := rng.randf_range(260, 480)
		var cone := CylinderMesh.new()
		cone.top_radius = rad * (0.02 if green else 0.35)
		cone.bottom_radius = rad
		cone.height = hgt
		cone.radial_segments = 7
		cone.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = m
		mi.position = Vector3(c.x + cos(a) * r, hgt * 0.5 - 30.0, c.y + sin(a) * r)
		mi.rotation.y = rng.randf() * TAU
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		if green and hgt > 300:
			var cm := CylinderMesh.new()
			cm.top_radius = cone.top_radius
			cm.bottom_radius = rad * 0.3
			cm.height = hgt * 0.3
			cm.radial_segments = 7
			cm.rings = 1
			var ci := MeshInstance3D.new()
			ci.mesh = cm
			ci.material_override = cap
			ci.position = mi.position + Vector3(0, hgt * 0.35 + 0.5, 0)
			ci.rotation.y = mi.rotation.y
			ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(ci)


func _buildings(density := 1.0) -> void:
	var mats: Array[StandardMaterial3D] = []
	for f in ["facade", "facade2"]:
		var m := TrackBuilder.mat_tex(f, Vector3(1, 1, 1), 0.6)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.045, 0.045, 0.045)
		if night or track.lighting == "por_do_sol":
			m.emission_enabled = true
			m.emission_texture = TrackBuilder.tex(f + "_emit")
			m.emission_energy_multiplier = 1.6 if night else 0.5
		mats.append(m)
	var mm: Array[MultiMesh] = []
	for i in 2:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		multi.mesh = bm
		mm.append(multi)
	var xf: Array = [[], []]
	var d := 0.0
	while d < track.length:
		for side in [-1.0, 1.0]:
			if rng.randf() > 0.55 * density:
				continue
			var f := track.frame(d)
			var off: float = (TrackBuilder.WALL_OFF + rng.randf_range(14.0, 60.0)) * side
			var p := f.origin + f.basis.x * off
			var n := tb.nearest(p.x, p.z, 2)
			if n.x < TrackBuilder.WALL_OFF + 8.0:
				continue
			var hgt := rng.randf_range(14.0, 58.0) * (1.4 if track.style == "noturno" else 1.0)
			var size := Vector3(rng.randf_range(14, 26), hgt, rng.randf_range(14, 26))
			var b := Basis(Vector3.UP, f.basis.get_euler().y).scaled(size)
			xf[rng.randi() % 2].append(Transform3D(b, Vector3(p.x, height_at(p.x, p.z) + hgt * 0.5 - 0.5, p.z)))
		d += 26.0
	for i in 2:
		mm[i].instance_count = xf[i].size()
		for k in xf[i].size():
			mm[i].set_instance_transform(k, xf[i][k])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm[i]
		mi.material_override = mats[i]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


func _prop_mesh(name: String) -> Mesh:
	var ps: PackedScene = load("res://assets/models/env/%s.glb" % name)
	var r := ps.instantiate()
	var found: Mesh = null
	var stack: Array[Node] = [r]
	while not stack.is_empty() and found == null:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			found = n.mesh
		stack.append_array(n.get_children())
	r.free()
	return found


func _props() -> void:
	var key := track.style
	if snow:
		key = "montanha_neve"
	var list: Array = PROPS.get(key, PROPS.moderno)
	var count := 520 if quality == "high" else (380 if quality == "medium" else 200)
	if track.style in ["urbano", "noturno"]:
		count = int(count * 0.35)
	var total_w := 0.0
	for e in list:
		total_w += float(e[1])
	var buckets: Array = []
	for e in list:
		buckets.append([])
	var tries := 0
	var placed := 0
	var c := bounds.get_center()
	var ext := maxf(bounds.size.x, bounds.size.y) * 0.5 + 260.0
	while placed < count and tries < count * 6:
		tries += 1
		var x := c.x + rng.randf_range(-ext, ext)
		var z := c.y + rng.randf_range(-ext, ext)
		var n := tb.nearest(x, z, 3)
		var min_d := TrackBuilder.WALL_OFF + 5.0
		if n.x < min_d:
			continue
		# mais denso perto da pista (é o que a câmera vê)
		if n.x > 140.0 and rng.randf() < 0.65:
			continue
		var y := height_at(x, z)
		if track.style == "costeiro" and y < -8.0:
			continue
		var roll := rng.randf() * total_w
		var idx := 0
		while idx < list.size() - 1 and roll > float(list[idx][1]):
			roll -= float(list[idx][1])
			idx += 1
		var s: float = float(list[idx][2]) * rng.randf_range(0.75, 1.3)
		buckets[idx].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, y - 0.1, z)))
		placed += 1
	for i in list.size():
		var mesh := _prop_mesh(list[i][0])
		if mesh == null or buckets[i].is_empty():
			continue
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = buckets[i].size()
		for k in buckets[i].size():
			multi.set_instance_transform(k, buckets[i][k])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Props_" + list[i][0]
		mi.multimesh = multi
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if quality == "high" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


func _lamps() -> void:
	var post := MultiMesh.new()
	post.transform_format = MultiMesh.TRANSFORM_3D
	var pm := BoxMesh.new()
	pm.size = Vector3(0.25, 1.0, 0.25)
	post.mesh = pm
	var head := MultiMesh.new()
	head.transform_format = MultiMesh.TRANSFORM_3D
	var hm := BoxMesh.new()
	hm.size = Vector3(2.4, 0.22, 0.7)
	head.mesh = hm
	var posts: Array[Transform3D] = []
	var heads: Array[Transform3D] = []
	var d := 0.0
	var side := 1.0
	while d < track.length:
		var f := track.frame(d)
		var p := f.origin + f.basis.x * (TrackBuilder.WALL_OFF + 1.5) * side
		posts.append(Transform3D(Basis().scaled(Vector3(1, 11, 1)), p + Vector3.UP * 5.5))
		var hp := f.origin + f.basis.x * (TrackBuilder.WALL_OFF - 0.3) * side + Vector3.UP * 11.0
		heads.append(Transform3D(Basis(Vector3.UP, f.basis.get_euler().y + PI * 0.5), hp))
		d += 34.0
		side = -side
	post.instance_count = posts.size()
	head.instance_count = heads.size()
	for i in posts.size():
		post.set_instance_transform(i, posts[i])
		head.set_instance_transform(i, heads[i])
	var a := MultiMeshInstance3D.new()
	a.multimesh = post
	a.material_override = TrackBuilder.solid(Color("2a2d34"), 0.6, 0.4)
	root.add_child(a)
	var b := MultiMeshInstance3D.new()
	b.multimesh = head
	b.material_override = TrackBuilder.solid(Color("fff3d6"), 0.0, 0.3, 4.0)
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(b)
