class_name ToggleSwitch
extends Control
## Chave liga/desliga: a bolinha corre com mola e o trilho muda de cor.

signal toggled(on: bool)

var on := false
var _k := 0.0


func setup(v: bool) -> ToggleSwitch:
	on = v
	_k = 1.0 if v else 0.0
	custom_minimum_size = Vector2(112, 60)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return self


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and Rect2(Vector2.ZERO, size).has_point(ev.position):
		on = not on
		Audio.play("toggle_on" if on else "toggle_off", -5.0)
		create_tween().tween_method(func(x: float):
			_k = x
			queue_redraw(), _k, 1.0 if on else 0.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		toggled.emit(on)
		accept_event()


func _draw() -> void:
	var r := Rect2(Vector2(4, 8), size - Vector2(8, 16))
	var kk := clampf(_k, 0.0, 1.0)
	var c := Color("2a355c").lerp(UI.GREEN.darkened(0.1), kk)
	_pill(r.grow(3.0), Color(0.02, 0.03, 0.08), Color(1, 1, 1, 0.16))
	_pill(r, c.darkened(0.35), c.lightened(0.08))
	var rad := r.size.y * 0.5 + 4.0
	var cx := lerpf(r.position.x + r.size.y * 0.5, r.end.x - r.size.y * 0.5, _k)
	var p := Vector2(cx, r.get_center().y)
	draw_circle(p + Vector2(0, 3), rad, Color(0, 0, 0.04, 0.45), true, -1.0, true)
	draw_circle(p, rad, Color("c4cde2"), true, -1.0, true)
	draw_circle(p + Vector2(0, -1.5), rad - 2.0, Color.WHITE, true, -1.0, true)
	draw_circle(p, rad * 0.32, UI.GREEN if on else Color("8d98b8"), true, -1.0, true)


func _pill(r: Rect2, c0: Color, c1: Color) -> void:
	var pts := SkinBox._rrect(r, r.size.y * 0.5, 10)
	var cols := PackedColorArray()
	for p in pts:
		cols.append(c0.lerp(c1, (p.y - r.position.y) / r.size.y))
	draw_polygon(pts, cols)
