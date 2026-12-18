class_name CardFX
extends Node3D
## Animações das cartas e batidas na pista 3D:
##   escudo  — bolha com borda fresnel e hexágonos; pisca e "estoura" ao bloquear
##   míssil  — projétil em arco com chama e rastro de fumaça; explode no alvo
##   reta    — rastros de luz nas pontas das asas enquanto está em reta
##   curva   — dois anéis giroscópicos verdes girando em volta da nave nas curvas
##   saída   — rajada de chamas + anel laranja ao sair de cada curva
##   impulso — faíscas roxas enquanto ativo; onda de choque roxa a cada ultrapassagem
##   batida  — faíscas, tremida da nave e da câmera

const NEAR := 140.0

var scene: Node3D
var sim: RaceSim
var track: TrackData
var cars: Array = []
var vfx: RaceVFX
var cam: Camera3D
var aura: Array[Dictionary] = []
var missiles: Array[Dictionary] = []
var _glow: Texture2D
var _t := 0.0


func setup(p_scene: Node3D, p_sim: RaceSim, p_cars: Array, p_vfx: RaceVFX, p_cam: Camera3D) -> void:
	scene = p_scene
	sim = p_sim
	track = sim.track
	cars = p_cars
	vfx = p_vfx
	cam = p_cam
	_glow = load("res://assets/textures/glow.png")
	for i in cars.size():
		aura.append(_build_aura(cars[i]))


# ───────────────────────── construção ─────────────────────────

