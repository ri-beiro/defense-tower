class_name MechanicNPC
extends Node3D
## Mecânico cartoon do hangar (cabeção, macacão, boné ou máscara), feito de primitivas com
## material "toon" e contorno, igual às naves. Animações procedurais por papel:
##  weld   — solda a lateral da nave: máscara abaixada, faíscas em rajadas e luz piscando;
##  wrench — martela/aperta com a chave inglesa, faíscas a cada batida;
##  tablet — consulta o tablet, olha para a nave e aponta;
##  walk   — anda entre pontos, para e olha em volta.

const OUTLINE := Color(0.07, 0.06, 0.16)

var role := "walk"
var suit := Color("ff8a1f")
var skin := Color("f1c27d")
var accent := Color("3a3f52")
var path: Array = []
var speed := 1.5

var hips: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var mask: Node3D
var sparks: CPUParticles3D
var torch_light: OmniLight3D

var _t := 0.0
var _seg := 0
var _wait := 0.0
var _phase := 0.0
var _hit_prev := 0.0
var _mats := {}

static var _outline: StandardMaterial3D


func setup(r: String, suit_col: Color, skin_col: Color, accent_col: Color) -> MechanicNPC:
	role = r
	suit = suit_col
	skin = skin_col
	accent = accent_col
	_phase = randf() * TAU
	_build()
	return self


func _toon(col: Color, rough := 0.5, outline := true) -> StandardMaterial3D:
	var key := "%s%s" % [col.to_html(), outline]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.4
	if outline:
		if _outline == null:
			_outline = StandardMaterial3D.new()
			_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_outline.cull_mode = BaseMaterial3D.CULL_FRONT
			_outline.grow = true
			_outline.grow_amount = 0.018
			_outline.albedo_color = OUTLINE
		m.next_pass = _outline
	_mats[key] = m
	return m


