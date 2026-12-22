class_name HangarBuilder
extends RefCounted
## Hangar 3D da nave, todo montado em código com cantos arredondados: salão redondo com cúpula e
## arcos, janelão panorâmico para o espaço (planeta, anéis e naves passando), plataforma com
## anéis de luz, luminária circular com facho, braço robótico de solda, bancadas, telas
## holográficas, tanques de energia e a equipe (MechanicNPC + robô ajudante).
## A luz e o céu são próprios (environment()), trocados pela câmera ao entrar.

const R := 13.0                  ## raio do salão
const TOP_Y := 0.30              ## altura do topo da plataforma
## Direção do centro do janelão: atrás da nave vista pela câmera automática.
const WIN_A := 2.164
const WIN_W := 0.80              ## meia abertura (rad)
const WIN_Y0 := 0.95
const WIN_Y1 := 7.2

var root: HangarRoot
var _quality := "medium"
var _m: ShaderMaterial           ## salão e móveis
var _sky_dir := Vector3.ZERO

const WALL := "53619c"
const WALL_LOW := "34406f"
const WHITE := "e6ecfb"
const ORANGE := "ff9a35"
const CYAN := "3fdcff"


func build(parent: Node3D, origin: Vector3, quality := "medium") -> Node3D:
	_quality = quality
	root = HangarRoot.new()
	root.name = "Hangar"
	root.position = origin
	parent.add_child(root)
	_m = HangarKit.mat(0.0, 1.0, "room")
	_sky_dir = Vector3(cos(WIN_A), 0, sin(WIN_A))
	_lights()
	_floor()
	_platform()
	_shell()
	_window()
	_space()
	_ceiling_lamp()
	_furniture()
	_screens()
	_robot_arm()
	_crew()
	root.setup_fx(_m)
	return root


## Transform (global) do topo da plataforma, onde a nave fica.
func lift_transform() -> Transform3D:
	return Transform3D(Basis(), root.global_position + Vector3(0, TOP_Y, 0))


## Ambiente próprio do hangar (a câmera usa este no lugar do da pista).
func environment() -> Environment:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/world/space_sky.gdshader")
	sm.set_shader_parameter("panorama", load("res://assets/textures/sky/serra_condor.jpg"))
	sm.set_shader_parameter("stars", 1.0)
	sm.set_shader_parameter("energy", 0.36)
	sm.set_shader_parameter("sun_size", 0.0)
	sm.set_shader_parameter("sun_dir", Vector3(0, -1, 0))
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("8fa2e6")
	e.ambient_light_energy = 0.5
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 5.0
	e.tonemap_exposure = 1.08
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.1
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.12
	e.adjustment_contrast = 1.06
	return e


# ───────────────────────── ajudas ─────────────────────────

func _at(a: float, r: float, y := 0.0, turn := 0.0) -> Transform3D:
	# posição polar, com −Z virado para o centro do salão
	var p := Vector3(cos(a) * r, y, sin(a) * r)
	return Transform3D(Basis(Vector3.UP, atan2(p.x, p.z) + turn), p)


