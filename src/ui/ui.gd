class_name UI
extends RefCounted
## Identidade visual: painéis azul-marinho profundo, texto branco, destaque amarelo-âmbar
## (ação principal) e vermelho (perigo). Fábrica de componentes de interface construídos em código.

const BG := Color("0b1222")
const PANEL := Color("131d33")
const PANEL2 := Color("1a2742")
const GRAPHITE := Color("22314f")
const LINE := Color("33456b")
const TEXT := Color("f3f5fa")
const MUTED := Color("93a2c2")
const RED := Color("e8112d")
const ORANGE := Color("ffa524")
const YELLOW := Color("ffd23a")
const INK := Color("17181c")
const METAL := Color("c3c9d4")
const GOLD := Color("ffc83d")
const GREEN := Color("2ed47a")
const CYAN := Color("00d8ff")

static var _fonts: Dictionary = {}


static func font(weight := "SemiBold") -> FontFile:
	if not _fonts.has(weight):
		_fonts[weight] = load("res://assets/fonts/TitilliumWeb-%s.ttf" % weight)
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
	p.add_theme_stylebox_override("panel", box(bg, radius, border, bw, pad))
	return p


## Botão esportivo. kind: primary (vermelho→laranja), secondary (grafite), ghost (contorno), gold.
static func button(text: String, kind := "primary", size := 30, min_h := 92) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font("Bold"))
	b.add_theme_font_size_override("font_size", size)
	var c := YELLOW
	var fg := INK
	var border := Color(0, 0, 0, 0)
	match kind:
		"secondary":
			c = PANEL2
			border = LINE
			fg = Color.WHITE
		"ghost":
			c = Color(1, 1, 1, 0.04)
			border = Color(1, 1, 1, 0.22)
			fg = Color.WHITE
		"gold":
			c = Color("ff9f1c")
			fg = INK
		"green":
			c = Color("1f9e5c")
			fg = Color.WHITE
		"danger":
			c = RED
			fg = Color.WHITE
		"disabled":
			c = Color("18213a")
			fg = Color("56648a")
	var n := box(c, 16, border, 2 if border.a > 0 else 0, 22)
	if kind == "primary" or kind == "gold":
		n.border_color = c.darkened(0.3)
		n.border_width_bottom = 5
	var h := n.duplicate()
	h.bg_color = c.lightened(0.12)
	var p := n.duplicate()
	p.bg_color = c.darkened(0.2)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", box(Color("18213a"), 16, LINE, 1, 22))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, fg)
	b.add_theme_color_override("font_disabled_color", Color("56648a"))
	b.pressed.connect(func(): Audio.play("click", -4.0))
	return b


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


static func bar(value: float, color := ORANGE, h := 10, bg := GRAPHITE) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.min_value = 0.0
	pb.max_value = 1.0
	pb.value = value
	pb.custom_minimum_size = Vector2(0, h)
	pb.add_theme_stylebox_override("background", box(bg, h / 2, Color(), 0, 0))
	pb.add_theme_stylebox_override("fill", box(color, h / 2, Color(), 0, 0))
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
	for k in ["credits", "fragments", "materials", "tokens"]:
		if int(r.get(k, 0)) > 0:
			parts.append("+%s %s" % [fmt_int(int(r[k])), Economy.NAMES[k]])
	if int(r.get("xp", 0)) > 0:
		parts.append("+%d XP" % int(r.xp))
	if r.has("part"):
		parts.append("Peça %s nv %d" % [ShipStats.CAT_NAMES[r.part.cat], int(r.part.level)])
	if int(r.get("part_crate", 0)) > 0:
		parts.append("%d caixa(s) de peça" % int(r.part_crate))
	return "  ·  ".join(parts)
