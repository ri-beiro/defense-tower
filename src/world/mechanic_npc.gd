class_name MechanicNPC
extends Node3D
## Mecânico(a) do hangar: personagem original, rechonchudo e de cantos macios, montado em código.
## Braços e pernas usam dois ossos com alvo (mãos e pés), então andar, soldar, apertar parafuso,
## anotar no tablet, empurrar o carrinho, acenar e comemorar se misturam sem trancos.
## Frente do personagem = −Z.

const HIP := 0.50
const THIGH := 0.25
const SHIN := 0.25
const ARM := 0.205
const STRIDE := 0.19
const FADE := 0.9          ## some quando a câmera encosta (m)

var role := "wrench"
var path: Array = []       ## pontos (mundo local do hangar) para quem anda
var stop_time := 3.2
var speed := 0.85
var look_target := Vector3(0, 1.0, 0)   ## ponto de interesse (a nave), no espaço do hangar

var _o := {}
var _body: Node3D
var _head: Node3D
var _eyes: Node3D
var _mask: Node3D
var _arms: Array = []      ## [ombro esq., antebraço esq., ombro dir., antebraço dir.]
var _legs: Array = []      ## [coxa e, canela e, pé e, coxa d, canela d, pé d]
var _tool: Node3D
var _cart: Node3D
var _sparks: CPUParticles3D
var _flash: OmniLight3D
var _t := 0.0
var _girth := 1.0
var _phase := 0.0
var _walk_k := 0.0
var _seg := 0
var _wait := 0.0
var _yaw := 0.0
var _cheer := 0.0
var _cheer_delay := 0.0
var _wave := 0.0
var _blink := 2.0
# pose atual (suavizada) — espaço do quadril; pés no espaço do personagem
var _hl := Vector3(-0.3, 0.05, 0)
var _hr := Vector3(0.3, 0.05, 0)
var _lean := 0.0
var _crouch := 0.0
var _twist := 0.0
var _look := Vector2.ZERO
var _mask_k := 0.0
var _size := 1.0
var _shown := 1.0


func setup(r: String, o: Dictionary) -> MechanicNPC:
	role = r
	_o = o
	_girth = float(o.get("girth", 1.0))
	_t = randf() * 6.0
	_blink = randf_range(0.8, 3.0)
	_size = float(o.get("height", 1.0))
	scale = Vector3.ONE * _size
	_build()
	return self


func _m() -> ShaderMaterial:
	return HangarKit.mat(FADE, 0.35, "crew")