## Parede curva vista de dentro: perfil (raio, altura) de cima para baixo, arco a0→a1.
func _arc(k: MeshKit, prof: Array, a0: float, a1: float, seg: int, col: Color, g := Vector2.ZERO) -> void:
	var rows := []
	for p: Vector2 in prof:
		var row := PackedVector3Array()
		for i in seg + 1:
			var a := lerpf(a0, a1, float(i) / seg)
			row.append(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
		rows.append(row)
	k.grid(rows, [col], g, false)


func _smooth(pts: Array, n := 6) -> Array:
	var out := []
	for i in pts.size() - 1:
		var p0 = pts[maxi(i - 1, 0)]
		var p1 = pts[i]
		var p2 = pts[i + 1]
		var p3 = pts[mini(i + 2, pts.size() - 1)]
		for j in n:
			out.append(p1.cubic_interpolate(p2, p0, p3, float(j) / n))
	out.append(pts[-1])
	return out


func _mesh(mesh: Mesh, m: Material, pos := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else root).add_child(mi)
	return mi


# ───────────────────────── luz ─────────────────────────

func _lights() -> void:
	var key := DirectionalLight3D.new()
	key.light_color = Color("fff1de")
	key.light_energy = 1.25
	key.light_specular = 0.5
	key.rotation_degrees = Vector3(-54, 118, 0)
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 24.0
	key.shadow_blur = 2.0
	key.shadow_opacity = 0.8
	key.shadow_bias = 0.04
	key.shadow_normal_bias = 1.2
	root.add_child(key)
	# contraluz do janelão (violeta) e duas luzes de canto que desenham o contorno da nave
	for o in [[_sky_dir * 6.0 + Vector3(0, 3.6, 0), "a98bff", 2.6, 11.0], [Vector3(5.2, 2.6, 3.2), "ffb066", 0.7, 8.0], [Vector3(-4.8, 2.4, -3.4), "4fd2ff", 1.1, 8.0]]:
		var l := OmniLight3D.new()
		l.position = o[0]
		l.light_color = Color(String(o[1]))
		l.light_energy = o[2]
		l.omni_range = o[3]
		l.omni_attenuation = 1.1
		root.add_child(l)


# ───────────────────────── piso e plataforma ─────────────────────────

func _floor() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(R * 2.1, R * 2.1)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/hangar_floor.gdshader")
	m.set_shader_parameter("window_dir", Vector2(_sky_dir.x, _sky_dir.z))
	m.set_shader_parameter("room", R)
	_mesh(pm, m)
	root.floor_mat = m


func _platform() -> void:
	var k := MeshKit.new()
	var w := HangarKit.c(WHITE)
	var d := HangarKit.c("2b3560")
	# degrau de baixo e topo, com bordas boleadas
	k.lathe([Vector2(4.05, 0.0), Vector2(4.05, 0.05), Vector2(4.0, 0.095), Vector2(3.9, 0.12), Vector2(2.95, 0.12)], 96, d)
	k.lathe([Vector2(3.0, 0.1), Vector2(3.0, 0.22), Vector2(2.965, 0.272), Vector2(2.9, 0.295), Vector2(2.82, 0.30), Vector2(2.42, 0.30)], 96, w)
	k.lathe([Vector2(2.42, 0.302), Vector2(1.2, 0.302), Vector2(0.001, 0.302)], 96, HangarKit.c("5a6cb4"))
	k.torus(2.42, 0.035, 96, 10, HangarKit.c("aebbe0", HangarKit.METAL), Vector2.ZERO, MeshKit.at(0, 0.30, 0))
	k.torus(3.01, 0.028, 96, 10, HangarKit.c(CYAN), Vector2(1.5, 0), MeshKit.at(0, 0.16, 0))
	k.torus(4.05, 0.024, 96, 10, HangarKit.c(ORANGE), Vector2(0.9, 0), MeshKit.at(0, 0.05, 0))
	# sapatas e luzes guia
	for i in 12:
		var a := TAU * i / 12.0
		k.rbox(0.46, 0.03, 0.16, 0.07, HangarKit.c("4a5a96"), Vector2.ZERO, _at(a, 3.5, 0.115), 4)
		k.capsule(0.022, 0.3, 8, HangarKit.c(CYAN), Vector2(1.2, 0), _at(a, 3.5, 0.147) * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO))
	HangarKit.node(k, root, _m)
	# anel giratório com marcas (no topo, sob a nave)
	var rk := MeshKit.new()
	for i in 24:
		var a := TAU * i / 24.0
		var ln := 0.34 if i % 6 == 0 else 0.16
		rk.capsule(0.016, ln, 8, HangarKit.c(CYAN if i % 6 else ORANGE), Vector2(1.3, 0), _at(a, 2.1 - ln * 0.5, 0.306) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	rk.torus(1.45, 0.012, 80, 8, HangarKit.c(CYAN), Vector2(1.0, 0), MeshKit.at(0, 0.304, 0))
	root.dial = HangarKit.node(rk, root, _m, false)


# ───────────────────────── salão ─────────────────────────

func _shell() -> void:
	var k := MeshKit.new()
	var wall := HangarKit.c(WALL, HangarKit.PANEL)
	var low := HangarKit.c(WALL_LOW, HangarKit.PANEL)
	var dome := HangarKit.c("414f8a", HangarKit.PANEL)
	var top := _smooth([Vector2(1.6, 10.9), Vector2(4.8, 10.5), Vector2(8.4, 9.5), Vector2(11.0, 8.2), Vector2(12.2, WIN_Y1)], 4)
	_arc(k, top, 0.0, TAU, 72, dome)
	var a0 := WIN_A + WIN_W
	var a1 := WIN_A - WIN_W + TAU
	_arc(k, _smooth([Vector2(12.2, WIN_Y1), Vector2(12.85, 5.4), Vector2(R, 3.2), Vector2(R, 1.9)], 3), a0, a1, 56, wall)
	_arc(k, [Vector2(R, 1.9), Vector2(R, WIN_Y0), Vector2(R, 0.3), Vector2(R, 0.0)], a0, a1, 56, low)
	_arc(k, [Vector2(R, WIN_Y0), Vector2(R, 0.5), Vector2(R, 0.0)], a1 - TAU, a0, 28, low)
	# rodapé e friso de luz contornando o salão
	k.torus(R - 0.05, 0.16, 96, 10, HangarKit.c("27305a"), Vector2.ZERO, MeshKit.at(0, 0.08, 0))
	k.torus(R - 0.06, 0.05, 72, 8, HangarKit.c(CYAN), Vector2(1.1, 0), MeshKit.at(0, 1.9, 0), 1.0, a0 + 0.02, a1 - 0.02)
	# arcos brancos que sobem até o lustre
	var rib := HangarKit.c(WHITE)
	for i in 10:
		var a := WIN_A + PI / 10.0 + TAU * i / 10.0
		var over_win := absf(angle_difference(a, WIN_A)) < WIN_W + 0.05
		var pts := []
		for p: Vector2 in _smooth([Vector2(1.7, 10.7), Vector2(4.8, 10.3), Vector2(8.3, 9.3), Vector2(10.85, 8.05), Vector2(12.0, 7.1), Vector2(12.65, 5.4), Vector2(12.8, 3.2), Vector2(12.8, 1.0), Vector2(12.8, 0.0)], 3):
			if over_win and p.y < WIN_Y1 + 0.35:
				continue
			pts.append(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
		k.tube(pts, 0.17, 0.24, 14, rib)
		if not over_win:
			k.capsule(0.05, 1.5, 10, HangarKit.c(ORANGE), Vector2(1.5, 0), _at(a, 12.52, 3.4))
			k.rbox(0.7, 0.5, 0.6, 0.2, HangarKit.c("2b3560"), Vector2.ZERO, _at(a, 12.75, 0.0), 5)
	k.torus(1.75, 0.3, 48, 14, rib, Vector2.ZERO, MeshKit.at(0, 10.75, 0), 0.6)
	k.lathe([Vector2(1.7, 10.95), Vector2(0.8, 11.0), Vector2(0.001, 11.0)].map(func(v): return v), 40, HangarKit.c("26305a"))
	HangarKit.node(k, root, _m, false)


func _window() -> void:
	var k := MeshKit.new()
	var a0 := WIN_A - WIN_W
	var a1 := WIN_A + WIN_W
	# moldura grossa com cantos redondos, acompanhando a curva da parede
	var loop := []
	var cr := 0.12          # raio do canto em ângulo (×R ≈ 1,5 m)
	var cy := 1.45
	var corner := func(ca: float, yy: float, sa: float, sy: float, from: float) -> void:
		for j in 9:
			var t := from + PI * 0.5 * j / 8.0
			loop.append(Vector2(ca + cos(t) * cr * sa, yy + sin(t) * cy * sy))
	corner.call(a1 - cr, WIN_Y1 - cy, 1.0, 1.0, 0.0)
	corner.call(a0 + cr, WIN_Y1 - cy, 1.0, 1.0, PI * 0.5)
	corner.call(a0 + cr, WIN_Y0 + cy, 1.0, 1.0, PI)
	corner.call(a1 - cr, WIN_Y0 + cy, 1.0, 1.0, PI * 1.5)
	# mais pontos nos lados compridos (a parede é curva)
	var full := []
	for i in loop.size():
		var p: Vector2 = loop[i]
		var q: Vector2 = loop[(i + 1) % loop.size()]
		var n := maxi(1, int(absf(p.x - q.x) / 0.08))
		for j in n:
			full.append(p.lerp(q, float(j) / n))
	full.append(full[0])
	var wall_r := func(y: float) -> float:
		return lerpf(R, 12.2, smoothstep(3.0, WIN_Y1 + 0.6, y))
	var ring := []
	var ring2 := []
	for p: Vector2 in full:
		var r: float = wall_r.call(p.y)
		ring.append(Vector3(cos(p.x) * (r - 0.05), p.y, sin(p.x) * (r - 0.05)))
		var c := Vector2(WIN_A, (WIN_Y0 + WIN_Y1) * 0.5)
		var q := c + (p - c) * Vector2(0.965, 0.93)
		ring2.append(Vector3(cos(q.x) * (r - 0.16), q.y, sin(q.x) * (r - 0.16)))
	k.tube(ring, 0.34, 0.34, 16, HangarKit.c(WHITE))
	k.tube(ring2, 0.055, 0.055, 10, HangarKit.c(CYAN), Vector2(1.7, 0))
	# cantos da parede que sobram fora da curva da moldura
	var fill := HangarKit.c(WALL, HangarKit.PANEL)
	for side: float in [-1.0, 1.0]:
		for up in [false, true]:
			var rows := []
			for j in 9:
				var f := j / 8.0
				var y: float = (WIN_Y1 - cy * f) if up else (WIN_Y0 + cy * (1.0 - f))
				var t: float = clampf((absf(y - ((WIN_Y1 - cy) if up else (WIN_Y0 + cy)))) / cy, 0.0, 1.0)
				var inner := cr * (1.0 - sqrt(maxf(0.0, 1.0 - t * t)))
				var r: float = wall_r.call(y)
				var aa := WIN_A + side * WIN_W
				var bb := aa - side * inner
				var row := PackedVector3Array()
				for i in 4:
					var a: float = lerpf(minf(aa, bb), maxf(aa, bb), i / 3.0)
					row.append(Vector3(cos(a) * r, y, sin(a) * r))
				rows.append(row)
			k.grid(rows, [fill], Vector2.ZERO, false)
	# montantes finos
	for f: float in [-0.33, 0.33]:
		var pts := []
		for j in 9:
			var y := lerpf(WIN_Y0, WIN_Y1, j / 8.0)
			var r: float = wall_r.call(y)
			pts.append(Vector3(cos(WIN_A + f * WIN_W) * r, y, sin(WIN_A + f * WIN_W) * r))
		k.tube(pts, 0.10, 0.10, 10, HangarKit.c("cfd9f2"))
	# banco/peitoril iluminado
	var sill := []
	for i in 25:
		var a := lerpf(a0 + 0.02, a1 - 0.02, i / 24.0)
		sill.append(Vector3(cos(a) * (R - 0.45), 0.52, sin(a) * (R - 0.45)))
	k.tube(sill, 0.26, 0.26, 14, HangarKit.c("3a4880"))
	HangarKit.node(k, root, _m, false)


## Lá fora: planeta com anéis e naves cruzando devagar.
func _space() -> void:
	var out := Node3D.new()
	root.add_child(out)
	var pl := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 26.0
	sm.height = 52.0
	sm.radial_segments = 64
	sm.rings = 32
	pl.mesh = sm
	pl.position = Vector3(cos(WIN_A - 0.2), 0, sin(WIN_A - 0.2)) * 118.0 + Vector3(0, 33.0, 0)
	pl.rotation = Vector3(0.3, 0.8, 0.25)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/world/planet.gdshader")
	m.set_shader_parameter("surface", load("res://assets/textures/space/planet_gas.png"))
	m.set_shader_parameter("tint", Color("ffd2a8"))
	m.set_shader_parameter("atmo", Color("ffc9ff"))
	m.set_shader_parameter("sky_col", Color("4a3490"))
	m.set_shader_parameter("sun_dir", (-_sky_dir * 0.75 + Vector3(0.5, 0.75, 0.0)).normalized())
	m.set_shader_parameter("sun_col", Color("fff0d8"))
	m.set_shader_parameter("haze", 0.06)
	pl.material_override = m
	pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.add_child(pl)
	root.planet = pl
	for i in 3:
		var s := Node3D.new()
		out.add_child(s)
		var k := MeshKit.new()
		var col: Color = HangarKit.c(["ff7a5a", "ffd15a", "7de8ff"][i])
		k.capsule(0.55, 3.4, 18, col, Vector2(0.15, 0), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
		k.rbox(3.6, 0.16, 1.1, 0.4, HangarKit.c(WHITE), Vector2(0.1, 0), MeshKit.at(0, -0.1, 0.6), 5)
		k.ball(0.4, 14, HangarKit.c("6ff0ff"), Vector2(1.2, 0), MeshKit.at(0, 0.36, -0.5))
		k.ball(0.42, 14, HangarKit.c("9fe8ff"), Vector2(2.4, 0), MeshKit.at(0, 0, 1.7))
		k.tube([Vector3(0, 0, 1.8), Vector3(0, 0, 5.0), Vector3(0, 0, 9.0)], 0.26, 0.01, 10, HangarKit.c("5fc8ff"), Vector2(1.3, 0))
		HangarKit.node(k, s, HangarKit.mat(0.0, 0.0, "out"), false)
		root.traffic.append(s)
	root.sky_dir = _sky_dir


func _ceiling_lamp() -> void:
	var k := MeshKit.new()
	var y := 7.1
	k.torus(2.9, 0.16, 80, 14, HangarKit.c(WHITE), Vector2.ZERO, MeshKit.at(0, y, 0), 0.8)
	k.torus(2.9, 0.085, 80, 10, HangarKit.c("fff4dc"), Vector2(2.0, 0), MeshKit.at(0, y - 0.1, 0))
	k.torus(1.55, 0.09, 60, 12, HangarKit.c("aebbe0", HangarKit.METAL), Vector2.ZERO, MeshKit.at(0, y + 0.5, 0))
	for i in 6:
		var a := TAU * i / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		k.tube([d * 2.85 + Vector3(0, y, 0), d * 2.3 + Vector3(0, y + 0.42, 0), d * 1.55 + Vector3(0, y + 0.5, 0)], 0.05, 0.05, 10, HangarKit.c("aebbe0", HangarKit.METAL))
		if i % 2 == 0:
			k.tube([d * 1.55 + Vector3(0, y + 0.5, 0), d * 1.6 + Vector3(0, 10.6, 0)], 0.035, 0.035, 8, HangarKit.c("2b3560"))
	root.lamp = HangarKit.node(k, root, _m, false)
	var cm := CylinderMesh.new()
	cm.top_radius = 2.7
	cm.bottom_radius = 3.3
	cm.height = y - 0.4
	cm.radial_segments = 48
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	var lm := ShaderMaterial.new()
	lm.shader = load("res://assets/shaders/light_cone.gdshader")
	lm.set_shader_parameter("col", Color("a8c4ff"))
	lm.set_shader_parameter("strength", 0.045)
	_mesh(cm, lm, Vector3(0, (y - 0.4) * 0.5 + 0.3, 0))
	root.cone_mat = lm


# ───────────────────────── móveis ─────────────────────────

func _furniture() -> void:
	var k := MeshKit.new()
	# tanques de energia ladeando o janelão
	for o in [[WIN_A - WIN_W - 0.17, "7dffb0"], [WIN_A + WIN_W + 0.17, "ffc24a"], [WIN_A + WIN_W + 0.40, "4fd8ff"]]:
		_tank(k, _at(o[0], 11.6), Color(String(o[1])))
	_workbench(k, _at(WIN_A + PI - 0.62, 11.4))
	_workbench(k, _at(WIN_A - WIN_W - 0.62, 11.3), true)
	_locker(k, _at(WIN_A + PI, 12.0))
	_locker(k, _at(WIN_A + PI + 0.30, 12.0), "ff9a35")
	_crates(k, _at(WIN_A + WIN_W + 0.86, 11.0, 0.0, 0.3))
	_crates(k, _at(WIN_A - WIN_W - 1.05, 11.2, 0.0, -0.5))
	_console(k, _at(WIN_A - 0.42, 5.9, 0.0, PI))
	_console(k, _at(WIN_A + 0.50, 6.2, 0.0, PI))
	# mangueiras no chão, da plataforma até os tanques
	for o in [[WIN_A - WIN_W - 0.17, 4.0, "ff9a35"], [WIN_A + WIN_W + 0.17, 4.0, "3fdcff"]]:
		var pts := []
		for j in 22:
			var f := j / 21.0
			var a := float(o[0]) + sin(f * 5.2) * 0.12 * (1.0 - f)
			var r := lerpf(4.0, 11.3, f)
			pts.append(Vector3(cos(a) * r, 0.07, sin(a) * r))
		k.tube(pts, 0.065, 0.065, 10, HangarKit.c(String(o[2]), HangarKit.CLOTH))
	HangarKit.node(k, root, _m, true)


func _tank(k: MeshKit, xf: Transform3D, col: Color) -> void:
	var w := HangarKit.c(WHITE)
	k.lathe([Vector2(0.85, 0), Vector2(0.86, 0.3), Vector2(0.8, 0.42), Vector2(0.66, 0.48)], 36, w, Vector2.ZERO, xf)
	k.lathe([Vector2(0.62, 0.45), Vector2(0.62, 2.95)], 36, HangarKit.kind(col, 1.0), Vector2(0.42, 0), xf, HangarKit.kind(col.lightened(0.35), 1.0))
	k.lathe([Vector2(0.66, 2.9), Vector2(0.8, 2.96), Vector2(0.86, 3.08), Vector2(0.85, 3.4), Vector2(0.7, 3.58), Vector2(0.35, 3.68), Vector2(0.001, 3.7)], 36, w, Vector2.ZERO, xf)
	for y: float in [1.2, 1.95]:
		k.torus(0.645, 0.045, 36, 8, HangarKit.c("aebbe0", HangarKit.METAL), Vector2.ZERO, xf * MeshKit.at(0, y, 0))
	k.capsule(0.09, 0.9, 12, HangarKit.c("ffffff"), Vector2(0.9, 0), xf * MeshKit.at(-0.28, 1.8, -0.54))
	k.tube([Vector3(0, 3.6, 0), Vector3(0, 4.3, 0.1), Vector3(0, 4.9, 0.6), Vector3(0, 5.1, 1.5)].map(func(v): return v), 0.13, 0.13, 12, HangarKit.c("aebbe0", HangarKit.METAL), Vector2.ZERO, xf)


func _workbench(k: MeshKit, xf: Transform3D, alt := false) -> void:
	var body := HangarKit.c("f0f3fd")
	var acc := HangarKit.c("ff9a35" if not alt else "8a6bff")
	k.rbox(3.4, 0.14, 1.05, 0.1, HangarKit.c("2f3a68"), Vector2.ZERO, xf * MeshKit.at(0, 0.95, 0), 4)
	for sx: float in [-1.15, 1.15]:
		k.rbox(0.95, 0.93, 0.9, 0.12, body, Vector2.ZERO, xf * MeshKit.at(sx, 0.02, 0), 4)
		for i in 3:
			k.block(0.76, 0.2, 0.06, 0.03, acc if i == 0 else HangarKit.c("cdd7f0"), Vector2.ZERO, xf * MeshKit.at(sx, 0.2 + 0.26 * i, -0.45))
			k.capsule(0.018, 0.3, 8, HangarKit.c("5a6796"), Vector2.ZERO, xf * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(sx, 0.2 + 0.26 * i, -0.5)))
	# painel de ferramentas
	k.block(3.2, 1.5, 0.12, 0.05, HangarKit.c("3c4a80"), Vector2.ZERO, xf * MeshKit.at(0, 2.15, 0.5))
	k.capsule(0.045, 2.9, 10, HangarKit.c("fff0cc"), Vector2(1.6, 0), xf * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 2.98, 0.32)))
	var steel := HangarKit.c("dbe3f5", HangarKit.METAL)
	var cols := ["ff6a5a", "ffd15a", "3fdcff", "7dffb0", "ff9a35"]
	for i in 5:
		var x := -1.2 + 0.6 * i
		var hc := HangarKit.c(cols[i])
		if i % 2 == 0:
			k.capsule(0.05, 0.42, 12, hc, Vector2.ZERO, xf * MeshKit.at(x, 1.9, 0.4))
			k.capsule(0.03, 0.42, 10, steel, Vector2.ZERO, xf * MeshKit.at(x, 2.25, 0.4))
			k.torus(0.08, 0.032, 18, 8, steel, Vector2.ZERO, xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, 2.52, 0.4)), 1.0, -1.0, PI + 1.0)
		else:
			k.capsule(0.045, 0.6, 12, hc, Vector2.ZERO, xf * MeshKit.at(x, 2.0, 0.4))
			k.block(0.34, 0.15, 0.14, 0.05, steel, Vector2.ZERO, xf * MeshKit.at(x, 2.36, 0.4))
	# em cima da bancada
	k.capsule(0.22, 0.62, 20, HangarKit.c("7dffb0" if alt else "3fdcff"), Vector2(0.45, 0), xf * MeshKit.at(-1.1, 1.42, 0))
	k.cyl(0.26, 0.24, 0.14, 22, body, Vector2.ZERO, xf * MeshKit.at(-1.1, 1.09, 0))
	k.rbox(0.72, 0.36, 0.42, 0.09, HangarKit.c("ff5a5a"), Vector2.ZERO, xf * MeshKit.at(0.25, 1.09, 0.02), 4)
	k.tube([Vector3(0.05, 1.45, 0.02), Vector3(0.08, 1.56, 0.02), Vector3(0.25, 1.59, 0.02), Vector3(0.42, 1.56, 0.02), Vector3(0.45, 1.45, 0.02)], 0.025, 0.025, 8, steel, Vector2.ZERO, xf)
	k.ball(0.2, 20, HangarKit.c("ffd15a"), Vector2.ZERO, xf * MeshKit.at(1.2, 1.27, 0.05))


