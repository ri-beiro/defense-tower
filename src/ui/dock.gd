class_name Dock
extends Control
## Barra de abas fixa na base dos menus. O indicador desliza até a aba escolhida, o ícone salta
## e cresce; selos mostram o que há para resgatar.

signal picked(id: String)

const H := 126.0
const TABS := [["shop", "shop", "Loja"], ["garage", "wrench", "Hangar"], ["home", "flag", "Corrida"], ["drivers", "helmet", "Pilotos"], ["leagues", "trophy", "Ligas"]]

var sel := "home"
var accent := UI.YELLOW
var _x := -1.0            ## centro do indicador (px)
var _sx := 1.0            ## esticada do indicador enquanto corre
var _items: Dictionary = {}
var _badges: Dictionary = {}
var _tw: Tween


static func index_of(id: String) -> int:
	for i in TABS.size():
		if TABS[i][0] == id:
			return i
	return -1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_left = 0
	offset_right = 0
	offset_top = -H
	offset_bottom = 0
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in TABS.size():
		var id: String = TABS[i][0]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.anchor_left = float(i) / TABS.size()
		b.anchor_right = float(i + 1) / TABS.size()
		b.anchor_bottom = 1.0
		var ic := MenuIcon.new().setup(TABS[i][1])
		UI.place(ic, Vector2(0.5, 0), Vector2(-39, 12), Vector2(78, 78))
		ic.pivot_offset = Vector2(39, 39)
		UI.shine(ic, 7.0, i * 1.1, 0.35)
		b.add_child(ic)
		var l := UI.label(TABS[i][2], 20, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.09, 0.9))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(l, Vector2(0.5, 1), Vector2(-70, -36), Vector2(140, 28))
		b.add_child(l)
		b.button_down.connect(func(): ic.create_tween().tween_property(ic, "scale", ic.scale * 0.88, 0.07))
		b.button_up.connect(func(): _pose(id, id == sel, true))
		b.pressed.connect(func():
			if id != sel:
				Audio.play("tab", -6.0)
				Audio.haptic(10)
			picked.emit(id))
		add_child(b)
		_items[id] = {"b": b, "ic": ic, "l": l}
	resized.connect(func(): select(sel, accent, false))
	select(sel, accent, false)


func _pose(id: String, on: bool, animate := true) -> void:
	var it: Dictionary = _items[id]
	var ic: Control = it.ic
	var l: Label = it.l
	var y := -14.0 if on else 12.0
	var sc := Vector2(1.16, 1.16) if on else Vector2(0.8, 0.8)
	var mod := Color.WHITE if on else Color(0.72, 0.78, 0.92, 0.9)
	var lc := Color.WHITE if on else Color(0.62, 0.69, 0.86)
	if not animate:
		ic.offset_top = y
		ic.offset_bottom = y + 78
		ic.scale = sc
		ic.modulate = mod
		l.modulate = lc
		return
	var tw := ic.create_tween().set_parallel(true)
	tw.tween_property(ic, "offset_top", y, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ic, "offset_bottom", y + 78.0, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ic, "scale", sc, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ic, "modulate", mod, 0.2)
	tw.tween_property(l, "modulate", lc, 0.2)


func select(id: String, col: Color, animate := true) -> void:
	var i := index_of(id)
	if i < 0 or _items.is_empty():
		return
	var prev := sel
	sel = id
	var cx := size.x * (i + 0.5) / TABS.size()
	if _tw:
		_tw.kill()
	if animate and _x >= 0.0 and not is_equal_approx(_x, cx):
		_tw = create_tween().set_parallel(true)
		_tw.tween_property(self, "_x", cx, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tw.tween_method(func(k: float): _sx = 1.0 + sin(k * PI) * 0.4, 0.0, 1.0, 0.36)
		_tw.tween_property(self, "accent", col, 0.3)
	else:
		_x = cx
		_sx = 1.0
		accent = col
	for k in _items:
		if k == id or k == prev or not animate:
			_pose(k, k == id, animate)
	queue_redraw()


## Área da aba na tela (tutorial).
func tab_rect(id: String) -> Rect2:
	return (_items[id].b as Control).get_global_rect().grow_individual(-4.0, 18.0, -4.0, -6.0)


func set_badge(id: String, n: int) -> void:
	if _badges.has(id) and is_instance_valid(_badges[id]):
		_badges[id].queue_free()
	_badges.erase(id)
	if n <= 0:
		return
	var bd := UI.badge_dot(n)
	UI.place(bd, Vector2(0.5, 0), Vector2(20, -2), Vector2(32, 32))
	(_items[id].b as Control).add_child(bd)
	_badges[id] = bd


func _process(_dt: float) -> void:
	if _tw and _tw.is_running():
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	# sombra + corpo em degradê com filete na cor da tela
	for i in 5:
		draw_rect(Rect2(0, -6.0 - i * 5.0, w, 8.0 + i * 5.0), Color(0, 0, 0.03, 0.10))
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h + 60), Vector2(0, h + 60)]),
		PackedColorArray([Color("1c2a58"), Color("1c2a58"), Color("080d20"), Color("080d20")]))
	for i in TABS.size() - 1:
		var x := w * (i + 1) / TABS.size()
		draw_polygon(PackedVector2Array([Vector2(x - 1, 20), Vector2(x + 1, 20), Vector2(x + 1, h - 16), Vector2(x - 1, h - 16)]),
			PackedColorArray([Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0)]))
	draw_rect(Rect2(0, 0, w, 2), Color(1, 1, 1, 0.16))
	# aba escolhida: placa inclinada que se eleva acima da barra
	var hw := w / TABS.size() * 0.5 * _sx + 3.0
	var tp := -16.0
	var skew := 12.0
	var pts := PackedVector2Array([Vector2(_x - hw + skew, tp), Vector2(_x + hw + skew * 0.4, tp), Vector2(_x + hw - skew * 0.4, h + 60), Vector2(_x - hw - skew * 0.2, h + 60)])
	var sh := PackedVector2Array()
	for p in pts:
		sh.append(p + Vector2(0, -5) + Vector2(signf(p.x - _x) * 5.0, 0))
	draw_colored_polygon(sh, Color(0, 0, 0.04, 0.4))
	var a0 := Color.from_hsv(accent.h, minf(1.0, accent.s * 1.1), minf(accent.v, 0.94))
	if a0.h > 0.09 and a0.h < 0.18:
		a0 = a0.lerp(Color("ff9d1f"), 0.45)      # amarelo escurecido vira marrom: puxa para âmbar
	draw_polygon(pts, PackedColorArray([a0, a0, a0.darkened(0.6), a0.darkened(0.6)]))
	draw_line(pts[0], pts[1], accent.lightened(0.45), 4.0, true)
	draw_polygon(PackedVector2Array([pts[0], pts[1], pts[1] + Vector2(-2, 34), pts[0] + Vector2(-2, 34)]),
		PackedColorArray([Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0), Color(1, 1, 1, 0)]))
