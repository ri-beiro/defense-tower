class_name CarVisual
extends Node3D
## Monoposto montado a partir das peças GLB (5 variantes visuais por categoria).
## As cores de equipe são aplicadas nos materiais "Paint", "Paint2" e "Helmet".

const FILES := {"body": "chassis", "motor": "engine", "fwing": "fwing", "rwing": "rwing", "tires": "wheel"}
const FRONT_AXLE := 1.78
const REAR_AXLE := 1.62
const TRACK_F := 0.80
const TRACK_R := 0.78
const WHEEL_R_F := 0.355
const WHEEL_R_R := 0.37

static var _mesh_cache: Dictionary = {}
static var _base_mats: Dictionary = {}

var levels: Dictionary = {}
var team := Color("d7261e")
var accent := Color("f2f2f2")
var helmet := Color("f4c430")
var body_root: Node3D
var parts: Dictionary = {}       # cat -> MeshInstance3D (a roda é tratada à parte)
var wheels: Array[Node3D] = []   # pivôs: [FL, FR, RL, RR]
var wheel_meshes: Array[MeshInstance3D] = []
var _spin := 0.0
var _mats: Dictionary = {}
var lod_far := 0.0               # >0: distância de visibilidade das peças finas (IA)


static func part_mesh(cat: String, tier: int) -> Mesh:
	var key := "%s_%d" % [FILES[cat], tier]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var ps: PackedScene = load("res://assets/models/car/%s.glb" % key)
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
	_make_mats()
	if body_root == null:
		body_root = Node3D.new()
		body_root.name = "Body"
		add_child(body_root)
		for i in 4:
			var piv := Node3D.new()
			var front := i < 2
			var right := i % 2 == 1
			var r := WHEEL_R_F if front else WHEEL_R_R
			piv.position = Vector3((TRACK_F if front else TRACK_R) * (1.0 if right else -1.0), r, -FRONT_AXLE if front else REAR_AXLE)
			add_child(piv)
			var mi := MeshInstance3D.new()
			mi.scale = Vector3(-1.0 if not right else 1.0, r / 0.36, r / 0.36)
			piv.add_child(mi)
			wheels.append(piv)
			wheel_meshes.append(mi)
		# sombra de contato sob o carro (barata e ancora o carro no asfalto)
		var shadow := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.1, 5.4)
		q.orientation = PlaneMesh.FACE_Y
		shadow.mesh = q
		shadow.position.y = 0.03
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := StandardMaterial3D.new()
		sm.albedo_texture = load("res://assets/textures/glow.png")
		sm.albedo_color = Color(0, 0, 0, 0.55)
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shadow.material_override = sm
		add_child(shadow)
	set_levels(lv)


func set_levels(lv: Dictionary) -> void:
	levels = lv.duplicate()
	for cat in ["body", "motor", "fwing", "rwing"]:
		var mi: MeshInstance3D = parts.get(cat)
		if mi == null:
			mi = MeshInstance3D.new()
			mi.name = cat
			body_root.add_child(mi)
			parts[cat] = mi
		mi.mesh = part_mesh(cat, CarStats.visual_tier(int(levels.get(cat, 1))))
		_apply_mats(mi)
		if lod_far > 0.0 and cat != "body":
			mi.visibility_range_end = lod_far
	var wm := part_mesh("tires", CarStats.visual_tier(int(levels.get("tires", 1))))
	for mi in wheel_meshes:
		mi.mesh = wm
		_apply_mats(mi)


func _make_mats() -> void:
	_mats.clear()
	for nm in ["Paint", "Paint2", "Helmet"]:
		var m := StandardMaterial3D.new()
		match nm:
			"Paint":
				m.albedo_color = team
				m.metallic = 0.55
				m.roughness = 0.24
				m.clearcoat_enabled = true
				m.clearcoat = 0.6
				m.clearcoat_roughness = 0.15
			"Paint2":
				m.albedo_color = accent
				m.metallic = 0.3
				m.roughness = 0.3
			"Helmet":
				m.albedo_color = helmet
				m.metallic = 0.2
				m.roughness = 0.25
		_mats[nm] = m


func _apply_mats(mi: MeshInstance3D) -> void:
	var mesh := mi.mesh
	if mesh == null:
		return
	for i in mesh.get_surface_count():
		var base := mesh.surface_get_material(i)
		var nm := base.resource_name if base else ""
		if _mats.has(nm):
			mi.set_surface_override_material(i, _mats[nm])
		else:
			mi.set_surface_override_material(i, null)


## Anima rodas (giro e esterço) e a carroceria (rolagem na troca de faixa, arfagem na aceleração).
func animate(speed: float, steer: float, accel: float, dt: float) -> void:
	_spin = fmod(_spin + speed / 0.36 * dt, TAU)
	for i in wheels.size():
		var w := wheels[i]
		w.rotation = Vector3(0.0, -steer * 0.35 if i < 2 else 0.0, 0.0)
		wheel_meshes[i].rotation.x = -_spin
	if body_root:
		body_root.rotation.z = lerpf(body_root.rotation.z, steer * 0.05, minf(1.0, dt * 8.0))
		body_root.rotation.x = lerpf(body_root.rotation.x, clampf(accel * 0.0025, -0.02, 0.02), minf(1.0, dt * 4.0))


## Brilho temporário (efeitos de carta / escudo) via cor de emissão da pintura.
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