func _build() -> void:
	var suit := HangarKit.kind(_o.suit, HangarKit.CLOTH)
	var suit2 := HangarKit.kind(_o.suit2, HangarKit.CLOTH)
	var dark := HangarKit.c("28304f", HangarKit.CLOTH)
	var steel := HangarKit.c("d5ddf0", HangarKit.METAL)
	var glove := HangarKit.kind(_o.get("glove", Color("ffb13d")), 1.0)
	var g := _girth
	_body = Node3D.new()
	_body.position.y = HIP
	add_child(_body)
	# tronco: pera macia com cinto, gola, zíper, bolso e mochila
	var k := MeshKit.new()
	var sq := Vector2(1.0, 0.86)
	k.lathe([Vector2(0.001, -0.11), Vector2(0.10, -0.105), Vector2(0.17, -0.08), Vector2(0.21, -0.02), Vector2(0.232, 0.06), Vector2(0.235, 0.14),
		Vector2(0.222, 0.24), Vector2(0.196, 0.34), Vector2(0.155, 0.42), Vector2(0.10, 0.47), Vector2(0.06, 0.49)].map(func(v): return Vector2(v.x * g, v.y)), 28, suit, Vector2.ZERO, Transform3D.IDENTITY, null, sq)
	k.torus(0.224 * g, 0.026, 32, 10, dark, Vector2.ZERO, Transform3D(Basis.from_scale(Vector3(1, 1, 0.87)), Vector3(0, 0.02, 0)))
	k.block(0.085, 0.07, 0.03, 0.014, steel, Vector2.ZERO, MeshKit.at(0, 0.02, -0.21 * g))
	k.torus(0.105 * g, 0.036, 28, 10, suit2, Vector2.ZERO, Transform3D(Basis.IDENTITY, Vector3(0, 0.455, 0)))
	k.capsule(0.011, 0.26, 8, steel, Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, 0.14), Vector3(0, 0.25, -0.197 * g)))
	k.block(0.085, 0.075, 0.02, 0.01, suit2, Vector2.ZERO, Transform3D(Basis(Vector3.UP, 0.45) * Basis(Vector3.RIGHT, 0.12), Vector3(-0.105 * g, 0.28, -0.168 * g)))
	k.ball(0.02, 12, HangarKit.c("6ff0ff"), Vector2(0.9, 0), MeshKit.at(0.105 * g, 0.30, -0.172 * g))
	for sx: float in [-1.0, 1.0]:
		# bolsas do cinto
		k.block(0.075, 0.095, 0.06, 0.022, suit2, Vector2.ZERO, MeshKit.at(sx * 0.215 * g, -0.02, -0.03, 0.0))
	if role != "cart":
		k.block(0.27, 0.27, 0.13, 0.05, HangarKit.c("e9eefb"), Vector2.ZERO, MeshKit.at(0, 0.24, 0.225 * g))
		k.block(0.15, 0.05, 0.03, 0.014, HangarKit.kind(_o.suit, 1.0), Vector2.ZERO, MeshKit.at(0, 0.30, 0.225 * g + 0.065))
		k.ball(0.022, 12, HangarKit.c("7dffb0"), Vector2(1.0, 0), MeshKit.at(0, 0.19, 0.225 * g + 0.07))
	HangarKit.node(k, _body, _m())
	_build_head(steel, dark)
	for sx: float in [-1.0, 1.0]:
		var up := MeshKit.new()
		up.capsule(0.066, ARM + 0.13, 18, suit, Vector2.ZERO, MeshKit.at(0, -ARM * 0.5, 0))
		up.torus(0.062, 0.014, 20, 8, suit2, Vector2.ZERO, MeshKit.at(0, -ARM * 0.45, 0))
		_arms.append(HangarKit.node(up, _body, _m()))
		var fo := MeshKit.new()
		fo.capsule(0.06, ARM + 0.10, 18, suit, Vector2.ZERO, MeshKit.at(0, -ARM * 0.46, 0))
		fo.torus(0.06, 0.02, 20, 8, dark, Vector2.ZERO, MeshKit.at(0, -ARM * 0.86, 0))
		fo.ball(0.074, 18, glove, Vector2.ZERO, MeshKit.at(0, -ARM - 0.045, 0))
		fo.capsule(0.026, 0.09, 10, glove, Vector2.ZERO, Transform3D(Basis(Vector3.BACK, sx * 0.7), Vector3(-sx * 0.055, -ARM - 0.03, -0.02)))
		_arms.append(HangarKit.node(fo, _body, _m()))
	for sx: float in [-1.0, 1.0]:
		var th := MeshKit.new()
		th.capsule(0.092, THIGH + 0.15, 18, suit, Vector2.ZERO, MeshKit.at(0, -THIGH * 0.5, 0))
		_legs.append(HangarKit.node(th, self, _m()))
		var sh := MeshKit.new()
		sh.capsule(0.082, SHIN + 0.12, 18, suit, Vector2.ZERO, MeshKit.at(0, -SHIN * 0.45, 0))
		sh.ball(0.07, 16, suit2, Vector2.ZERO, MeshKit.at(0, 0.0, -0.035))
		_legs.append(HangarKit.node(sh, self, _m()))
		var ft := MeshKit.new()
		ft.cyl(0.088, 0.082, 0.12, 20, dark, Vector2.ZERO, MeshKit.at(0, -0.03, 0))
		ft.ball(0.1, 20, dark, Vector2.ZERO, Transform3D(Basis.from_scale(Vector3(0.95, 0.72, 1.45)), Vector3(0, -0.005, -0.045)))
		ft.rbox(0.18, 0.035, 0.28, 0.08, HangarKit.kind(_o.suit2, 1.0), Vector2.ZERO, MeshKit.at(0, -0.075, -0.045), 5)
		_legs.append(HangarKit.node(ft, self, _m()))
	_build_tool(steel, dark)


