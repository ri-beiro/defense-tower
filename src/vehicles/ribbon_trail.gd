class_name RibbonTrail
extends MeshInstance3D
## Rastro de fita (pontas das asas): guarda as últimas posições do ponto seguido e desenha
## uma faixa que afina e some. Largura/opacidade acompanham a velocidade.

const POINTS := 14
const STEP := 0.028

var target: Node3D
var color := Color(0.6, 0.9, 1.0)
var width := 0.16
var intensity := 0.0          ## 0..1 (definido pela nave conforme a velocidade/turbo)
var _pts: Array[Vector3] = []
var _acc := 0.0
var _im: ImmediateMesh

static var _mat: StandardMaterial3D


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_im = ImmediateMesh.new()
	mesh = _im
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true
		_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_mat.disable_fog = true
	material_override = _mat
	extra_cull_margin = 40.0


func reset() -> void:
	_pts.clear()


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var p := target.global_position
	_acc += delta
	if _pts.is_empty() or _acc >= STEP:
		_acc = 0.0
		_pts.push_front(p)
		if _pts.size() > POINTS:
			_pts.pop_back()
	else:
		_pts[0] = p
	# salto grande (reposicionamento) zera o rastro
	if _pts.size() > 1 and _pts[0].distance_to(_pts[1]) > 12.0:
		_pts = [p]
	_im.clear_surfaces()
	if intensity < 0.03 or _pts.size() < 3 or not visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _pts.size()
	for i in n:
		var a := _pts[i]
		var b := _pts[mini(i + 1, n - 1)] if i < n - 1 else a + (a - _pts[i - 1])
		var dir := (b - a)
		if dir.length_squared() < 0.0001:
			dir = Vector3.FORWARD
		var to_cam := (cam.global_position - a).normalized()
		var side := dir.cross(to_cam).normalized()
		var f := 1.0 - float(i) / float(n - 1)
		var w := width * (0.25 + 0.75 * f) * (0.6 + 0.4 * intensity)
		# some perto da câmera: de longe é um risco fino, nunca uma faixa cobrindo a pista
		var near := smoothstep(6.0, 11.5, cam.global_position.distance_to(a))
		var c := Color(color * 1.4, f * f * intensity * near * 0.7)
		w *= 0.45 + 0.55 * near
		_im.surface_set_color(c)
		_im.surface_add_vertex(a + side * w)
		_im.surface_set_color(c)
		_im.surface_add_vertex(a - side * w)
	_im.surface_end()