func _part(mesh: Mesh, pos: Vector3, mat: Material, parent: Node3D, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 14
	c.rings = 4
	return c


func _ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return s


func _cube(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


func _build() -> void:
	var boot := _toon(Color("2a2730"))
	var suit_m := _toon(suit)
	var skin_m := _toon(skin)
	hips = Node3D.new()
	hips.position.y = 0.78
	add_child(hips)
	# pernas
	for sgn in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(sgn * 0.14, 0, 0)
		hips.add_child(leg)
		_part(_capsule(0.115, 0.74), Vector3(0, -0.36, 0), suit_m, leg)
		_part(_cube(Vector3(0.23, 0.16, 0.34)), Vector3(0, -0.72, -0.05), boot, leg)
		if sgn < 0:
			leg_l = leg
		else:
			leg_r = leg
	# tronco (macacão), cinto e bolso
	torso = Node3D.new()
	hips.add_child(torso)
	_part(_capsule(0.28, 0.8), Vector3(0, 0.36, 0), suit_m, torso)
	_part(_cube(Vector3(0.6, 0.1, 0.42)), Vector3(0, 0.06, 0), _toon(Color("2a2730")), torso)
	_part(_cube(Vector3(0.12, 0.09, 0.05)), Vector3(0, 0.06, -0.21), _toon(Color("ffd23a"), 0.3, false), torso)
	_part(_cube(Vector3(0.2, 0.16, 0.05)), Vector3(-0.1, 0.42, -0.25), _toon(suit.darkened(0.25), 0.5, false), torso)
	_part(_cube(Vector3(0.14, 0.06, 0.04)), Vector3(0.12, 0.5, -0.26), _toon(accent, 0.5, false), torso)
	# braços
	for sgn in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(sgn * 0.35, 0.62, 0)
		torso.add_child(arm)
		_part(_capsule(0.09, 0.6), Vector3(0, -0.27, 0), suit_m, arm)
		_part(_ball(0.105), Vector3(0, -0.58, 0), _toon(Color("f2f2f2") if role != "weld" else Color("3a2a1f")), arm)
		if sgn < 0:
			arm_l = arm
		else:
			arm_r = arm
	# cabeça (cartoon: grande, olhos com brilho, nariz, orelhas)
	head = Node3D.new()
	head.position.y = 0.98
	torso.add_child(head)
	_part(_ball(0.34), Vector3.ZERO, skin_m, head)
	for sgn in [-1.0, 1.0]:
		_part(_ball(0.075), Vector3(sgn * 0.33, -0.02, 0), skin_m, head)
		_part(_ball(0.078), Vector3(sgn * 0.125, 0.03, -0.28), _toon(Color.WHITE, 0.3, false), head)
		_part(_ball(0.046), Vector3(sgn * 0.125, 0.03, -0.345), _toon(Color("1b1630"), 0.2, false), head)
		_part(_ball(0.016), Vector3(sgn * 0.125 + 0.015, 0.055, -0.385), _toon(Color.WHITE, 0.1, false), head)
	_part(_ball(0.055), Vector3(0, -0.05, -0.34), _toon(skin.darkened(0.12), 0.5, false), head)
	var mouth := _part(_cube(Vector3(0.12, 0.025, 0.03)), Vector3(0, -0.15, -0.31), _toon(Color("5a2430"), 0.5, false), head)
	mouth.rotation.x = 0.3
	if role == "weld":
		# máscara de solda (abaixada) com visor verde
		mask = Node3D.new()
		mask.position = Vector3(0, 0.22, -0.05)
		head.add_child(mask)
		_part(_cube(Vector3(0.56, 0.5, 0.12)), Vector3(0, -0.24, -0.33), _toon(accent), mask)
		var vis := StandardMaterial3D.new()
		vis.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		vis.albedo_color = Color(0.2, 0.9, 0.4)
		_part(_cube(Vector3(0.34, 0.1, 0.02)), Vector3(0, -0.2, -0.4), vis, mask)
		_part(_ball(0.355), Vector3(0, 0.0, 0.02), _toon(accent), mask).scale = Vector3(1, 0.55, 1)
	else:
		# boné com aba
		var cap := SphereMesh.new()
		cap.radius = 0.355
		cap.height = 0.355
		cap.is_hemisphere = true
		cap.radial_segments = 16
		cap.rings = 6
		_part(cap, Vector3(0, 0.06, 0), _toon(accent), head)
		_part(_cube(Vector3(0.42, 0.04, 0.26)), Vector3(0, 0.08, -0.38), _toon(accent.darkened(0.2)), head)
		_part(_ball(0.06), Vector3(0, 0.41, 0), _toon(accent.lightened(0.2)), head)
	_tools()
	scale = Vector3.ONE * 0.72
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _tools() -> void:
	var metal := _toon(Color("cfd6e4"), 0.25)
	match role:
		"weld":
			var torch := Node3D.new()
			torch.position = Vector3(0, -0.62, -0.05)
			arm_r.add_child(torch)
			_part(_capsule(0.04, 0.34), Vector3(0, -0.12, 0), _toon(Color("2a2730")), torch)
			_part(_capsule(0.03, 0.2), Vector3(0, -0.32, 0), metal, torch)
			sparks = _make_sparks(Color(1.0, 0.85, 0.4))
			sparks.position = Vector3(0, -0.45, 0)
			torch.add_child(sparks)
			torch_light = OmniLight3D.new()
			torch_light.light_color = Color(0.6, 0.85, 1.0)
			torch_light.omni_range = 3.5
			torch_light.light_energy = 0.0
			torch_light.position = Vector3(0, -0.45, 0)
			torch.add_child(torch_light)
		"wrench":
			var wr := Node3D.new()
			wr.position = Vector3(0, -0.62, 0)
			arm_r.add_child(wr)
			_part(_cube(Vector3(0.06, 0.5, 0.05)), Vector3(0, -0.2, 0), metal, wr)
			var head_t := TorusMesh.new()
			head_t.inner_radius = 0.05
			head_t.outer_radius = 0.11
			_part(head_t, Vector3(0, -0.46, 0), metal, wr, Vector3(PI * 0.5, 0, 0))
			sparks = _make_sparks(Color(1.0, 0.9, 0.6))
			sparks.amount = 10
			sparks.position = Vector3(0, -0.5, 0)
			wr.add_child(sparks)
			# caixa de ferramentas aos pés
			var box := _part(_cube(Vector3(0.55, 0.3, 0.3)), Vector3(0.45, 0.15, -0.35), _toon(Color("e23b3b")), self)
			box.rotation.y = 0.4
		"tablet":
			var tb := Node3D.new()
			tb.position = Vector3(-0.35, -0.6, -0.1)
			arm_r.add_child(tb)
			_part(_cube(Vector3(0.42, 0.04, 0.3)), Vector3.ZERO, _toon(Color("2a2730")), tb)
			var scr := StandardMaterial3D.new()
			scr.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			scr.albedo_color = Color(0.3, 0.85, 1.0)
			_part(_cube(Vector3(0.36, 0.01, 0.24)), Vector3(0, 0.025, 0), scr, tb)
		"walk":
			# carrega uma caixa
			_part(_cube(Vector3(0.5, 0.4, 0.4)), Vector3(0, 0.25, -0.42), _toon(Color("f08a24")), torso)


func _make_sparks(col: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 24
	p.lifetime = 0.45
	p.explosiveness = 0.1
	p.direction = Vector3(0, 0.6, -1)
	p.spread = 55.0
	p.gravity = Vector3(0, -9.0, 0)
	p.initial_velocity_min = 1.8
	p.initial_velocity_max = 3.6
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.025, 0.09)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col * 2.5
	bm.material = m
	p.mesh = bm
	p.particle_flag_align_y = true
	p.emitting = false
	p.local_coords = false
	return p


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	var t := _t + _phase
	torso.scale = Vector3(1.0, 1.0 + sin(t * 2.2) * 0.015, 1.0)
	match role:
		"weld":
			hips.position.y = 0.62
			leg_l.rotation.x = -0.9
			leg_r.rotation.x = 0.35
			torso.rotation.x = -0.32
			arm_r.rotation.x = 1.15 + sin(t * 1.3) * 0.08
			arm_r.rotation.z = 0.1
			arm_l.rotation.x = 0.6
			head.rotation.x = 0.15
			var burst := fmod(t, 2.2) < 1.5
			sparks.emitting = burst
			torch_light.light_energy = randf_range(1.5, 4.0) if burst else 0.0
		"wrench":
			var swing := sin(t * 6.0)
			arm_r.rotation.x = 1.0 + swing * 0.55
			arm_l.rotation.x = 0.3
			arm_l.rotation.z = -0.35
			torso.rotation.x = -0.12 + swing * 0.04
			head.rotation.x = 0.1 + swing * 0.05
			if _hit_prev > -0.95 and swing <= -0.95:
				sparks.restart()
				sparks.emitting = true
			_hit_prev = swing
		"tablet":
			var look := fmod(t, 6.0)
			arm_r.rotation.x = 0.95
			arm_r.rotation.z = 0.35
			arm_l.rotation.x = 0.95
			arm_l.rotation.z = -0.35
			if look < 4.0:
				head.rotation.x = 0.35
				head.rotation.y = sin(t * 0.8) * 0.12
			else:
				head.rotation.x = lerpf(head.rotation.x, -0.15, delta * 6.0)
				head.rotation.y = lerpf(head.rotation.y, 0.4, delta * 6.0)
				arm_l.rotation.x = lerpf(arm_l.rotation.x, 1.9, minf(1.0, (look - 4.0) * 3.0))
		"walk":
			_walk(delta, t)


func _walk(delta: float, t: float) -> void:
	if path.size() < 2:
		return
	if _wait > 0.0:
		_wait -= delta
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, delta * 8.0)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, delta * 8.0)
		arm_l.rotation.x = lerpf(arm_l.rotation.x, 0.9, delta * 6.0)
		arm_r.rotation.x = lerpf(arm_r.rotation.x, 0.9, delta * 6.0)
		head.rotation.y = sin(t * 1.4) * 0.6
		hips.position.y = 0.78
		return
	var target: Vector3 = path[(_seg + 1) % path.size()]
	var to := target - position
	to.y = 0.0
	if to.length() < 0.15:
		_seg = (_seg + 1) % path.size()
		_wait = randf_range(1.2, 2.8)
		return
	var dir := to.normalized()
	position += dir * minf(speed * delta, to.length())
	var want := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, want, minf(1.0, delta * 6.0))
	var ph := _t * 8.0
	leg_l.rotation.x = sin(ph) * 0.6
	leg_r.rotation.x = -sin(ph) * 0.6
	# braços seguram a caixa à frente
	arm_l.rotation.x = 0.9 + sin(ph) * 0.05
	arm_r.rotation.x = 0.9 - sin(ph) * 0.05
	hips.position.y = 0.78 + absf(sin(ph)) * 0.05
	head.rotation.y = lerpf(head.rotation.y, 0.0, delta * 4.0)