func _build_head(steel: Color, dark: Color) -> void:
	_head = Node3D.new()
	_head.position = Vector3(0, 0.47, 0)
	_body.add_child(_head)
	var skin: Color = _o.skin
	var skin_m := HangarKit.kind(skin, 0.95)
	var hair := HangarKit.kind(_o.get("hair", Color("3a2a22")), HangarKit.CLOTH)
	var hat := HangarKit.kind(_o.get("hat_col", _o.suit2), 1.0)
	var k := MeshKit.new()
	k.cyl(0.075, 0.075, 0.09, 16, skin_m, Vector2.ZERO, MeshKit.at(0, -0.02, 0))
	k.ball(0.262, 36, skin_m, Vector2.ZERO, MeshKit.at(0, 0.25, 0), 0.94)
	for sx: float in [-1.0, 1.0]:
		k.ball(0.052, 16, skin_m, Vector2.ZERO, MeshKit.at(sx * 0.252, 0.225, 0.01))
		k.ball(0.04, 14, HangarKit.kind(skin.lerp(Color("ff6a5a"), 0.38), 0.95), Vector2.ZERO, Transform3D(Basis(Vector3.UP, -sx * 0.7) * Basis.from_scale(Vector3(1, 0.75, 0.3)), Vector3(sx * 0.158, 0.175, -0.186)))
	k.ball(0.036, 14, HangarKit.kind(skin.lerp(Color("ff7a5a"), 0.16), 0.95), Vector2.ZERO, MeshKit.at(0, 0.205, -0.262))
	var brow := HangarKit.kind(_o.get("hair", Color("3a2a22")), HangarKit.CLOTH)
	for sx: float in [-1.0, 1.0]:
		k.capsule(0.012, 0.075, 8, brow, Vector2.ZERO, Transform3D(Basis(Vector3.UP, -sx * 0.4) * Basis(Vector3.BACK, PI * 0.5 - sx * 0.16), Vector3(sx * 0.095, 0.335, -0.232)))
	match String(_o.get("hair_style", "short")):
		"short":
			HangarKit.cap(k, 0.276, -0.35, 0.52, hair, Vector3(0, 0.255, 0.012))
		"bun":
			HangarKit.cap(k, 0.276, -0.45, 0.58, hair, Vector3(0, 0.255, 0.012))
			k.ball(0.105, 18, hair, Vector2.ZERO, MeshKit.at(0, 0.53, 0.10))
			k.torus(0.06, 0.02, 18, 8, hat, Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0, 0.475, 0.085)))
		"pony":
			HangarKit.cap(k, 0.276, -0.45, 0.55, hair, Vector3(0, 0.255, 0.012))
			k.tube([Vector3(0, 0.36, 0.24), Vector3(0, 0.36, 0.33), Vector3(0, 0.26, 0.39), Vector3(0, 0.12, 0.38), Vector3(0, 0.02, 0.35)], 0.075, 0.03, 14, hair)
			k.ball(0.03, 12, hair, Vector2.ZERO, MeshKit.at(0, 0.02, 0.35))
			k.torus(0.055, 0.02, 18, 8, hat, Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.36, 0.265)))
		"beard":
			HangarKit.cap(k, 0.274, -0.35, 0.6, hair, Vector3(0, 0.25, 0.014))
			k.ball(0.17, 22, hair, Vector2.ZERO, MeshKit.at(0, 0.095, -0.108), 0.78)
			for sx: float in [-1.0, 1.0]:
				k.capsule(0.034, 0.13, 12, hair, Vector2.ZERO, Transform3D(Basis(Vector3.BACK, PI * 0.5 + sx * 0.35), Vector3(sx * 0.052, 0.165, -0.252)))
	if String(_o.get("hair_style", "")) != "beard":
		k.torus(0.055, 0.0095, 16, 8, HangarKit.c("7a2a2e"), Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.168, -0.243)), 1.0, 0.45, PI - 0.45)
	match String(_o.get("hat", "")):
		"helmet":
			HangarKit.cap(k, 0.3, -0.05, 0.16, hat, Vector3(0, 0.30, 0.012), 36, 0.92)
			k.torus(0.298, 0.022, 40, 10, hat, Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, 0.295, 0.0)))
			k.capsule(0.04, 0.5, 14, HangarKit.kind(hat.lightened(0.35), 1.0), Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.12), Vector3(0, 0.545, 0.02)))
			k.cyl(0.05, 0.045, 0.045, 18, steel, Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.1), Vector3(0, 0.435, -0.27)))
			k.ball(0.036, 14, HangarKit.c("fff3c8"), Vector2(1.6, 0), MeshKit.at(0, 0.435, -0.312))
		"cap":
			HangarKit.cap(k, 0.288, -0.02, 0.10, hat, Vector3(0, 0.305, 0.01), 32, 0.86)
			k.rbox(0.30, 0.03, 0.24, 0.115, hat, Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, 0.315, -0.30)), 7)
			k.ball(0.026, 12, hat, Vector2.ZERO, MeshKit.at(0, 0.555, 0.01))
			k.ball(0.05, 16, HangarKit.c("ffffff"), Vector2.ZERO, Transform3D(Basis.from_scale(Vector3(1, 1, 0.3)), Vector3(0, 0.42, -0.258)))
		"goggles":
			k.torus(0.272, 0.022, 36, 8, dark, Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, 0.22), Vector3(0, 0.375, 0.0)), 1.6)
			for sx: float in [-1.0, 1.0]:
				var xf := Transform3D(Basis(Vector3.UP, -sx * 0.32) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.35), Vector3(sx * 0.085, 0.405, -0.238))
				k.torus(0.068, 0.02, 22, 10, steel, Vector2.ZERO, xf)
				k.ball(0.062, 18, HangarKit.c("49c8ff"), Vector2(0.35, 0), xf * Transform3D(Basis.from_scale(Vector3(1, 0.35, 1)), Vector3.ZERO))
		"phones":
			k.torus(0.285, 0.024, 30, 10, dark, Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.25, 0.01)), 1.4, 0.0, PI)
			for sx: float in [-1.0, 1.0]:
				k.ball(0.085, 20, hat, Vector2.ZERO, Transform3D(Basis.from_scale(Vector3(0.6, 1, 1)), Vector3(sx * 0.27, 0.24, 0.01)))
			k.tube([Vector3(-0.27, 0.2, -0.03), Vector3(-0.25, 0.13, -0.14), Vector3(-0.16, 0.11, -0.22)], 0.012, 0.012, 8, dark)
			k.ball(0.026, 12, dark, Vector2.ZERO, MeshKit.at(-0.15, 0.11, -0.225))
	HangarKit.node(k, _head, _m())
	# olhos num nó próprio: piscam
	_eyes = Node3D.new()
	_eyes.position = Vector3(0, 0.255, 0)
	_head.add_child(_eyes)
	var ek := MeshKit.new()
	for sx: float in [-1.0, 1.0]:
		var b := Basis(Vector3.UP, -sx * 0.36)
		ek.ball(0.04, 18, HangarKit.c("1b1a2e"), Vector2.ZERO, Transform3D(b * Basis.from_scale(Vector3(0.88, 1.28, 0.45)), Vector3(sx * 0.094, 0, -0.238)))
		ek.ball(0.0135, 10, HangarKit.c("ffffff"), Vector2(0.7, 0), Transform3D(b, Vector3(sx * 0.094 + 0.012, 0.02, -0.254)))
	HangarKit.node(ek, _eyes, _m(), false)
	if role == "weld":
		_mask = Node3D.new()
		_mask.position = Vector3(0, 0.27, 0.0)
		_head.add_child(_mask)
		var mk := MeshKit.new()
		var rows := []
		for j in 8:
			var y := lerpf(0.16, -0.20, j / 7.0)
			var r := 0.315 * sqrt(maxf(0.05, 1.0 - pow((y + 0.02) / 0.34, 4.0)))
			var row := PackedVector3Array()
			for i in 21:
				var a := lerpf(PI + 0.18, TAU - 0.18, i / 20.0)
				row.append(Vector3(cos(a) * r, y, sin(a) * r))
			rows.append(row)
		var mc := HangarKit.c("39446c")
		mk.grid(rows, [mc], Vector2.ZERO, false)
		var inv := []
		for j in 8:
			var row: PackedVector3Array = rows[7 - j]
			var q := PackedVector3Array()
			for v in row:
				q.append(v * Vector3(0.96, 1, 0.96))
			inv.append(q)
		mk.grid(inv, [mc.darkened(0.4)], Vector2.ZERO, false)
		mk.block(0.24, 0.10, 0.05, 0.022, HangarKit.c("ffb13d"), Vector2.ZERO, MeshKit.at(0, 0.02, -0.315))
		mk.block(0.20, 0.062, 0.04, 0.018, HangarKit.c("15203c"), Vector2.ZERO, MeshKit.at(0, 0.02, -0.328))
		mk.capsule(0.007, 0.13, 8, HangarKit.c("8fe8ff"), Vector2(1.4, 0), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 0.034, -0.35)))
		HangarKit.node(mk, _mask, _m())


