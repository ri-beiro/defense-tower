class_name TrackBuilder
extends RefCounted
## Constrói a pista flutuante espacial a partir de TrackData: deque de painéis com linhas
## luminosas (shader), trilhos laterais com faixa de luz, casco por baixo com emissores de
## levitação, setas holográficas nas curvas, painéis holográficos com marcas fictícias,
## arco de largada (anel) com semáforo, aros dos portões de habilidade e marcas do grid.
## Tudo agrupado em poucas malhas (poucas draw calls).

const STEP := 3.0
const EDGE := TrackData.ROAD_HALF + 0.6     ## deque inclui a faixa além da linha
const RAIL_OUT := EDGE + 0.8                ## borda externa do trilho
const ARCH := RAIL_OUT / 6.65               ## escala de arcos/portões (feitos para a pista de 3 faixas)
const CELL := 40.0

## Cores por tema: deque A/B, linhas, borda luminosa, trilho/casco, destaque
const THEMES := {
	"urbano": ["3b4c93", "34437f", "d8f6ff", "4fe3ff", "f4f6ff", "4fc3ff"],
	"costeiro": ["2f6f8f", "2a6382", "e9fffb", "6ff2e0", "f4fffd", "3bd1c3"],
	"montanha": ["5a4a86", "51437a", "fff0ff", "ff9bd0", "fff4fb", "c08bff"],
	"deserto": ["7a3f5a", "6e3852", "fff3e0", "ffb347", "fff6ea", "ff7a4a"],
	"moderno": ["4a2f80", "422a73", "ffe8fb", "ff6ad5", "fff0fb", "43e8ff"],
	"noturno": ["2a2350", "241e46", "e6dcff", "a27bff", "e8e2ff", "ff8a3c"],
	"tecnico": ["2f6a6a", "295e5e", "eafff6", "7dffcf", "f0fff9", "5ab0ff"],
	"velocidade": ["3550a0", "2f478f", "ffffff", "ffd23a", "ffffff", "ffd23a"],
}

var track: TrackData
var root: Node3D
var style := "moderno"
var theme: Array = []
var gate_nodes: Array[Node3D] = []
var start_lights: Array[MeshInstance3D] = []
var light_mats: Array[StandardMaterial3D] = []
var spatial: Dictionary = {}     # célula -> Array[Vector3] (amostras do eixo)


static func tex(name: String) -> Texture2D:
	return load("res://assets/textures/%s.png" % name)


static func col(i: int, th: Array) -> Color:
	return Color(String(th[i]))


func c(i: int) -> Color:
	return Color(String(theme[i]))