## Drone de inspeção: orbita a nave com um cone de luz de varredura.
class InspectionDrone extends Node3D:
	var _t := 0.0
	var rotor: Node3D
	var cone: MeshInstance3D

	func _ready() -> void:
		var body := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.26
		s.height = 0.4
		body.mesh = s
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("eef2f8")
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		body.material_override = m
		add_child(body)
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.09
		es.height = 0.18
		eye.mesh = es
		var em := StandardMaterial3D.new()
		em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		em.albedo_color = Color(0.4, 0.95, 1.0) * 2.0
		eye.material_override = em
		eye.position = Vector3(0, -0.08, -0.22)
		add_child(eye)
		rotor = Node3D.new()
		rotor.position.y = 0.2
		add_child(rotor)
		for k in 2:
			var blade := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.9, 0.02, 0.08)
			blade.mesh = b
			blade.rotation.y = k * PI * 0.5
			blade.material_override = m
			rotor.add_child(blade)
		cone = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.05
		c.bottom_radius = 0.9
		c.height = 2.4
		c.cap_top = false
		c.cap_bottom = false
		cone.mesh = c
		var cm := StandardMaterial3D.new()
		cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		cm.cull_mode = BaseMaterial3D.CULL_DISABLED
		cm.albedo_color = Color(0.3, 0.85, 1.0, 0.08)
		cone.material_override = cm
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.position.y = -1.25
		add_child(cone)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		var a := _t * 0.35
		position = Vector3(cos(a) * 3.0, 2.8 + sin(_t * 1.7) * 0.15, sin(a) * 3.0)
		rotation.y = -a
		rotor.rotation.y += delta * 30.0
		cone.rotation.z = sin(_t * 1.3) * 0.25
		(cone.material_override as StandardMaterial3D).albedo_color.a = 0.06 + 0.03 * sin(_t * 6.0)
