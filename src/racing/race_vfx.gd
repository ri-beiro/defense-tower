class_name RaceVFX
extends Node3D
## Efeitos visuais da corrida com pooling: anéis de energia (cartas/ataques), faíscas de
## colisão, chama do escapamento/nitro, bolha de escudo e linhas de velocidade.

const RING_POOL := 8

var _rings: Array[MeshInstance3D] = []
var _ring_i := 0
var sparks: CPUParticles3D
var speed_lines: CPUParticles3D
var _glow_tex: Texture2D


func _ready() -> void:
	_glow_tex = load("res://assets/textures/glow.png")
	for i in RING_POOL:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		q.orientation = PlaneMesh.FACE_Y
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.albedo_texture = _glow_tex
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_rings.append(mi)
	sparks = CPUParticles3D.new()
	sparks.emitting = false
	sparks.one_shot = true
	sparks.amount = 40
	sparks.lifetime = 0.5
	sparks.explosiveness = 0.95
	sparks.direction = Vector3(0, 1, 0)
	sparks.spread = 80.0
	sparks.initial_velocity_min = 6.0
	sparks.initial_velocity_max = 14.0
	sparks.gravity = Vector3(0, -18, 0)
	sparks.scale_amount_min = 0.05
	sparks.scale_amount_max = 0.12
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(1.0, 0.75, 0.3)
	sm.emission_enabled = true
	sm.emission = Color(1.0, 0.6, 0.2)
	sm.emission_energy_multiplier = 4.0
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 1, 3)
	bm.material = sm
	sparks.mesh = bm
	add_child(sparks)


func ring(at: Vector3, col: Color, size_to := 9.0, dur := 0.55) -> void:
	var mi := _rings[_ring_i]
	_ring_i = (_ring_i + 1) % RING_POOL
	mi.visible = true
	mi.global_position = at + Vector3.UP * 0.4
	mi.scale = Vector3.ONE * 1.5
	var m: StandardMaterial3D = mi.material_override
	m.albedo_color = Color(col.r, col.g, col.b, 1.0)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * size_to, dur).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, dur)
	tw.chain().tween_callback(func(): mi.visible = false)


func spark(at: Vector3) -> void:
	sparks.global_position = at + Vector3.UP * 0.5
	sparks.restart()
	sparks.emitting = true


func make_speed_lines(cam: Camera3D) -> void:
	speed_lines = CPUParticles3D.new()
	speed_lines.amount = 36
	speed_lines.lifetime = 0.35
	speed_lines.local_coords = true
	speed_lines.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	speed_lines.emission_box_extents = Vector3(7, 4, 1)
	speed_lines.position = Vector3(0, 0, -16)
	speed_lines.direction = Vector3(0, 0, 1)
	speed_lines.spread = 0.0
	speed_lines.gravity = Vector3.ZERO
	speed_lines.initial_velocity_min = 60.0
	speed_lines.initial_velocity_max = 80.0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1, 1, 1, 0.22)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.02, 0.02, 2.2)
	bm.material = m
	speed_lines.mesh = bm
	speed_lines.emitting = false
	cam.add_child(speed_lines)


## Chama do escapamento (nitro/turbo) presa ao carro.
static func exhaust_flame(car: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.13
	cm.height = 0.9
	cm.radial_segments = 8
	mi.mesh = cm
	mi.rotation.x = -PI * 0.5
	mi.position = Vector3(0, 0.52, 2.62)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.4, 0.7, 1.0, 0.9)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	car.add_child(mi)
	return mi


static func shield_bubble(car: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.scale = Vector3(1.5, 0.9, 3.0)
	mi.position = Vector3(0, 0.6, 0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.2, 0.6, 1.0, 0.16)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	car.add_child(mi)
	return mi
