class_name ShipVisual
extends Node3D
## Nave cartoon montada a partir das peças GLB (5 variantes visuais por categoria).
## Materiais "toon" com contorno (casco invertido), flutuação, inclinação nas curvas
## e chamas dos propulsores que crescem com a velocidade/turbo.

const SCALE := 0.8
const HOVER := 0.85
# comprimento do casco por tier (igual a tools/blender/build_ship.py) e bocais (x, raio, altura)
const HULL_LEN := [3.7, 4.0, 4.2, 4.4, 4.6]
const NOZZLES := [
	[Vector3(0.0, 0.34, 0.45)],
	[Vector3(-0.32, 0.27, 0.42), Vector3(0.32, 0.27, 0.42)],
	[Vector3(-0.36, 0.33, 0.42), Vector3(0.36, 0.33, 0.42)],
	[Vector3(0.0, 0.36, 0.5), Vector3(-0.5, 0.26, 0.36), Vector3(0.5, 0.26, 0.36)],
	[Vector3(-0.28, 0.32, 0.55), Vector3(0.28, 0.32, 0.55), Vector3(-0.66, 0.24, 0.32), Vector3(0.66, 0.24, 0.32)],
]
const OUTLINE := Color(0.07, 0.06, 0.16)

static var _mesh_cache: Dictionary = {}
static var _flame_shader: Shader

var levels: Dictionary = {}
var rival: Dictionary = {}   ## vazio = nave montada por peças (jogador)
var rival_rank := 1
var rival_ace := false
var team := Color("e8343f")
var accent := Color("f7f3ea")
var helmet := Color("ffcc33")
var hover_root: Node3D      # sobe/desce (flutuação) — efeitos presos à nave ficam aqui
var bank_root: Node3D       # inclinação lateral / arfagem
var model: Node3D
var parts: Dictionary = {}
var flames: Array[MeshInstance3D] = []
var glow_pad: MeshInstance3D
var lod_far := 0.0
var outline := true
var level_paint := true      ## peças pintadas na cor do nível (jogador); rivais usam a cor da equipe
var trails_enabled := false   ## rastros nas pontas das asas (corrida)
var trails: Array[RibbonTrail] = []
var _tips: Array[Node3D] = []
var boost := 0.0             # 0..1: turbo ativo (chamas maiores e azuladas)
var power_trail := 0.0       # 0..1: carta de reta ativa (rastros dourados, largos e intensos)
var _trail_col := Color.WHITE
var _mats: Dictionary = {}
var showroom := false          ## acabamento de vitrine (menus)
var _pmats: Dictionary = {}   # cat → {nome do material → material na cor do nível da peça}
var _addons: Dictionary = {}  # cat → Node3D com os detalhes extras do nível
var _spin: Array[Node3D] = []
var _pulse: Array[Node3D] = []
var _ol: StandardMaterial3D
var _t := 0.0
var _jolt := 0.0
var _bank := 0.0             # inclinação lateral atual (rad) e velocidade da mola
var _bank_v := 0.0
var _jets: Array[MeshInstance3D] = []   # jatos laterais: esquerda, direita (nave do jogador)
var _jet_mat: ShaderMaterial
var _jolt_t := 0.0
var _phase := 0.0
var _flame_mat: ShaderMaterial
var _flame_edge := Color(1.0, 0.45, 0.12)


static func part_mesh(cat: String, tier: int) -> Mesh:
	var key := "%s_%d" % [cat, tier]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var ps: PackedScene = load("res://assets/models/ship/%s.glb" % key)
	var root := ps.instantiate()
	var mesh: Mesh = null
	for c in root.get_children():
		if c is MeshInstance3D:
			mesh = c.mesh
			break
	root.free()
	_mesh_cache[key] = mesh
	return mesh


## Nave de rival: modelo próprio (uma malha só) no lugar das peças. `rank` 1..10 = dificuldade da
## liga: a cor das luzes e das chamas evolui; o ás da liga usa detalhes dourados.
func set_rival(id: String, rank := 1, ace := false) -> void:
	rival = DataDB.ship(id)
	rival_rank = rank
	rival_ace = ace


