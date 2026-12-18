class_name HangarBuilder
extends RefCounted
## Hangar 3D (oficina da nave) montado em código, sem assets externos: piso de placas com
## zebrado, elevador circular, paredes com nervuras e faixas de luz, portão aberto para o
## espaço com campo de força, vigas e luminárias pendentes, bancada com painel de ferramentas,
## armário, prateleiras com caixas, barris, telas de diagnóstico, braço robótico e a equipe
## de mecânicos animados (MechanicNPC) + drone de inspeção.

const W := 18.0   ## meia largura (x)
const D := 18.0   ## meia profundidade (z)
const H := 12.0   ## pé-direito
const GATE_W := 11.0
const GATE_H := 8.5

var root: Node3D
var arm_joints: Array[Node3D] = []
var _mats := {}
var _quality := "medium"

static var _hazard: ImageTexture


func build(parent: Node3D, origin: Vector3, quality := "medium") -> Node3D:
	_quality = quality
	root = HangarRoot.new()
	root.name = "Hangar"
	root.position = origin
	parent.add_child(root)
	_floor()
	_lift()
	_walls()
	_gate()
	_ceiling()
	_bench_wall()
	_screens_wall()
	_front_wall()
	_clutter()
	_robot_arm()
	_crew()
	return root


## Transform (global) do topo do elevador, onde a nave fica.
func lift_transform() -> Transform3D:
	return Transform3D(Basis(), root.global_position + Vector3(0, 0.02, 0))


# ───────────────────────── materiais e primitivas ─────────────────────────

