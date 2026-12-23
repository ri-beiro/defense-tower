class_name TrackBuilder
extends RefCounted
## Constrói a pista a partir de TrackData, com o visual do mundo (WorldData): deque que reflete o
## céu, zebra e setas pintadas nas curvas, barreiras com painéis e LED, casco com nervuras, pilares
## até o chão, pórticos e túneis do estilo do mundo, placas de curva, patrocinadores (marcas
## fictícias), arco de largada com semáforo, portões de poderes, grid e placas de turbo.
## Linhas e símbolos são SDF nos shaders (nítidos); malhas longas são divididas em trechos para o
## que está fora da tela não ser desenhado.

const STEP := 3.0
const EDGE := TrackData.ROAD_HALF + 0.6     ## deque inclui a faixa além da linha
const RAIL_OUT := EDGE + 0.8                ## borda externa do trilho
const CELL := 40.0
const SIGN_W := 3.8                         ## placa de curva (face)
const SIGN_H := 1.5
const SIGN_Y := 2.9                         ## altura do centro da placa sobre o deque
const AD_W := 9.0                           ## painel de patrocinador
const AD_H := AD_W * 0.25

const CHUNK_STEPS := 90                     ## passos por trecho de malha (~270 m)
const MOTIF := {"truss": 0, "clean": 1, "neon": 2, "crystal": 3, "stone": 4, "brass": 5}

var track: TrackData
var root: Node3D
var style := "moderno"
var theme: Array = []             ## [deque A, deque B, linhas, borda luminosa, trilho, destaque]
var world: Dictionary = {}
var arch := "truss"               ## família visual: truss, clean, neon, crystal, stone, brass
var tunnels: Array[Vector2] = []  ## trechos cobertos (início, fim) na distância da curva
var gantries: Array[float] = []   ## distâncias dos pórticos
var prop_mat: ShaderMaterial
var _frames: Array[Transform3D] = []
var _fstep := STEP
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
	world = WorldData.of(t.id)
	theme = world.road
	arch = String(world.arch)
	prop_mat = SceneryBuilder.prop_material(world)
	root = Node3D.new()
	root.name = "Track"
	parent.add_child(root)
	_index()
	_sample_frames()
	_plan_features()
	_road()
	_walls()
	_corner_signs()
	_holo_ads()
	_pylons()
	_start_finish()
	_gates()
	_grid_marks()
	_boost_pads()
	_gantries()
	_tunnels()


## Quadros da pista em passo regular que fecha exatamente na volta (usados por todas as malhas).
func _sample_frames() -> void:
	var n := int(ceil(track.length / STEP))
	_fstep = track.length / n
	_frames.resize(n + 1)
	for i in n:
		_frames[i] = track.frame(i * _fstep)
	_frames[n] = _frames[0]


func _k(d: float) -> float:
	var n := track.curvature.size()
	return track.curvature[int(fposmod(d, track.length) / TrackData.SAMPLE_STEP) % n]


func in_tunnel(d: float, pad := 0.0) -> bool:
	for t in tunnels:
		if d > t.x - pad and d < t.y + pad:
			return true
	return false


## Escolhe onde ficam túneis (trechos mais retos, longe da largada e dos portões) e pórticos.
func _plan_features() -> void:
	var stops: Array[float] = []
	for fr in track.gate_fracs():
		stops.append(track.curve_dist(fr * track.length))
	var start := track.curve_dist(0.0)
	var far := func(a: float, b: float) -> float: return absf(wrapf(a - b, -track.length * 0.5, track.length * 0.5))
	var L := 130.0 if String(world.tunnel) != "ring" else 150.0
	for ti in int(world.get("tunnels", 1)):
		var best := INF
		var bd := -1.0
		var d := 10.0
		while d < track.length - L - 10.0:
			var mid := d + L * 0.5
			var ok: bool = far.call(mid, start) > L * 0.5 + 130.0
			for s in stops:
				ok = ok and far.call(mid, s) > L * 0.5 + 40.0
			for t in tunnels:
				ok = ok and far.call(mid, (t.x + t.y) * 0.5) > track.length * 0.25
			if ok:
				var acc := 0.0
				var s := 0.0
				while s <= L:
					acc += absf(_k(d + s))
					s += 8.0
				if acc < best:
					best = acc
					bd = d
			d += 12.0
		if bd >= 0.0:
			tunnels.append(Vector2(bd, bd + L))
	var g := 60.0
	while g < track.length - 40.0:
		var ok2: bool = far.call(g, start) > 70.0 and not in_tunnel(g, 45.0) and absf(_k(g)) < 0.006
		for s in stops:
			ok2 = ok2 and far.call(g, s) > 55.0
		if ok2:
			gantries.append(g)
			g += 210.0
		else:
			g += 10.0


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