static func rival_mesh(id: String) -> Mesh:
	var key := "rival_" + id
	if not _mesh_cache.has(key):
		var root := (load("res://assets/models/rivals/%s.glb" % id) as PackedScene).instantiate()
		_mesh_cache[key] = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		root.free()
	return _mesh_cache[key]


## Cor de energia do rival conforme a liga: âmbar → ciano → violeta → magenta.
static func rank_color(rank: int) -> Color:
	const COLS: Array[Color] = [Color("ff9a3c"), Color("ffc24a"), Color("55e6ff"), Color("4aa8ff"), Color("a77bff"), Color("ff5fc8")]
	return COLS[clampi((rank - 1) / 2, 0, COLS.size() - 1)]


func setup(lv: Dictionary, team_color: Color, accent_color: Color, helmet_color: Color) -> void:
	team = team_color
	accent = accent_color
	helmet = helmet_color
	_phase = randf() * TAU
	_make_mats()
	if hover_root == null:
		hover_root = Node3D.new()
		hover_root.name = "Hover"
		hover_root.position.y = HOVER
		add_child(hover_root)
		bank_root = Node3D.new()
		hover_root.add_child(bank_root)
		model = Node3D.new()
		model.scale = Vector3.ONE * SCALE
		bank_root.add_child(model)
		# sombra suave + brilho de levitação sob a nave (baratos; ancoram a nave na pista)
		for k in 2:
			var pad := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(2.7, 4.8) if k == 0 else Vector2(2.0, 3.6)
			q.orientation = PlaneMesh.FACE_Y
			pad.mesh = q
			pad.position.y = 0.05 + k * 0.01
			pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sm := StandardMaterial3D.new()
			sm.albedo_texture = load("res://assets/textures/glow.png")
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			if k == 0:
				sm.albedo_color = Color(0.01, 0.0, 0.06, 0.78)
			else:
				sm.albedo_color = Color(team.lerp(Color(0.4, 0.95, 1.0), 0.65), 0.7)
				sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				glow_pad = pad
			pad.material_override = sm
			add_child(pad)
	set_levels(lv)


## Rastros nas pontas das asas (pontos presos ao modelo; a fita vive no espaço do mundo).
func enable_trails(col: Color) -> void:
	trails_enabled = true
	for t in trails:
		t.queue_free()
	trails.clear()
	_tips.clear()
	var wm: MeshInstance3D = parts.get("wings")
	var half := 1.6
	var zt := 0.6
	var yt := 0.35
	if not rival.is_empty():
		half = rival.tip[0]
		yt = rival.tip[1]
		zt = rival.tip[2]
	elif wm and wm.mesh:
		var bb := wm.mesh.get_aabb()
		half = maxf(absf(bb.position.x), absf(bb.end.x)) * 0.97
		zt = bb.end.z * 0.6
	for sgn in [-1.0, 1.0]:
		var tip := Node3D.new()
		tip.position = Vector3(sgn * half, yt, zt)
		model.add_child(tip)
		_tips.append(tip)
		var tr := RibbonTrail.new()
		tr.target = tip
		tr.color = col
		tr.width = 0.17
		_trail_col = col
		add_child(tr)
		trails.append(tr)


func set_levels(lv: Dictionary) -> void:
	levels = lv.duplicate()
	if not rival.is_empty():
		var body: MeshInstance3D = parts.get("rival")
		if body == null:
			body = MeshInstance3D.new()
			body.name = "rival"
			model.add_child(body)
			parts["rival"] = body
		body.mesh = rival_mesh(rival.id)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_apply_mats(body)
		_build_flames()
		return
	for cat in ShipStats.CATS:
		var mi: MeshInstance3D = parts.get(cat)
		if mi == null:
			mi = MeshInstance3D.new()
			mi.name = cat
			model.add_child(mi)
			parts[cat] = mi
		var plv := int(levels.get(cat, 1))
		mi.mesh = part_mesh(cat, ShipStats.visual_tier(plv))
		_part_mats(cat, plv)
		_apply_mats(mi, cat)
		_build_addons(cat, plv, mi)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if lod_far > 0.0 and cat in ["shield", "reactor"]:
			mi.visibility_range_end = lod_far
	_build_flames()


