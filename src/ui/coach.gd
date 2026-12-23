class_name Coach
extends Control
## Instrutora do tutorial: escurece a tela, ilumina o alvo com um recorte redondo, mostra a fala num
## balão com o retrato e um dedo animado fazendo o gesto. Fora do recorte os toques não passam; dentro
## dele passam para o botão de verdade (ver _has_point), então o jogador aprende fazendo.
##
## Cada lição aparece uma única vez (Save.profile.tutorial) e pode ser pulada.

signal tapped            ## toque em qualquer lugar (lições do tipo "entendi")
signal skipped

const TEACHER := "nadia"
const HAND_TIP := Vector2(68, 26)   ## ponta do dedo na arte da mão (px de 256)
enum Gesture { NONE, TAP, HOLD }

var target := Callable()     ## devolve o Rect2 a iluminar (px desta camada); vazio = sem recorte
var free := false            ## deixa todos os toques passarem (lições em que a tela inteira é o controle)
var _tip := false              ## dica com "ENTENDI": qualquer toque segue, até no que está em destaque
var gesture := Gesture.NONE
var hand_at := Callable()    ## posição do dedo (px); padrão: centro do alvo
var bubble_y := -1.0         ## topo do balão; -1 = escolhe o lado livre
var _hole := Rect2()
var _t := 0.0
var _veil: ColorRect
var _mat: ShaderMaterial
var _bubble: Control
var _hand: TextureRect
var _ripple: Control
var _skip: Button
var _text: Label


## Capturas automáticas ficam sem tutorial (a não ser com --qa-coach).
static func enabled() -> bool:
	var a := QAAutoplay.args()
	return not a.has("shots") or a.has("coach")


static func done(id: String) -> bool:
	return bool((Save.profile.get("tutorial", {}) as Dictionary).get(id, false))


static func mark(id: String) -> void:
	if not Save.profile.has("tutorial"):
		Save.profile.tutorial = {}
	Save.profile.tutorial[id] = true
	Save.mark_dirty()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS


## say(texto): fala curta. title opcional em destaque; button = texto do botão "entendi" ("" = nenhum).
func say(text: String, title := "", button := "") -> Coach:
	_tip = button != ""
	_build(text, title, button)
	return self


func _build(text: String, title: String, button: String) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_veil = ColorRect.new()
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/coach_spot.gdshader")
	_mat.set_shader_parameter("dim", 0.34 if free else 0.74)
	_veil.material = _mat
	add_child(_veil)
	_ripple = Ripple.new()
	_ripple.visible = false
	add_child(_ripple)
	_hand = TextureRect.new()
	_hand.texture = MenuIcon.image("hand")
	_hand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hand.size = Vector2(150, 150)
	_hand.pivot_offset = HAND_TIP * 150.0 / 256.0
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand.visible = false
	add_child(_hand)
	_bubble = Control.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bubble)
	var pnl := PanelContainer.new()
	var st := SkinBox.make(Color("f4f7ff"), 28, UI.YELLOW, 4, 12.0, 0.0, 0.0, 0)
	st.content_margin_left = 150
	st.content_margin_right = 24
	st.content_margin_top = 18
	st.content_margin_bottom = 20
	pnl.add_theme_stylebox_override("panel", st)
	pnl.custom_minimum_size = Vector2(660, 0)
	pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.add_child(pnl)
	var v := UI.vbox(6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pnl.add_child(v)
	if title != "":
		var tl := UI.label(title, 32, Color("12204a"), "Black")
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(tl)
	_text = UI.label(text, 25, Color("2b3a63"), "Bold")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(484, 0)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_text)
	if button != "":
		var b := UI.button(button, "primary", 26, 74)
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.custom_minimum_size.x = 230
		b.pressed.connect(func(): tapped.emit())
		v.add_child(b)
	var por := DriverPortrait.new().setup(DataDB.driver(TEACHER))
	por.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(por, Vector2.ZERO, Vector2(8, -30), Vector2(134, 134))
	_bubble.add_child(por)
	_skip = Button.new()
	_skip.text = "Pular tutorial"
	_skip.flat = true
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.add_theme_font_override("font", UI.font("Bold"))
	_skip.add_theme_font_size_override("font_size", 21)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		_skip.add_theme_color_override(k, Color(1, 1, 1, 0.85))
	_skip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_skip.add_theme_constant_override("outline_size", 6)
	_skip.custom_minimum_size = Vector2(200, 56)
	_skip.pressed.connect(func():
		Audio.play("back", -6.0)
		skipped.emit())
	_bubble.add_child(_skip)
	_layout()
	_bubble.modulate.a = 0.0
	_bubble.pivot_offset = Vector2(330, 80)
	_bubble.scale = Vector2(0.86, 0.86)
	var tw := _bubble.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_bubble, "modulate:a", 1.0, 0.16)
	tw.tween_property(_bubble, "scale", Vector2.ONE, 0.34)
	_veil.modulate.a = 0.0
	_veil.create_tween().tween_property(_veil, "modulate:a", 1.0, 0.2)
	Audio.play("open", -9.0, 1.15)