func _mesh_node(st: SurfaceTool, mat: Material, name: String, shadows := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


func _road() -> void:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/world/track_deck.gdshader")
	sm.set_shader_parameter("noise_tex", load("res://assets/textures/world_noise.png"))
	sm.set_shader_parameter("road_a", c(0))
	sm.set_shader_parameter("road_b", c(1))
	sm.set_shader_parameter("line_col", c(2))
	sm.set_shader_parameter("edge_col", c(3))
	sm.set_shader_parameter("hot_col", c(5))
	sm.set_shader_parameter("road_width", EDGE * 2.0)
	sm.set_shader_parameter("lane_w", TrackData.LANE_W)
	sm.set_shader_parameter("lanes", float(TrackData.LANES))
	sm.set_shader_parameter("motif", MOTIF.get(arch, 0))
	sm.set_shader_parameter("wet", 1.0 if world.weather == "rain" else 0.0)
	sm.set_shader_parameter("snow", 1.0 if world.weather == "snow" else 0.0)
	_strip([Vector2(-EDGE, 0), Vector2(EDGE, 0)], [Color.WHITE], [0.0], 0.0, sm, "Road", true)


## Extruda um perfil ao longo da volta em trechos. Cada segmento tem cor e tipo (UV2.x). side 0 =
## perfil já nas duas direções; ±1 espelha. No deque (`deck`), COLOR leva força e lado da curva.
func _strip(prof: Array, cols: Array, kinds: Array, side: float, mat: Material, nm: String, deck := false) -> void:
	var nseg := prof.size() - 1
	var sx := side if side != 0.0 else 1.0
	var nr: Array[Vector2] = []
	var per := [0.0]
	for i in nseg:
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[i + 1]
		nr.append(Vector2(-(b.y - a.y), b.x - a.x).normalized())
		per.append(per[i] + a.distance_to(b))
	var nf := _frames.size() - 1
	var i0 := 0
	var part := 0
	while i0 < nf:
		var i1 := mini(i0 + CHUNK_STEPS, nf)
		var rows := i1 - i0 + 1
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var U := PackedVector2Array()
		var U2 := PackedVector2Array()
		var C := PackedColorArray()
		var I := PackedInt32Array()
		for s in nseg:
			var base := V.size()
			var pa: Vector2 = prof[s]
			var pb: Vector2 = prof[s + 1]
			var kd := Vector2(float(kinds[s % kinds.size()]), 0)
			var cc: Color = cols[s % cols.size()]
			for r in rows:
				var f := _frames[i0 + r]
				var d := (i0 + r) * _fstep
				var bk := track.bank_at(d) / TrackData.BANK_MAX
				var nn := f.basis.x * nr[s].x * sx + f.basis.y * nr[s].y
				V.append(f.origin + f.basis.x * pa.x * sx + f.basis.y * pa.y)
				V.append(f.origin + f.basis.x * pb.x * sx + f.basis.y * pb.y)
				N.append(nn)
				N.append(nn)
				if deck:
					U.append(Vector2(0, d))
					U.append(Vector2(1, d))
				else:
					U.append(Vector2(per[s], d))
					U.append(Vector2(per[s + 1], d))
				U2.append(kd)
				U2.append(kd)
				var col2 := Color(absf(bk), 1.0 if bk > 0.0 else 0.0, 0) if deck else Color(cc, absf(bk))
				C.append(col2)
				C.append(col2)
			for r in rows - 1:
				var q := base + r * 2
				if sx > 0.0:
					I.append_array(PackedInt32Array([q, q + 3, q + 1, q, q + 2, q + 3]))
				else:
					I.append_array(PackedInt32Array([q, q + 1, q + 3, q, q + 3, q + 2]))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = V
		arr[Mesh.ARRAY_NORMAL] = N
		arr[Mesh.ARRAY_TEX_UV] = U
		arr[Mesh.ARRAY_TEX_UV2] = U2
		arr[Mesh.ARRAY_COLOR] = C
		arr[Mesh.ARRAY_INDEX] = I
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = nm if part == 0 else "%s%d" % [nm, part]
		mi.mesh = am
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		part += 1
		i0 = i1


## Barreira lateral (parede com painéis, calha de LED, topo arredondado) + casco por fora e por baixo.
func _walls() -> void:
	var h: float = {"truss": 1.05, "clean": 0.85, "neon": 0.75, "crystal": 0.9, "stone": 1.15, "brass": 1.0}.get(arch, 1.0)
	var rail := c(4)
	var dk := c(1)
	var e := EDGE
	var prof := [Vector2(e, 0.0), Vector2(e + 0.10, h * 0.60), Vector2(e + 0.20, h * 0.62), Vector2(e + 0.20, h * 0.80),
		Vector2(e + 0.12, h * 0.84), Vector2(e + 0.20, h * 0.96), Vector2(e + 0.36, h), Vector2(e + 0.62, h), Vector2(e + 0.78, h * 0.92),
		Vector2(RAIL_OUT, h * 0.55), Vector2(RAIL_OUT + 0.55, -0.35), Vector2(RAIL_OUT + 0.45, -0.95),
		Vector2(e * 0.62, -1.9), Vector2(e * 0.55, -2.1), Vector2(0.0, -2.2)]
	var cols := [rail, dk.darkened(0.4), dk, dk.darkened(0.4), rail, rail, rail.lightened(0.1), rail, rail.darkened(0.1),
		rail.darkened(0.12), rail.darkened(0.35), dk.lerp(rail, 0.22), dk, dk.darkened(0.2)]
	var kinds := [1.0, 0.0, 2.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 3.0, 0.0, 3.0, 2.0, 0.0]
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/world/track_wall.gdshader")
	m.set_shader_parameter("noise_tex", load("res://assets/textures/world_noise.png"))
	m.set_shader_parameter("edge_col", c(3))
	m.set_shader_parameter("hot_col", c(5))
	m.set_shader_parameter("rail_col", rail)
	_strip(prof, cols, kinds, 1.0, m, "HullR")
	_strip(prof, cols, kinds, -1.0, m, "HullL")


func _multi(mesh: Mesh, mat: Material, xs: Array, nm: String) -> MultiMeshInstance3D:
	if xs.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


## Pilares do deque até o chão (ou propulsores de levitação nos mundos sem chão).
func add_supports(ter: TerrainBuilder) -> void:
	var head := MeshKit.new()
	var rail := c(4).darkened(0.10)
	var dk := c(1).lerp(c(4), 0.25)
	if ter.active():
		head.block(15.0, 1.1, 2.6, 0.5, dk, Vector2.ZERO, MeshKit.at(0, -2.4, 0))
		head.tube([Vector3(-6.4, -2.6, 0), Vector3(-3.4, -4.0, 0), Vector3(0, -6.4, 0)], 0.75, 1.15, 8, rail)
		head.tube([Vector3(6.4, -2.6, 0), Vector3(3.4, -4.0, 0), Vector3(0, -6.4, 0)], 0.75, 1.15, 8, rail)
		head.torus(1.35, 0.22, 16, 6, c(3), Vector2(1.1, 0), MeshKit.at(0, -6.9, 0))
	else:
		for sx in [-4.6, 4.6]:
			head.lathe([Vector2(1.5, -3.6), Vector2(1.9, -2.6), Vector2(1.7, -1.9)], 14, rail, Vector2.ZERO, MeshKit.at(sx, 0, 0))
			head.lathe([Vector2(0.01, -3.9), Vector2(1.2, -3.75), Vector2(1.45, -3.6)], 14, c(3), Vector2(1.3, 0), MeshKit.at(sx, 0, 0))
	var shaft := MeshKit.new()
	shaft.lathe([Vector2(1.5, 0.0), Vector2(1.15, 0.25), Vector2(1.1, 1.0)], 12, rail.darkened(0.12), Vector2.ZERO, Transform3D.IDENTITY, rail)
	var hx := []
	var sx2 := []
	var n := int(track.length / 38.0)
	for i in n:
		var f := track.frame(track.length * i / n)
		var fw := Vector3(f.basis.z.x, 0, f.basis.z.z).normalized()
		hx.append(Transform3D(f.basis, f.origin))
		if ter.active():
			var top := f.origin + f.basis.y * -6.2
			var gy := ter.height(top.x, top.z) - 3.0 - (12.0 if ter.kind == "clouds" else 0.0)
			var b := Basis(Vector3.UP.cross(fw).normalized(), Vector3.UP, fw)
			sx2.append(Transform3D(b.scaled_local(Vector3(1, maxf(1.0, top.y - gy), 1)), Vector3(top.x, gy, top.z)))
	_multi(head.commit(), prop_mat, hx, "SupportHeads")
	_multi(shaft.commit(), prop_mat, sx2, "Supports")


# ───────────────────── pórticos e túneis ─────────────────────

const GW := RAIL_OUT + 2.6        ## meia largura livre dos pórticos
const GH := 11.5                  ## altura livre


func _gantries() -> void:
	var k := MeshKit.new()
	call("_g_" + arch, k)
	var xs := []
	for d in gantries:
		xs.append(track.frame(d))
	_multi(k.commit(), prop_mat, xs, "Gantries")


func _arc_pts(w: float, h: float, y0: float, n: int, p := 1.0) -> Array:
	var pts := []
	for i in n + 1:
		var a := PI * i / n
		# sin(PI) sai um fio abaixo de zero e a potência fracionada viraria NaN (ponto inválido na malha)
		pts.append(Vector3(cos(a) * w, y0 + pow(maxf(0.0, sin(a)), p) * h, 0))
	return pts


func _g_truss(k: MeshKit) -> void:
	var m := c(4)
	var dk := c(1).darkened(0.1)
	for s: float in [-1.0, 1.0]:
		k.rbox(2.6, 1.6, 3.4, 0.5, dk, Vector2.ZERO, MeshKit.at(s * (GW + 0.4), -1.6, 0))
		for z in [-0.9, 0.9]:
			for x in [-0.6, 0.6]:
				k.cyl(0.2, 0.2, GH + 1.4, 6, m, Vector2.ZERO, MeshKit.at(s * (GW + 0.4) + x, -0.4, z))
		for i in 5:
			var y := 0.6 + i * 2.2
			k.tube([Vector3(s * (GW + 0.4) - 0.6, y, 0.9), Vector3(s * (GW + 0.4) + 0.6, y + 2.2, 0.9)], 0.1, 0.1, 4, m)
			k.tube([Vector3(s * (GW + 0.4) - 0.6, y, -0.9), Vector3(s * (GW + 0.4) + 0.6, y + 2.2, -0.9)], 0.1, 0.1, 4, m)
		k.rbox(0.5, GH - 1.0, 0.5, 0.2, c(3), Vector2(1.2, 0), MeshKit.at(s * (GW - 0.45), 0.6, 0), 1)
	for z in [-0.9, 0.9]:
		k.block(GW * 2.0 + 2.4, 0.42, 0.42, 0.15, m, Vector2.ZERO, MeshKit.at(0, GH, z))
		k.block(GW * 2.0 + 2.4, 0.42, 0.42, 0.15, m, Vector2.ZERO, MeshKit.at(0, GH + 1.8, z))
		for i in 14:
			var x0 := -GW + i * GW * 2.0 / 14.0
			k.tube([Vector3(x0, GH + (0.0 if i % 2 == 0 else 1.8), z), Vector3(x0 + GW * 2.0 / 14.0, GH + (1.8 if i % 2 == 0 else 0.0), z)], 0.12, 0.12, 4, m)
	k.block(11.0, 2.6, 0.5, 0.24, dk.darkened(0.2), Vector2.ZERO, MeshKit.at(0, GH + 0.9, 1.35))
	for i in 5:
		k.block(1.1, 1.3, 0.2, 0.1, c(5) if i % 2 == 0 else c(3), Vector2(1.0, 0), MeshKit.at((i - 2) * 2.0, GH + 0.9, 1.65))


func _g_clean(k: MeshKit) -> void:
	k.tube(_arc_pts(GW + 0.8, GH + 1.4, -1.6, 26, 0.72), 0.95, 0.95, 12, c(4))
	k.tube(_arc_pts(GW - 0.15, GH + 0.5, -1.0, 26, 0.72), 0.17, 0.17, 6, c(3), Vector2(1.6, 0))
	k.tube(_arc_pts(GW + 1.75, GH + 2.3, -1.6, 26, 0.72), 0.2, 0.2, 6, c(5), Vector2(0.8, 0))
	for s: float in [-1.0, 1.0]:
		k.lathe([Vector2(2.0, -2.4), Vector2(1.8, -0.6), Vector2(1.1, 0.4)], 14, c(1), Vector2.ZERO, MeshKit.at(s * (GW + 0.8), 0, 0))
	k.rbox(8.6, 2.2, 0.9, 0.45, c(1).darkened(0.1), Vector2.ZERO, MeshKit.at(0, GH - 2.4, 0))
	k.rbox(7.4, 1.2, 0.3, 0.15, c(3), Vector2(0.8, 0), MeshKit.at(0, GH - 1.9, 0.5), 1)


func _g_neon(k: MeshKit) -> void:
	for layer in 2:
		var o := layer * 1.25
		var pts := [Vector3(-GW - o, -1.6, 0), Vector3(-GW - 2.2 - o, 5.2, 0), Vector3(-GW * 0.52, GH + o, 0), Vector3(GW * 0.52, GH + o, 0), Vector3(GW + 2.2 + o, 5.2, 0), Vector3(GW + o, -1.6, 0)]
		var fine := []
		for i in pts.size() - 1:
			for t in 4:
				fine.append(pts[i].lerp(pts[i + 1], t / 4.0))
		fine.append(pts[pts.size() - 1])
		k.tube(fine, 0.62 if layer == 1 else 0.24, 0.62 if layer == 1 else 0.24, 8, c(1).lightened(0.1) if layer == 1 else c(3), Vector2(0.0 if layer == 1 else 1.7, 0))
	for s: float in [-1.0, 1.0]:
		k.block(2.0, 3.0, 2.0, 0.6, c(4), Vector2.ZERO, MeshKit.at(s * (GW + 3.0), 5.2, 0))
		k.block(0.6, 2.2, 2.2, 0.25, c(5), Vector2(1.5, 0), MeshKit.at(s * (GW + 1.9), 5.2, 0))
		k.rbox(2.6, 2.0, 2.6, 0.7, c(1), Vector2.ZERO, MeshKit.at(s * (GW + 1.0), -2.2, 0))


func _g_crystal(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		k.boulder(3.0, 0.7, 11, 0.2, 5, c(1).darkened(0.1), c(1).lightened(0.2), MeshKit.ROCK, MeshKit.at(s * (GW + 2.0), -1.4, 0))
		for i in 7:
			var t := i / 6.0
			var a := t * PI * 0.47
			var p := Vector3(s * (GW + 1.6) * cos(a), sin(a) * (GH + 0.6) - 1.2, (i % 2) * 0.7 - 0.35)
			var cc := c(3) if i % 3 != 1 else c(5)
			var b := Basis(Vector3.BACK, s * (0.05 + a * 0.98))
			k.crystal(1.6 - t * 0.7, 6.4 - t * 2.4, 6, cc.darkened(0.42), cc.lightened(0.1), Transform3D(b, p), 0.34)
	k.crystal(1.3, 4.4, 6, c(5).darkened(0.3), c(5).lightened(0.2), Transform3D(Basis(Vector3.BACK, PI), Vector3(0, GH + 3.6, 0)), 0.6)


func _g_stone(k: MeshKit) -> void:
	var cs: Array = world.ground.get("cols", ["8a7068", "b09080", "d8c0a8", "6a5048"])
	var st := Color(String(cs[2])).lerp(Color(String(cs[3])), 0.35)
	for s: float in [-1.0, 1.0]:
		k.rbox(4.8, 1.8, 4.8, 0.6, st.darkened(0.25), Vector2(0, MeshKit.ROCK), MeshKit.at(s * (GW + 1.6), -2.0, 0))
		k.rbox(3.6, GH + 0.6, 3.6, 0.5, st, Vector2(0, MeshKit.ROCK), MeshKit.at(s * (GW + 1.6), -0.6, 0), 2, null, 0.84)
		for i in 3:
			k.block(1.2 - i * 0.2, 0.9, 0.24, 0.1, c(3), Vector2(1.2, 0), MeshKit.at(s * (GW + 1.6), 2.6 + i * 2.6, 1.80 - i * 0.07))
	k.rbox(GW * 2.0 + 8.4, 2.6, 4.0, 0.6, st.lightened(0.04), Vector2(0, MeshKit.ROCK), MeshKit.at(0, GH - 0.1, 0))
	k.rbox(GW * 2.0 + 5.2, 1.4, 3.2, 0.5, st.darkened(0.08), Vector2(0, MeshKit.ROCK), MeshKit.at(0, GH + 2.4, 0))
	k.lathe([Vector2(1.7, 0), Vector2(1.7, 0.4), Vector2(0.01, 0.45)], 20, c(5), Vector2(0.9, 0), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, GH + 1.2, 1.95)))
	k.block(GW * 1.5, 0.3, 0.2, 0.08, c(3), Vector2(1.2, 0), MeshKit.at(0, GH + 0.25, 2.05))