func _build_flames() -> void:
	for f in flames:
		f.queue_free()
	flames.clear()
	var tt := ShipStats.visual_tier(int(levels.get("thruster", 1)))
	var zb := float(HULL_LEN[tt]) * 0.45 + 0.12
	# bocais: x, raio, altura, z da boca
	var noz: Array = []
	if rival.is_empty():
		for n: Vector3 in NOZZLES[tt]:
			noz.append([n.x, n.y, n.z, zb])
	else:
		for n: Dictionary in rival.nozzles:
			noz.append([float(n.x), float(n.r) * 0.92, float(n.y), float(n.z)])
	_flame_edge = Color(1.0, 0.45, 0.12) if rival.is_empty() else rank_color(rival_rank)
	if _flame_shader == null:
		_flame_shader = load("res://src/vehicles/flame.gdshader")
	_flame_mat = ShaderMaterial.new()
	_flame_mat.shader = _flame_shader
	_flame_mat.set_shader_parameter("core", Color(1.0, 0.97, 0.8))
	_flame_mat.set_shader_parameter("edge", _flame_edge)
	for n: Array in noz:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var rad: float = n[1]
		cm.top_radius = rad * 0.8
		cm.bottom_radius = 0.02
		cm.height = 1.0
		cm.radial_segments = 12
		cm.rings = 1
		mi.mesh = cm
		mi.rotation.x = -PI * 0.5
		mi.position = Vector3(n[0], n[2], n[3])
		mi.set_meta("r", rad)
		mi.set_meta("z", n[3])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = _flame_mat
		if lod_far > 0.0:
			mi.visibility_range_end = lod_far
		model.add_child(mi)
		flames.append(mi)


func _toon(col: Color, rough := 0.5, rim := 0.35) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if showroom:
		# vitrine dos menus: pintura automotiva, com verniz refletindo o ambiente
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		m.roughness = rough * 0.8
		rim *= 0.35
		m.clearcoat_enabled = true
		m.clearcoat = 0.55
		m.clearcoat_roughness = 0.08
	else:
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.rim_enabled = true
	m.rim = rim
	m.rim_tint = 0.4
	return m


func _make_mats() -> void:
	_mats.clear()
	var ol: StandardMaterial3D = null
	_ol = null
	if outline and not showroom:
		ol = StandardMaterial3D.new()
		ol.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ol.cull_mode = BaseMaterial3D.CULL_FRONT
		ol.grow = true
		ol.grow_amount = 0.035
		ol.albedo_color = OUTLINE
	_ol = ol
	_mats["Paint"] = _toon(team, 0.35, 0.45)
	_mats["Paint2"] = _toon(accent, 0.4)
	_mats["Dark"] = _toon(Color(0.16, 0.17, 0.27), 0.6, 0.2)
	_mats["Metal"] = _toon(Color(0.74, 0.78, 0.88), 0.25, 0.5)
	_mats["Helmet"] = _toon(helmet, 0.3)
	_mats["Visor"] = _toon(Color(0.1, 0.12, 0.25), 0.1, 0.6)
	var glass := _toon(Color(0.55, 0.9, 1.0, 0.45), 0.05, 0.8)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic_specular = 1.0
	_mats["Glass"] = glass
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.78, 0.35)
	_mats["Glow"] = glow
	var energy := StandardMaterial3D.new()
	energy.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	energy.albedo_color = Color(0.45, 1.0, 1.0)
	_mats["Energy"] = energy
	if not rival.is_empty():
		energy.albedo_color = rank_color(rival_rank).lightened(0.35)
		glow.albedo_color = rank_color(rival_rank).lightened(0.6)
		if rival_ace:
			_mats["Paint2"].albedo_color = Color("ffc93c")
			_mats["Metal"].albedo_color = Color("ffdf8a")
	if ol:
		for k in ["Paint", "Paint2", "Dark", "Metal", "Helmet"]:
			_mats[k].next_pass = ol


