class_name DriverPortrait
extends Control
## Retrato do piloto: ilustração em assets/portraits/<id>.png (ou .svg) recortada na moldura da
## cor da raridade. Sem arte para o id,
## cai no capacete procedural com as cores da equipe. Na corrida todos usam capacete; o retrato
## aparece nas telas de escolha, pódio e recompensas.

const MASK_SHADER := preload("res://assets/shaders/portrait_mask.gdshader")

var helmet := Color("f4c430")
var team := Color("d7261e")
var nation := Color("c8102e")
var rarity := Color("9aa3ad")
var initials := ""
var locked := false
var art: Texture2D
var _art_layer: Control
var _overlay: Control


func setup(d: Dictionary, is_locked := false) -> DriverPortrait:
	helmet = Color(d.get("helmet", "#f4c430"))
	team = Color(d.get("team_color", "#d7261e"))
	nation = Color(d.get("nation_color", "#c8102e"))
	rarity = DriverSystem.RARITY_COLORS.get(d.get("rarity", "comum"), Color.GRAY)
	var parts := String(d.get("name", "?")).split(" ")
	initials = (parts[0].substr(0, 1) + (parts[1].substr(0, 1) if parts.size() > 1 else "")).to_upper()
	locked = is_locked
	var path := art_path(String(d.get("id", "")))
	art = load(path) if path != "" else null
	_build_layers()
	queue_redraw()
	return self


static func art_path(id: String) -> String:
	for ext in ["png", "svg"]:
		var p := "res://assets/portraits/%s.%s" % [id, ext]
		if ResourceLoader.exists(p):
			return p
	return ""


static func has_art(id: String) -> bool:
	return art_path(id) != ""


func _build_layers() -> void:
	if _art_layer == null:
		_art_layer = Control.new()
		_art_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_art_layer.material = ShaderMaterial.new()
		_art_layer.material.shader = MASK_SHADER
		_art_layer.draw.connect(_draw_art)
		_art_layer.resized.connect(_sync_mask)
		add_child(_art_layer)
		_overlay = Control.new()
		_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_overlay.draw.connect(_draw_overlay)
		add_child(_overlay)
	_art_layer.visible = art != null
	_sync_mask()
	_art_layer.queue_redraw()
	_overlay.queue_redraw()


func _sync_mask() -> void:
	if _art_layer == null:
		return
	var m := _art_layer.material as ShaderMaterial
	m.set_shader_parameter("rect_size", _art_layer.size - Vector2(6, 6))
	m.set_shader_parameter("radius", 13.0)
	m.set_shader_parameter("dim", 0.75 if locked else 0.0)
	_art_layer.queue_redraw()


func _draw_art() -> void:
	if art == null:
		return
	# aspect-fill ancorado no topo (rosto sempre visível), deslocado 3 px pela borda
	var dst := Rect2(Vector2(3, 3), _art_layer.size - Vector2(6, 6))
	if dst.size.x <= 1.0 or dst.size.y <= 1.0:
		return
	var ts := art.get_size()
	var sc := maxf(dst.size.x / ts.x, dst.size.y / ts.y) * 1.04
	var src_size := dst.size / sc
	var src := Rect2(Vector2((ts.x - src_size.x) * 0.5, (ts.y - src_size.y) * 0.35), src_size)
	_art_layer.draw_texture_rect_region(art, dst, src)


func _draw_overlay() -> void:
	var s := _overlay.size
	var c := _overlay
	if art != null:
		var frame := UI.box(Color(0, 0, 0, 0), 16, rarity, 3, 0)
		frame.draw_center = false
		c.draw_style_box(frame, Rect2(Vector2.ZERO, s))
	var f := UI.font("Black")
	var fs := int(clampf(minf(s.x, s.y) * 0.14, 14.0, 34.0))
	c.draw_string_outline(f, Vector2(9, fs + 6), initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.6))
	c.draw_string(f, Vector2(9, fs + 6), initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if locked:
		if art == null:
			c.draw_rect(Rect2(3, 3, s.x - 6, s.y - 6), Color(0, 0, 0, 0.55))
		# cadeado pequeno no canto: o personagem continua reconhecível
		var k := clampf(minf(s.x, s.y) / 130.0, 0.6, 1.2)
		var lc := Vector2(s.x - 24.0 * k, s.y - 26.0 * k)
		c.draw_circle(lc + Vector2(0, 2) * k, 19.0 * k, Color(0, 0, 0, 0.6))
		c.draw_rect(Rect2(lc.x - 10 * k, lc.y - 3 * k, 20 * k, 15 * k), Color(1, 1, 1, 0.92))
		c.draw_arc(lc + Vector2(0, -3) * k, 6.5 * k, PI, TAU, 12, Color(1, 1, 1, 0.92), 3.0 * k)