func _locker(k: MeshKit, xf: Transform3D, col := "7a86ff") -> void:
	for i in 2:
		var x := -0.62 + 1.24 * i
		k.rbox(1.16, 2.7, 0.8, 0.16, HangarKit.c(WHITE), Vector2.ZERO, xf * MeshKit.at(x, 0.04, 0), 5)
		k.block(0.94, 2.34, 0.08, 0.04, HangarKit.c(col), Vector2.ZERO, xf * MeshKit.at(x, 1.36, -0.4))
		for j in 3:
			k.capsule(0.03, 0.5, 8, HangarKit.c("2f3a68"), Vector2.ZERO, xf * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 2.05 + 0.12 * j, -0.45)))
		k.capsule(0.035, 0.36, 10, HangarKit.c("e8eefc", HangarKit.METAL), Vector2.ZERO, xf * MeshKit.at(x + 0.32, 1.25, -0.48))


func _crates(k: MeshKit, xf: Transform3D) -> void:
	for o in [[Vector3(-0.75, 0, 0), 1.25, "ff9a35", 0.1], [Vector3(0.72, 0, 0.1), 1.15, "5b78ff", -0.18], [Vector3(-0.1, 1.27, 0.05), 1.0, "3fcf9a", 0.32]]:
		var s: float = o[1]
		var b: Transform3D = xf * MeshKit.at(o[0].x, o[0].y, o[0].z, o[3])
		var col := HangarKit.c(String(o[2]))
		k.rbox(s, s, s, s * 0.14, col, Vector2.ZERO, b, 5)
		k.rbox(s * 1.03, s * 0.16, s * 1.03, s * 0.15, HangarKit.c(WHITE), Vector2.ZERO, b * MeshKit.at(0, s * 0.42, 0), 5)
		k.block(s * 0.3, s * 0.2, 0.05, 0.02, HangarKit.c("2f3a68"), Vector2.ZERO, b * MeshKit.at(0, s * 0.5, -s * 0.52))
		k.ball(s * 0.045, 10, HangarKit.c("7dffb0"), Vector2(1.6, 0), b * MeshKit.at(0, s * 0.5, -s * 0.55))