func _apply_mats(mi: MeshInstance3D, cat := "") -> void:
	var mesh := mi.mesh
	if mesh == null:
		return
	var pm: Dictionary = _pmats.get(cat, {})
	for i in mesh.get_surface_count():
		var base := mesh.surface_get_material(i)
		var nm := base.resource_name if base else ""
		mi.set_surface_override_material(i, pm.get(nm, _mats.get(nm, _mats["Paint"])))


## Materiais da peça na cor do seu nível: a pintura principal assume a cor do nível, a secundária
## um tom mais escuro (no casco, a cor da equipe) e as luzes/energia brilham na mesma cor.
func _part_mats(cat: String, lv: int) -> void:
	var col := ShipStats.level_color(lv) if level_paint else team
	var hi := clampf(float(lv - 1) / float(ShipStats.MAX_LEVEL - 1), 0.0, 1.0)
	var pm := {}
	pm["Paint"] = _toon(col, lerpf(0.4, 0.22, hi), lerpf(0.4, 0.7, hi))
	if not level_paint:
		pm["Paint2"] = _toon(accent, 0.4)
	else:
		pm["Paint2"] = _toon(team if cat == "hull" else col.darkened(0.3), 0.4)
	for k in ["Paint", "Paint2"]:
		if _ol:
			pm[k].next_pass = _ol
		if lv >= 12 and level_paint:
			# níveis máximos: pintura com leve brilho próprio
			pm[k].emission_enabled = true
			pm[k].emission = col
			pm[k].emission_energy_multiplier = 0.12
	pm["Trim"] = _toon(col.darkened(0.32), 0.4)
	if _ol:
		pm["Trim"].next_pass = _ol
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = col.lightened(0.45)
	pm["Glow"] = glow
	var en := StandardMaterial3D.new()
	en.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	en.albedo_color = col.lightened(0.5)
	en.set_meta("base", col.lightened(0.5))
	pm["Energy"] = en
	_pmats[cat] = pm