func _g_brass(k: MeshKit) -> void:
	var gold := Color("d8a24a")
	var R := GW + 1.4
	var x := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.8, 0))
	k.lathe([Vector2(R, -0.9), Vector2(R + 1.3, -0.9), Vector2(R + 1.5, -0.6), Vector2(R + 1.5, 0.6), Vector2(R + 1.3, 0.9), Vector2(R, 0.9), Vector2(R, -0.9)], 48, gold, Vector2.ZERO, x)
	k.torus(R - 0.1, 0.2, 48, 6, c(3), Vector2(1.5, 0), x)
	for i in 22:
		var a := i * TAU / 22.0
		k.block(1.4, 1.3, 1.9, 0.35, gold.darkened(0.12), Vector2.ZERO, x * Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * (R + 2.0), 0, sin(a) * (R + 2.0))))
	for i in 8:
		var a := i * TAU / 8.0 + 0.39
		k.ball(0.42, 8, c(4), Vector2.ZERO, x * MeshKit.at(cos(a) * (R + 0.75), 0.95, sin(a) * (R + 0.75)))


func _tunnels() -> void:
	for ti in tunnels.size():
		var t := tunnels[ti]
		match String(world.tunnel):
			"rock":
				_tunnel_rock(t, ti)
			"ring":
				_tunnel_rings(t)
			_:
				_tunnel_glass(t)