func _console(k: MeshKit, xf: Transform3D) -> void:
	var w := HangarKit.c(WHITE)
	k.lathe([Vector2(0.42, 0), Vector2(0.42, 0.05), Vector2(0.36, 0.1), Vector2(0.16, 0.16), Vector2(0.13, 0.5), Vector2(0.17, 0.82), Vector2(0.001, 0.84)], 28, w, Vector2.ZERO, xf)
	k.block(1.25, 0.12, 0.62, 0.055, HangarKit.c("2f3a68"), Vector2.ZERO, xf * Transform3D(Basis(Vector3.RIGHT, 0.36), Vector3(0, 0.95, 0)))
	for i in 5:
		k.capsule(0.03, 0.14, 8, HangarKit.c(["3fdcff", "7dffb0", "ffd15a", "ff6a5a", "3fdcff"][i]), Vector2(1.0, 0), xf * Transform3D(Basis(Vector3.RIGHT, 0.36) * Basis(Vector3.BACK, PI * 0.5), Vector3(-0.44 + 0.22 * i, 1.03, 0.02)))


## Telas holográficas: duas nos consoles e três nas paredes.
func _screens() -> void:
	var list := [
		[_at(WIN_A - 0.42, 5.9, 1.95, PI), Vector2(1.7, 1.05), 0, "4fdcff"],
		[_at(WIN_A + 0.50, 6.2, 1.95, PI), Vector2(1.2, 1.35), 3, "4fdcff"],
		[_at(WIN_A + WIN_W + 0.62, 12.3, 3.9), Vector2(3.0, 1.9), 1, "7dffc0"],
		[_at(WIN_A - WIN_W - 0.62, 12.2, 4.5), Vector2(3.2, 1.9), 2, "8fb0ff"],
		[_at(WIN_A + PI + 0.14, 12.3, 4.3), Vector2(3.4, 2.0), 3, "4fdcff"],
		[_at(WIN_A + PI - 0.62, 12.2, 4.6), Vector2(3.2, 1.8), 0, "ffb060"],
	]
	for i in list.size():
		var o: Array = list[i]
		var q := QuadMesh.new()
		q.size = o[1]
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/holo_screen.gdshader")
		m.set_shader_parameter("kind", o[2])
		m.set_shader_parameter("col", Color(String(o[3])))
		m.set_shader_parameter("ratio", o[1].x / o[1].y)
		var mi := _mesh(q, m)
		# o quadro olha para +Z; as telas dos consoles e das paredes olham para o centro (−Z)
		mi.transform = o[0] * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		if i < 2:
			root.floaters.append(mi)