func _add_mat(col: Color, a := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(col.r, col.g, col.b, a)
	return m


func _trail(col: Color, amount: int, life: float, size: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	p.direction = Vector3(0, 0, 1)
	p.spread = 0.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _add_mat(col, 0.85)
	p.mesh = bm
	return p


func _build_aura(car: Node3D) -> Dictionary:
	var root: Node3D = car.hover_root if car.hover_root else car
	var d := {}
	# bolha do escudo
	var b := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 24
	sm.rings = 12
	b.mesh = sm
	b.scale = Vector3(2.0, 1.25, 3.2)
	b.position = Vector3(0, 0.35, 0.2)
	var bm := ShaderMaterial.new()
	bm.shader = load("res://assets/shaders/shield_bubble.gdshader")
	bm.set_shader_parameter("hit", 0.0)
	bm.set_shader_parameter("alpha", 0.0)
	b.material_override = bm
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.visible = false
	root.add_child(b)
	d.bubble = b
	d.bubble_mat = bm
	d.bubble_a = 0.0
	# anéis giroscópicos (curva)
	var gyro := Node3D.new()
	gyro.position = Vector3(0, 0.4, 0.1)
	gyro.visible = false
	root.add_child(gyro)
	for k in 2:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 2.05
		tm.outer_radius = 2.25
		tm.rings = 32
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = _add_mat(Color(0.2, 1.0, 0.5), 0.75)
		ring.rotation = Vector3(PI * 0.5, 0, 0.5 if k == 0 else -0.5)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gyro.add_child(ring)
	d.gyro = gyro
	# rastros de asa (reta)
	d.trails = []
	for side in [-1.0, 1.0]:
		var tr := _trail(Color(1.0, 0.6, 0.15), 48, 0.45, Vector3(0.16, 0.05, 0.9))
		tr.position = Vector3(side * 1.55, 0.35, 0.6)
		root.add_child(tr)
		d.trails.append(tr)
	# faíscas roxas (impulso ativo)
	var sp := CPUParticles3D.new()
	sp.amount = 24
	sp.lifetime = 0.5
	sp.local_coords = false
	sp.emitting = false
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sp.emission_sphere_radius = 1.2
	sp.direction = Vector3(0, 1, 0)
	sp.spread = 180.0
	sp.initial_velocity_min = 1.0
	sp.initial_velocity_max = 3.0
	sp.gravity = Vector3.ZERO
	var c2 := Curve.new()
	c2.add_point(Vector2(0, 1))
	c2.add_point(Vector2(1, 0))
	sp.scale_amount_curve = c2
	var qm := QuadMesh.new()
	qm.size = Vector2(0.45, 0.45)
	var qmat := _add_mat(Color(0.75, 0.35, 1.0), 1.0)
	qmat.albedo_texture = _glow
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = qmat
	sp.mesh = qm
	sp.position = Vector3(0, 0.5, 1.2)
	root.add_child(sp)
	d.sparkle = sp
	return d


# ───────────────────────── atualização ─────────────────────────

func update(delta: float) -> void:
	_t += delta
	var cpos := cam.global_position
	for i in sim.racers.size():
		var r := sim.racers[i]
		var d: Dictionary = aura[i]
		var car_i: Node3D = cars[i]
		var near: bool = car_i.global_position.distance_to(cpos) < NEAR and car_i.visible
		var fx: Array[String] = r.active_fx() if near and not r.finished else ([] as Array[String])
		# escudo: fade in/out e pulso
		var want := 1.0 if r.shields() > 0 and near else 0.0
		d.bubble_a = move_toward(float(d.bubble_a), want, delta * 4.0)
		var b: MeshInstance3D = d.bubble
		b.visible = float(d.bubble_a) > 0.01
		if b.visible:
			var mat: ShaderMaterial = d.bubble_mat
			mat.set_shader_parameter("alpha", float(d.bubble_a) * (0.85 + 0.15 * sin(_t * 6.0 + i)))
			var hit: float = float(mat.get_shader_parameter("hit") if mat.get_shader_parameter("hit") != null else 0.0)
			mat.set_shader_parameter("hit", maxf(0.0, hit - delta * 2.5))
		# curva: anéis giram enquanto está em curva
		var k := absf(track.curvature_at(r.dist))
		var g: Node3D = d.gyro
		var in_curve := fx.has("curva") and k > 0.004
		g.visible = in_curve or (g.visible and g.scale.x > 0.05 and fx.has("curva"))
		var gs := move_toward(g.scale.x, 1.0 if in_curve else 0.0, delta * 5.0)
		g.scale = Vector3.ONE * maxf(gs, 0.001)
		g.visible = gs > 0.02
		if g.visible:
			g.rotation.z += delta * 9.0 * signf(track.curvature_at(r.dist) + 0.0001)
			g.get_child(0).rotation.y += delta * 4.0
			g.get_child(1).rotation.y -= delta * 4.0
		# reta: rastros nas asas
		var straight_on := fx.has("reta") and k < 0.004 and sim.phase == RaceSim.Phase.RUNNING
		for tr in d.trails:
			(tr as CPUParticles3D).emitting = straight_on
		# impulso ativo: faíscas roxas
		(d.sparkle as CPUParticles3D).emitting = fx.has("impulso") and sim.phase == RaceSim.Phase.RUNNING
	_update_missiles()


# ───────────────────────── eventos ─────────────────────────

func shield_block(idx: int) -> void:
	var d: Dictionary = aura[idx]
	(d.bubble_mat as ShaderMaterial).set_shader_parameter("hit", 1.0)
	var b: MeshInstance3D = d.bubble
	var s0 := Vector3(2.0, 1.25, 3.2)
	b.scale = s0 * 1.25
	b.create_tween().tween_property(b, "scale", s0, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	vfx.ring(cars[idx].global_position, Color(0.3, 0.75, 1.0), 9.0)


func exit_boost(idx: int) -> void:
	var car: Node3D = cars[idx]
	if car.global_position.distance_to(cam.global_position) > NEAR:
		return
	car.set_meta("exit_boost", 0.9)
	var back := car.global_transform * Vector3(0, 0.3, 2.6)
	vfx.ring(back, Color(1.0, 0.6, 0.1), 6.0, 0.4)
	_flash_ball(back, Color(1.0, 0.55, 0.1), 2.5, 0.3)


func pass_boost(idx: int) -> void:
	var car: Node3D = cars[idx]
	if car.global_position.distance_to(cam.global_position) > NEAR:
		return
	car.set_meta("exit_boost", 1.2)
	vfx.ring(car.global_position, Color(0.75, 0.35, 1.0), 14.0, 0.6)
	_flash_ball(car.global_position + Vector3.UP * 0.5, Color(0.7, 0.3, 1.0), 4.0, 0.35)
	# "fantasmas" da nave ficando para trás
	for k in 3:
		var gh := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(2.6, 0.5, 3.6)
		gh.mesh = bx
		gh.material_override = _add_mat(Color(0.65, 0.3, 1.0), 0.35 - k * 0.09)
		add_child(gh)
		gh.global_transform = car.global_transform.translated_local(Vector3(0, 0.6, 2.5 + k * 2.6))
		var tw := gh.create_tween()
		tw.tween_property(gh, "scale", Vector3(1.4, 1.4, 0.2), 0.4).set_delay(k * 0.04)
		tw.tween_callback(gh.queue_free)


func rear_hit(back_idx: int, front_idx: int) -> void:
	var a: Node3D = cars[back_idx]
	var b: Node3D = cars[front_idx]
	var at := a.global_position.lerp(b.global_position, 0.5) + Vector3.UP * 0.4
	if at.distance_to(cam.global_position) > NEAR:
		return
	vfx.spark(at)
	_flash_ball(at, Color(1.0, 0.7, 0.3), 2.2, 0.2)
	if a.has_method("jolt"):
		a.jolt(1.0)
	if b.has_method("jolt"):
		b.jolt(-0.5)


func _flash_ball(at: Vector3, col: Color, size: float, dur: float) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mi.mesh = q
	var m := _add_mat(col, 1.0)
	m.albedo_texture = _glow
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mi.material_override = m
	add_child(mi)
	mi.global_position = at
	mi.scale = Vector3.ONE * size * 0.4
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * size * 2.0, dur)
	tw.tween_property(m, "albedo_color:a", 0.0, dur)
	tw.chain().tween_callback(mi.queue_free)


# ───────────────────────── míssil ─────────────────────────

func fire_missile(from: int, to: int, eta: float) -> void:
	var r := sim.racers[from]
	var node := Node3D.new()
	add_child(node)
	node.set_meta("missile", true)
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.2
	cap.height = 1.3
	body.mesh = cap
	body.rotation = Vector3(PI * 0.5, 0, 0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.95, 0.95, 1.0)
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.25, 0.3)
	bmat.emission_energy_multiplier = 0.6
	body.material_override = bmat
	node.add_child(body)
	var nose := MeshInstance3D.new()
	var nm := SphereMesh.new()
	nm.radius = 0.22
	nm.height = 0.44
	nose.mesh = nm
	nose.position = Vector3(0, 0, -0.62)
	var nmat := StandardMaterial3D.new()
	nmat.albedo_color = Color(1.0, 0.2, 0.3)
	nmat.emission_enabled = true
	nmat.emission = Color(1.0, 0.15, 0.25)
	nmat.emission_energy_multiplier = 2.0
	nose.material_override = nmat
	node.add_child(nose)
	for k in 4:
		var fin := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.04, 0.34, 0.36)
		fin.mesh = fb
		fin.material_override = nmat
		fin.position = Vector3(0, 0, 0.5)
		fin.rotation = Vector3(0, 0, k * PI * 0.5)
		fin.translate_object_local(Vector3(0, 0.2, 0))
		node.add_child(fin)
	var glow := MeshInstance3D.new()
	var gq := QuadMesh.new()
	gq.size = Vector2(1.4, 1.4)
	glow.mesh = gq
	var gm := _add_mat(Color(1.0, 0.55, 0.2), 1.0)
	gm.albedo_texture = _glow
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.material_override = gm
	glow.position = Vector3(0, 0, 0.85)
	node.add_child(glow)
	var smoke := CPUParticles3D.new()
	smoke.amount = 40
	smoke.lifetime = 0.6
	smoke.local_coords = false
	smoke.gravity = Vector3(0, 0.6, 0)
	smoke.initial_velocity_max = 0.6
	smoke.spread = 180.0
	var c := Curve.new()
	c.add_point(Vector2(0, 0.4))
	c.add_point(Vector2(1, 1.6))
	smoke.scale_amount_curve = c
	var sq := QuadMesh.new()
	sq.size = Vector2(0.55, 0.55)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_texture = _glow
	smat.albedo_color = Color(0.9, 0.9, 1.0, 0.55)
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.vertex_color_use_as_albedo = true
	sq.material = smat
	smoke.mesh = sq
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 0.8, 0.5, 0.9), Color(1, 1, 1, 0.0)])
	smoke.color_ramp = grad
	smoke.position = Vector3(0, 0, 0.9)
	node.add_child(smoke)
	node.scale = Vector3.ONE * 1.7
	for ch in node.get_children():
		if ch is GeometryInstance3D:
			(ch as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# halo vermelho piscando na ogiva (fica visível de longe)
	var halo := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(1.6, 1.6)
	halo.mesh = hq
	var hm := _add_mat(Color(1.0, 0.2, 0.3), 1.0)
	hm.albedo_texture = _glow
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo.material_override = hm
	halo.position = Vector3(0, 0, -0.5)
	node.add_child(halo)
	var d0 := r.dist + 2.5
	missiles.append({"node": node, "from": from, "to": to, "t0": sim.time, "eta": eta, "d0": d0, "x0": r.x, "done": false})
	if cars[from].global_position.distance_to(cam.global_position) < NEAR:
		_flash_ball(cars[from].global_position + Vector3.UP * 1.0, Color(1.0, 0.5, 0.3), 2.0, 0.2)


func _missile_pos(m: Dictionary, u: float) -> Transform3D:
	var to: int = m.to
	var d1: float
	var x1: float
	if to >= 0:
		d1 = sim.racers[to].dist
		x1 = sim.racers[to].x
	else:
		d1 = float(m.d0) + 90.0
		x1 = float(m.x0)
	var d := lerpf(float(m.d0), d1, u)
	var x := lerpf(float(m.x0), x1, u * u)
	var lift := 1.2 + sin(u * PI) * 3.2
	return track.transform_at(d, x, lift)


func _update_missiles() -> void:
	var keep: Array[Dictionary] = []
	for m in missiles:
		var node: Node3D = m.node
		var u := clampf((sim.time - float(m.t0)) / maxf(0.05, float(m.eta)), 0.0, 1.0)
		var xf := _missile_pos(m, u)
		var xf2 := _missile_pos(m, minf(1.0, u + 0.04))
		node.global_position = xf.origin
		if xf2.origin.distance_to(xf.origin) > 0.01:
			node.look_at(xf2.origin, xf.basis.y)
		if u >= 1.0 or m.done:
			if int(m.to) < 0:
				_flash_ball(node.global_position, Color(1.0, 0.6, 0.3), 3.0, 0.3)
			node.queue_free()
			continue
		keep.append(m)
	missiles = keep


## Chamado no impacto (acertou ou o escudo bloqueou): explosão no alvo.
func missile_impact(target: int, blocked: bool) -> void:
	for m in missiles:
		if int(m.to) == target and not m.done:
			m.done = true
			break
	var at: Vector3 = cars[target].global_position + Vector3.UP * 0.8
	if at.distance_to(cam.global_position) > NEAR * 1.5:
		return
	if blocked:
		shield_block(target)
		_flash_ball(at, Color(0.4, 0.8, 1.0), 4.0, 0.3)
	else:
		_flash_ball(at, Color(1.0, 0.45, 0.15), 6.0, 0.45)
		_flash_ball(at, Color(1.0, 0.9, 0.6), 3.0, 0.2)
		vfx.ring(at, Color(1.0, 0.35, 0.2), 10.0)
		vfx.spark(at)
		if cars[target].has_method("jolt"):
			cars[target].jolt(1.4)