## Tubo de vidro: arcos brancos, casca clara e linha de luz no alto.
func _tunnel_glass(t: Vector2) -> void:
	var rib := MeshKit.new()
	rib.tube(_arc_pts(GW - 0.6, GH, -1.2, 22, 0.8), 0.42, 0.42, 8, c(4))
	rib.tube(_arc_pts(GW - 1.1, GH - 0.45, -0.6, 22, 0.8), 0.11, 0.11, 5, c(3), Vector2(1.6, 0))
	for s: float in [-1.0, 1.0]:
		rib.rbox(1.9, 2.4, 1.7, 0.5, c(1), Vector2.ZERO, MeshKit.at(s * (GW - 0.6), -2.2, 0))
	var xs := []
	var n := int((t.y - t.x) / 9.0)
	for i in n + 1:
		xs.append(track.frame(lerpf(t.x, t.y, float(i) / n)))
	_multi(rib.commit(), prop_mat, xs, "TunnelRibs")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arc := _arc_pts(GW - 0.6, GH, -1.2, 22, 0.8)
	var steps := int((t.y - t.x) / 5.0)
	for j in steps + 1:
		var d := lerpf(t.x, t.y, float(j) / steps)
		var f := track.frame(d)
		for i in arc.size():
			var a := PI * i / (arc.size() - 1)
			st.set_normal((f.basis * Vector3(cos(a), sin(a), 0)).normalized())
			st.set_uv(Vector2(float(i) / (arc.size() - 1), d))
			st.add_vertex(f * arc[i])
	var w := arc.size()
	for j in steps:
		for i in w - 1:
			var q := j * w + i
			for v in [q, q + 1, q + w, q + 1, q + w + 1, q + w]:
				st.add_index(v)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/world/tunnel_glass.gdshader")
	m.set_shader_parameter("col", c(3).lerp(Color.WHITE, 0.6))
	m.set_shader_parameter("edge_col", c(3))
	_mesh_node(st, m, "TunnelGlass")