func _build_tool(steel: Color, dark: Color) -> void:
	_tool = Node3D.new()
	var k := MeshKit.new()
	var lh := false
	match role:
		"weld":
			k.capsule(0.028, 0.2, 14, HangarKit.c("ff8a2a"), Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.03)))
			k.tube([Vector3(0, 0, -0.12), Vector3(0, -0.005, -0.2), Vector3(0, -0.035, -0.27)], 0.016, 0.01, 10, steel)
			k.tube([Vector3(0, 0, 0.07), Vector3(0.0, -0.08, 0.14), Vector3(0.05, -0.2, 0.16)], 0.014, 0.014, 8, dark)
			_sparks = _make_sparks()
			_sparks.position = Vector3(0, -0.04, -0.29)
			_tool.add_child(_sparks)
			_flash = OmniLight3D.new()
			_flash.light_color = Color("9fe4ff")
			_flash.omni_range = 2.4
			_flash.light_energy = 0.0
			_flash.position = Vector3(0, 0.05, -0.34)
			_tool.add_child(_flash)
		"wrench":
			k.capsule(0.022, 0.3, 12, steel, Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.1)))
			k.torus(0.045, 0.02, 20, 10, steel, Vector2.ZERO, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0, -0.28)), 1.0, -2.2, 2.2)
			k.torus(0.03, 0.014, 18, 8, steel, Vector2.ZERO, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0, 0.07)))
		"tablet":
			lh = true
			k.block(0.3, 0.21, 0.025, 0.012, HangarKit.c("26305a"), Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, -0.95), Vector3(0.04, 0.03, -0.06)))
			k.block(0.26, 0.17, 0.018, 0.008, HangarKit.c("5fdcff"), Vector2(0.9, 0), Transform3D(Basis(Vector3.RIGHT, -0.95), Vector3(0.04, 0.039, -0.053)))
	if not k.V.is_empty():
		HangarKit.node(k, _tool, _m())
	# a ferramenta fica na mão (ponta do antebraço)
	(_arms[1] if lh else _arms[3]).add_child(_tool)
	_tool.position = Vector3(0, -ARM - 0.05, -0.02)
	if role == "cart":
		_cart = Node3D.new()
		_cart.position = Vector3(0, 0, -0.95)
		add_child(_cart)
		var ck := MeshKit.new()
		var white := HangarKit.c("e9eefb")
		ck.block(0.84, 0.16, 1.05, 0.07, white, Vector2.ZERO, MeshKit.at(0, 0.36, 0))
		ck.block(0.7, 0.05, 0.9, 0.02, HangarKit.c("40e0ff"), Vector2(0.9, 0), MeshKit.at(0, 0.265, 0))
		ck.tube([Vector3(-0.3, 0.4, 0.45), Vector3(-0.3, 0.72, 0.58), Vector3(-0.22, 0.80, 0.6), Vector3(0.22, 0.80, 0.6), Vector3(0.3, 0.72, 0.58), Vector3(0.3, 0.4, 0.45)], 0.026, 0.026, 12, HangarKit.c("ff9a35"))
		for i in 2:
			var z := -0.27 + 0.46 * i
			var gc := HangarKit.c("7dffb0") if i == 0 else HangarKit.c("ffc24a")
			ck.cyl(0.19, 0.19, 0.08, 26, dark, Vector2.ZERO, MeshKit.at(0, 0.44, z))
			ck.capsule(0.145, 0.5, 24, gc, Vector2(0.65, 0), MeshKit.at(0, 0.70, z))
			ck.torus(0.16, 0.022, 26, 8, steel, Vector2.ZERO, MeshKit.at(0, 0.70, z))
			ck.lathe([Vector2(0.18, 0.9), Vector2(0.185, 0.96), Vector2(0.15, 1.01), Vector2(0.07, 1.03), Vector2(0.001, 1.035)], 26, white, Vector2.ZERO, MeshKit.at(0, 0, z))
		HangarKit.node(ck, _cart, _m())


