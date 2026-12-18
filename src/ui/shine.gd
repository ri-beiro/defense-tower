class_name Shine
extends ColorRect
## Brilho que varre periodicamente um botão/painel (chamariz das ações principais).

static var _shader: Shader


static func attach(target: Control, radius := 18.0, strength := 0.38) -> Shine:
	var s := Shine.new()
	if _shader == null:
		_shader = load("res://assets/shaders/ui_shine.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("offset", randf() * 3.0)
	s.material = m
	s.color = Color.WHITE
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sb := target.get_theme_stylebox("normal") if target is Button else null
	if sb is SkinBox:
		s.offset_bottom = -(sb as SkinBox).lip
	target.add_child(s)
	s.resized.connect(func(): m.set_shader_parameter("rect_size", s.size))
	return s
