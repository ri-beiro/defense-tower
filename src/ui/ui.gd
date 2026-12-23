class_name UI
extends RefCounted
## Identidade visual: painéis azul-marinho profundo, texto branco, destaque amarelo-âmbar
## (ação principal) e vermelho (perigo). Fábrica de componentes de interface construídos em código.

const BG := Color("0b1222")
const PANEL := Color("17244a")
const PANEL2 := Color("1e2e5c")
const GRAPHITE := Color("22314f")
const LINE := Color("3d5290")
const TEXT := Color("f3f5fa")
const MUTED := Color("a3b1d4")
const RED := Color("e8112d")
const ORANGE := Color("ffa524")
const YELLOW := Color("ffd23a")
const INK := Color("17181c")
const METAL := Color("c3c9d4")
const GOLD := Color("ffc83d")
const GREEN := Color("2ed47a")
const CYAN := Color("00d8ff")

## Tipografia: Lilita One (títulos, botões e números — grossa e arredondada, estilo jogo casual)
## e Nunito (textos — arredondada e legível). Ambas OFL.
const FONT_FILES := {"Black": "LilitaOne-Regular", "Bold": "Nunito-ExtraBold", "SemiBold": "Nunito-Bold",
	"Regular": "Nunito-SemiBold", "Light": "Nunito-SemiBold"}
static var _fonts: Dictionary = {}


static func font(weight := "SemiBold") -> FontFile:
	if not _fonts.has(weight):
		_fonts[weight] = load("res://assets/fonts/%s.ttf" % FONT_FILES.get(weight, "Nunito-Bold"))
	return _fonts[weight]


static func label(text: String, size := 28, color := TEXT, weight := "SemiBold", align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func box(bg: Color, radius := 14, border := Color(0, 0, 0, 0), bw := 0, pad := 18) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.7
	s.content_margin_bottom = pad * 0.7
	s.anti_aliasing = true
	return s


static func panel(bg := PANEL, radius := 18, border := LINE, bw := 1, pad := 20) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", card(bg, radius, border, bw, pad))
	return p


## Painel em camadas (sombra, brilho superior, friso de luz) — ver SkinBox.
static func card(bg := PANEL, radius := 18, border := LINE, bw := 1, pad := 20, shadow := 12.0) -> SkinBox:
	var b := border
	if bw > 0 and border.a > 0.0:
		b = Color(border.lightened(0.12), border.a)
	return SkinBox.make(bg, radius, b, bw, shadow if bg.a > 0.5 else 0.0, 0.0, 0.055, pad)


## Squash ao tocar e mola ao soltar (todo botão do jogo).
static func press_fx(b: Control) -> void:
	b.button_down.connect(func():
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2(0.95, 0.93), 0.07))
	b.button_up.connect(func():
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2.ONE, 0.45))


## Botão esportivo. kind: primary (vermelho→laranja), secondary (grafite), ghost (contorno), gold.
static func button(text: String, kind := "primary", size := 30, min_h := 92) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font("Bold"))
	b.add_theme_font_size_override("font_size", size)
	var c := YELLOW
	var fg := Color.WHITE
	var border := Color(0, 0, 0, 0)
	match kind:
		"secondary":
			c = Color("3a5cc4")
		"ghost":
			c = Color(1, 1, 1, 0.04)
			border = Color(1, 1, 1, 0.22)
		"gold":
			c = Color("ff9f1c")
		"green":
			c = Color("22b366")
		"danger":
			c = Color("e8384f")
		"disabled":
			c = Color("323a55")
			fg = Color("98a2bd")
	var solid := kind in ["primary", "gold", "green", "danger", "secondary", "disabled"]
	var lip := clampf(min_h * 0.1, 5.0, 10.0) if solid else 0.0
	var gl := 0.17 if kind in ["primary", "gold", "green", "danger"] else 0.1
	var bw := 2 if border.a > 0 else 0
	var rad := clampf(min_h * 0.27, 13.0, 26.0)
	var n := SkinBox.make(c, rad, border, bw, 8.0 if solid else 0.0, lip, gl, 22)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", n.tinted(c.lightened(0.08)))
	b.add_theme_stylebox_override("pressed", n.tinted(c.darkened(0.06), true))
	b.add_theme_stylebox_override("disabled", SkinBox.make(Color("323a55"), rad, Color(0, 0, 0, 0), 0, 6.0, maxf(lip, 4.0), 0.05, 22))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if solid:
		b.add_theme_font_override("font", font("Black"))
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, fg)
	b.add_theme_color_override("font_disabled_color", Color("8a93ad"))
	if kind == "primary":
		# amarelo: texto escuro, sem contorno (leitura limpa)
		for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(st, Color("2b1a04"))
		b.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.35))
		b.add_theme_constant_override("shadow_offset_x", 0)
		b.add_theme_constant_override("shadow_offset_y", 2)
	elif solid and kind != "disabled":
		# cores saturadas: texto branco com contorno fino e sombra curta na cor do botão
		b.add_theme_color_override("font_outline_color", c.darkened(0.55))
		b.add_theme_constant_override("outline_size", clampi(int(size * 0.14), 3, 5))
		b.add_theme_color_override("font_shadow_color", Color(c.darkened(0.6), 0.85))
		b.add_theme_constant_override("shadow_offset_x", 0)
		b.add_theme_constant_override("shadow_offset_y", 2)
		b.add_theme_constant_override("shadow_outline_size", clampi(int(size * 0.14), 3, 5))
	b.pressed.connect(func(): Audio.play("confirm" if kind in ["primary", "gold", "green"] else "click", -5.0))
	press_fx(b)
	if kind in ["primary", "gold", "green"]:
		Shine.attach(b, rad)
	return b