func _make_sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 26
	p.lifetime = 0.55
	p.local_coords = false
	p.direction = Vector3(0, 0.7, 0.6)
	p.spread = 48.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, -6.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var sm := SphereMesh.new()
	sm.radius = 0.014
	sm.height = 0.028
	sm.radial_segments = 8
	sm.rings = 4
	p.mesh = sm
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(3.0, 2.6, 1.6), Color(2.4, 1.0, 0.25), Color(1.2, 0.2, 0.05, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	p.color_ramp = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


# ───────────────────────── reações ─────────────────────────

func cheer(delay := 0.0) -> void:
	_cheer_delay = maxf(delay, 0.001)


## Sai da frente da câmera (encolhe com um saltinho) ou volta.
func set_clear(away: bool, dt: float) -> void:
	_shown = move_toward(_shown, 0.0 if away else 1.0, dt * 3.2)
	var k := _shown * _shown * (3.0 - 2.0 * _shown)
	k *= 1.0 + 0.22 * sin(_shown * PI)
	scale = Vector3.ONE * _size * maxf(k, 0.001)
	visible = _shown > 0.01


func wave() -> void:
	_wave = 2.4


func head_position() -> Vector3:
	return _head.global_position + Vector3(0, 0.25, 0) * _size


# ───────────────────────── animação ─────────────────────────

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dt := minf(delta, 0.05)
	_t += dt
	if _cheer_delay > 0.0:
		_cheer_delay -= dt
		if _cheer_delay <= 0.0:
			_cheer = 1.9
	_cheer = maxf(0.0, _cheer - dt)
	_wave = maxf(0.0, _wave - dt)
	var busy := _cheer > 0.0 or _wave > 0.0
	# pose de repouso: respira, braços soltos
	var br := sin(_t * 1.9) * 0.008
	var hl := Vector3(-0.30 * _girth - 0.02, 0.02 + br, -0.05)
	var hr := Vector3(0.30 * _girth + 0.02, 0.02 + br, -0.05)
	var lean := 0.0
	var crouch := 0.02 + br
	var twist := 0.0
	var look := Vector2.ZERO
	var mask := 0.0
	var spark := false
	var walking := false
	match role:
		"weld":
			var c := fmod(_t, 8.5)
			if c < 5.4:
				crouch = 0.15
				lean = 0.2
				var x := sin(_t * 0.9) * 0.07
				hr = Vector3(0.10 + x, 0.20 + sin(_t * 23.0) * 0.003, -0.34)
				hl = Vector3(-0.16 + x * 0.6, 0.15, -0.31)
				look = Vector2(-0.1 - x, -0.28)
				mask = 1.0
				spark = c > 0.7 and c < 5.1 and sin(_t * 2.7) > -0.55
			else:
				hl = Vector3(-0.23 * _girth, 0.06, -0.14)
				hr = Vector3(0.20, 0.52 + sin(_t * 5.0) * 0.015, -0.24) if c < 7.0 else hr
				look = _look_at(look_target) + Vector2(sin(_t * 0.8) * 0.12, 0.05)
		"wrench":
			var c := fmod(_t, 9.0)
			if c < 5.6:
				lean = 0.10
				var a := sin(_t * 3.4)
				hr = Vector3(0.12 + a * 0.10, 0.33 - absf(a) * 0.05, -0.36)
				hl = Vector3(-0.12, 0.33, -0.33)
				twist = a * 0.10
				crouch = 0.05 + 0.02 * absf(a)
				look = Vector2(0.0, -0.18 + a * 0.03)
			elif c < 7.6:
				# coça a cabeça pensando
				hr = Vector3(0.27, 0.78 + sin(_t * 13.0) * 0.012, 0.02)
				hl = Vector3(-0.20 * _girth, 0.05, -0.16)
				look = _look_at(look_target) + Vector2(0.0, 0.12)
			else:
				hr = Vector3(0.22, 0.38, -0.27)
				look = _look_at(look_target) + Vector2(0, sin(_t * 6.0) * 0.10)
		"tablet":
			hl = Vector3(-0.10, 0.27, -0.26)
			hr = Vector3(0.07 + sin(_t * 1.7) * 0.05, 0.31 + maxf(0.0, sin(_t * 7.0)) * 0.03, -0.29)
			if _wait > 0.0 and fmod(_t, 4.2) > 2.1:
				look = _look_at(look_target) + Vector2(0, 0.1)
				hr = Vector3(0.27 * _girth, 0.05, -0.08)
			else:
				look = Vector2(0.02, -0.34)
			walking = _follow(dt, busy)
		"cart":
			hl = Vector3(-0.17, 0.30, -0.33)
			hr = Vector3(0.17, 0.30, -0.33)
			lean = 0.10
			look = Vector2(sin(_t * 0.5) * 0.35, 0.02)
			walking = _follow(dt, busy)
	if busy:
		look = _look_cam()
		mask = 0.0
		spark = false
		lean = 0.0
		if _cheer > 0.0:
			var w := sin(_t * 11.0) * 0.06
			hl = Vector3(-0.27 + w, 0.80, -0.06)
			hr = Vector3(0.27 + w, 0.80, -0.06)
			crouch = 0.05
		else:
			hr = Vector3(0.30 + sin(_t * 10.0) * 0.08, 0.72, -0.08)
	# pulo da comemoração
	var hop := absf(sin((1.9 - _cheer) * 5.0)) * 0.17 * smoothstep(0.0, 0.35, _cheer) if _cheer > 0.0 else 0.0
	_walk_k = lerpf(_walk_k, 1.0 if walking else 0.0, minf(1.0, dt * 7.0))
	var s := 1.0 - exp(-dt * 11.0)
	_hl = _hl.lerp(hl, s)
	_hr = _hr.lerp(hr, s)
	var s2 := 1.0 - exp(-dt * 6.0)
	_lean = lerpf(_lean, lean + _walk_k * 0.05, s2)
	_crouch = lerpf(_crouch, crouch, s2)
	_twist = lerpf(_twist, twist, s2)
	_look = _look.lerp(Vector2(clampf(look.x, -1.1, 1.1), clampf(look.y, -0.45, 0.5)), s2)
	_mask_k = lerpf(_mask_k, mask, 1.0 - exp(-dt * 9.0))
	_pose(hop, busy)
	_blink -= dt
	if _blink < 0.0:
		_blink = randf_range(1.6, 4.2)
	_eyes.scale.y = maxf(0.08, absf(_blink - 0.08) / 0.08) if _blink < 0.16 else 1.0
	if _sparks:
		var on := spark and _mask_k > 0.9
		_sparks.emitting = on
		_flash.light_energy = (0.7 + 0.6 * sin(_t * 61.0) * sin(_t * 37.0)) if on else 0.0
	if _cart:
		_cart.position.y = 0.03 + sin(_t * 2.1) * 0.015
		_cart.rotation.z = sin(_t * 1.6) * 0.012


func _pose(hop: float, busy: bool) -> void:
	var bob := absf(sin(_phase * PI)) * 0.022 * _walk_k
	var hip := Vector3(sin(_phase * TAU) * 0.012 * _walk_k, HIP - _crouch - 0.012 * _walk_k + bob + hop, 0)
	_body.position = hip
	_body.rotation = Vector3(-_lean, _twist + sin(_phase * TAU) * 0.07 * _walk_k, sin(_phase * TAU) * 0.025 * _walk_k)
	_head.rotation = Vector3(_look.y + _lean * 0.7, -_look.x - _twist * 0.6, sin(_t * 1.1) * 0.025)
	if _mask:
		_mask.rotation.x = lerpf(1.12, 0.0, _mask_k)
		_mask.position.y = lerpf(0.29, 0.27, _mask_k)
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var sh := Vector3(sx * (0.198 * _girth + 0.012), 0.375, 0)
		var h := _hl if i == 0 else _hr
		if role != "cart" and role != "tablet" and not busy:
			h.z += sin(_phase * TAU + (PI if i == 0 else 0.0)) * 0.13 * _walk_k
		h = HangarKit.reach(sh, h, ARM, ARM + 0.045)
		var el := HangarKit.joint(sh, h, ARM, ARM + 0.045, Vector3(sx * 0.7, -0.55, 0.55))
		HangarKit.aim(_arms[i * 2], sh, el, Vector3.BACK)
		HangarKit.aim(_arms[i * 2 + 1], el, h, Vector3(0, 0.75, 0.65))
		# pé: apoia parado e volta pelo ar (sem escorregar)
		var ph := fposmod(_phase + 0.5 * i, 1.0)
		var fz := 0.0
		var fy := 0.0
		if ph < 0.6:
			fz = lerpf(-STRIDE, STRIDE, ph / 0.6)
		else:
			var q := (ph - 0.6) / 0.4
			fz = lerpf(STRIDE, -STRIDE, smoothstep(0.0, 1.0, q))
			fy = sin(q * PI) * 0.10
		var an := Vector3(sx * 0.115 * maxf(1.0, _girth * 0.95), 0.095 + fy * _walk_k + hop, fz * _walk_k)
		if role == "weld":
			an.z += -0.10 if i == 0 else 0.12
		var hp := hip + Vector3(sx * 0.10 * maxf(1.0, _girth * 0.95), 0, 0)
		an = HangarKit.reach(hp, an, THIGH, SHIN)
		var kn := HangarKit.joint(hp, an, THIGH, SHIN, Vector3(sx * 0.15, 0, -1))
		HangarKit.aim(_legs[i * 3], hp, kn, Vector3.BACK)
		HangarKit.aim(_legs[i * 3 + 1], kn, an, Vector3.BACK)
		var f: Node3D = _legs[i * 3 + 2]
		f.position = an
		f.rotation.x = (-fy * 3.0 * _walk_k) - hop * 2.0


## Ângulos (yaw, pitch) da cabeça até um ponto do hangar.
func _look_at(p: Vector3) -> Vector2:
	var d := transform.affine_inverse() * p - Vector3(0, 1.2, 0)
	return Vector2(atan2(d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))


func _look_cam() -> Vector2:
	var cam := HangarKit.camera(self)
	if cam == null:
		return Vector2.ZERO
	return _look_at((get_parent() as Node3D).to_local(cam.global_position))


## Anda pelos pontos do caminho; devolve true enquanto está em movimento.
func _follow(dt: float, busy: bool) -> bool:
	if path.size() < 2:
		return false
	if _wait > 0.0:
		_wait -= dt
		_turn(_yaw_to(look_target), dt)
		return false
	if busy:
		return false
	var to: Vector3 = path[_seg]
	var d := to - position
	d.y = 0.0
	if d.length() < 0.14:
		_seg = (_seg + 1) % path.size()
		if stop_time > 0.0:
			_wait = stop_time * randf_range(0.8, 1.4)
			return false
		return true
	_turn(atan2(-d.x, -d.z), dt)
	var fwd := Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	var k := clampf(fwd.dot(d.normalized()), 0.15, 1.0) * _walk_k
	position += fwd * speed * maxf(k, 0.2) * dt
	_phase = fposmod(_phase + speed * maxf(k, 0.2) * dt / (_size * 2.0 * STRIDE / 0.6), 1.0)
	return true


func _yaw_to(p: Vector3) -> float:
	var d := p - position
	return atan2(-d.x, -d.z)


func _turn(yaw: float, dt: float) -> void:
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-dt * 4.5))