static func solid(cc: Color, metal := 0.0, rough := 0.6, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cc
	m.metallic = metal
	m.roughness = rough
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = cc
		m.emission_energy_multiplier = emit
	return m


static func glow_mat(cc: Color, alpha := 1.0, additive := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(cc, alpha)
	if alpha < 1.0 or additive:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m


func build(t: TrackData, parent: Node3D) -> void:
	track = t
	style = t.style
	theme = THEMES.get(style, THEMES.urbano)
	root = Node3D.new()
	root.name = "Track"
	parent.add_child(root)
	_index()
	_road()
	_hull()
	_emitters()
	_corner_arrows()
	_holo_ads()
	_start_finish()
	_gates()
	_grid_marks()
	_boost_pads()


# ───────────────────── índice espacial (distância até a pista) ─────────────────────

func _index() -> void:
	var d := 0.0
	while d < track.length:
		var p := track.curve.sample_baked(d, true)
		var key := Vector2i(int(floor(p.x / CELL)), int(floor(p.z / CELL)))
		if not spatial.has(key):
			spatial[key] = []
		spatial[key].append(p)
		d += 5.0


## Distância horizontal até o eixo da pista e a altura do ponto mais próximo (x=dist, y=altura).
func nearest(x: float, z: float, search := 2) -> Vector2:
	var cx := int(floor(x / CELL))
	var cz := int(floor(z / CELL))
	var best := INF
	var h := 0.0
	for i in range(-search, search + 1):
		for j in range(-search, search + 1):
			var arr: Array = spatial.get(Vector2i(cx + i, cz + j), [])
			for p in arr:
				var dd: float = (p.x - x) * (p.x - x) + (p.z - z) * (p.z - z)
				if dd < best:
					best = dd
					h = p.y
	return Vector2(sqrt(best), h)


# ───────────────────── malhas ao longo da pista ─────────────────────

## Fita entre as laterais a e b (m), na altura relativa h. UV.x 0..1 na largura, UV.y em metros*uv_v.
func _ribbon(st: SurfaceTool, a: float, b: float, h: float, uv_v_per_m: float, d0 := 0.0, d1 := -1.0) -> void:
	if d1 < 0.0:
		d1 = track.length
	var d := d0
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var prev_v := 0.0
	var first := true
	while true:
		var dd := minf(d, d1)
		var f := track.frame(dd)
		var pl := f.origin + f.basis.x * a + f.basis.y * h
		var pr := f.origin + f.basis.x * b + f.basis.y * h
		var v := dd * uv_v_per_m
		if not first:
			st.set_normal(f.basis.y)
			st.set_uv(Vector2(0, prev_v)); st.add_vertex(prev_l)
			st.set_uv(Vector2(1, v)); st.add_vertex(pr)
			st.set_uv(Vector2(1, prev_v)); st.add_vertex(prev_r)
			st.set_uv(Vector2(0, prev_v)); st.add_vertex(prev_l)
			st.set_uv(Vector2(0, v)); st.add_vertex(pl)
			st.set_uv(Vector2(1, v)); st.add_vertex(pr)
		prev_l = pl
		prev_r = pr
		prev_v = v
		first = false
		if dd >= d1:
			break
		d += STEP


## Extruda um perfil 2D (x lateral, y altura) ao longo da pista, com cor por segmento.
func _loft(st: SurfaceTool, prof: Array, cols: Array, side: float, step := STEP) -> void:
	var d := 0.0
	var prev: Array[Vector3] = []
	while true:
		var dd := minf(d, track.length)
		var f := track.frame(dd)
		var pts: Array[Vector3] = []
		for p in prof:
			pts.append(f.origin + f.basis.x * (p.x * side) + f.basis.y * p.y)
		if not prev.is_empty():
			for i in prof.size() - 1:
				var a2: Vector2 = prof[i]
				var b2: Vector2 = prof[i + 1]
				var n2 := Vector2(-(b2.y - a2.y), b2.x - a2.x).normalized()
				st.set_normal((f.basis.x * n2.x * side + f.basis.y * n2.y).normalized())
				st.set_color(cols[i])
				st.add_vertex(prev[i]); st.add_vertex(prev[i + 1]); st.add_vertex(pts[i + 1])
				st.add_vertex(prev[i]); st.add_vertex(pts[i + 1]); st.add_vertex(pts[i])
		prev = pts
		if dd >= track.length:
			break
		d += step


func _mesh_node(st: SurfaceTool, mat: Material, name: String, shadows := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


func _road() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ribbon(st, -EDGE, EDGE, 0.0, 1.0)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/space_road.gdshader")
	sm.set_shader_parameter("road_a", c(0))
	sm.set_shader_parameter("road_b", c(1))
	sm.set_shader_parameter("line_col", c(2))
	sm.set_shader_parameter("edge_col", c(3))
	sm.set_shader_parameter("road_width", EDGE * 2.0)
	sm.set_shader_parameter("lane_w", TrackData.LANE_W)
	sm.set_shader_parameter("lanes", float(TrackData.LANES))
	_mesh_node(st, sm, "Road")


## Trilhos laterais + casco por baixo do deque (perfil extrudado, cores por vértice).
func _hull() -> void:
	var rail := c(4)
	var acc := c(5)
	var prof := [Vector2(EDGE, 0.0), Vector2(EDGE + 0.05, 0.42), Vector2(EDGE + 0.35, 0.56), Vector2(EDGE + 0.7, 0.42),
		Vector2(RAIL_OUT, 0.0), Vector2(RAIL_OUT - 0.05, -0.8), Vector2(EDGE * 0.72, -1.75), Vector2(0.0, -1.95)]
	var cols := [rail.darkened(0.08), rail, rail, acc, rail.darkened(0.12), acc.darkened(0.45), c(1).darkened(0.35)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		_loft(st, prof, cols, side)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.5
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.rim_enabled = true
	m.rim = 0.3
	_mesh_node(st, m, "Hull")
	# faixa de luz no topo dos trilhos
	var gl := SurfaceTool.new()
	gl.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var a: float = (EDGE + 0.22) * side
		var b: float = (EDGE + 0.48) * side
		_ribbon(gl, minf(a, b), maxf(a, b), 0.575, 0.1)
	_mesh_node(gl, glow_mat(c(3).lightened(0.15)), "RailGlow")


## Emissores de levitação sob a pista (MultiMesh: uma draw call).
func _emitters() -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 0.7
	cm.height = 0.3
	cm.radial_segments = 14
	cm.rings = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cm
	var xs: Array[Transform3D] = []
	var d := 10.0
	while d < track.length:
		var f := track.frame(d)
		for s in [-1.0, 1.0]:
			xs.append(Transform3D(f.basis, f.origin + f.basis.x * (EDGE * 0.45 * s) + f.basis.y * -1.95))
		d += 30.0
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = glow_mat(c(5).lightened(0.3))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Trechos de curva (|k| acima do limiar), mesclados com folga.
func corner_spans() -> Array[Vector2]:
	var spans: Array[Vector2] = []
	var inside := false
	var s0 := 0.0
	var n := track.curvature.size()
	for i in n:
		var k := absf(track.curvature[i])
		var d := i * TrackData.SAMPLE_STEP
		if k > 0.0075 and not inside:
			inside = true
			s0 = maxf(0.0, d - 12.0)
		elif k <= 0.0075 and inside:
			inside = false
			spans.append(Vector2(s0, minf(track.length, d + 12.0)))
	if inside:
		spans.append(Vector2(s0, track.length))
	return spans


## Setas holográficas no lado externo das curvas, voltadas para quem chega.
func _corner_arrows() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2(2.2, 2.2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = qm
	var xs: Array[Transform3D] = []
	for sp in corner_spans():
		var d := sp.x + 6.0
		while d < sp.y - 4.0:
			var k := track.curvature[int(d / TrackData.SAMPLE_STEP) % track.curvature.size()]
			var side := -1.0 if k > 0.0 else 1.0   # lado externo
			var f := track.frame(d)
			var b := f.basis
			if k < 0.0:
				b = b * Basis.from_scale(Vector3(-1, 1, 1))
			xs.append(Transform3D(b, f.origin + f.basis.x * ((RAIL_OUT + 1.6) * side) + f.basis.y * 2.3))
			d += 12.0
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/space/arrow.png")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Painéis holográficos com marcas fictícias, flutuando ao lado das retas.
func _holo_ads() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d := 45.0
	var i := 0
	while d < track.length - 20.0:
		var k := track.curvature[int(d / TrackData.SAMPLE_STEP) % track.curvature.size()]
		if absf(k) < 0.006:
			_ad_panel(st, d, -1.0 if (i % 2 == 0) else 1.0, i % 10)
			i += 1
			d += 70.0 + float(i % 3) * 20.0
		else:
			d += 15.0
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/space/holo_ads.png")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh_node(st, m, "HoloAds")


func _ad_panel(st: SurfaceTool, d: float, side: float, idx: int) -> void:
	var w := 9.0
	var f := track.frame(d)
	# painel inclinado ~35° para dentro, voltado para quem vem pela pista
	var center := f.origin + f.basis.x * ((RAIL_OUT + 4.0) * side) + f.basis.y * 4.2
	var face := (f.basis.z * 0.8 - f.basis.x * side * 0.6).normalized()  # normal: para trás e para a pista
	var right := f.basis.y.cross(face).normalized()
	var up := face.cross(right).normalized()
	var hw := w * 0.5
	var hh := w * 0.125
	var u0 := float(idx % 2) * 0.5
	var v0 := float(idx / 2) * 0.2
	var p00 := center - right * hw - up * hh
	var p10 := center + right * hw - up * hh
	var p01 := center - right * hw + up * hh
	var p11 := center + right * hw + up * hh
	st.set_normal(face)
	var vs := [[p00, Vector2(u0, v0 + 0.2)], [p10, Vector2(u0 + 0.5, v0 + 0.2)], [p11, Vector2(u0 + 0.5, v0)],
		[p00, Vector2(u0, v0 + 0.2)], [p11, Vector2(u0 + 0.5, v0)], [p01, Vector2(u0, v0)]]
	for vv in vs:
		st.set_uv(vv[1])
		st.add_vertex(vv[0])


# ───────────────────── largada, portões, grid ─────────────────────

func _torus(r_in: float, r_out: float, mat: Material, xf: Transform3D, parent: Node3D, rings := 48) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r_in
	tm.outer_radius = r_out
	tm.rings = rings
	tm.ring_segments = 12
	mi.mesh = tm
	mi.transform = xf
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _box(size: Vector3, xf: Transform3D, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.transform = xf
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else root).add_child(mi)
	return mi


func _start_finish() -> void:
	var f := track.transform_at(0.0, 0.0)
	# faixa quadriculada
	var q := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(EDGE * 2.0, 2.4)
	q.mesh = pm
	q.transform = f.translated_local(Vector3(0, 0.025, 0))
	var cm := StandardMaterial3D.new()
	cm.albedo_texture = tex("checker")
	cm.uv1_scale = Vector3(EDGE * 2.0 / 2.4, 1, 1)
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material_override = cm
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(q)
	# arco de largada: anel gigante em volta da pista flutuante
	var g := Node3D.new()
	g.name = "StartArch"
	g.transform = f.scaled_local(Vector3.ONE * ARCH)
	root.add_child(g)
	var ring_xf := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.6, 0))
	_torus(9.4, 10.6, solid(c(4), 0.1, 0.4), ring_xf, g, 64)
	_torus(9.1, 9.4, glow_mat(c(3)), ring_xf, g, 64)
	_torus(10.6, 10.85, glow_mat(c(5)), ring_xf, g, 64)
	# faixa com o nome e o semáforo no alto do anel
	var navy := solid(Color("1a2250"), 0.2, 0.4)
	_box(Vector3(12.0, 2.2, 1.0), Transform3D(Basis(), Vector3(0, 10.8, 0)), navy, g)
	_box(Vector3(12.2, 0.22, 1.05), Transform3D(Basis(), Vector3(0, 9.75, 0)), glow_mat(c(3)), g)
	var lbl := Label3D.new()
	lbl.text = "COSMO RACERS"
	lbl.font = load("res://assets/fonts/LilitaOne-Regular.ttf")
	lbl.font_size = 200
	lbl.pixel_size = 0.0055
	lbl.position = Vector3(0, 11.15, 0.52)
	lbl.modulate = Color("ffd23a")
	lbl.outline_size = 24
	lbl.outline_modulate = Color("0b1030")
	g.add_child(lbl)
	var lbl2: Label3D = lbl.duplicate()
	lbl2.position = Vector3(0, 11.15, -0.52)
	lbl2.rotation.y = PI
	g.add_child(lbl2)
	# semáforo: 5 luzes voltadas para o grid
	for i in 5:
		var m := solid(Color(0.15, 0.04, 0.08), 0.0, 0.3, 0.0)
		m.emission_enabled = true
		m.emission = Color(1, 0.15, 0.25)
		m.emission_energy_multiplier = 0.0
		var sp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.36
		sm.height = 0.72
		sp.mesh = sm
		sp.material_override = m
		sp.position = Vector3((i - 2) * 1.1, 10.25, 0.55)
		g.add_child(sp)
		start_lights.append(sp)
		light_mats.append(m)


## Estado do semáforo: n luzes vermelhas acesas (0..5) ou verde.
func set_start_lights(n: int, green := false) -> void:
	for i in light_mats.size():
		var m := light_mats[i]
		if green:
			m.emission = Color(0.2, 1.0, 0.45)
			m.emission_energy_multiplier = 3.0
		else:
			m.emission = Color(1, 0.15, 0.25)
			m.emission_energy_multiplier = 3.5 if i < n else 0.0


## Portões de habilidade: aro duplo de energia em volta da pista + cortina translúcida.
func _gates() -> void:
	for frac in track.gate_fracs():
		var d: float = frac * track.length
		var f := track.transform_at(d, 0.0)
		var g := Node3D.new()
		g.name = "Gate"
		g.transform = f.scaled_local(Vector3.ONE * ARCH)
		root.add_child(g)
		var ring_xf := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.6, 0))
		_torus(9.2, 10.0, solid(Color("1a2250"), 0.3, 0.35), ring_xf, g, 56)
		_torus(8.9, 9.2, glow_mat(Color("5ff3ff")), ring_xf, g, 56)
		_torus(10.0, 10.25, glow_mat(Color("ffd23a")), ring_xf, g, 56)
		var cur := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 8.9
		cyl.bottom_radius = 8.9
		cyl.height = 0.02
		cyl.radial_segments = 40
		cyl.rings = 1
		cur.mesh = cyl
		cur.transform = ring_xf
		cur.material_override = glow_mat(Color(0.2, 0.85, 1.0), 0.12, true)
		cur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(cur)
		var lbl := Label3D.new()
		lbl.text = "PORTÃO DE HABILIDADE"
		lbl.font = load("res://assets/fonts/LilitaOne-Regular.ttf")
		lbl.font_size = 150
		lbl.pixel_size = 0.005
		lbl.position = Vector3(0, 11.6, 0.0)
		lbl.modulate = Color("e9fbff")
		lbl.outline_size = 20
		lbl.outline_modulate = Color("0b1030")
		g.add_child(lbl)
		gate_nodes.append(g)


func _grid_marks() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var gs := RaceSim.grid_slot(i)
		var f := track.transform_at(float(gs.dist) + 2.2, float(gs.lane) * TrackData.LANE_W, 0.03)
		var hw := 1.3
		var pts := [Vector3(-hw, 0, 0), Vector3(hw, 0, 0), Vector3(hw, 0, 0.3), Vector3(-hw, 0, 0.3)]
		var w: Array[Vector3] = []
		for pp in pts:
			w.append(f * pp)
		st.set_normal(f.basis.y)
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(w[k])
	_mesh_node(st, glow_mat(c(2)), "GridMarks")


## Placas de turbo: base laranja translúcida + três divisas brilhantes apontando para a frente.
func _boost_pads() -> void:
	var base := SurfaceTool.new()
	base.begin(Mesh.PRIMITIVE_TRIANGLES)
	var chev := SurfaceTool.new()
	chev.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pd in track.boost_pads():
		var f := track.transform_at(pd.x, pd.y * TrackData.LANE_W, 0.1)
		_quad(base, f, Vector3(-1.6, 0, -6.4), Vector3(1.6, 0, -6.4), Vector3(1.6, 0, 6.4), Vector3(-1.6, 0, 6.4))
		var f2 := track.transform_at(pd.x, pd.y * TrackData.LANE_W, 0.16)
		for j in 4:
			var z := 4.2 - j * 2.9
			_quad(chev, f2, Vector3(-1.25, 0, z + 0.9), Vector3(0, 0, z - 1.0), Vector3(0, 0, z - 0.2), Vector3(-1.25, 0, z + 1.7))
			_quad(chev, f2, Vector3(0, 0, z - 1.0), Vector3(1.25, 0, z + 0.9), Vector3(1.25, 0, z + 1.7), Vector3(0, 0, z - 0.2))
	var bm := glow_mat(Color(1.0, 0.36, 0.05), 0.9)
	bm.render_priority = 1
	_mesh_node(base, bm, "BoostPadBase")
	var cm2 := glow_mat(Color(1.0, 0.93, 0.45))
	cm2.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm2.render_priority = 2
	_mesh_node(chev, cm2, "BoostPadChevrons")


func _quad(st: SurfaceTool, f: Transform3D, a: Vector3, b: Vector3, cc: Vector3, d: Vector3) -> void:
	st.set_normal(f.basis.y)
	for p in [a, b, cc, a, cc, d]:
		st.add_vertex(f * p)