# ───────────────────────── braço robótico ─────────────────────────

const ARM1 := 2.35
const ARM2 := 2.1

func _robot_arm() -> void:
	var base := Vector3(-0.9, 0.0, 4.15)
	var m := HangarKit.mat(MechanicNPC.FADE, 0.4, "arm")
	var org := HangarKit.c("ffb02e")
	var w := HangarKit.c(WHITE)
	var steel := HangarKit.c("c9d3ea", HangarKit.METAL)
	var dark := HangarKit.c("2b3560")
	var k := MeshKit.new()
	k.lathe([Vector2(0.62, 0), Vector2(0.62, 0.12), Vector2(0.56, 0.2), Vector2(0.42, 0.24), Vector2(0.36, 0.5), Vector2(0.36, 0.7), Vector2(0.28, 0.78), Vector2(0.001, 0.8)], 36, dark, Vector2.ZERO, MeshKit.at(base.x, 0, base.z))
	k.torus(0.44, 0.03, 36, 8, HangarKit.c(CYAN), Vector2(1.4, 0), MeshKit.at(base.x, 0.25, base.z))
	HangarKit.node(k, root, m)
	var sh := MeshKit.new()
	sh.ball(0.33, 28, org)
	sh.torus(0.33, 0.04, 32, 8, w, Vector2.ZERO, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO))
	HangarKit.node(sh, root, m, true, base + Vector3(0, 0.98, 0))
	var a1 := MeshKit.new()
	a1.tube([Vector3(0, -0.1, 0), Vector3(0, -ARM1 * 0.5, 0), Vector3(0, -ARM1 + 0.1, 0)], 0.23, 0.17, 20, org)
	a1.torus(0.225, 0.035, 26, 8, w, Vector2.ZERO, MeshKit.at(0, -0.5, 0))
	a1.torus(0.19, 0.03, 26, 8, dark, Vector2.ZERO, MeshKit.at(0, -ARM1 + 0.5, 0))
	a1.tube([Vector3(0, -0.3, 0.22), Vector3(0, -1.1, 0.34), Vector3(0, -1.9, 0.24), Vector3(0, -ARM1, 0.22)], 0.045, 0.045, 10, HangarKit.c("2b3560", HangarKit.CLOTH))
	a1.ball(0.26, 26, w, Vector2.ZERO, MeshKit.at(0, -ARM1, 0))
	a1.torus(0.255, 0.03, 28, 8, org, Vector2.ZERO, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, -ARM1, 0)))
	var n1 := HangarKit.node(a1, root, m)
	var a2 := MeshKit.new()
	a2.tube([Vector3(0, -0.1, 0), Vector3(0, -ARM2 * 0.55, 0), Vector3(0, -ARM2 + 0.12, 0)], 0.17, 0.105, 18, org)
	a2.torus(0.155, 0.028, 24, 8, w, Vector2.ZERO, MeshKit.at(0, -0.62, 0))
	a2.ball(0.15, 20, w, Vector2.ZERO, MeshKit.at(0, -ARM2, 0))
	var n2 := HangarKit.node(a2, root, m)
	# ferramenta: anel com três garras e ponta de solda
	var tk := MeshKit.new()
	tk.lathe([Vector2(0.001, -0.14), Vector2(0.09, -0.13), Vector2(0.13, -0.08), Vector2(0.13, 0.0), Vector2(0.10, 0.08), Vector2(0.001, 0.1)], 24, dark)
	for i in 3:
		var a := TAU * i / 3.0
		var d := Vector3(cos(a), 0, sin(a))
		tk.tube([d * 0.09 + Vector3(0, -0.08, 0), d * 0.18 + Vector3(0, -0.18, 0), d * 0.13 + Vector3(0, -0.31, 0)], 0.028, 0.018, 10, steel)
	tk.capsule(0.03, 0.2, 10, steel, Vector2.ZERO, MeshKit.at(0, -0.2, 0))
	tk.ball(0.04, 12, HangarKit.c("8fefff"), Vector2(2.2, 0), MeshKit.at(0, -0.31, 0))
	var n3 := HangarKit.node(tk, root, m)
	root.arm = [n1, n2, n3]
	root.arm_base = base + Vector3(0, 0.98, 0)
	root.arm_tip = Vector3(-0.4, 3.0, 2.4)