## Brilho que atravessa o ícone periodicamente (shader). offset desencontra ícones vizinhos.
static var _shine_shader: Shader = null
static func shine(c: CanvasItem, period := 4.5, offset := -1.0, strength := 0.6) -> void:
	if _shine_shader == null:
		_shine_shader = load("res://assets/shaders/icon_shine.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _shine_shader
	m.set_shader_parameter("period", period)
	m.set_shader_parameter("offset", offset if offset >= 0.0 else randf() * period)
	m.set_shader_parameter("strength", strength)
	c.material = m


static func hbox(sep := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func vbox(sep := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func spacer(h := 0, w := 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	if h == 0 and w == 0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


## true enquanto uma tela entra: as barras criadas enchem de 0 até o valor.
static var animate_bars := false


static func bar(value: float, color := ORANGE, h := 10, bg := GRAPHITE) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.min_value = 0.0
	pb.max_value = 1.0
	pb.value = value
	pb.custom_minimum_size = Vector2(0, h)
	pb.step = 0.0001
	pb.add_theme_stylebox_override("background", BarBox.make(bg, false))
	pb.add_theme_stylebox_override("fill", BarBox.make(color, true))
	if animate_bars and value > 0.0:
		# enche ao aparecer na tela
		pb.value = 0.0
		pb.ready.connect(func():
			var tw := pb.create_tween()
			tw.tween_interval(0.22)
			tw.tween_property(pb, "value", value, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT), CONNECT_ONE_SHOT)
	return pb


static func fmt_int(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func fmt_time(t: float) -> String:
	var m := int(t) / 60
	var s := fmod(t, 60.0)
	return "%d:%06.3f" % [m, s]


## Coloca um ícone desenhado centralizado dentro de um botão (no lugar de emoji/texto).
static func button_icon(b: Button, icon: String, col := Color.WHITE, sz := 30.0) -> MenuIcon:
	b.text = ""
	var ic := MenuIcon.new().setup(icon, col)
	place(ic, Vector2(0.5, 0.5), Vector2(-sz * 0.5, -sz * 0.5), Vector2(sz, sz))
	b.add_child(ic)
	return ic


## Chip de moeda (ícone desenhado + valor).
static func currency_chip(kind: String, amount: int, size := 24) -> HBoxContainer:
	var h := hbox(6)
	var ic := CurrencyIcon.new()
	ic.kind = kind
	ic.custom_minimum_size = Vector2(size, size)
	h.add_child(ic)
	var l := label(fmt_int(amount), size, TEXT, "Bold")
	l.name = "Amount"
	h.add_child(l)
	return h


## Selo vermelho pulsante com a quantidade de itens para resgatar.
static func badge_dot(n: int) -> Control:
	var dot := PanelContainer.new()
	var st := box(Color("ff3049"), 16, Color.WHITE, 3, 0)
	st.shadow_color = Color(0.3, 0, 0.05, 0.5)
	st.shadow_size = 4
	dot.add_theme_stylebox_override("panel", st)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.custom_minimum_size = Vector2(32, 32)
	dot.pivot_offset = Vector2(16, 16)
	var l := label(str(n) if n < 100 else "99", 17, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_child(l)
	dot.ready.connect(func():
		var tw := dot.create_tween().set_loops()
		tw.tween_property(dot, "scale", Vector2(1.2, 1.2), 0.28).set_trans(Tween.TRANS_SINE)
		tw.tween_property(dot, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(1.5), CONNECT_ONE_SHOT)
	return dot


## Ancora um controle num ponto relativo do pai (0..1) com deslocamento e tamanho em pixels.
static func place(c: Control, anchor: Vector2, pos: Vector2, size: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = pos.x
	c.offset_top = pos.y
	c.offset_right = pos.x + size.x
	c.offset_bottom = pos.y + size.y


static func pop(c: Control, scale_from := 0.85) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * scale_from
	c.modulate.a = 0.0
	var tw := c.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.28)
	tw.tween_property(c, "modulate:a", 1.0, 0.18)


static func reward_text(r: Dictionary) -> String:
	var parts: Array[String] = []
	for k in ["credits", "tokens", "diamonds"]:
		if int(r.get(k, 0)) > 0:
			parts.append("+%s %s" % [fmt_int(int(r[k])), Economy.NAMES[k]])
	if int(r.get("xp", 0)) > 0:
		parts.append("+%d XP" % int(r.xp))
	if r.has("part"):
		parts.append("Peça %s nv %d" % [ShipStats.CAT_NAMES[r.part.cat], int(r.part.level)])
	for cat in r.get("kit", []):
		parts.append("Peça %s nv %d" % [ShipStats.CAT_NAMES[cat], Economy.kit_level(Save.profile)])
	return "  ·  ".join(parts)
