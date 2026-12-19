class_name CardFX
extends Node3D
## Animações das cartas e batidas na pista 3D (camadas: antecipação → ação → impacto → dissipação):
##   escudo  — bolha surge com mola e onda hexagonal; pisca ao bloquear; estilhaça em hexágonos
##             quando a última carga acaba
##   míssil  — sai com clarão, sobe em arco com rastro de fita e fumaça; mira vermelha trava no alvo e
##             fecha conforme ele se aproxima; explosão com bola de fogo procedural, brasas e onda de choque
##   reta    — rastros das asas ficam dourados, largos e intensos enquanto está em reta
##   curva   — dois anéis de arcos tracejados girando em volta da nave nas curvas
##   saída   — rajada de chamas + pulsos de anel em sequência atrás da nave + faíscas
##   impulso — faíscas roxas enquanto ativo; a cada ultrapassagem, imagens fantasmas da nave ficam
##             para trás, túnel de riscos de luz e onda de choque roxa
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
var _player_idx := -1
var _t := 0.0


func setup(p_scene: Node3D, p_sim: RaceSim, p_cars: Array, p_vfx: RaceVFX, p_cam: Camera3D) -> void:
	scene = p_scene
	sim = p_sim
	track = sim.track
	cars = p_cars
	vfx = p_vfx
	cam = p_cam
	_glow = load("res://assets/textures/glow.png")
	_player_idx = sim.player.idx if sim.player else -1
	for i in cars.size():
		aura.append(_build_aura(cars[i]))


## Som via autoload "Audio" (buscado em tempo de execução: o script compila também fora do jogo).
func _sfx(n: String, db := 0.0, pitch := 1.0, variation := 0.05) -> void:
	var a := get_node_or_null("/root/Audio")
	if a:
		a.play(n, db, pitch, variation)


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
		var gm := ShaderMaterial.new()
		gm.shader = load("res://assets/shaders/gyro_ring.gdshader")
		gm.set_shader_parameter("dashes", 4.0 if k == 0 else 5.0)
		gm.set_shader_parameter("speed", 1.1 if k == 0 else -1.4)
		ring.material_override = gm
		ring.rotation = Vector3(PI * 0.5, 0, 0.5 if k == 0 else -0.5)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gyro.add_child(ring)
	d.gyro = gyro
	# rastros de asa (reta): com rastros de fita a nave só os intensifica (power_trail);
	# sem eles (qualidade baixa) usa partículas simples
	d.trails = []
	for side in ([] if car.trails_enabled else [-1.0, 1.0]):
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
	# túnel de riscos de luz (impulso de ultrapassagem)
	var tun := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 2.3
	cy.bottom_radius = 3.0
	cy.height = 10.0
	cy.cap_top = false
	cy.cap_bottom = false
	cy.radial_segments = 20
	cy.rings = 1
	tun.mesh = cy
	tun.rotation = Vector3(-PI * 0.5, 0, 0)
	tun.position = Vector3(0, 0.6, 1.5)
	var tm2 := ShaderMaterial.new()
	tm2.shader = load("res://assets/shaders/speed_tunnel.gdshader")
	tun.material_override = tm2
	tun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tun.visible = false
	root.add_child(tun)
	d.tunnel = tun
	d.tunnel_t = 0.0
	d.shields = 0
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
		# escudo: surge com mola ao ganhar carga, estilhaça quando a última acaba
		var sh := r.shields()
		if sh > 0 and int(d.shields) == 0 and near and sim.phase == RaceSim.Phase.RUNNING:
			shield_up(i)
		elif sh == 0 and int(d.shields) > 0 and near:
			shield_break(i)
		d.shields = sh
		var want := 1.0 if sh > 0 and near else 0.0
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
		if "power_trail" in car_i:
			car_i.power_trail = move_toward(float(car_i.power_trail), 1.0 if straight_on else 0.0, delta * 3.0)
		# túnel do impulso: aparece forte e some em ~1 s
		var tun: MeshInstance3D = d.tunnel
		d.tunnel_t = maxf(0.0, float(d.tunnel_t) - delta)
		tun.visible = float(d.tunnel_t) > 0.0 and near
		if tun.visible:
			var a := clampf(float(d.tunnel_t) / 0.4, 0.0, 1.0)
			(tun.material_override as ShaderMaterial).set_shader_parameter("alpha", a)
			tun.scale = Vector3.ONE * (1.0 + (1.0 - a) * 0.3)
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


