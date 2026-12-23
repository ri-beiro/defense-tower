class_name HeaderBar
extends Control
## Cabeçalho das telas: placa com corte diagonal na cor do tema, textura de faixas, medalhão com
## o ícone 3D da tela, título, frase curta e um filete com um ponto de luz que corre pela borda.

const H := 188.0
const CUT := 40.0

var accent := UI.CYAN
var _icon: MenuIcon
var _title: Label
var _sub: Label
var _t := 0.0
var _edge: Control


func setup(title: String, sub: String, icon: String, col: Color, animate := true) -> HeaderBar:
	accent = col
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, H)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	offset_bottom = H
	_edge = Control.new()
	_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.draw.connect(_draw_edge)
	add_child(_edge)
	_icon = MenuIcon.new().setup(icon)
	_icon.position = Vector2(20, 94)
	_icon.size = Vector2(80, 80)
	_icon.pivot_offset = Vector2(40, 40)
	UI.shine(_icon, 5.0, 0.6, 0.5)
	add_child(_icon)
	_title = UI.label(title, 42, Color.WHITE, "Black")
	_title.position = Vector2(112, 88 if sub != "" else 104)
	_title.add_theme_constant_override("outline_size", 8)
	_title.add_theme_color_override("font_outline_color", Color(0.015, 0.025, 0.08, 0.95))
	_title.add_theme_color_override("font_shadow_color", accent.darkened(0.45))
	_title.add_theme_constant_override("shadow_offset_x", 0)
	_title.add_theme_constant_override("shadow_offset_y", 4)
	_title.add_theme_constant_override("shadow_outline_size", 8)
	add_child(_title)
	_sub = UI.label(sub, 19, accent.lightened(0.45), "Bold")
	_sub.position = Vector2(114, 138)
	_sub.add_theme_constant_override("outline_size", 5)
	_sub.add_theme_color_override("font_outline_color", Color(0.015, 0.025, 0.08, 0.8))
	add_child(_sub)
	if animate:
		_icon.scale = Vector2(0.3, 0.3)
		_icon.rotation = -0.7
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_icon, "scale", Vector2.ONE, 0.5)
		tw.tween_property(_icon, "rotation", 0.0, 0.5)
		for l: Label in [_title, _sub]:
			var x := l.position.x
			l.position.x = x + 46.0
			l.modulate.a = 0.0
			var d := 0.05 if l == _title else 0.13
			tw.tween_property(l, "position:x", x, 0.42).set_delay(d).set_trans(Tween.TRANS_CUBIC)
			tw.tween_property(l, "modulate:a", 1.0, 0.25).set_delay(d).set_trans(Tween.TRANS_LINEAR)
	return self


func _shape(dy := 0.0) -> PackedVector2Array:
	var w := size.x
	var h := H + dy
	return PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h - CUT), Vector2(w * 0.80, h - CUT), Vector2(w * 0.72, h), Vector2(0, h)])


func _draw() -> void:
	# sombra projetada
	for i in 4:
		draw_colored_polygon(_shape(4.0 + i * 5.0), Color(0, 0, 0.03, 0.13))
	var pts := _shape()
	var c0 := Color(0.02, 0.03, 0.085, 0.985)
	var c1 := accent.darkened(0.62)
	c1 = c1.lerp(Color("101a38"), 0.35)
	var cols := PackedColorArray()
	for p in pts:
		cols.append(c0.lerp(c1, clampf(p.y / H, 0.0, 1.0)))
	draw_polygon(pts, cols)
	draw_rect(Rect2(0, -200, size.x, 200.5), c0)      # atrás da câmera/entalhe, em telas recortadas
	# faixas diagonais: textura do lado direito, somem para a esquerda
	var w := size.x
	for i in 9:
		var x := w * 0.30 + i * 34.0
		var a := 0.02 + 0.012 * i
		draw_colored_polygon(PackedVector2Array([Vector2(x + 60, 86), Vector2(x + 76, 86), Vector2(x + 16, 86 + 62), Vector2(x, 86 + 62)]), Color(accent.lightened(0.2), a))
	# brilho atrás do medalhão
	for i in 5:
		draw_circle(Vector2(60, 134), 62.0 - i * 9.0, Color(accent, 0.05))


func _process(delta: float) -> void:
	_t += delta
	_edge.queue_redraw()


func _draw_edge() -> void:
	var w := size.x
	var pts := PackedVector2Array([Vector2(0, H), Vector2(w * 0.72, H), Vector2(w * 0.80, H - CUT), Vector2(w, H - CUT)])
	_edge.draw_polyline(pts, Color(accent, 0.25), 9.0, true)
	_edge.draw_polyline(pts, accent.lightened(0.15), 3.5, true)
	# ponto de luz correndo pela borda
	var k := fmod(_t * 0.28, 1.6)
	if k < 1.0:
		var total := 0.0
		for i in 3:
			total += pts[i].distance_to(pts[i + 1])
		for j in 12:
			var d := (k - j * 0.006) * total
			if d < 0.0:
				continue
			for i in 3:
				var l := pts[i].distance_to(pts[i + 1])
				if d <= l:
					_edge.draw_circle(pts[i].lerp(pts[i + 1], d / l), 4.6 - j * 0.3, Color(1, 1, 1, 0.55 - j * 0.045))
					break
				d -= l