## Túnel escavado na rocha, com luminárias; por fora parece um morro que engole a pista.
func _tunnel_rock(t: Vector2, idx: int) -> void:
	var cs: Array = world.ground.get("cols", ["", "", "", ""])
	var c_out := Color(String(world.rocks.col)) if world.has("rocks") else Color(String(cs[3]))
	var c_top := c_out.lightened(0.15) if world.has("rocks") else Color(String(cs[1]))
	var nz := FastNoiseLite.new()
	nz.seed = 71 + idx
	nz.frequency = 0.06
	nz.fractal_octaves = 3
	var k := MeshKit.new()
	var L := t.y - t.x
	var steps := int(L / 5.0)
	var seg := 20
	var void_w: bool = world.ground.kind == "void"
	var inner := []
	var outer := []
	var cin := []
	var cout := []
	for j in steps + 1:
		var u := float(j) / steps
		var f := track.frame(t.x + u * L)
		var ri := PackedVector3Array()
		var ro := PackedVector3Array()
		var ends := smoothstep(0.0, 0.10, minf(u, 1.0 - u))
		for i in seg + 1:
			var a := PI * i / seg
			var lx := cos(a)
			var ly := pow(maxf(0.0, sin(a)), 0.75)
			var ns := nz.get_noise_3d(lx * 14.0, u * L, ly * 14.0)
			var w := GW + 0.7 + ns * 1.6
			ri.append(f * Vector3(lx * w, -2.6 + ly * (GH + 2.8 + ns * 1.8), 0))
			var a2 := lerpf(-0.42, PI + 0.42, float(i) / seg)
			var nh := nz.get_noise_3d(cos(a2) * 30.0 + 50.0, u * L * 0.7, sin(a2) * 30.0)
			var R := lerpf(3.2, 9.0, ends) + nh * 9.0 * ends
			var oy := sin(a2) * (GH + 2.0 + R)
			var ox := cos(a2) * (GW + 2.0 + R)
			if sin(a2) < 0.0:
				oy = sin(a2) * (14.0 if void_w else 46.0)
				ox = cos(a2) * (GW + 2.0 + R) * (0.75 if void_w else 1.25)
			ro.append(f * Vector3(ox, oy, 0))
		inner.append(ri)
		outer.append(ro)
		cin.append(c_out.darkened(0.42))
		cout.append(c_out.lerp(c_top, 0.35))
	# bocas: moldura grossa entre a parede interna e a externa
	var inv := []
	for r in inner:
		var rr: PackedVector3Array = r.duplicate()
		rr.reverse()
		inv.append(rr)
	k.grid(outer, cout, Vector2(0, MeshKit.ROCK), false)
	k.grid(inv, cin, Vector2(0, MeshKit.ROCK), false)
	k.grid([outer[0], inner[0]], [c_out.lightened(0.05)], Vector2(0, MeshKit.ROCK), false)
	k.grid([inner[steps], outer[steps]], [c_out.lightened(0.05)], Vector2(0, MeshKit.ROCK), false)
	var mi := MeshInstance3D.new()
	mi.name = "TunnelRock"
	mi.mesh = k.commit()
	var m := prop_mat.duplicate() as ShaderMaterial
	m.shader = _two_sided(m.shader)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# portais de luz nas bocas e luminárias por dentro
	var lamp := MeshKit.new()
	for s: float in [-1.0, 1.0]:
		lamp.rbox(0.5, 0.5, 3.2, 0.2, c(3), Vector2(1.7, 0), MeshKit.at(s * (GW - 0.9), 5.4, 0), 1)
		lamp.rbox(0.9, 0.35, 3.8, 0.15, c(1), Vector2.ZERO, MeshKit.at(s * (GW - 0.6), 5.95, 0), 1)
	lamp.block(3.0, 0.4, 1.2, 0.18, c(5).lightened(0.3), Vector2(1.4, 0), MeshKit.at(0, GH - 1.1, 0))
	var xs := []
	var n := int(L / 13.0)
	for i in n:
		xs.append(track.frame(t.x + L * (i + 0.5) / n))
	_multi(lamp.commit(), prop_mat, xs, "TunnelLamps")
	var por := MeshKit.new()
	por.tube(_arc_pts(GW + 0.6, GH + 0.8, -2.0, 24, 0.75), 0.85, 0.85, 9, c(4).darkened(0.05))
	por.tube(_arc_pts(GW - 0.3, GH - 0.1, -1.4, 24, 0.75), 0.18, 0.18, 6, c(5), Vector2(1.7, 0))
	_multi(por.commit(), prop_mat, [track.frame(t.x - 0.6), track.frame(t.y + 0.6)], "TunnelPortals")


static var _ts: Shader


static func _two_sided(s: Shader) -> Shader:
	if _ts == null:
		_ts = Shader.new()
		_ts.code = s.code.replace("cull_back", "cull_disabled").replace("uniform float night = 0.5;", "uniform float night = 0.5;")
	return _ts


## Sequência de aros de luz: cada um girado um pouco em relação ao anterior.
func _tunnel_rings(t: Vector2) -> void:
	var k := MeshKit.new()
	var x := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.4, 0))
	var R := GW + 0.7
	k.torus(R, 0.55, 40, 8, c(1).lightened(0.06), Vector2.ZERO, x, 1.3)
	k.torus(R - 0.62, 0.17, 40, 6, c(3), Vector2(1.7, 0), x)
	for i in 6:
		var a := i * TAU / 6.0
		k.block(1.7, 2.2, 3.0, 0.5, c(4), Vector2.ZERO, x * Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * (R + 0.5), 0, sin(a) * (R + 0.5))))
		k.block(0.4, 1.2, 1.7, 0.16, c(5), Vector2(1.5, 0), x * Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * (R - 0.42), 0, sin(a) * (R - 0.42))))
	var xs := []
	var n := int((t.y - t.x) / 11.0)
	for i in n + 1:
		var f := track.frame(lerpf(t.x, t.y, float(i) / n))
		var roll := Transform3D(Basis(Vector3.BACK, i * 0.17), Vector3(0, 1.4, 0)) * Transform3D(Basis(), Vector3(0, -1.4, 0))
		xs.append(f * roll)
	_multi(k.commit(), prop_mat, xs, "TunnelRings")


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


