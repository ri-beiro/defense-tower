class_name TrackBuilder
extends RefCounted
## Constrói a pista 3D a partir de TrackData: asfalto (shader), zebras nas curvas, áreas de
## escape, muros com publicidade fictícia, largada/chegada com pórtico e semáforo, portões de
## habilidade, arquibancadas e grid. Tudo agrupado em poucas malhas (poucas draw calls).

const STEP := 3.0
const EDGE := TrackData.ROAD_HALF + 0.6     ## asfalto inclui a faixa além da linha
const KERB_W := 1.4
const RUNOFF := 11.0
const WALL_OFF := TrackData.ROAD_HALF + 10.0
const WALL_H := 1.15

const STYLE_GROUND := {
	"urbano": "concrete", "noturno": "concrete", "costeiro": "sand", "montanha": "grass", "deserto": "sand",
	"moderno": "grass", "tecnico": "grass", "velocidade": "grass",
}
const STYLE_RUNOFF := {
	"urbano": "concrete", "noturno": "concrete", "costeiro": "gravel", "montanha": "gravel", "deserto": "gravel",
	"moderno": "concrete", "tecnico": "gravel", "velocidade": "grass",
}
const STYLE_WALL := {
	"urbano": [Color("d9dadc"), Color("c8102e")], "noturno": [Color("2a2d34"), Color("00d0ff")],
	"costeiro": [Color("f0f0f0"), Color("0091d5")], "montanha": [Color("e8e8e8"), Color("2e8b57")],
	"deserto": [Color("e9dcc4"), Color("d46a00")], "moderno": [Color("e4e6ea"), Color("7a3fb0")],
	"tecnico": [Color("e8e8e8"), Color("c8102e")], "velocidade": [Color("eeeeee"), Color("ff5a1f")],
}

var track: TrackData
var root: Node3D
var style := "moderno"
var gate_nodes: Array[Node3D] = []
var start_lights: Array[MeshInstance3D] = []
var light_mats: Array[StandardMaterial3D] = []
var spatial: Dictionary = {}     # célula -> Array[Vector3] (amostras do eixo)
const CELL := 40.0


static func tex(name: String) -> Texture2D:
	return load("res://assets/textures/%s.png" % name)