func _has_point(p: Vector2) -> bool:
	return not free and (_tip or not (_hole.size.x > 1.0 and _hole.has_point(p)))


func _gui_input(ev: InputEvent) -> void:
	accept_event()
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		if not _tip and target.is_valid() and _hole.size.x > 1.0:
			# tocou fora do alvo: o balão balança e o dedo mostra de novo onde é
			_t = 0.0
			_bubble.create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).tween_property(_bubble, "scale", Vector2.ONE, 0.5).from(Vector2(1.04, 1.04))
		else:
			tapped.emit()


func _layout() -> void:
	var pnl: Control = _bubble.get_child(0)
	pnl.reset_size()
	var h := maxf(pnl.size.y, 104.0)
	var y := bubble_y
	if y < 0.0:
		y = size.y * 0.5 - h * 0.5
		if _hole.size.x > 1.0:
			var above := _hole.position.y - h - 90.0
			var below := _hole.end.y + 70.0
			# o dedo aponta por baixo do alvo; o balão vai para o lado com mais espaço
			y = above if _hole.get_center().y > size.y * 0.5 else below
			if gesture != Gesture.NONE and y == below:
				y += 70.0
	y = clampf(y, 60.0, maxf(60.0, size.y - h - 80.0))
	_bubble.position = Vector2((size.x - 660.0) * 0.5, y)
	_skip.position = Vector2(660.0 - 200.0, h + 4.0)


func _process(delta: float) -> void:
	_t += delta
	if _veil == null:
		return
	var r := Rect2()
	if target.is_valid():
		var got: Variant = target.call()
		if got is Rect2:
			r = got
	if not r.is_equal_approx(_hole):
		# o recorte corre suave até o alvo
		_hole = r if _hole.size.x < 1.0 or r.size.x < 1.0 else Rect2(_hole.position.lerp(r.position, minf(1.0, delta * 14.0)), _hole.size.lerp(r.size, minf(1.0, delta * 14.0)))
	_layout()
	# o véu cobre a tela toda, inclusive atrás do entalhe (a camada pode estar recuada)
	var off := global_position
	_veil.position = -off
	_veil.size = get_viewport_rect().size
	_mat.set_shader_parameter("px_size", _veil.size)
	_mat.set_shader_parameter("hole", Vector4(_hole.position.x + off.x, _hole.position.y + off.y, _hole.size.x, _hole.size.y))
	var show_hand := gesture != Gesture.NONE
	_hand.visible = show_hand
	_ripple.visible = show_hand
	if show_hand:
		# botão largo: o dedo fica à direita do texto
		var at: Vector2 = hand_at.call() if hand_at.is_valid() else _hole.position + _hole.size * Vector2(0.78 if _hole.size.x > _hole.size.y * 2.5 else 0.5, 0.5)
		var cyc := fmod(_t, 1.5)
		# aproxima, toca (encolhe um pouco) e solta; em HOLD fica apoiado
		var press := smoothstep(0.25, 0.5, cyc) * (1.0 - smoothstep(0.75, 1.0, cyc))
		if gesture == Gesture.HOLD:
			press = smoothstep(0.0, 0.35, _t)
			(_ripple as Ripple).hold = true
		_hand.position = at - _hand.pivot_offset + Vector2(10, 16) * (1.0 - press)
		_hand.scale = Vector2.ONE * (1.0 - 0.12 * press)
		_ripple.position = at
		(_ripple as Ripple).k = press if gesture == Gesture.HOLD else clampf((cyc - 0.42) / 0.6, 0.0, 1.0)
		(_ripple as Ripple).t = _t
		_ripple.queue_redraw()


## Ondas do toque sob o dedo.
class Ripple extends Control:
	var k := 0.0
	var t := 0.0
	var hold := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if hold:
			for i in 3:
				var q := fmod(t * 0.9 + i / 3.0, 1.0)
				draw_arc(Vector2.ZERO, 24.0 + q * 60.0, 0, TAU, 48, Color(1, 1, 1, (1.0 - q) * 0.75 * k), 5.0, true)
			draw_circle(Vector2.ZERO, 26.0, Color(1.0, 0.85, 0.3, 0.45 * k), true, -1.0, true)
		elif k > 0.0 and k < 1.0:
			draw_arc(Vector2.ZERO, 18.0 + k * 62.0, 0, TAU, 48, Color(1, 1, 1, (1.0 - k) * 0.9), 6.0, true)