## Placas 3D no lado externo das curvas, voltadas para quem chega: corpo arredondado sobre um
## poste no trilho + face com três chevrons acendendo em sequência para o lado da curva.
## Duas MultiMesh (corpo e face) = duas draw calls para todas as placas.
func _corner_signs() -> void:
	var xs: Array[Transform3D] = []
	for sp in corner_spans():
		var d := sp.x + 6.0
		while d < sp.y - 4.0:
			var k := track.curvature[int(d / TrackData.SAMPLE_STEP) % track.curvature.size()]
			var side := -1.0 if k > 0.0 else 1.0   # lado externo
			var f := track.frame(d)
			var b := f.basis
			if side < 0.0:
				b = b * Basis.from_scale(Vector3(-1, 1, 1))   # espelha: chevrons sempre para dentro
			xs.append(Transform3D(b, f.origin + f.basis.x * ((RAIL_OUT + 1.35) * side) + f.basis.y * SIGN_Y))
			d += 14.0
	if xs.is_empty():
		return
	var body := MultiMesh.new()
	body.transform_format = MultiMesh.TRANSFORM_3D
	body.mesh = _sign_body_mesh()
	body.instance_count = xs.size()
	var face := MultiMesh.new()
	face.transform_format = MultiMesh.TRANSFORM_3D
	face.use_custom_data = true
	var qm := QuadMesh.new()
	qm.size = Vector2(SIGN_W, SIGN_H)
	face.mesh = qm
	face.instance_count = xs.size()
	for i in xs.size():
		body.set_instance_transform(i, xs[i])
		face.set_instance_transform(i, xs[i].translated_local(Vector3(0, 0, 0.13)))
		face.set_instance_custom_data(i, Color(fposmod(-float(i) * 0.13, 1.0), 0, 0, 0))
	var bm := solid(c(1).darkened(0.45), 0.35, 0.35)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.rim_enabled = true
	bm.rim = 0.4
	var fm := ShaderMaterial.new()
	fm.shader = load("res://assets/shaders/sign_chevron.gdshader")
	fm.set_shader_parameter("chev_col", c(5).lerp(Color("ffd23a"), 0.35))
	fm.set_shader_parameter("size", Vector2(SIGN_W, SIGN_H))
	for pair in [[body, bm, "CornerSignBody"], [face, fm, "CornerSignFace"]]:
		var mi := MultiMeshInstance3D.new()
		mi.name = pair[2]
		mi.multimesh = pair[0]
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


## Corpo da placa de curva: moldura arredondada com espessura + poste no lado interno (−x).
func _sign_body_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rounded_slab(st, SIGN_W + 0.26, SIGN_H + 0.26, 0.45, 0.22)
	var px := -SIGN_W * 0.5 + 0.45
	cylinder(st, 0.13, 0.17, -SIGN_Y - 0.4, -SIGN_H * 0.5, Transform3D(Basis(), Vector3(px, 0, -0.16)))
	return st.commit()


## Prisma de retângulo arredondado (frente +z, verso −z, lateral com normais suaves).
static func rounded_slab(st: SurfaceTool, w: float, h: float, r: float, depth: float, xf := Transform3D.IDENTITY, seg := 6) -> void:
	var ol: Array[Vector2] = []
	var on: Array[Vector2] = []
	var cs := [Vector2(w * 0.5 - r, h * 0.5 - r), Vector2(-w * 0.5 + r, h * 0.5 - r), Vector2(-w * 0.5 + r, -h * 0.5 + r), Vector2(w * 0.5 - r, -h * 0.5 + r)]
	for ci in 4:
		for k in seg + 1:
			var a := (float(ci) + float(k) / seg) * PI * 0.5
			var nn := Vector2(cos(a), sin(a))
			ol.append(cs[ci] + nn * r)
			on.append(nn)
	var zf := depth * 0.5
	var nb := xf.basis
	var cnt := ol.size()
	for i in cnt:
		var j := (i + 1) % cnt
		var a3 := Vector3(ol[i].x, ol[i].y, 0)
		var b3 := Vector3(ol[j].x, ol[j].y, 0)
		var fz := Vector3(0, 0, zf)
		st.set_normal((nb * Vector3.BACK).normalized())
		for p in [fz, b3 + fz, a3 + fz]:
			st.add_vertex(xf * p)
		st.set_normal((nb * Vector3.FORWARD).normalized())
		for p in [-fz, a3 - fz, b3 - fz]:
			st.add_vertex(xf * p)
		var na := (nb * Vector3(on[i].x, on[i].y, 0)).normalized()
		var nb2 := (nb * Vector3(on[j].x, on[j].y, 0)).normalized()
		st.set_normal(na); st.add_vertex(xf * (a3 + fz))
		st.set_normal(nb2); st.add_vertex(xf * (b3 + fz))
		st.set_normal(nb2); st.add_vertex(xf * (b3 - fz))
		st.set_normal(na); st.add_vertex(xf * (a3 + fz))
		st.set_normal(nb2); st.add_vertex(xf * (b3 - fz))
		st.set_normal(na); st.add_vertex(xf * (a3 - fz))


## Cilindro vertical (eixo y de y0 a y1) com normais suaves, para postes.
static func cylinder(st: SurfaceTool, r_top: float, r_bot: float, y0: float, y1: float, xf := Transform3D.IDENTITY, seg := 12) -> void:
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var n0 := (xf.basis * d0).normalized()
		var n1 := (xf.basis * d1).normalized()
		var b0 := d0 * r_bot + Vector3(0, y0, 0)
		var b1 := d1 * r_bot + Vector3(0, y0, 0)
		var t0 := d0 * r_top + Vector3(0, y1, 0)
		var t1 := d1 * r_top + Vector3(0, y1, 0)
		st.set_normal(n0); st.add_vertex(xf * b0)
		st.set_normal(n1); st.add_vertex(xf * t1)
		st.set_normal(n1); st.add_vertex(xf * b1)
		st.set_normal(n0); st.add_vertex(xf * b0)
		st.set_normal(n0); st.add_vertex(xf * t0)
		st.set_normal(n1); st.add_vertex(xf * t1)