# ───────────────────────── robô ajudante ─────────────────────────

## Robozinho flutuante: segue o lado livre da nave, pisca, e varre com luz a peça trocada.
class HelperBot extends Node3D:
	var target := Vector3(1.9, 2.3, 0.4)
	var scan_at := Vector3.ZERO
	var _scan := 0.0
	var _t := 0.0
	var _eyes: MeshInstance3D
	var _beam: MeshInstance3D
	var _bm: ShaderMaterial
	var _shell: Node3D
	var _vel := Vector3.ZERO
	var _blink := 2.0

	func _init() -> void:
		_shell = Node3D.new()
		add_child(_shell)
		var m := HangarKit.mat(MechanicNPC.FADE, 0.0, "bot")
		var k := MeshKit.new()
		var white := HangarKit.c("f2f5ff")
		var org := HangarKit.c("ff9a35")
		var dark := HangarKit.c("1a2140")
		k.ball(0.26, 36, white, Vector2.ZERO, Transform3D.IDENTITY, 0.92)
		k.ball(0.225, 32, dark, Vector2.ZERO, Transform3D(Basis.from_scale(Vector3(0.98, 0.74, 0.55)), Vector3(0, 0.015, -0.155)))
		k.torus(0.262, 0.017, 40, 8, org, Vector2.ZERO, MeshKit.at(0, -0.075, 0))
		for sx: float in [-1.0, 1.0]:
			k.ball(0.075, 18, org, Vector2.ZERO, Transform3D(Basis.from_scale(Vector3(0.55, 1, 1)), Vector3(sx * 0.258, 0.02, 0)))
			k.rbox(0.03, 0.2, 0.09, 0.014, white, Vector2.ZERO, Transform3D(Basis(Vector3.BACK, -sx * 0.35), Vector3(sx * 0.275, 0.06, 0.02)), 4)
		k.lathe([Vector2(0.10, -0.27), Vector2(0.13, -0.25), Vector2(0.15, -0.21), Vector2(0.15, -0.18)], 24, HangarKit.c("c9d3ea", HangarKit.METAL))
		k.ball(0.075, 18, HangarKit.c("57e2ff"), Vector2(1.5, 0), MeshKit.at(0, -0.25, 0))
		k.capsule(0.01, 0.14, 8, dark, Vector2.ZERO, MeshKit.at(0, 0.29, 0.04))
		k.ball(0.028, 12, HangarKit.c("ff5a6a"), Vector2(1.6, 0), MeshKit.at(0, 0.37, 0.04))
		HangarKit.node(k, _shell, m)
		var e := MeshKit.new()
		for sx: float in [-1.0, 1.0]:
			e.capsule(0.032, 0.105, 14, HangarKit.c("7deeff"), Vector2(1.7, 0), Transform3D(Basis(Vector3.UP, -sx * 0.25) * Basis.from_scale(Vector3(1, 1, 0.4)), Vector3(sx * 0.072, 0, -0.283)))
		_eyes = HangarKit.node(e, _shell, m, false, Vector3(0, 0.025, 0))
		_bm = ShaderMaterial.new()
		_bm.shader = load("res://assets/shaders/light_cone.gdshader")
		_beam = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.55
		cm.height = 1.0
		cm.radial_segments = 32
		cm.rings = 1
		cm.cap_top = false
		cm.cap_bottom = false
		_beam.mesh = cm
		_beam.material_override = _bm
		_beam.visible = false
		_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_beam)

	func scan(p: Vector3, col: Color, time := 1.5) -> void:
		scan_at = p
		_scan = time
		_bm.set_shader_parameter("col", col)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var dt := minf(delta, 0.05)
		_t += dt
		var goal := target + Vector3(sin(_t * 0.6) * 0.22, sin(_t * 1.7) * 0.09, cos(_t * 0.5) * 0.2)
		var acc := (goal - position) * 9.0 - _vel * 4.6
		_vel += acc * dt
		position += _vel * dt
		_scan = maxf(0.0, _scan - dt)
		var look := scan_at if _scan > 0.0 else Vector3(0, 1.0, 0)
		if _scan <= 0.0 and fmod(_t, 9.0) > 6.2:
			var cam := HangarKit.camera(self)
			if cam:
				look = (get_parent() as Node3D).to_local(cam.global_position)
		var d := look - position
		_shell.rotation.y = lerp_angle(_shell.rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-dt * 5.0))
		_shell.rotation.x = lerpf(_shell.rotation.x, clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.8, 0.5) - _vel.length() * 0.05, 1.0 - exp(-dt * 5.0))
		_shell.rotation.z = lerpf(_shell.rotation.z, clampf(-_vel.x * 0.18, -0.4, 0.4), 1.0 - exp(-dt * 5.0))
		_blink -= dt
		if _blink < 0.0:
			_blink = randf_range(1.8, 4.5)
		_eyes.scale.y = maxf(0.1, absf(_blink - 0.08) / 0.08) if _blink < 0.16 else 1.0
		_beam.visible = _scan > 0.02
		if _beam.visible:
			var from := position + Vector3(0, -0.2, 0)
			var to := scan_at + Vector3(sin(_t * 5.0) * 0.18, 0, cos(_t * 4.1) * 0.18)
			var ln := from.distance_to(to)
			var tmp := Node3D.new()
			HangarKit.aim(tmp, from - position, to - position, Vector3.BACK)
			var b := tmp.basis
			tmp.free()
			_beam.basis = b * Basis.from_scale(Vector3(1, ln, 1))
			_beam.position = (from + to) * 0.5 - position
			_bm.set_shader_parameter("strength", 0.55 * smoothstep(0.0, 0.3, _scan))
