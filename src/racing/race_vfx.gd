class_name RaceVFX
extends Node3D
## Efeitos visuais da corrida com pooling: anéis de energia (cartas/ataques), faíscas de
## colisão, chama do escapamento/nitro, bolha de escudo e linhas de velocidade.

const RING_POOL := 8

var _rings: Array[MeshInstance3D] = []
var _ring_i := 0
var sparks: CPUParticles3D
var scrape: CPUParticles3D
var speed_lines: ShaderMaterial
var speed_node: MeshInstance3D
var _speed := 0.0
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
	sparks = _burst(46, 0.55, 9.0, 20.0, -24.0, Vector2(0.10, 0.95), Color("ffd890"), Color("ff7a2a"))
	scrape = _burst(16, 0.35, 5.0, 11.0, -20.0, Vector2(0.07, 0.6), Color("fff2d0"), Color("ffb04a"))
	add_child(scrape)
	add_child(sparks)


## Rajada de faíscas: riscos de luz alinhados à direção do voo, do claro ao alaranjado.
func _burst(n: int, life: float, v0: float, v1: float, grav: float, size: Vector2, c0: Color, c1: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = n
	p.lifetime = life
	p.explosiveness = 0.96
	p.lifetime_randomness = 0.5
	p.direction = Vector3(0, 1, 0)
	p.spread = 75.0
	p.initial_velocity_min = v0
	p.initial_velocity_max = v1
	p.gravity = Vector3(0, grav, 0)
	p.damping_min = 4.0
	p.damping_max = 9.0
	p.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1))
	sc.add_point(Vector2(1, 0.05))
	p.scale_amount_curve = sc
	var gr := Gradient.new()
	gr.set_color(0, Color(1.5, 1.45, 1.3))
	gr.set_color(1, Color(c1, 0.0))
	gr.add_point(0.35, c0)
	p.color_ramp = gr
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _glow_tex
	# dois planos cruzados: o risco aparece de qualquer ângulo
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ax: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		for q in [[-0.5, -0.5], [0.5, 0.5], [0.5, -0.5], [-0.5, -0.5], [-0.5, 0.5], [0.5, 0.5]]:
			st.set_uv(Vector2(q[0] + 0.5, q[1] + 0.5))
			st.add_vertex(ax * float(q[0]) * size.x * 2.0 + Vector3.UP * float(q[1]) * size.y)
	st.set_material(m)
	p.mesh = st.commit()
	return p


## Raspada na barreira: poucas faíscas na lateral da nave.
func scrape_at(at: Vector3) -> void:
	scrape.global_position = at
	scrape.restart()
	scrape.emitting = true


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


## Quadro transparente colado na câmera com os riscos de velocidade (shader).
func make_speed_lines(cam: Camera3D) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "SpeedLines"
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 5.8)
	mi.mesh = q
	mi.position = Vector3(0, 0, -1.5)
	speed_lines = ShaderMaterial.new()
	speed_lines.shader = load("res://assets/shaders/world/speed_lines.gdshader")
	speed_lines.render_priority = 10
	mi.material_override = speed_lines
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(mi)
	speed_node = mi


func set_speed_power(v: float) -> void:
	speed_node.visible = v > 0.01
	speed_lines.set_shader_parameter("power", v)


static func shield_bubble(car: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.scale = Vector3(1.9, 1.1, 3.2)
	mi.position = Vector3(0, 0.4, 0.2)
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