## Painéis de patrocinadores (marcas fictícias) ao lado das retas: face com arte, cantos
## arredondados, moldura luminosa e brilho que varre (shader) + corpo com espessura por trás.
func _holo_ads() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frames := SurfaceTool.new()
	frames.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d := 45.0
	var i := 0
	while d < track.length - 20.0:
		var k := track.curvature[int(d / TrackData.SAMPLE_STEP) % track.curvature.size()]
		if absf(k) < 0.006 and not in_tunnel(d, 16.0):
			var xf := _ad_panel(st, d, -1.0 if (i % 2 == 0) else 1.0, i % 10, float(i) * 0.37)
			rounded_slab(frames, AD_W + 0.4, AD_H + 0.4, 0.62, 0.36, xf.translated_local(Vector3(0, 0, -0.2)))
			# braço de suporte até o trilho (por trás do painel)
			cylinder(frames, 0.16, 0.22, -4.6, -AD_H * 0.5, xf.translated_local(Vector3(0, 0, -0.3)))
			i += 1
			d += 70.0 + float(i % 3) * 20.0
		else:
			d += 15.0
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/holo_ad.gdshader")
	m.set_shader_parameter("atlas", load("res://assets/textures/space/holo_ads.png"))
	m.set_shader_parameter("frame_col", c(3))
	m.set_shader_parameter("size", Vector2(AD_W, AD_H))
	_mesh_node(st, m, "HoloAds")
	var fm := solid(c(1).darkened(0.6), 0.4, 0.35)
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.rim_enabled = true
	fm.rim = 0.35
	_mesh_node(frames, fm, "AdFrames")


## Face de um painel: retorna a transformação do painel (x = largura, y = altura, z = frente).
func _ad_panel(st: SurfaceTool, d: float, side: float, idx: int, phase: float) -> Transform3D:
	var f := track.frame(d)
	# painel inclinado ~35° para dentro, voltado para quem vem pela pista
	var center := f.origin + f.basis.x * ((RAIL_OUT + 4.0) * side) + f.basis.y * 4.2
	var face := (f.basis.z * 0.8 - f.basis.x * side * 0.6).normalized()  # normal: para trás e para a pista
	var right := f.basis.y.cross(face).normalized()
	var up := face.cross(right).normalized()
	var hw := AD_W * 0.5
	var hh := AD_H * 0.5
	var u0 := float(idx % 2) * 0.5
	var v0 := float(idx / 2) * 0.2
	var p00 := center - right * hw - up * hh
	var p10 := center + right * hw - up * hh
	var p01 := center - right * hw + up * hh
	var p11 := center + right * hw + up * hh
	st.set_normal(face)
	st.set_color(Color(fposmod(phase, 1.0), 0, 0))
	var vs := [[p00, Vector2(u0, v0 + 0.2), Vector2(0, 1)], [p10, Vector2(u0 + 0.5, v0 + 0.2), Vector2(1, 1)],
		[p11, Vector2(u0 + 0.5, v0), Vector2(1, 0)], [p00, Vector2(u0, v0 + 0.2), Vector2(0, 1)],
		[p11, Vector2(u0 + 0.5, v0), Vector2(1, 0)], [p01, Vector2(u0, v0), Vector2(0, 0)]]
	for vv in vs:
		st.set_uv(vv[1])
		st.set_uv2(vv[2])
		st.add_vertex(vv[0])
	return Transform3D(Basis(right, up, face), center)