# ───────────────────────── equipe ─────────────────────────

func _crew() -> void:
	# lado livre: a equipe trabalha nas beiradas da plataforma, fora do arco da câmera
	var weld := MechanicNPC.new().setup("weld", {"suit": Color("ff8a2a"), "suit2": Color("2f3a68"), "skin": Color("c98a5a"), "hair": Color("2a1c18"), "hair_style": "bun", "height": 1.02, "girth": 0.95, "hat_col": Color("ffd15a")})
	weld.position = Vector3(-3.05, 0.12, 0.25)
	root.add_child(weld)
	var wrench := MechanicNPC.new().setup("wrench", {"suit": Color("3a78ff"), "suit2": Color("ffd15a"), "skin": Color("f0bf94"), "hair": Color("c9642a"), "hair_style": "beard", "hat": "cap", "hat_col": Color("ffb02e"), "height": 0.98, "girth": 1.22})
	wrench.position = Vector3(1.75, 0.12, 2.95)
	root.add_child(wrench)
	var tablet := MechanicNPC.new().setup("tablet", {"suit": Color("22b98a"), "suit2": Color("e9eefb"), "skin": Color("8a5534"), "hair": Color("241814"), "hair_style": "pony", "hat": "goggles", "hat_col": Color("ff6a8a"), "height": 1.08, "girth": 0.92})
	tablet.path = [Vector3(-2.75, 0, 3.35), Vector3(-4.25, 0, 1.9), Vector3(-4.9, 0, -0.6), Vector3(-4.25, 0, 1.9)]
	tablet.position = tablet.path[0]
	root.add_child(tablet)
	var cart := MechanicNPC.new().setup("cart", {"suit": Color("8a5bff"), "suit2": Color("ffb02e"), "skin": Color("f2c9a0"), "hair": Color("4a2f22"), "hair_style": "short", "hat": "helmet", "hat_col": Color("ffd15a"), "height": 1.04, "girth": 1.04})
	for i in 20:
		var a := TAU * i / 20.0
		cart.path.append(Vector3(cos(a), 0, sin(a)) * 8.6)
	cart.stop_time = 0.0
	cart.speed = 0.95
	cart.position = cart.path[5]
	cart._seg = 6
	root.add_child(cart)
	for n: MechanicNPC in [weld, wrench, tablet, cart]:
		var d := Vector3.ZERO - n.position
		n.rotation.y = atan2(-d.x, -d.z)
		root.crew.append(n)
	root.bot = MechanicNPC.HelperBot.new()
	root.bot.position = Vector3(1.9, 2.6, 0.6)
	root.add_child(root.bot)