## Detalhes que aparecem nos degraus de cada tier (o modelo troca a cada tier; entre uma troca e
## outra, cada nível acrescenta peças: anéis, aletas, luzes, núcleo...).
func _build_addons(cat: String, lv: int, mi: MeshInstance3D) -> void:
	var old: Node3D = _addons.get(cat)
	if old:
		_spin.erase(old.get_meta("spin_a", null))
		for n in old.get_children():
			_spin.erase(n)
			_pulse.erase(n)
		old.queue_free()
	var root := Node3D.new()
	root.name = "addons_" + cat
	mi.add_child(root)
	_addons[cat] = root
	mi.scale = Vector3.ONE
	var sub := ShipStats.sub_level(lv)
	var tier := ShipStats.visual_tier(lv)
	var pm: Dictionary = _pmats[cat]
	var bb := mi.mesh.get_aabb() if mi.mesh else AABB()
	var ctr := bb.get_center()
	if sub <= 0:
		return
	match cat:
		"thruster":
			var zb := float(HULL_LEN[tier]) * 0.45 + 0.12
			for n in NOZZLES[tier]:
				var ring := _prim_torus(n.y * 1.0, n.y * 1.28, pm["Energy"])
				ring.rotation.x = PI * 0.5
				ring.position = Vector3(n.x, n.z, zb - 0.04)
				root.add_child(ring)
			if sub >= 2:
				for sg in [-1.0, 1.0]:
					var fin := _prim_prism(Vector3(0.07, 0.42, 0.62), pm["Paint"])
					fin.position = Vector3(sg * bb.size.x * 0.32, bb.end.y + 0.16, ctr.z + 0.05)
					root.add_child(fin)
		"wings":
			var tipx := maxf(absf(bb.position.x), absf(bb.end.x)) * 0.94
			var y := bb.position.y + bb.size.y * 0.5
			var zt := bb.end.z * 0.6
			for sg in [-1.0, 1.0]:
				var wl := _prim_prism(Vector3(0.07, 0.46, 0.62), pm["Trim"])
				wl.position = Vector3(sg * tipx, y + 0.22, zt)
				root.add_child(wl)
				if sub >= 2:
					var lamp := _prim_sphere(0.1, pm["Energy"])
					lamp.position = Vector3(sg * tipx, y + 0.5, zt + 0.12)
					root.add_child(lamp)
					_pulse.append(lamp)
			if sub >= 2:
				mi.scale = Vector3(1.07, 1.0, 1.04)
		"hull":
			var hx := bb.size.x * 0.5
			for sg in [-1.0, 1.0]:
				var cn := _prim_prism(Vector3(0.62, 0.07, 0.42), pm["Trim"])
				cn.rotation = Vector3(PI * 0.5, 0.0, 0.0)
				cn.position = Vector3(sg * (hx * 0.72 + 0.18), bb.position.y + bb.size.y * 0.3, bb.position.z + bb.size.z * 0.36)
				root.add_child(cn)
			if sub >= 2:
				var dfin := _prim_prism(Vector3(0.09, 0.5, 0.75), pm["Trim"])
				dfin.position = Vector3(0, bb.position.y + bb.size.y * 0.82, bb.position.z + bb.size.z * 0.74)
				root.add_child(dfin)
		"shield":
			var rad := clampf(maxf(bb.size.x, bb.size.z) * 0.5 + 0.08, 0.3, 0.7)
			var ring := _prim_torus(rad, rad + 0.045, pm["Energy"])
			ring.position = ctr
			ring.rotation.x = 0.35
			root.add_child(ring)
			ring.set_meta("spin", 1.6)
			_spin.append(ring)
			if sub >= 2:
				var r2 := _prim_torus(rad * 0.8, rad * 0.8 + 0.045, pm["Energy"])
				r2.position = ctr
				r2.rotation = Vector3(-0.6, 0.0, 0.9)
				root.add_child(r2)
				r2.set_meta("spin", -2.2)
				_spin.append(r2)
		"reactor":
			var core := _prim_sphere(0.15, pm["Energy"])
			core.position = Vector3(ctr.x, bb.end.y + 0.1, ctr.z)
			root.add_child(core)
			_pulse.append(core)
			if sub >= 2:
				for i in 4:
					var a := TAU * (float(i) + 0.5) / 4.0
					var v := _prim_box(Vector3(0.06, 0.24, 0.26), pm["Paint"])
					v.position = Vector3(ctr.x + cos(a) * (bb.size.x * 0.5 + 0.06), ctr.y + bb.size.y * 0.15, ctr.z + sin(a) * (bb.size.z * 0.5 + 0.06))
					v.rotation.y = -a
					root.add_child(v)
	if lod_far > 0.0:
		for n in root.get_children():
			(n as GeometryInstance3D).visibility_range_end = lod_far