static func mat_tex(name: String, uv_scale := Vector3.ONE, rough := 0.9, world := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(name)
	m.roughness = rough
	m.uv1_scale = uv_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if world:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
	return m


func build(t: TrackData, parent: Node3D) -> void:
	track = t
	style = t.style
	root = Node3D.new()
	root.name = "Track"
	parent.add_child(root)
	_index()
	_road()
	_kerbs()
	_runoff()
	_walls_and_ads()
	_start_finish()
	_gates()
	_grandstands()
	_grid_marks()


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


# ───────────────────── fitas ao longo da pista ─────────────────────

## Gera uma fita entre as laterais a e b (m), com altura relativa ha/hb. uv_v_per_m controla o V.
func _ribbon(st: SurfaceTool, a: float, b: float, ha: float, hb: float, uv_v_per_m: float, d0 := 0.0, d1 := -1.0, col := Color.WHITE) -> void:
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
		var pl := f.origin + f.basis.x * a + f.basis.y * ha
		var pr := f.origin + f.basis.x * b + f.basis.y * hb
		var v := dd * uv_v_per_m
		if not first:
			var n := f.basis.y
			st.set_color(col)
			st.set_normal(n)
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
	_ribbon(st, -EDGE, EDGE, 0.0, 0.0, 1.0)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/road.gdshader")
	sm.set_shader_parameter("asphalt", tex("asphalt"))
	sm.set_shader_parameter("road_width", EDGE * 2.0)
	sm.set_shader_parameter("lane_w", TrackData.LANE_W)
	if track.lighting == "nublado":
		sm.set_shader_parameter("wet", 0.35)
	_mesh_node(st, sm, "Road")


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


func _kerbs() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sp in corner_spans():
		_ribbon(st, EDGE, EDGE + KERB_W, 0.02, 0.07, 0.5, sp.x, sp.y)
		_ribbon(st, -EDGE - KERB_W, -EDGE, 0.07, 0.02, 0.5, sp.x, sp.y)
	_mesh_node(st, mat_tex("kerb", Vector3.ONE, 0.6), "Kerbs")


func _runoff() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ribbon(st, EDGE, EDGE + RUNOFF, -0.02, -0.25, 0.08)
	_ribbon(st, -EDGE - RUNOFF, -EDGE, -0.25, -0.02, 0.08)
	var m := mat_tex(STYLE_RUNOFF.get(style, "grass"), Vector3(1, 1, 1) * 0.12, 0.95, true)
	_mesh_node(st, m, "Runoff")


func _walls_and_ads() -> void:
	var cols: Array = STYLE_WALL.get(style, [Color.WHITE, Color.RED])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var off: float = WALL_OFF * side
		# face interna (voltada para a pista) e topo; faixa colorida via cor de vértice
		_wall_strip(st, off, 0.0, WALL_H * 0.72, cols[0], side)
		_wall_strip(st, off, WALL_H * 0.72, WALL_H, cols[1], side)
		_wall_top(st, off, side, cols[1])
	var wm := StandardMaterial3D.new()
	wm.vertex_color_use_as_albedo = true
	wm.roughness = 0.7
	if style == "noturno" or track.lighting == "noite":
		wm.emission_enabled = true
		wm.emission = cols[1] * 0.0
	_mesh_node(st, wm, "Walls", true)
	# placas de publicidade (lado externo das retas, uma malha só)
	var ads := SurfaceTool.new()
	ads.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d := 40.0
	var i := 0
	while d < track.length - 10.0:
		var k := track.curvature[int(d / TrackData.SAMPLE_STEP) % track.curvature.size()]
		var side := -1.0 if k > 0.0 else 1.0   # lado externo da curva/reta
		_ad_board(ads, d, side, i % 10)
		i += 1
		d += 55.0 + float(i % 3) * 15.0
	var am := StandardMaterial3D.new()
	am.albedo_texture = tex("ads")
	am.roughness = 0.45
	if track.lighting in ["noite", "por_do_sol"]:
		am.emission_enabled = true
		am.emission_texture = tex("ads")
		am.emission_energy_multiplier = 0.55 if track.lighting == "noite" else 0.2
	_mesh_node(ads, am, "Ads")


func _wall_strip(st: SurfaceTool, off: float, h0: float, h1: float, col: Color, side: float) -> void:
	var d := 0.0
	var prev_a := Vector3.ZERO
	var prev_b := Vector3.ZERO
	var first := true
	while d <= track.length + 0.01:
		var f := track.frame(minf(d, track.length))
		var a := f.origin + f.basis.x * off + Vector3.UP * h0
		var b := f.origin + f.basis.x * off + Vector3.UP * h1
		if not first:
			st.set_color(col)
			st.set_normal(-f.basis.x * side)
			if side > 0:
				st.add_vertex(prev_a); st.add_vertex(b); st.add_vertex(prev_b)
				st.add_vertex(prev_a); st.add_vertex(a); st.add_vertex(b)
			else:
				st.add_vertex(prev_a); st.add_vertex(prev_b); st.add_vertex(b)
				st.add_vertex(prev_a); st.add_vertex(b); st.add_vertex(a)
		prev_a = a
		prev_b = b
		first = false
		d += STEP * 2.0


func _wall_top(st: SurfaceTool, off: float, side: float, col: Color) -> void:
	var d := 0.0
	var pa := Vector3.ZERO
	var pb := Vector3.ZERO
	var first := true
	while d <= track.length + 0.01:
		var f := track.frame(minf(d, track.length))
		var a := f.origin + f.basis.x * off + Vector3.UP * WALL_H
		var b := f.origin + f.basis.x * (off + 0.5 * side) + Vector3.UP * WALL_H
		if not first:
			st.set_color(col.darkened(0.2))
			st.set_normal(Vector3.UP)
			if side > 0:
				st.add_vertex(pa); st.add_vertex(b); st.add_vertex(pb)
				st.add_vertex(pa); st.add_vertex(a); st.add_vertex(b)
			else:
				st.add_vertex(pa); st.add_vertex(pb); st.add_vertex(b)
				st.add_vertex(pa); st.add_vertex(b); st.add_vertex(a)
		pa = a
		pb = b
		first = false
		d += STEP * 2.0


func _ad_board(st: SurfaceTool, d: float, side: float, idx: int) -> void:
	var w := 7.0
	var f0 := track.frame(d)
	var f1 := track.frame(minf(track.length, d + w))
	var off := (WALL_OFF - 0.3) * side
	var y0 := WALL_H + 0.05
	var y1 := y0 + 1.75
	var a0 := f0.origin + f0.basis.x * off
	var a1 := f1.origin + f1.basis.x * off
	var u0 := float(idx % 2) * 0.5
	var v0 := float(idx / 2) * 0.2
	var n := -f0.basis.x * side
	st.set_normal(n)
	var p00 := a0 + Vector3.UP * y0
	var p10 := a1 + Vector3.UP * y0
	var p01 := a0 + Vector3.UP * y1
	var p11 := a1 + Vector3.UP * y1
	# texto legível para quem vem pela pista: inverte U conforme o lado
	var ua := u0 if side < 0 else u0 + 0.5
	var ub := u0 + 0.5 if side < 0 else u0
	var verts := [[p00, Vector2(ua, v0 + 0.2)], [p10, Vector2(ub, v0 + 0.2)], [p11, Vector2(ub, v0)],
		[p00, Vector2(ua, v0 + 0.2)], [p11, Vector2(ub, v0)], [p01, Vector2(ua, v0)]]
	if side > 0:
		verts = [verts[0], verts[2], verts[1], verts[3], verts[5], verts[4]]
	for vv in verts:
		st.set_uv(vv[1])
		st.add_vertex(vv[0])


# ───────────────────── largada, portões, arquibancadas ─────────────────────

func _box(size: Vector3, xf: Transform3D, mat: Material, parent: Node3D = null, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.transform = xf
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else root).add_child(mi)
	return mi


static func solid(c: Color, metal := 0.0, rough := 0.6, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


func _start_finish() -> void:
	var f := track.transform_at(0.0, 0.0)
	# faixa quadriculada
	var q := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(EDGE * 2.0, 2.4)
	q.mesh = pm
	q.transform = f.translated_local(Vector3(0, 0.025, 0))
	var cm := mat_tex("checker", Vector3(EDGE * 2.0 / 2.4, 1, 1), 0.7)
	q.material_override = cm
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(q)
	# pórtico
	var g := Node3D.new()
	g.name = "Gantry"
	g.transform = f
	root.add_child(g)
	var dark := solid(Color("1b1d22"), 0.6, 0.35)
	var red := solid(Color("d7261e"), 0.2, 0.4)
	var span := WALL_OFF * 2.0
	for s in [-1.0, 1.0]:
		_box(Vector3(0.9, 8.2, 0.9), Transform3D(Basis(), Vector3(s * (span / 2.0 - 0.6), 4.1, 0)), dark, g)
	_box(Vector3(span, 1.6, 1.1), Transform3D(Basis(), Vector3(0, 7.6, 0)), dark, g)
	_box(Vector3(span, 0.25, 1.15), Transform3D(Basis(), Vector3(0, 6.7, 0)), red, g)
	var lbl := Label3D.new()
	lbl.text = "APEX RUSH"
	lbl.font = load("res://assets/fonts/TitilliumWeb-Black.ttf")
	lbl.font_size = 220
	lbl.pixel_size = 0.0055
	lbl.position = Vector3(0, 7.62, 0.58)
	lbl.rotation.y = 0.0
	lbl.modulate = Color.WHITE
	lbl.outline_size = 0
	g.add_child(lbl)
	var lbl2 := lbl.duplicate()
	lbl2.position = Vector3(0, 7.62, -0.58)
	lbl2.rotation.y = PI
	g.add_child(lbl2)
	# semáforo de largada: 5 luzes voltadas para o grid
	for i in 5:
		var m := solid(Color(0.12, 0.02, 0.02), 0.0, 0.3, 0.0)
		m.emission_enabled = true
		m.emission = Color(1, 0.08, 0.05)
		m.emission_energy_multiplier = 0.0
		var sp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.32
		sm.height = 0.64
		sp.mesh = sm
		sp.material_override = m
		sp.position = Vector3((i - 2) * 1.0, 6.05, 0.3)
		g.add_child(sp)
		start_lights.append(sp)
		light_mats.append(m)


## Estado do semáforo: n luzes vermelhas acesas (0..5) ou verde.
func set_start_lights(n: int, green := false) -> void:
	for i in light_mats.size():
		var m := light_mats[i]
		if green:
			m.emission = Color(0.1, 1.0, 0.3)
			m.emission_energy_multiplier = 3.0
		else:
			m.emission = Color(1, 0.08, 0.05)
			m.emission_energy_multiplier = 3.5 if i < n else 0.0


func _gates() -> void:
	var gm := solid(Color("15171c"), 0.7, 0.3)
	for frac in RaceSim.GATE_FRACTIONS:
		var d: float = frac * track.length
		var f := track.transform_at(d, 0.0)
		var g := Node3D.new()
		g.name = "Gate"
		g.transform = f
		root.add_child(g)
		var span := EDGE * 2.0 + 3.0
		for s in [-1.0, 1.0]:
			_box(Vector3(0.7, 6.2, 0.7), Transform3D(Basis(), Vector3(s * span / 2.0, 3.1, 0)), gm, g)
			var strip := _box(Vector3(0.12, 5.6, 0.12), Transform3D(Basis(), Vector3(s * (span / 2.0 - 0.4), 3.0, -0.36)), solid(Color("00e0ff"), 0, 0.3, 2.5), g, false)
			strip.name = "Strip"
		_box(Vector3(span + 0.7, 0.9, 0.8), Transform3D(Basis(), Vector3(0, 6.4, 0)), gm, g)
		_box(Vector3(span - 0.6, 0.18, 0.84), Transform3D(Basis(), Vector3(0, 6.0, 0)), solid(Color("00e0ff"), 0, 0.3, 2.5), g, false)
		var lbl := Label3D.new()
		lbl.text = "PORTÃO DE HABILIDADE"
		lbl.font = load("res://assets/fonts/TitilliumWeb-Black.ttf")
		lbl.font_size = 150
		lbl.pixel_size = 0.005
		lbl.position = Vector3(0, 6.42, 0.42)
		lbl.rotation.y = 0.0
		lbl.modulate = Color("e9fbff")
		g.add_child(lbl)
		# cortina de energia translúcida
		var cur := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(span - 0.8, 5.6)
		cur.mesh = qm
		cur.position = Vector3(0, 2.9, 0)
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.0, 0.85, 1.0, 0.13)
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		cur.material_override = cmat
		cur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(cur)
		gate_nodes.append(g)


func _grandstands() -> void:
	var crowd := mat_tex("crowd", Vector3(6, 2, 1), 0.85)
	var steel := solid(Color("2b2e36"), 0.6, 0.4)
	var roofm := solid(Color("e8e8ea"), 0.3, 0.5)
	# arquibancada principal na reta de largada (lado esquerdo) + outras em curvas marcantes
	var spots: Array = [[-60.0, -1.0, 140.0]]
	var spans := corner_spans()
	for i in mini(3, spans.size()):
		var sp: Vector2 = spans[(i * 2 + 1) % spans.size()]
		var mid := (sp.x + sp.y) * 0.5 - track.start_offset
		var k := track.curvature_at(mid)
		spots.append([mid - 40.0, -1.0 if k > 0.0 else 1.0, 80.0])   # lado externo da curva
	for s in spots:
		_stand(float(s[0]), float(s[1]), float(s[2]), crowd, steel, roofm)


func _stand(d0: float, side: float, length: float, crowd: Material, steel: Material, roofm: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 9
	var base_off := WALL_OFF + 3.0
	var d := d0
	while d < d0 + length:
		var fa := track.transform_at(d, 0.0)
		var fb := track.transform_at(d + 4.0, 0.0)
		for r in rows:
			var off0 := (base_off + r * 1.3) * side
			var off1 := (base_off + (r + 1) * 1.3) * side
			var h0 := 1.2 + r * 0.85
			var a0 := fa.origin + fa.basis.x * off0 + Vector3.UP * h0
			var a1 := fa.origin + fa.basis.x * off1 + Vector3.UP * (h0 + 0.85)
			var b0 := fb.origin + fb.basis.x * off0 + Vector3.UP * h0
			var b1 := fb.origin + fb.basis.x * off1 + Vector3.UP * (h0 + 0.85)
			var u0 := (d - d0) / 8.0
			var u1 := (d + 4.0 - d0) / 8.0
			var v0 := float(r) / rows
			var v1 := float(r + 1) / rows
			st.set_normal((-fa.basis.x * side + Vector3.UP).normalized())
			var quad := [[a0, Vector2(u0, v1)], [b0, Vector2(u1, v1)], [b1, Vector2(u1, v0)], [a0, Vector2(u0, v1)], [b1, Vector2(u1, v0)], [a1, Vector2(u0, v0)]]
			if side > 0:
				quad = [quad[0], quad[2], quad[1], quad[3], quad[5], quad[4]]
			for q in quad:
				st.set_uv(q[1])
				st.add_vertex(q[0])
		d += 4.0
	var mi := _mesh_node(st, crowd, "Stand", true)
	mi.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	# cobertura e colunas
	var mid := d0 + length * 0.5
	var fm := track.transform_at(mid, 0.0)
	var roof_off := (base_off + rows * 0.65) * side
	var roof := _box(Vector3(rows * 1.3 + 3.0, 0.3, length), Transform3D(fm.basis, fm.origin + fm.basis.x * roof_off + Vector3.UP * (1.2 + rows * 0.85 + 3.2)), roofm)
	roof.rotate_object_local(Vector3.FORWARD, 0.08 * side)
	var dd := d0
	while dd <= d0 + length:
		var fc := track.transform_at(dd, 0.0)
		_box(Vector3(0.35, 1.2 + rows * 0.85 + 3.2, 0.35), Transform3D(fc.basis, fc.origin + fc.basis.x * (base_off + rows * 1.3 + 0.5) * side + Vector3.UP * (0.6 + rows * 0.425 + 1.6)), steel)
		dd += 20.0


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
	_mesh_node(st, solid(Color(0.95, 0.95, 0.95), 0.0, 0.6), "GridMarks")
