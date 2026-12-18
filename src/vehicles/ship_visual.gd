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
var trails_enabled := false   ## rastros nas pontas das asas (corrida)
var trails: Array[RibbonTrail] = []
var _tips: Array[Node3D] = []
var boost := 0.0             # 0..1: turbo ativo (chamas maiores e azuladas)
var _mats: Dictionary = {}
var _t := 0.0
var _jolt := 0.0
var _jolt_t := 0.0
var _phase := 0.0
var _flame_mat: ShaderMaterial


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
	if wm and wm.mesh:
		var bb := wm.mesh.get_aabb()
		half = maxf(absf(bb.position.x), absf(bb.end.x)) * 0.97
		zt = bb.end.z * 0.6
	for sgn in [-1.0, 1.0]:
		var tip := Node3D.new()
		tip.position = Vector3(sgn * half, 0.35, zt)
		model.add_child(tip)
		_tips.append(tip)
		var tr := RibbonTrail.new()
		tr.target = tip
		tr.color = col
		tr.width = 0.17
		add_child(tr)
		trails.append(tr)


func set_levels(lv: Dictionary) -> void:
	levels = lv.duplicate()
	for cat in ShipStats.CATS:
		var mi: MeshInstance3D = parts.get(cat)
		if mi == null:
			mi = MeshInstance3D.new()
			mi.name = cat
			model.add_child(mi)
			parts[cat] = mi
		mi.mesh = part_mesh(cat, ShipStats.visual_tier(int(levels.get(cat, 1))))
		_apply_mats(mi)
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
	if _flame_shader == null:
		_flame_shader = load("res://src/vehicles/flame.gdshader")
	_flame_mat = ShaderMaterial.new()
	_flame_mat.shader = _flame_shader
	_flame_mat.set_shader_parameter("core", Color(1.0, 0.97, 0.8))
	_flame_mat.set_shader_parameter("edge", Color(1.0, 0.45, 0.12))
	for n in NOZZLES[tt]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = n.y * 0.8
		cm.bottom_radius = 0.02
		cm.height = 1.0
		cm.radial_segments = 12
		cm.rings = 1
		mi.mesh = cm
		mi.rotation.x = -PI * 0.5
		mi.position = Vector3(n.x, n.z, zb)
		mi.set_meta("r", n.y)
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
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.rim_enabled = true
	m.rim = rim
	m.rim_tint = 0.4
	return m


func _make_mats() -> void:
	_mats.clear()
	var ol: StandardMaterial3D = null
	if outline:
		ol = StandardMaterial3D.new()
		ol.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ol.cull_mode = BaseMaterial3D.CULL_FRONT
		ol.grow = true
		ol.grow_amount = 0.035
		ol.albedo_color = OUTLINE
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
	if ol:
		for k in ["Paint", "Paint2", "Dark", "Metal", "Helmet"]:
			_mats[k].next_pass = ol


func _apply_mats(mi: MeshInstance3D) -> void:
	var mesh := mi.mesh
	if mesh == null:
		return
	for i in mesh.get_surface_count():
		var base := mesh.surface_get_material(i)
		var nm := base.resource_name if base else ""
		mi.set_surface_override_material(i, _mats.get(nm, _mats["Paint"]))


## Flutuação, inclinação na troca de faixa, arfagem na aceleração e chamas dos propulsores.
func animate(speed: float, steer: float, accel: float, dt: float) -> void:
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
	bank_root.rotation.z = lerpf(bank_root.rotation.z, steer * 0.42 + sin(_t * 1.7 + _phase) * 0.02, minf(1.0, dt * 7.0)) + jz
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
		var ti := clampf((sp - 0.55) * 1.6, 0.0, 1.0) * 0.8 + boost_v * 0.5 + absf(steer) * 0.3
		for t in trails:
			t.intensity = lerpf(t.intensity, clampf(ti, 0.0, 1.0), minf(1.0, dt * 4.0))
	for f in flames:
		var r: float = f.get_meta("r")
		var len := (0.5 + sp * 1.6 + boost_v * 1.8) * (0.9 + 0.1 * sin(_t * 47.0 + r * 30.0))
		f.scale = Vector3(1.0 + boost_v * 0.25, len, 1.0 + boost_v * 0.25)
		f.position.z = float(HULL_LEN[ShipStats.visual_tier(int(levels.get("thruster", 1)))]) * 0.45 + 0.12 + len * 0.5
	if _flame_mat:
		_flame_mat.set_shader_parameter("power", pw)
		_flame_mat.set_shader_parameter("edge", Color(1.0, 0.45, 0.12).lerp(Color(0.3, 0.75, 1.0), boost_v))
	var e: StandardMaterial3D = _mats.get("Energy")
	if e:
		var k := 0.75 + 0.25 * sin(_t * 4.0 + _phase)
		e.albedo_color = Color(0.45 * k, k, k)


## Tremida rápida (batida / míssil): balança e dá um tranco para cima (decai em ~0,5 s).
func jolt(strength := 1.0) -> void:
	_jolt = strength
	_jolt_t = 0.0


## Brilho temporário (efeitos de carta / escudo) via emissão da pintura.
func flash(col: Color, strength := 1.2) -> void:
	var m: StandardMaterial3D = _mats.get("Paint")
	if m == null:
		return
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = strength
	var tw := create_tween()
	tw.tween_property(m, "emission_energy_multiplier", 0.0, 0.6)
	tw.tween_callback(func(): m.emission_enabled = false)