func _prim(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _prim_box(sz: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = sz
	return _prim(b, mat)


func _prim_prism(sz: Vector3, mat: Material) -> MeshInstance3D:
	var b := PrismMesh.new()
	b.size = sz
	b.left_to_right = 0.15
	var m := _prim(b, mat)
	m.rotation.x = 0.0
	return m


func _prim_sphere(r: float, mat: Material) -> MeshInstance3D:
	var b := SphereMesh.new()
	b.radius = r
	b.height = r * 2.0
	b.radial_segments = 12
	b.rings = 6
	return _prim(b, mat)


func _prim_torus(r_in: float, r_out: float, mat: Material) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = r_in
	t.outer_radius = r_out
	t.rings = 24
	t.ring_segments = 6
	return _prim(t, mat)


## Flutuação, inclinação na troca de faixa, arfagem na aceleração e chamas dos propulsores.
func animate(speed: float, steer: float, accel: float, dt: float, lean := 0.0) -> void:
	_t += dt
	if hover_root == null:
		return
	var jz := 0.0
	var jy := 0.0
	if _jolt != 0.0:
		_jolt_t += dt
		var env := maxf(0.0, 1.0 - _jolt_t / 0.55)
		jz = sin(_jolt_t * 38.0) * 0.32 * _jolt * env
		jy = absf(_jolt) * 0.5 * env * env
		if env <= 0.0:
			_jolt = 0.0
	hover_root.position.y = HOVER + sin(_t * 2.3 + _phase) * 0.07 + jy
	# inclinação por mola (leve balanço ao endireitar) — passos fixos para não depender do FPS
	var want := -steer * 0.5 - lean * 0.55
	var sub_n := clampi(ceili(dt / 0.012), 1, 6)
	for i in sub_n:
		var h := minf(dt, 0.07) / sub_n
		_bank_v += ((want - _bank) * 190.0 - _bank_v * 19.0) * h
		_bank += _bank_v * h
	bank_root.rotation.z = _bank + sin(_t * 1.7 + _phase) * 0.02 + jz
	bank_root.position.x = lerpf(bank_root.position.x, 0.0, minf(1.0, dt * 6.0)) - steer * 0.12 * minf(1.0, dt * 6.0)
	_animate_jets(steer, lean, speed, dt)
	bank_root.rotation.x = lerpf(bank_root.rotation.x, clampf(accel * 0.004, -0.06, 0.06), minf(1.0, dt * 4.0))
	var sp := clampf(speed / 85.0, 0.0, 1.3)
	var eb := 0.0
	if has_meta("exit_boost"):
		eb = float(get_meta("exit_boost"))
		if eb <= 0.0:
			remove_meta("exit_boost")
		else:
			set_meta("exit_boost", eb - dt)
	var boost_v := maxf(boost, clampf(eb * 1.5, 0.0, 1.0))
	var pw := 0.35 + sp * 0.75 + boost_v * 0.8
	if trails_enabled:
		var ti := clampf((sp - 0.55) * 1.6, 0.0, 1.0) * 0.8 + boost_v * 0.5 + absf(steer) * 0.4 + power_trail
		for t in trails:
			t.intensity = lerpf(t.intensity, clampf(ti, 0.0, 1.0), minf(1.0, dt * 4.0))
			t.color = _trail_col.lerp(Color(1.0, 0.72, 0.2), power_trail)
			t.width = 0.095 * (1.0 + power_trail * 1.1 + absf(steer) * 0.15)
	for f in flames:
		var r: float = f.get_meta("r")
		var len := (0.5 + sp * 1.6 + boost_v * 1.8) * (0.9 + 0.1 * sin(_t * 47.0 + r * 30.0))
		f.scale = Vector3(1.0 + boost_v * 0.25, len, 1.0 + boost_v * 0.25)
		f.position.z = float(f.get_meta("z")) + len * 0.5
	if _flame_mat:
		_flame_mat.set_shader_parameter("power", pw)
		_flame_mat.set_shader_parameter("edge", _flame_edge.lerp(Color(0.3, 0.75, 1.0), boost_v))
	var k := 0.75 + 0.25 * sin(_t * 4.0 + _phase)
	var e: StandardMaterial3D = _mats.get("Energy")
	if e:
		var ec := Color(0.45, 1.0, 1.0) if rival.is_empty() else rank_color(rival_rank).lightened(0.35)
		e.albedo_color = Color(ec.r * k, ec.g * k, ec.b * k)
	for cat in _pmats:
		var pe: StandardMaterial3D = _pmats[cat].get("Energy")
		if pe:
			pe.albedo_color = (pe.get_meta("base") as Color) * Color(k, k, k)
	for n in _spin:
		n.rotate_object_local(Vector3.UP, float(n.get_meta("spin")) * dt)
	for n in _pulse:
		n.scale = Vector3.ONE * (0.85 + 0.25 * k)


## Jatos laterais de manobra (nave do jogador): o do lado de fora empurra a nave na virada.
func enable_jets() -> void:
	if not _jets.is_empty():
		return
	_jet_mat = ShaderMaterial.new()
	_jet_mat.shader = _flame_shader
	_jet_mat.set_shader_parameter("core", Color(0.9, 1.0, 1.0))
	_jet_mat.set_shader_parameter("edge", Color(0.2, 0.75, 1.0))
	for sgn: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.15
		cm.bottom_radius = 0.015
		cm.height = 1.0
		cm.radial_segments = 10
		cm.rings = 1
		mi.mesh = cm
		# aponta para fora e um pouco para trás/baixo
		mi.basis = Basis(Quaternion(Vector3.DOWN, Vector3(sgn, -0.12, 0.55).normalized()))
		mi.set_meta("base", mi.basis)
		mi.set_meta("sgn", sgn)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = _jet_mat
		mi.visible = false
		model.add_child(mi)
		_jets.append(mi)


func _animate_jets(steer: float, lean: float, speed: float, dt: float) -> void:
	if _jets.is_empty():
		return
	for mi in _jets:
		var sgn: float = mi.get_meta("sgn")
		# virar para a direita acende o jato da esquerda (e vice-versa)
		var on := clampf(-sgn * (steer * 0.7 + lean * 1.5), 0.0, 1.0) if speed > 8.0 else 0.0
		var a: float = lerpf(float(mi.get_meta("a", 0.0)), on, minf(1.0, dt * 14.0))
		mi.set_meta("a", a)
		mi.visible = a > 0.04
		if mi.visible:
			var ln := a * 1.15 * (0.88 + 0.12 * sin(_t * 53.0))
			var b: Basis = mi.get_meta("base")
			mi.basis = b.scaled_local(Vector3(0.7 + a * 0.5, ln, 0.7 + a * 0.5))
			mi.position = Vector3(sgn * 0.62, 0.42, 0.35) - b.y * ln * 0.5
	_jet_mat.set_shader_parameter("power", 1.1)


## Tremida rápida (batida / míssil): balança e dá um tranco para cima (decai em ~0,5 s).
func jolt(strength := 1.0) -> void:
	_jolt = strength
	_jolt_t = 0.0


## Hangar: só a peça escolhida pulsa duas vezes na cor do nível.
func highlight(cat: String) -> void:
	var m: StandardMaterial3D = _pmats.get(cat, {}).get("Paint")
	if m == null:
		return
	if _hl_tw and _hl_tw.is_valid():
		_hl_tw.custom_step(10.0)
	var on := m.emission_enabled
	var e0 := m.emission_energy_multiplier
	var c0 := m.emission
	m.emission_enabled = true
	m.emission = m.albedo_color.lightened(0.35)
	m.emission_energy_multiplier = 0.0
	_hl_tw = create_tween().set_trans(Tween.TRANS_SINE)
	for i in 2:
		_hl_tw.tween_property(m, "emission_energy_multiplier", 0.9, 0.26)
		_hl_tw.tween_property(m, "emission_energy_multiplier", 0.0, 0.38)
	_hl_tw.tween_callback(func():
		m.emission_enabled = on
		m.emission = c0
		m.emission_energy_multiplier = e0)


var _hl_tw: Tween


## Brilho temporário (efeitos de carta / escudo) via emissão da pintura.
func flash(col: Color, strength := 1.2) -> void:
	var ms: Array[StandardMaterial3D] = []
	if _mats.get("Paint"):
		ms.append(_mats["Paint"])
	for cat in _pmats:
		ms.append(_pmats[cat]["Paint"])
	if ms.is_empty():
		return
	var tw := create_tween().set_parallel(true)
	for m in ms:
		var e0 := m.emission_energy_multiplier if m.emission_enabled else 0.0
		var c0 := m.emission
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = strength
		tw.tween_property(m, "emission_energy_multiplier", e0, 0.6)
		if e0 <= 0.0:
			tw.chain().tween_callback(func(): m.emission_enabled = false)
		else:
			tw.chain().tween_callback(func(): m.emission = c0)