## Escudo ligando: bolha cresce com mola, onda hexagonal clara e anel ciano.
func shield_up(idx: int) -> void:
	var d: Dictionary = aura[idx]
	var b: MeshInstance3D = d.bubble
	var s0 := Vector3(2.0, 1.25, 3.2)
	d.bubble_a = 1.0
	b.visible = true
	b.scale = s0 * 0.25
	b.create_tween().tween_property(b, "scale", s0, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	(d.bubble_mat as ShaderMaterial).set_shader_parameter("hit", 1.0)
	vfx.ring(cars[idx].global_position, Color(0.35, 0.85, 1.0), 7.0, 0.45)
	if idx == _player_idx:
		_sfx("shield_up", -5.0)


## Última carga do escudo acabou: a bolha estilhaça em placas hexagonais que voam e somem.
func shield_break(idx: int) -> void:
	var d: Dictionary = aura[idx]
	var b: MeshInstance3D = d.bubble
	var center := b.global_position
	var basis := (cars[idx] as Node3D).global_transform.basis
	d.bubble_a = 0.0
	b.visible = false
	var hm := CylinderMesh.new()
	hm.top_radius = 0.42
	hm.bottom_radius = 0.42
	hm.height = 0.05
	hm.radial_segments = 6
	hm.rings = 1
	for k in 14:
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.3, 1), randf_range(-1, 1)).normalized()
		var mi := MeshInstance3D.new()
		mi.mesh = hm
		var m := _add_mat(Color(0.35, 0.8, 1.0), 0.9)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var start := center + basis * (dir * Vector3(2.0, 1.25, 3.0))
		mi.global_position = start
		mi.look_at(start + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		var dur := randf_range(0.45, 0.7)
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_property(mi, "global_position", start + basis * dir * randf_range(3.0, 5.0) + Vector3.UP * 0.8, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(mi, "rotation", mi.rotation + Vector3(randf_range(-4, 4), randf_range(-4, 4), 0), dur)
		tw.tween_property(mi, "scale", Vector3.ONE * 0.2, dur).set_ease(Tween.EASE_IN)
		tw.tween_property(m, "albedo_color:a", 0.0, dur).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(mi.queue_free)
	_flash_ball(center, Color(0.5, 0.9, 1.0), 4.5, 0.25)
	if center.distance_to(cam.global_position) < NEAR:
		if idx == _player_idx:
			_sfx("shield_break", -3.0)
		else:
			_sfx("shield_break", -12.0)


## Saída de curva: chamas maiores (ShipVisual), três pulsos de anel em sequência atrás da nave e faíscas.
func exit_boost(idx: int) -> void:
	var car: Node3D = cars[idx]
	if car.global_position.distance_to(cam.global_position) > NEAR:
		return
	car.set_meta("exit_boost", 0.9)
	var back := car.global_transform * Vector3(0, 0.3, 2.6)
	_flash_ball(back, Color(1.0, 0.55, 0.1), 2.5, 0.3)
	for k in 3:
		var at := car.global_transform * Vector3(0, 0.35, 2.4 + k * 1.6)
		get_tree().create_timer(0.07 * k).timeout.connect(func(): vfx.ring(at, Color(1.0, 0.62 - k * 0.12, 0.12), 4.5 - k * 0.8, 0.35))
	_embers(back, car.global_transform.basis.z * 6.0, Color(1.0, 0.65, 0.2), 14, 0.45)
	if idx == _player_idx:
		_sfx("exit_burst", -6.0)


## Impulso de ultrapassagem: imagens fantasmas da própria nave ficam para trás, túnel de riscos
## de luz em volta e onda de choque roxa.
func pass_boost(idx: int) -> void:
	var car: Node3D = cars[idx]
	if car.global_position.distance_to(cam.global_position) > NEAR:
		return
	car.set_meta("exit_boost", 1.2)
	aura[idx].tunnel_t = 0.7
	vfx.ring(car.global_position, Color(0.75, 0.35, 1.0), 14.0, 0.6)
	_flash_ball(car.global_position + Vector3.UP * 0.5, Color(0.7, 0.3, 1.0), 4.0, 0.35)
	_afterimages(car, Color(0.72, 0.38, 1.0), 3)
	if idx == _player_idx:
		_sfx("boost", -4.0)


## Cópias translúcidas (fresnel) das malhas da nave, deixadas para trás e se apagando.
func _afterimages(car: Node3D, col: Color, count: int) -> void:
	var src: Node3D = car.get("model") if car.get("model") else car
	var meshes: Array[MeshInstance3D] = []
	for n in src.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh and mi.visible:
			meshes.append(mi)
	if meshes.is_empty():
		return
	var inv := src.global_transform.affine_inverse()
	for k in count:
		var g := Node3D.new()
		add_child(g)
		g.global_transform = src.global_transform.translated_local(Vector3(0, 0, 1.6 * (k + 1)))
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/ghost.gdshader")
		m.set_shader_parameter("col", col)
		var a0 := 0.55 - k * 0.14
		m.set_shader_parameter("alpha", a0)
		for mi in meshes:
			var c := MeshInstance3D.new()
			c.mesh = mi.mesh
			c.material_override = m
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c.transform = inv * mi.global_transform
			g.add_child(c)
		var tw := g.create_tween().set_parallel(true)
		tw.tween_method(func(v: float): m.set_shader_parameter("alpha", v), a0, 0.0, 0.45 + k * 0.08).set_delay(k * 0.03)
		tw.tween_property(g, "scale", Vector3(1.15, 1.15, 1.3), 0.5)
		tw.chain().tween_callback(g.queue_free)


## Brasas: rajada única de pontos de luz com gravidade (explosões, saída de curva).
func _embers(at: Vector3, push: Vector3, col: Color, amount: int, life: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.spread = 180.0
	p.direction = Vector3.UP
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 12.0
	p.gravity = Vector3(0, -14, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	var m := _add_mat(col, 1.0)
	m.albedo_texture = _glow
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at
	p.direction = (Vector3.UP + push.normalized() * 0.6).normalized() if push.length() > 0.1 else Vector3.UP
	p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)


## Explosão em camadas: clarão branco curto, bola de fogo procedural, brasas e onda de choque.
func _explosion(at: Vector3, size := 1.0) -> void:
	_flash_ball(at, Color(1.0, 0.95, 0.8), 3.5 * size, 0.12)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/fireball.gdshader")
	m.set_shader_parameter("seed", randf() * 10.0)
	m.set_shader_parameter("t", 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = at
	mi.scale = Vector3.ONE * 3.0 * size
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_method(func(v: float): m.set_shader_parameter("t", v), 0.0, 1.0, 0.85).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(mi, "scale", Vector3.ONE * 7.5 * size, 0.85).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tw.tween_property(mi, "global_position", at + Vector3.UP * 1.5, 0.85)
	tw.chain().tween_callback(mi.queue_free)
	_embers(at, Vector3.ZERO, Color(1.0, 0.6, 0.2), 22, 0.8)
	vfx.ring(at, Color(1.0, 0.45, 0.2), 11.0 * size, 0.5)
	vfx.spark(at)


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
	# rastro de fita (fumaça clara + brilho) saindo da cauda
	var tail := Node3D.new()
	tail.position = Vector3(0, 0, 0.9)
	node.add_child(tail)
	var rt := RibbonTrail.new()
	rt.target = tail
	rt.color = Color(1.0, 0.75, 0.45)
	rt.width = 0.42
	rt.intensity = 1.0
	node.add_child(rt)
	# mira vermelha travando no alvo (anel + três marcas arredondadas que giram e fecham)
	var ret: Node3D = null
	if to >= 0:
		ret = _reticle(cars[to])
	var d0 := r.dist + 2.5
	missiles.append({"node": node, "from": from, "to": to, "t0": sim.time, "eta": eta, "d0": d0, "x0": r.x, "done": false, "reticle": ret})
	if cars[from].global_position.distance_to(cam.global_position) < NEAR:
		_flash_ball(cars[from].global_position + Vector3.UP * 1.0, Color(1.0, 0.5, 0.3), 2.0, 0.2)
		vfx.ring(cars[from].global_position, Color(1.0, 0.4, 0.3), 5.0, 0.3)
		_sfx("missile_launch", -4.0 if from == _player_idx else -11.0)
	if to == _player_idx:
		_sfx("lock_warn", -5.0, 1.0, 0.0)


func _reticle(car: Node3D) -> Node3D:
	var root := Node3D.new()
	var hr: Node3D = car.get("hover_root") if car.get("hover_root") else car
	hr.add_child(root)
	root.position = Vector3(0, 0.25, 0.2)
	var m := _add_mat(Color(1.0, 0.22, 0.3), 0.9)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.6
	tm.outer_radius = 2.78
	tm.rings = 40
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	var cap := CapsuleMesh.new()
	cap.radius = 0.16
	cap.height = 1.0
	for k in 3:
		var tick := MeshInstance3D.new()
		tick.mesh = cap
		tick.material_override = m
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * k / 3.0
		tick.position = Vector3(cos(a), 0, sin(a)) * 3.3
		tick.rotation = Vector3(PI * 0.5, -a + PI * 0.5, 0)
		root.add_child(tick)
	root.set_meta("mat", m)
	root.scale = Vector3.ONE * 1.6
	return root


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
		var ret: Node3D = m.get("reticle")
		if ret and is_instance_valid(ret):
			# a mira fecha e pisca mais rápido conforme o míssil chega
			ret.scale = Vector3.ONE * lerpf(1.6, 0.85, u)
			ret.rotation.y += get_process_delta_time() * lerpf(1.5, 7.0, u)
			var rm: StandardMaterial3D = ret.get_meta("mat")
			rm.albedo_color.a = 0.45 + 0.45 * absf(sin(sim.time * lerpf(6.0, 22.0, u)))
		if u >= 1.0 or m.done:
			if int(m.to) < 0:
				_explosion(node.global_position, 0.6)
			if ret and is_instance_valid(ret):
				ret.queue_free()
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
	var near_player := at.distance_to(cam.global_position) < NEAR
	if blocked:
		shield_block(target)
		_flash_ball(at, Color(0.4, 0.8, 1.0), 4.0, 0.3)
		_embers(at, Vector3.ZERO, Color(0.45, 0.85, 1.0), 12, 0.5)
	else:
		_explosion(at, 1.0)
		if cars[target].has_method("jolt"):
			cars[target].jolt(1.4)
		if near_player:
			_sfx("explosion", -3.0 if target == _player_idx else -8.0)