func _mat(col: Color, rough := 0.6, toon := true, emit := 0.0) -> StandardMaterial3D:
	var key := "%s_%.2f_%s_%.2f" % [col.to_html(), rough, toon, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if toon:
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_TOON
		m.rim_enabled = true
		m.rim = 0.2
		m.rim_tint = 0.5
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m


func _glow(col: Color, energy := 2.0) -> StandardMaterial3D:
	var key := "glow_%s_%.2f" % [col.to_html(), energy]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col * energy
	_mats[key] = m
	return m


func _add(mesh: Mesh, pos: Vector3, mat: Material, parent: Node3D = null, shadow := false, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else root).add_child(mi)
	return mi


func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = null, shadow := false, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _add(b, pos, mat, parent, shadow, rot)


func _cyl(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, parent: Node3D = null, shadow := false, rot := Vector3.ZERO, seg := 20) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return _add(c, pos, mat, parent, shadow, rot)


func _sphere(r: float, pos: Vector3, mat: Material, parent: Node3D = null, shadow := false) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return _add(s, pos, mat, parent, shadow)


static func hazard_tex() -> ImageTexture:
	if _hazard:
		return _hazard
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var on := int(floor((x + y) / 16.0)) % 2 == 0
			img.set_pixel(x, y, Color(1.0, 0.78, 0.16) if on else Color(0.07, 0.07, 0.09))
	_hazard = ImageTexture.create_from_image(img)
	return _hazard


func _hazard_mat(scale := Vector3(1, 1, 1)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = hazard_tex()
	m.uv1_scale = scale
	m.roughness = 0.6
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	return m


# ───────────────────────── estrutura ─────────────────────────

func _floor() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(W * 2.0, D * 2.0)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/hangar_floor.gdshader")
	_add(pm, Vector3(0, -0.02, 0), sm)
	# deque externo além do portão (com luzes de borda)
	_box(Vector3(GATE_W * 2.0, 0.4, 8.0), Vector3(0, -0.22, -D - 4.0), _mat(Color("2a3046"), 0.7))
	for i in 9:
		var x := -GATE_W + 1.0 + i * (GATE_W * 2.0 - 2.0) / 8.0
		_box(Vector3(0.5, 0.08, 0.25), Vector3(x, 0.02, -D - 7.8), _glow(Color("ffb340"), 2.5))


func _lift() -> void:
	_cyl(3.6, 3.8, 0.32, Vector3(0, -0.17, 0), _mat(Color("6a7594"), 0.35), null, false, Vector3.ZERO, 48)
	_cyl(2.9, 2.9, 0.04, Vector3(0, 0.0, 0), _mat(Color("8590ad"), 0.3), null, false, Vector3.ZERO, 48)
	for rr in [3.45, 2.3]:
		var ring := TorusMesh.new()
		ring.inner_radius = rr
		ring.outer_radius = rr + (0.15 if rr > 3.0 else 0.06)
		ring.rings = 64
		ring.ring_segments = 6
		_add(ring, Vector3(0, 0.02, 0), _glow(Color(0.3, 0.85, 1.0), 2.2))
	# sapatas do elevador
	for k in 4:
		var a := k * PI * 0.5 + PI * 0.25
		_box(Vector3(0.7, 0.1, 0.4), Vector3(cos(a) * 3.15, 0.04, sin(a) * 3.15), _mat(Color("ffc83d"), 0.5), null, false, Vector3(0, -a, 0))


func _walls() -> void:
	var wall := _mat(Color("2b3350"), 0.8)
	var rib := _mat(Color("3a4468"), 0.6)
	var dark := _mat(Color("1d2338"), 0.8)
	var strip := _glow(Color(0.3, 0.8, 1.0), 1.6)
	for sgn in [-1.0, 1.0]:
		var x: float = sgn * W
		_box(Vector3(0.6, H, D * 2.0), Vector3(x, H * 0.5, 0), wall)
		_box(Vector3(0.3, 1.2, D * 2.0), Vector3(x - sgn * 0.35, 0.6, 0), dark)
		_box(Vector3(0.12, 0.14, D * 2.0), Vector3(x - sgn * 0.5, 4.6, 0), strip)
		var z := -D + 3.0
		while z < D:
			_box(Vector3(0.6, H, 0.7), Vector3(x - sgn * 0.45, H * 0.5, z), rib)
			z += 6.0
	# parede de trás (portão) — trechos laterais e verga
	var side_w := W - GATE_W
	for sgn in [-1.0, 1.0]:
		_box(Vector3(side_w, H, 0.8), Vector3(sgn * (GATE_W + side_w * 0.5), H * 0.5, -D), wall)
	_box(Vector3(GATE_W * 2.0, H - GATE_H, 0.8), Vector3(0, GATE_H + (H - GATE_H) * 0.5, -D), wall)
	# parede da frente
	_box(Vector3(W * 2.0, H, 0.6), Vector3(0, H * 0.5, D), wall)
	_box(Vector3(W * 2.0, 1.2, 0.3), Vector3(0, 0.6, D - 0.35), dark)
	_box(Vector3(W * 2.0, 0.14, 0.12), Vector3(0, 4.6, D - 0.5), strip)
	var x2 := -W + 3.0
	while x2 < W:
		_box(Vector3(0.7, H, 0.6), Vector3(x2, H * 0.5, D - 0.45), rib)
		x2 += 6.0


func _gate() -> void:
	var hz := _hazard_mat(Vector3(1, 8, 1))
	for sgn in [-1.0, 1.0]:
		_box(Vector3(0.9, GATE_H, 1.2), Vector3(sgn * (GATE_W + 0.2), GATE_H * 0.5, -D + 0.3), hz)
	var top := _hazard_mat(Vector3(18, 1, 1))
	_box(Vector3(GATE_W * 2.0 + 1.3, 0.9, 1.2), Vector3(0, GATE_H + 0.2, -D + 0.3), top)
	# porta de enrolar meio aberta (lâminas)
	for i in 4:
		_box(Vector3(GATE_W * 2.0, 0.42, 0.25), Vector3(0, GATE_H - 0.5 - i * 0.45, -D - 0.1), _mat(Color("4b5576") if i % 2 == 0 else Color("424b6a"), 0.5))
	# campo de força
	var q := QuadMesh.new()
	q.size = Vector2(GATE_W * 2.0, GATE_H - 2.2)
	var fm := ShaderMaterial.new()
	fm.shader = load("res://assets/shaders/force_field.gdshader")
	_add(q, Vector3(0, (GATE_H - 2.2) * 0.5, -D + 0.1), fm)
	# luzes de aviso girando nos cantos do portão
	for sgn in [-1.0, 1.0]:
		var beacon := _sphere(0.28, Vector3(sgn * (GATE_W + 0.2), GATE_H + 0.9, -D + 0.6), _glow(Color(1.0, 0.55, 0.1), 2.5))
		(root as HangarRoot).beacons.append(beacon)


func _ceiling() -> void:
	_box(Vector3(W * 2.0, 0.4, D * 2.0), Vector3(0, H, 0), _mat(Color("161b2c"), 0.9))
	var beam := _mat(Color("3a4262"), 0.6)
	var z := -D + 4.0
	while z < D:
		_box(Vector3(W * 2.0, 0.8, 0.5), Vector3(0, H - 0.6, z), beam)
		z += 6.0
	_box(Vector3(0.5, 0.8, D * 2.0), Vector3(-6, H - 0.9, 0), beam)
	_box(Vector3(0.5, 0.8, D * 2.0), Vector3(6, H - 0.9, 0), beam)
	# anel de luz sobre o elevador
	var ring := TorusMesh.new()
	ring.inner_radius = 3.3
	ring.outer_radius = 3.6
	ring.rings = 48
	ring.ring_segments = 8
	_add(ring, Vector3(0, H - 1.6, 0), _glow(Color(0.85, 0.95, 1.0), 1.8))
	for k in 4:
		var a := k * PI * 0.5
		_cyl(0.04, 0.04, 1.2, Vector3(cos(a) * 3.45, H - 1.0, sin(a) * 3.45), beam)
	var key := OmniLight3D.new()
	key.position = Vector3(0, H - 2.5, 0)
	key.light_color = Color(0.9, 0.95, 1.0)
	key.light_energy = 3.0
	key.omni_range = 16.0
	key.omni_attenuation = 0.8
	root.add_child(key)
	# luminárias pendentes (luz quente)
	for p in [Vector3(-8, 0, -7), Vector3(8, 0, -7), Vector3(-8, 0, 8), Vector3(8, 0, 8)]:
		var top := H - 0.4
		var y := H - 3.4
		_cyl(0.025, 0.025, top - y, Vector3(p.x, (top + y) * 0.5, p.z), _mat(Color("15151a")))
		_cyl(0.22, 0.85, 0.6, Vector3(p.x, y, p.z), _mat(Color("ffb347"), 0.4))
		_sphere(0.26, Vector3(p.x, y - 0.3, p.z), _glow(Color(1.0, 0.85, 0.55), 2.2))
		var sl := SpotLight3D.new()
		sl.position = Vector3(p.x, y - 0.4, p.z)
		sl.rotation = Vector3(-PI * 0.5, 0, 0)
		sl.light_color = Color(1.0, 0.82, 0.55)
		sl.light_energy = 3.0
		sl.spot_range = 14.0
		sl.spot_angle = 48.0
		sl.spot_attenuation = 0.9
		root.add_child(sl)


# ───────────────────────── paredes equipadas ─────────────────────────

## Parede esquerda: bancada, painel de ferramentas, armário vermelho e prateleiras.
func _bench_wall() -> void:
	var x := -W + 0.9
	var board := _mat(Color("3d4a70"), 0.7)
	_box(Vector3(0.12, 3.0, 7.0), Vector3(-W + 0.38, 3.2, -3.0), board)
	var tool_col := [Color("d9dee8"), Color("ff5a4f"), Color("ffc83d"), Color("3ec3ff"), Color("d9dee8")]
	for i in 14:
		var zz := -6.0 + (i % 7) * 1.0
		var yy := 4.0 if i < 7 else 2.6
		var c: Color = tool_col[i % tool_col.size()]
		if i % 3 == 0:
			_box(Vector3(0.08, 0.9, 0.14), Vector3(-W + 0.48, yy, zz), _mat(c, 0.3), null, false, Vector3(0.35, 0, 0))
			_sphere(0.12, Vector3(-W + 0.48, yy + 0.45, zz - 0.15), _mat(c, 0.3))
		elif i % 3 == 1:
			_cyl(0.05, 0.05, 0.8, Vector3(-W + 0.48, yy, zz), _mat(Color("2b2b33")))
			_box(Vector3(0.1, 0.25, 0.14), Vector3(-W + 0.5, yy + 0.45, zz), _mat(c, 0.4))
		else:
			_box(Vector3(0.1, 0.5, 0.5), Vector3(-W + 0.48, yy, zz), _mat(c, 0.4))
	# bancada
	var bench := _mat(Color("6a4a32"), 0.8)
	_box(Vector3(1.4, 0.14, 7.2), Vector3(x + 0.3, 1.05, -3.0), bench, null, true)
	for zz in [-6.4, 0.4]:
		_box(Vector3(1.2, 1.0, 0.12), Vector3(x + 0.3, 0.5, zz), _mat(Color("2b3040")), null, true)
	_box(Vector3(0.9, 0.5, 1.2), Vector3(x + 0.3, 1.37, -5.2), _mat(Color("e23b3b"), 0.4), null, true)
	_box(Vector3(0.6, 0.5, 0.06), Vector3(x + 0.35, 1.45, -1.5), _glow(Color(0.25, 0.9, 1.0), 1.2), null, false, Vector3(0, PI * 0.5, 0))
	_sphere(0.32, Vector3(x + 0.35, 1.42, -3.2), _mat(Color("ffd23a"), 0.25), null, true)
	# armário de ferramentas vermelho com gavetas
	var cab := Node3D.new()
	cab.position = Vector3(-W + 1.5, 0, 5.5)
	root.add_child(cab)
	_box(Vector3(1.4, 1.7, 1.0), Vector3(0, 0.95, 0), _mat(Color("d8313b"), 0.35), cab, true)
	for i in 5:
		_box(Vector3(0.08, 0.04, 0.9), Vector3(0.71, 0.4 + i * 0.3, 0), _mat(Color("8a1a22")), cab)
		_box(Vector3(0.06, 0.05, 0.4), Vector3(0.74, 0.5 + i * 0.3, 0), _mat(Color("e9edf5"), 0.2), cab)
	for k in 4:
		_cyl(0.08, 0.08, 0.06, Vector3(0.5 if k % 2 == 0 else -0.5, 0.06, 0.35 if k < 2 else -0.35), _mat(Color("1a1a1f")), cab, false, Vector3(PI * 0.5, 0, 0))
	# prateleiras com caixas
	var shelf := _mat(Color("8a93ad"), 0.5)
	for lv in 3:
		_box(Vector3(1.4, 0.08, 4.0), Vector3(-W + 1.1, 0.6 + lv * 1.5, 11.5), shelf, null, true)
	for zz in [9.6, 13.4]:
		_box(Vector3(0.1, 4.0, 0.1), Vector3(-W + 0.45, 2.0, zz), shelf)
		_box(Vector3(0.1, 4.0, 0.1), Vector3(-W + 1.75, 2.0, zz), shelf)
	var crate_cols := [Color("f08a24"), Color("3d9bff"), Color("2ed47a"), Color("c8cdd8"), Color("b35cff")]
	for lv in 3:
		for k in 3:
			if (lv + k) % 4 == 3:
				continue
			var s := 0.6 + 0.2 * ((lv * 3 + k) % 3)
			_crate(Vector3(-W + 1.1, 0.64 + lv * 1.5 + s * 0.5, 10.3 + k * 1.2), s, crate_cols[(lv + k * 2) % crate_cols.size()])


## Parede direita: telas de diagnóstico, barris de combustível e tanques.
func _screens_wall() -> void:
	var x := W - 0.45
	for i in 3:
		var z := -7.0 + i * 4.2
		_box(Vector3(0.2, 2.3, 3.6), Vector3(x, 4.6, z), _mat(Color("1a2036")))
		var q := QuadMesh.new()
		q.size = Vector2(3.3, 2.0)
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_texture = _screen_tex(i)
		_add(q, Vector3(x - 0.12, 4.6, z), sm, null, false, Vector3(0, -PI * 0.5, 0))
	# console embaixo das telas
	_box(Vector3(1.2, 1.1, 10.0), Vector3(W - 1.1, 0.55, -2.8), _mat(Color("3a4466"), 0.5), null, true)
	_box(Vector3(0.9, 0.06, 9.6), Vector3(W - 1.2, 1.12, -2.8), _glow(Color(0.2, 0.7, 1.0), 0.9))
	for i in 8:
		_box(Vector3(0.18, 0.1, 0.18), Vector3(W - 1.35, 1.17, -7.0 + i * 1.2), _glow([Color(1, 0.3, 0.3), Color(0.3, 1, 0.5), Color(1, 0.8, 0.2)][i % 3], 1.8))
	# barris
	var cols := [Color("ff7a1a"), Color("2f8cff"), Color("ff7a1a"), Color("e8e8ee"), Color("2f8cff")]
	var spots := [Vector3(W - 1.6, 0, 6.0), Vector3(W - 2.6, 0, 6.6), Vector3(W - 1.7, 0, 7.4), Vector3(W - 2.8, 0, 7.9), Vector3(W - 1.6, 0, 8.9)]
	for i in spots.size():
		var p: Vector3 = spots[i]
		_cyl(0.45, 0.45, 1.25, p + Vector3(0, 0.63, 0), _mat(cols[i], 0.35), null, true)
		_cyl(0.47, 0.47, 0.12, p + Vector3(0, 0.95, 0), _mat(Color("1d1f2a")))
		_cyl(0.47, 0.47, 0.12, p + Vector3(0, 0.3, 0), _mat(Color("1d1f2a")))
	# tanques grandes de gás
	for k in 2:
		var p := Vector3(W - 1.4, 0, 12.0 + k * 2.2)
		_cyl(0.8, 0.8, 3.2, p + Vector3(0, 1.6, 0), _mat(Color("d7dde8"), 0.25), null, true)
		_sphere(0.8, p + Vector3(0, 3.2, 0), _mat(Color("d7dde8"), 0.25))
		_cyl(0.82, 0.82, 0.3, p + Vector3(0, 2.2, 0), _mat(Color("2ed47a"), 0.4))


## Parede da frente: porta do corredor, cartazes e motor reserva.
func _front_wall() -> void:
	var z := D - 0.8
	_box(Vector3(3.2, 4.2, 0.4), Vector3(-9.0, 2.1, z), _mat(Color("1b2135")))
	_box(Vector3(2.6, 3.8, 0.1), Vector3(-9.0, 1.95, z - 0.25), _mat(Color("4a5578"), 0.4))
	_box(Vector3(2.6, 0.12, 0.12), Vector3(-9.0, 4.0, z - 0.3), _glow(Color(0.3, 1.0, 0.5), 2.0))
	var poster_cols := [Color("ff3d6e"), Color("ffd23a"), Color("3ec3ff")]
	for i in 3:
		_box(Vector3(2.0, 2.8, 0.06), Vector3(-1.0 + i * 3.0, 5.0, z - 0.2), _mat(poster_cols[i].darkened(0.35), 0.8))
		_box(Vector3(1.6, 0.4, 0.08), Vector3(-1.0 + i * 3.0, 5.9, z - 0.22), _mat(poster_cols[i], 0.6))
		_sphere(0.45, Vector3(-1.0 + i * 3.0, 4.7, z - 0.25), _mat(Color("f2f2f2"), 0.4))
	# motor reserva num cavalete
	var eng := Node3D.new()
	eng.position = Vector3(9.0, 0, D - 3.5)
	root.add_child(eng)
	_box(Vector3(2.2, 0.8, 0.3), Vector3(0, 0.4, -0.6), _mat(Color("ffc83d"), 0.5), eng, true)
	_box(Vector3(2.2, 0.8, 0.3), Vector3(0, 0.4, 0.6), _mat(Color("ffc83d"), 0.5), eng, true)
	_cyl(0.75, 0.75, 2.4, Vector3(0, 1.35, 0), _mat(Color("aeb6c8"), 0.25), eng, true, Vector3(0, 0, PI * 0.5))
	_cyl(0.55, 0.85, 0.6, Vector3(1.5, 1.35, 0), _mat(Color("3a3f52"), 0.4), eng, true, Vector3(0, 0, -PI * 0.5))
	_cyl(0.5, 0.5, 0.05, Vector3(1.81, 1.35, 0), _glow(Color(1.0, 0.55, 0.2), 1.5), eng, false, Vector3(0, 0, -PI * 0.5))


func _clutter() -> void:
	# pilhas de caixas e um carrinho
	_crate(Vector3(-11.5, 0.6, -12.5), 1.2, Color("f08a24"))
	_crate(Vector3(-10.2, 0.5, -12.0), 1.0, Color("c8cdd8"))
	_crate(Vector3(-11.0, 1.65, -12.3), 0.9, Color("3d9bff"))
	_crate(Vector3(12.0, 0.6, -12.8), 1.2, Color("2ed47a"))
	_crate(Vector3(13.2, 0.45, -11.8), 0.9, Color("f08a24"))
	_crate(Vector3(-13.0, 0.55, 14.5), 1.1, Color("b35cff"))
	var cart := Node3D.new()
	cart.position = Vector3(6.5, 0, 11.0)
	cart.rotation.y = 0.5
	root.add_child(cart)
	_box(Vector3(1.6, 0.12, 1.0), Vector3(0, 0.55, 0), _mat(Color("ff7a1a"), 0.4), cart, true)
	_box(Vector3(0.08, 0.9, 1.0), Vector3(-0.8, 1.0, 0), _mat(Color("2b3040")), cart, true)
	for k in 4:
		_cyl(0.12, 0.12, 0.08, Vector3(0.6 if k % 2 == 0 else -0.6, 0.12, 0.4 if k < 2 else -0.4), _mat(Color("15151a")), cart, false, Vector3(PI * 0.5, 0, 0))
	_crate(Vector3(0.2, 0.95, 0), 0.7, Color("c8cdd8"), cart)


func _crate(pos: Vector3, s: float, col: Color, parent: Node3D = null) -> void:
	var c := Node3D.new()
	c.position = pos
	c.rotation.y = fmod(pos.x * 1.7 + pos.z * 0.9, 0.4) - 0.2
	(parent if parent else root).add_child(c)
	_box(Vector3(s, s, s), Vector3.ZERO, _mat(col, 0.55), c, true)
	var edge := _mat(col.darkened(0.45), 0.6)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(s * 0.14, s * 1.02, s * 0.14), Vector3(sx * s * 0.45, 0, sz * s * 0.45), edge, c)
	_box(Vector3(s * 1.02, s * 0.1, s * 1.02), Vector3(0, s * 0.2, 0), edge, c)


## Braço robótico ao lado do elevador (gira devagar, como se ajustasse a nave).
func _robot_arm() -> void:
	var base := Node3D.new()
	base.position = Vector3(5.6, 0, -4.2)
	root.add_child(base)
	var yel := _mat(Color("ffb020"), 0.35)
	var dark := _mat(Color("2b3040"), 0.5)
	_cyl(0.7, 0.85, 0.5, Vector3(0, 0.25, 0), dark, base, true)
	var yaw := Node3D.new()
	yaw.position.y = 0.5
	base.add_child(yaw)
	_cyl(0.45, 0.55, 0.6, Vector3(0, 0.3, 0), yel, yaw, true)
	var sh := Node3D.new()
	sh.position.y = 0.7
	yaw.add_child(sh)
	_sphere(0.32, Vector3.ZERO, dark, sh)
	_box(Vector3(0.36, 2.4, 0.36), Vector3(0, 1.2, 0), yel, sh, true)
	var el := Node3D.new()
	el.position.y = 2.4
	sh.add_child(el)
	_sphere(0.26, Vector3.ZERO, dark, el)
	_box(Vector3(0.28, 1.9, 0.28), Vector3(0, 0.95, 0), yel, el, true)
	var wr := Node3D.new()
	wr.position.y = 1.9
	el.add_child(wr)
	_cyl(0.16, 0.2, 0.3, Vector3(0, 0.15, 0), dark, wr)
	for sgn in [-1.0, 1.0]:
		_box(Vector3(0.06, 0.4, 0.14), Vector3(sgn * 0.12, 0.45, 0), _mat(Color("d7dde8"), 0.3), wr)
	_sphere(0.07, Vector3(0, 0.55, 0), _glow(Color(0.4, 0.9, 1.0), 3.0), wr)
	sh.rotation.z = 0.6
	el.rotation.z = 1.4
	(root as HangarRoot).arm = [yaw, sh, el, wr]


func _crew() -> void:
	var hr := root as HangarRoot
	var welder := MechanicNPC.new()
	welder.setup("weld", Color("ff8a1f"), Color("f1c27d"), Color("3a3f52"))
	# a equipe fica atrás da nave (+Z, lado −X): a câmera automática percorre só o arco
	# da frente (3/4 dianteiro), então ninguém fica entre a câmera e a nave
	welder.position = Vector3(-0.95, 0, 1.75)
	welder.rotation.y = _face(welder.position, Vector3(0, 0, 0.6))
	root.add_child(welder)
	var wrench := MechanicNPC.new()
	wrench.setup("wrench", Color("2f7fff"), Color("8d5524"), Color("ffd23a"))
	wrench.position = Vector3(-2.1, 0, 0.55)
	wrench.rotation.y = _face(wrench.position, Vector3.ZERO)
	root.add_child(wrench)
	var tablet := MechanicNPC.new()
	tablet.setup("tablet", Color("2ed47a"), Color("e0ac69"), Color("ff3d6e"))
	tablet.position = Vector3(0.45, 0, 2.95)
	tablet.rotation.y = _face(tablet.position, Vector3.ZERO)
	root.add_child(tablet)
	var walker := MechanicNPC.new()
	walker.setup("walk", Color("b35cff"), Color("c68642"), Color("e8e8ee"))
	walker.path = [Vector3(-11, 0, 3), Vector3(-9, 0, -8), Vector3(4, 0, -11), Vector3(11, 0, -2), Vector3(10, 0, 7), Vector3(-3, 0, 11.5)]
	walker.position = walker.path[0]
	root.add_child(walker)
	var drone := MechanicNPC.InspectionDrone.new()
	root.add_child(drone)
	hr.crew = [welder, wrench, tablet, walker]


func _face(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(-d.x, -d.z)


func _screen_tex(kind: int) -> ImageTexture:
	var w := 160
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.03, 0.08, 0.16))
	var line := Color(0.2, 0.75, 1.0)
	for y in h:
		for x in w:
			if x % 16 == 0 or y % 16 == 0:
				img.set_pixel(x, y, Color(0.06, 0.16, 0.28))
	match kind:
		0:
			# esquema da nave (vista de cima)
			for t in 200:
				var a := TAU * t / 200.0
				var px := int(w * 0.5 + cos(a) * 18.0)
				var py := int(h * 0.5 + sin(a) * 34.0)
				img.set_pixel(clampi(px, 0, w - 1), clampi(py, 0, h - 1), line)
			for x in range(40, 120):
				img.set_pixel(x, int(h * 0.55), line)
			for k in 3:
				img.fill_rect(Rect2i(110, 18 + k * 22, 36, 8), Color(1.0, 0.75, 0.2) if k == 0 else Color(0.3, 0.95, 0.5))
		1:
			# barras de telemetria
			for k in 9:
				var bh := 10 + int(abs(sin(k * 1.7)) * 60.0)
				img.fill_rect(Rect2i(10 + k * 16, h - 8 - bh, 10, bh), Color(0.3, 0.95, 0.5) if k % 3 else Color(1.0, 0.45, 0.3))
		2:
			# radar
			for r in [12, 24, 36]:
				for t in 160:
					var a := TAU * t / 160.0
					img.set_pixel(clampi(int(w * 0.5 + cos(a) * r), 0, w - 1), clampi(int(h * 0.5 + sin(a) * r), 0, h - 1), line)
			for k in 30:
				img.set_pixel(clampi(w / 2 + k, 0, w - 1), clampi(h / 2 - k / 2, 0, h - 1), Color(0.4, 1.0, 0.6))
			img.fill_rect(Rect2i(w / 2 + 20, h / 2 + 10, 4, 4), Color(1.0, 0.4, 0.3))
	return ImageTexture.create_from_image(img)


## Nó raiz do hangar: anima o braço robótico e as luzes de aviso só enquanto visível.
class HangarRoot extends Node3D:
	var arm: Array = []
	var beacons: Array = []
	var crew: Array = []
	var t := 0.0

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		t += delta
		if arm.size() == 4:
			(arm[0] as Node3D).rotation.y = sin(t * 0.35) * 0.9 + 2.3
			(arm[1] as Node3D).rotation.z = 0.6 + sin(t * 0.5) * 0.18
			(arm[2] as Node3D).rotation.z = 1.4 + sin(t * 0.7 + 1.0) * 0.25
			(arm[3] as Node3D).rotation.y += delta * 2.0
		for i in beacons.size():
			var b: MeshInstance3D = beacons[i]
			var k := 0.5 + 0.5 * sin(t * 5.0 + i * PI)
			b.scale = Vector3.ONE * (0.8 + 0.4 * k)