# ───────────────────────── nó raiz ─────────────────────────

## Anima salão, braço e tráfego só enquanto visível, e dá as reações (work, cheer, tap).
class HangarRoot extends Node3D:
	var crew: Array[MechanicNPC] = []
	var bot: MechanicNPC.HelperBot
	var arm: Array = []
	var arm_base := Vector3.ZERO
	var arm_tip := Vector3.ZERO
	var dial: Node3D
	var lamp: Node3D
	var planet: Node3D
	var traffic: Array[Node3D] = []
	var floaters: Array[Node3D] = []
	var sky_dir := Vector3.ZERO
	var floor_mat: ShaderMaterial
	var cone_mat: ShaderMaterial
	var room_mat: ShaderMaterial
	var t := 0.0
	var power := 0.0
	var _work := 0.0
	var _work_at := Vector3.ZERO
	var _vel := Vector3.ZERO
	var _sparks: CPUParticles3D
	var _burst: CPUParticles3D
	var _light: OmniLight3D
	var _scan: MeshInstance3D
	var _scan_m: StandardMaterial3D
	var _scan_k := -1.0

	func setup_fx(m: ShaderMaterial) -> void:
		room_mat = m
		var helper := MechanicNPC.new()
		_sparks = helper._make_sparks()
		_burst = helper._make_sparks()
		helper.free()
		add_child(_sparks)
		_sparks.amount = 40
		_burst.amount = 70
		_burst.one_shot = true
		_burst.explosiveness = 0.95
		_burst.lifetime = 1.0
		_burst.direction = Vector3.UP
		_burst.spread = 110.0
		_burst.initial_velocity_min = 1.6
		_burst.initial_velocity_max = 4.2
		_burst.gravity = Vector3(0, -3.0, 0)
		_burst.scale_amount_min = 1.0
		_burst.scale_amount_max = 2.6
		add_child(_burst)
		_light = OmniLight3D.new()
		_light.omni_range = 5.0
		_light.light_energy = 0.0
		add_child(_light)
		# aro de varredura que percorre a nave do bico à cauda
		_scan = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.93
		tm.outer_radius = 2.0
		tm.rings = 72
		tm.ring_segments = 10
		_scan.mesh = tm
		_scan_m = StandardMaterial3D.new()
		_scan_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_scan_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_scan_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_scan.material_override = _scan_m
		_scan.rotation.x = PI * 0.5
		_scan.visible = false
		_scan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_scan)

	## Peça trocada ou fundida: o braço solda no lugar, o robô ilumina, o aro varre a nave, as
	## luzes do hangar pulsam na cor do nível e a equipe comemora. p = ponto local do hangar.
	func work(p: Vector3, col: Color, big := true) -> void:
		_work_at = p
		_work = 1.7
		power = 1.0
		for m: ShaderMaterial in [floor_mat, room_mat]:
			m.set_shader_parameter("power_col", col)
		cone_mat.set_shader_parameter("col", col.lerp(Color("a8c4ff"), 0.4))
		_scan_m.albedo_color = Color(col.r, col.g, col.b) * 1.8
		_scan_k = 0.0
		bot.scan(p, col)
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(3, 3, 3), Color(col.r * 2.4, col.g * 2.4, col.b * 2.4), Color(col.r, col.g, col.b, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		_burst.color_ramp = g
		_burst.position = p
		_burst.restart()
		_light.position = p + Vector3(0, 0.6, 0)
		_light.light_color = col
		if big:
			cheer()

	func cheer() -> void:
		for i in crew.size():
			crew[i].cheer(0.35 + 0.16 * i)

	## Toque num mecânico: ele acena. Devolve true se acertou alguém.
	func tap(cam: Camera3D, pos: Vector2, scale2: Vector2) -> bool:
		for n in crew:
			var h := n.head_position()
			if cam.is_position_behind(h):
				continue
			var mid := cam.unproject_position(h - Vector3(0, 0.45, 0)) * scale2
			if mid.distance_to(pos) < 78.0:
				n.wave()
				return true
		return false

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var dt := minf(delta, 0.05)
		t += dt
		if dial:
			dial.rotation.y -= dt * (0.22 + power * 2.6)
		if planet:
			planet.rotate_object_local(Vector3.UP, dt * 0.012)
		if lamp:
			lamp.position.y = sin(t * 0.7) * 0.03
		for i in floaters.size():
			floaters[i].position.y = 1.95 + sin(t * 1.3 + i * 2.0) * 0.035
		# naves ao longe, cada uma no seu tempo
		var side := Vector3(-sky_dir.z, 0, sky_dir.x)
		for i in traffic.size():
			var per := 13.0 + i * 5.0
			var f := fposmod(t / per + 0.31 * i, 1.0) * 2.0 - 1.0
			var sg := 1.0 if i % 2 == 0 else -1.0
			var s := traffic[i]
			s.position = sky_dir * (38.0 + i * 13.0) + side * f * sg * (46.0 + i * 12.0) + Vector3(0, 6.0 + i * 5.5 + sin(f * 3.0) * 1.5, 0)
			var dir := (side * sg + Vector3(0, cos(f * 3.0) * 0.1, 0)).normalized()
			s.basis = Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.BACK, sin(t + i) * 0.15)
		if power > 0.0:
			power = maxf(0.0, power - dt / 1.5)
			var k := smoothstep(0.0, 1.0, power)
			floor_mat.set_shader_parameter("power", k)
			room_mat.set_shader_parameter("power", k * 0.8)
			cone_mat.set_shader_parameter("strength", 0.045 + 0.3 * k)
			_light.light_energy = 3.2 * k
			if power <= 0.0:
				cone_mat.set_shader_parameter("col", Color("a8c4ff"))
		if _scan_k >= 0.0:
			_scan_k += dt / 1.15
			var e := smoothstep(0.0, 1.0, _scan_k)
			_scan.visible = _scan_k < 1.0
			_scan.position = Vector3(0, 1.35, lerpf(-2.9, 2.9, e))
			_scan.scale = Vector3.ONE * (0.86 + 0.18 * sin(e * PI))
			_scan_m.albedo_color.a = sin(clampf(_scan_k, 0.0, 1.0) * PI)
			if _scan_k >= 1.0:
				_scan_k = -1.0
		_drive_arm(dt)
		_make_way(dt)

	## Ninguém tampa a nave: quem ficaria entre a câmera e ela sai de cena num pulinho e volta
	## depois; o robô ajudante flutua sempre do lado de trás.
	func _make_way(dt: float) -> void:
		var cam := HangarKit.camera(self)
		if cam == null:
			return
		var c := to_local(cam.global_position)
		var fwd := Vector3(-c.x, 0, -c.z)
		var dist := maxf(fwd.length(), 0.1)
		fwd /= dist
		var right := Vector3(-fwd.z, 0, fwd.x)
		for n in crew:
			var v := n.position - c
			v.y = 0.0
			var depth := v.dot(fwd)
			n.set_clear(depth < dist * 0.72 and absf(v.dot(right)) < 0.6 + maxf(depth, 0.0) * 0.62, dt)
		bot.target = fwd * 1.5 - right * 1.75 + Vector3(0, 2.35, 0)

	func _drive_arm(dt: float) -> void:
		if arm.is_empty():
			return
		_work = maxf(0.0, _work - dt)
		var goal: Vector3
		if _work > 0.0:
			goal = _work_at + Vector3(sin(t * 7.0) * 0.10, 0.42, cos(t * 5.3) * 0.08 + 0.1)
		else:
			# ronda tranquila sobre a traseira da nave, parando para olhar
			var c := t * 0.32
			goal = Vector3(-0.35 + sin(c) * 1.05, 2.95 + sin(c * 1.7) * 0.28, 2.55 + cos(c * 1.3) * 0.45)
		_vel += ((goal - arm_tip) * 34.0 - _vel * 9.5) * dt
		arm_tip += _vel * dt
		var tip := HangarKit.reach(arm_base, arm_tip + Vector3(0, 0.32, 0), 2.35, 2.1)
		var el := HangarKit.joint(arm_base, tip, 2.35, 2.1, Vector3(-0.35, 1.0, 0.75))
		HangarKit.aim(arm[0], arm_base, el, Vector3.BACK)
		HangarKit.aim(arm[1], el, tip, Vector3.BACK)
		(arm[2] as Node3D).transform = Transform3D(Basis(Vector3.UP, t * (6.0 if _work > 0.0 else 0.6)) , tip)
		var on := _work > 0.15 and _work < 1.35
		_sparks.emitting = on
		_sparks.position = tip + Vector3(0, -0.33, 0)