## Pilares de luz nas laterais das retas, em ritmo regular (sensação de velocidade); uma onda de
## luz corre por eles no sentido da corrida. Uma MultiMesh = uma draw call.
func _pylons() -> void:
	var gates: Array[float] = []
	for fr in track.gate_fracs():
		gates.append(track.curve_dist(fr * track.length))
	var xs: Array[Transform3D] = []
	var ds: Array[float] = []
	var d := 40.0
	while d < track.length - 40.0:
		var k := track.curvature[int(d / TrackData.SAMPLE_STEP) % track.curvature.size()]
		var near_gate := false
		for g in gates:
			near_gate = near_gate or absf(g - d) < 14.0
		if absf(k) < 0.005 and not near_gate and not in_tunnel(d, 4.0):
			var f := track.frame(d)
			for side in [-1.0, 1.0]:
				xs.append(Transform3D(f.basis.scaled_local(Vector3.ONE * 0.68), f.origin + f.basis.x * ((RAIL_OUT - 0.28) * side) + f.basis.y * 1.45))
				ds.append(d)
		d += 24.0
	if xs.is_empty():
		return
	var cap := CapsuleMesh.new()
	cap.radius = 0.15
	cap.height = 2.6
	cap.radial_segments = 12
	cap.rings = 4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = cap
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
		mm.set_instance_custom_data(i, Color(ds[i], 0, 0, 0))
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/track_pylon.gdshader")
	m.set_shader_parameter("body_col", c(1).darkened(0.5))
	m.set_shader_parameter("glow_col", c(3))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Pylons"
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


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
	# arco de largada: torres, ponte em curva com LED e letreiro
	var g := Node3D.new()
	g.name = "StartArch"
	g.transform = f
	root.add_child(g)
	var k := MeshKit.new()
	var hull := c(4).darkened(0.10)
	var dk := Color("141a34")
	for s: float in [-1.0, 1.0]:
		k.rbox(5.4, 2.0, 5.4, 1.0, dk, Vector2.ZERO, MeshKit.at(s * (GW + 1.6), -2.2, 0))
		k.rbox(3.8, 15.5, 3.4, 1.2, hull, Vector2.ZERO, MeshKit.at(s * (GW + 1.6), -0.4, 0), 3, null, 0.8)
		k.rbox(0.4, 11.5, 0.5, 0.18, c(3), Vector2(1.1, 0), MeshKit.at(s * (GW - 0.30), 0.8, 0), 1)
		k.rbox(1.1, 9.6, 0.3, 0.14, c(5), Vector2(0.35, 0), MeshKit.at(s * (GW + 1.6), 1.6, 1.62), 1)
		k.ball(0.8, 12, c(5), Vector2(1.6, 0), MeshKit.at(s * (GW + 1.6), 16.4, 0))
		k.lathe([Vector2(1.3, 15.0), Vector2(0.8, 15.8), Vector2(0.5, 16.1)], 12, dk, Vector2.ZERO, MeshKit.at(s * (GW + 1.6), 0, 0))
	var beam := []
	for i in 21:
		var u := i / 20.0 * 2.0 - 1.0
		beam.append(Vector3(u * (GW + 1.4), 12.6 + (1.0 - u * u) * 2.6, 0))
	k.tube(beam, 1.25, 1.25, 12, hull)
	var led := []
	for p in beam:
		led.append(p + Vector3(0, -1.15, 0.62))
	k.tube(led, 0.17, 0.17, 6, c(3), Vector2(1.6, 0))
	k.block(17.5, 3.7, 1.7, 0.8, dk, Vector2.ZERO, MeshKit.at(0, 13.4, 0.9))
	k.block(17.9, 0.26, 1.9, 0.1, c(5), Vector2(1.3, 0), MeshKit.at(0, 15.35, 0.9))
	k.block(17.9, 0.26, 1.9, 0.1, c(3), Vector2(1.3, 0), MeshKit.at(0, 11.45, 0.9))
	k.block(9.6, 1.5, 1.0, 0.5, dk.darkened(0.3), Vector2.ZERO, MeshKit.at(0, 10.35, 0.9))
	var am := MeshInstance3D.new()
	am.mesh = k.commit()
	am.material_override = prop_mat
	am.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(am)
	var lbl := Label3D.new()
	lbl.text = "COSMO RACERS"
	lbl.font = load("res://assets/fonts/LilitaOne-Regular.ttf")
	lbl.font_size = 200
	lbl.pixel_size = 0.0092
	lbl.position = Vector3(0, 13.3, 1.82)
	lbl.modulate = Color("ffd23a")
	lbl.outline_size = 24
	lbl.outline_modulate = Color("0b1030")
	g.add_child(lbl)
	var lbl2: Label3D = lbl.duplicate()
	lbl2.position = Vector3(0, 13.3, -0.05)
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
		sm.radius = 0.52
		sm.height = 1.04
		sp.mesh = sm
		sp.material_override = m
		sp.position = Vector3((i - 2) * 1.7, 10.35, 1.32)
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


## Portões de poderes: moldura chanfrada com LED duplo, garras brancas e cortina hexagonal de energia.
func _gates() -> void:
	var k := MeshKit.new()
	var cy := Color("5ff3ff")
	var gd := Color("ffd23a")
	var outline := func(o: float) -> Array:
		var pts := [Vector2(-GW * 0.62, -1.4 - o), Vector2(-GW - o, 2.6), Vector2(-GW - o, 7.6), Vector2(-GW * 0.62, GH + 1.0 + o), Vector2(GW * 0.62, GH + 1.0 + o), Vector2(GW + o, 7.6), Vector2(GW + o, 2.6), Vector2(GW * 0.62, -1.4 - o)]
		var out := []
		for i in pts.size():
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % pts.size()]
			for t in 4:
				var q := a.lerp(b, t / 4.0)
				out.append(Vector3(q.x, q.y, 0))
		out.append(out[0])
		return out
	k.tube(outline.call(1.0), 0.95, 0.95, 10, Color("1c2450"))
	k.tube(outline.call(-0.15), 0.2, 0.2, 6, cy, Vector2(1.8, 0))
	k.tube(outline.call(2.1), 0.17, 0.17, 6, gd, Vector2(1.5, 0))
	for s: float in [-1.0, 1.0]:
		k.block(2.6, 6.4, 3.0, 0.8, Color("eef2ff"), Vector2.ZERO, MeshKit.at(s * (GW + 1.1), 5.1, 0))
		k.block(0.5, 4.4, 3.2, 0.2, gd, Vector2(1.2, 0), MeshKit.at(s * (GW + 1.1), 5.1, 0))
	k.block(12.6, 3.0, 2.4, 0.8, Color("1c2450"), Vector2.ZERO, MeshKit.at(0, GH + 2.2, 0))
	var frame_mesh := k.commit()
	for frac in track.gate_fracs():
		var d: float = frac * track.length
		var g := Node3D.new()
		g.name = "Gate"
		g.transform = track.transform_at(d, 0.0)
		root.add_child(g)
		var fr := MeshInstance3D.new()
		fr.mesh = frame_mesh
		fr.material_override = prop_mat
		fr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(fr)
		var cur := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(GW * 2.0 - 0.4, GH + 0.6)
		cur.mesh = qm
		cur.position = Vector3(0, GH * 0.5 + 0.3, 0)
		var cm := ShaderMaterial.new()
		cm.shader = load("res://assets/shaders/world/gate_curtain.gdshader")
		cm.set_shader_parameter("aspect", qm.size.x / qm.size.y)
		cur.material_override = cm
		cur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(cur)
		var lbl := Label3D.new()
		lbl.text = "PORTÃO DE PODER"
		lbl.font = load("res://assets/fonts/LilitaOne-Regular.ttf")
		lbl.font_size = 150
		lbl.pixel_size = 0.005
		lbl.position = Vector3(0, GH + 2.2, 1.3)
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


## Placas de turbo: base laranja arredondada com quatro chevrons acendendo em sequência para a
## frente (shader SDF). Todas numa malha só.
func _boost_pads() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pd in track.boost_pads():
		var f := track.transform_at(pd.x, pd.y * TrackData.LANE_W, 0.1)
		st.set_normal(f.basis.y)
		var vs := [[Vector3(-1.6, 0, 6.4), Vector2(0, 0)], [Vector3(1.6, 0, 6.4), Vector2(1, 0)],
			[Vector3(1.6, 0, -6.4), Vector2(1, 1)], [Vector3(-1.6, 0, -6.4), Vector2(0, 1)]]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_uv(vs[k][1])
			st.add_vertex(f * vs[k][0])
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/boost_pad.gdshader")
	m.render_priority = 1
	_mesh_node(st, m, "BoostPads")

