class_name ListKit
extends RefCounted
## Peças das listas dos submenus (Ligas, Missões, Passe): abas, ícones prontos, chips de
## recompensa, barra de progresso com contagem e linhas compactas. Objetivo: menos texto por
## linha, uma ação por vez e hierarquia clara (título > progresso > recompensa).

## Ícone (Fluent Emoji 3D) para cada estatística de missão/conquista/desafio.
const STAT_ICON := {"races": "chequered_flag", "overtakes": "comet", "perfect_starts": "sparkles",
	"podiums": "1st_place_medal", "cards_used": "high_voltage", "merges": "hammer_and_wrench", "wins": "trophy",
	"clean_races": "shield", "gp_wins": "crown", "max_part_level": "gear", "drivers_owned": "astronaut",
	"max_mastery": "glowing_star", "stage_cleared": "ringed_planet"}
const ROW_BG := Color("16223d")
const ROW_DONE := Color("0f1a2c")


## Imagem pronta (assets/icons/fluent/<nome>.png) num quadrado de lado sz.
static func img(name: String, sz := 48.0, dim := false) -> TextureRect:
	var t := TextureRect.new()
	t.texture = MenuIcon.image(name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(sz, sz)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if dim:
		t.modulate = Color(0.55, 0.6, 0.72, 0.7)
	return t


## Ícone dentro de um disco escuro com aro colorido.
static func badge(name: String, col: Color, sz := 64.0, dim := false) -> Control:
	var p := PanelContainer.new()
	var st := UI.box(Color(col.r, col.g, col.b, 0.16) if not dim else Color(1, 1, 1, 0.04), int(sz * 0.5), Color(col.r, col.g, col.b, 0.75 if not dim else 0.2), 2, 0)
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = Vector2(sz, sz)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c := CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(img(name, sz * 0.66, dim))
	p.add_child(c)
	return p


## Abas segmentadas. badges[i] > 0 mostra uma bolinha com o número (itens para resgatar).
static func tabs(names: Array, idx: int, on_pick: Callable, badges: Array = []) -> Control:
	var wrap := PanelContainer.new()
	wrap.add_theme_stylebox_override("panel", UI.box(Color(0.02, 0.03, 0.08, 0.75), 30, Color(1, 1, 1, 0.08), 1, 5))
	var h := UI.hbox(6)
	wrap.add_child(h)
	for i in names.size():
		var sel := i == idx
		var b := Button.new()
		b.text = String(names[i])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 58)
		b.add_theme_font_override("font", UI.font("Black"))
		b.add_theme_font_size_override("font_size", 21)
		var fg := UI.INK if sel else UI.METAL
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, fg)
		var bg := UI.box(UI.YELLOW if sel else Color(0, 0, 0, 0), 26, Color(), 0, 10)
		if sel:
			bg.shadow_color = Color(1, 0.75, 0.2, 0.35)
			bg.shadow_size = 8
		for k in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(k, bg)
		var ii := i
		b.pressed.connect(func():
			if ii != idx:
				Audio.play("click", -6.0)
				on_pick.call(ii))
		h.add_child(b)
		var n := int(badges[i]) if i < badges.size() else 0
		if n > 0:
			var dot := PanelContainer.new()
			dot.add_theme_stylebox_override("panel", UI.box(Color("ff3b4e"), 14, Color.WHITE, 2, 0))
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var dl := UI.label(str(n), 16, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
			dl.custom_minimum_size = Vector2(26, 26)
			dot.add_child(dl)
			UI.place(dot, Vector2(1, 0), Vector2(-34, 4), Vector2(28, 28))
			b.add_child(dot)
	return wrap


## Chips de recompensa com o ícone de cada moeda (sem texto por extenso).
static func reward_chips(r: Dictionary, size := 22, dim := false) -> HBoxContainer:
	var h := UI.hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := UI.TEXT if not dim else UI.MUTED
	for k in ["diamonds", "credits", "fragments", "materials", "tokens"]:
		if int(r.get(k, 0)) > 0:
			var c := UI.hbox(4)
			var ic := CurrencyIcon.new()
			ic.kind = k
			ic.custom_minimum_size = Vector2(size + 8, size + 8)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if dim:
				ic.modulate = Color(1, 1, 1, 0.55)
			c.add_child(ic)
			c.add_child(UI.label(UI.fmt_int(int(r[k])), size, col, "Black"))
			h.add_child(c)
	if int(r.get("xp", 0)) > 0:
		h.add_child(xp_chip(int(r.xp), size))
	if r.has("part") or int(r.get("part_crate", 0)) > 0:
		var c2 := UI.hbox(4)
		c2.add_child(img("wrapped_gift", size + 8, dim))
		c2.add_child(UI.label("Peça" if r.has("part") else "x%d" % int(r.part_crate), size, col, "Black"))
		h.add_child(c2)
	return h


static func xp_chip(xp: int, size := 22, done := false) -> Control:
	var p := PanelContainer.new()
	var col := UI.GREEN if done else Color("8f7bff")
	p.add_theme_stylebox_override("panel", UI.box(Color(col.r, col.g, col.b, 0.2), 14, col, 2, 8))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(UI.label("+%d XP" % xp, size - 2, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	return p


## Barra de progresso com a contagem escrita à direita.
static func progress(cur: int, target: int, col := UI.ORANGE, h := 12) -> HBoxContainer:
	var row := UI.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var br := UI.bar(clampf(float(cur) / float(maxi(1, target)), 0.0, 1.0), col, h)
	br.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(br)
	row.add_child(UI.label("%s/%s" % [UI.fmt_int(mini(cur, target)), UI.fmt_int(target)], 18, UI.METAL, "Bold"))
	return row


## Linha padrão: painel com borda de destaque (pronto para resgatar) ou apagado (concluído).
static func row(state := "normal") -> PanelContainer:
	var bg := ROW_DONE if state in ["done", "locked"] else ROW_BG
	var border := UI.LINE
	var bw := 1
	if state == "ready":
		border = UI.GOLD
		bw = 2
	elif state == "current":
		border = UI.YELLOW
		bw = 2
	return UI.panel(bg, 18, border, bw, 14)


## Botão compacto (resgatar / correr).
static func action(text: String, kind := "gold", w := 150.0) -> Button:
	var b := UI.button(text, kind, 19, 54)
	b.custom_minimum_size.x = w
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## Selo redondo "concluído".
static func done_mark(sz := 40.0) -> Control:
	var ic := MenuIcon.new().setup("check")
	ic.custom_minimum_size = Vector2(sz, sz)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return ic


## Faixa de informação discreta (ícone + texto), usada para prazos e sequências.
static func info_pill(icon: String, text: String, col := UI.METAL) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(Color(1, 1, 1, 0.06), 18, Color(1, 1, 1, 0.1), 1, 12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h := UI.hbox(6)
	h.add_child(img(icon, 28))
	h.add_child(UI.label(text, 19, col, "Bold"))
	p.add_child(h)
	return p
