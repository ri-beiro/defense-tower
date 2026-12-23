extends Screen
## Hangar: a nave 3D no meio do salão (gira com o dedo; tocar numa peça leva a câmera até ela),
## fileira com as 5 peças instaladas (ícone e cor do nível, iguais aos da nave), inventário em
## grade, fusão (toque em duas peças iguais ou arraste uma sobre a outra), equipar (toque na peça
## e depois na instalada, ou arraste até ela), venda e sorteio de peças com nível de sorteio.

## Ponto de cada peça na nave (espaço local): onde o toque pega e onde os efeitos acontecem.
const ANCHORS := {
	"thruster": Vector3(0.0, 0.95, 1.65),
	"hull": Vector3(-0.2, 1.0, -0.9),
	"wings": Vector3(1.15, 0.85, 0.35),
	"shield": Vector3(0.0, 1.35, -0.1),
	"reactor": Vector3(0.0, 1.35, 0.75),
}
const DESC := {"thruster": "Velocidade máxima e aceleração.", "hull": "Resistência a batidas e estabilidade.",
	"wings": "Curvas e agilidade nas trocas de faixa.", "shield": "Defesa contra ataques e estabilidade.",
	"reactor": "Largada turbo mais forte e agilidade."}
const TILE := Vector2(132, 146)
const TILES_Y := 446.0        ## topo da fileira de peças instaladas em 720×1280

var selected := -1
var inspecting := ""      ## peça instalada em exame (câmera nela e ficha embaixo)
var extra := 0.0          ## altura extra da janela 3D em telas mais altas que 720×1280
var bottom: Control
var _callout_nodes := {}
## Novidades a destacar na próxima montagem da tela (sem pop-ups: a peça "salta" no lugar).
var _fresh_uids := {}
var draw_btn: Button
var _fresh_cats := {}
var _draw_up := false


## Cor do nível — a mesma da pintura da peça na nave.
static func tier_color(level: int) -> Color:
	return ShipStats.level_color(level)


## Lugar da peça instalada na fileira (desce em telas altas).
func tile_rect(cat: String) -> Rect2:
	var i := ShipStats.CATS.find(cat)
	# em tablets (mais largos que 720) a fileira fica no meio
	var w: float = main.root_ui.size.x if main and main.root_ui else 720.0
	return Rect2(Vector2(14.0 + maxf(0.0, w - 720.0) * 0.5 + i * 140.0, TILES_Y + extra), TILE)


func build() -> void:
	var vis_h := get_viewport().get_visible_rect().size.y if get_viewport() else 1280.0
	vis_h -= main.safe.x + main.safe.y
	extra = clampf((vis_h - 1280.0) * 0.75, 0.0, 420.0)
	# a nave fica centrada na janela entre o cabeçalho e a fileira de peças
	main.screen_focus_y = main.safe.x + (212.0 + TILES_Y + extra) * 0.5 + 14.0 + 14.0 * (1.0 - clampf(extra / 200.0, 0.0, 1.0))
	main.garage_zoom = lerpf(1.42, 1.0, clampf(extra / 200.0, 0.0, 1.0))
	var drag := Control.new()
	UI.place(drag, Vector2(0, 0), Vector2(0, 190), Vector2(maxf(720.0, main.root_ui.size.x), 410 + extra))
	drag.gui_input.connect(_on_view_input)
	add_child(drag)
	_view_hud()
	var shade := Panel.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.offset_top = 596 + extra
	var sst := UI.box(Color(0.035, 0.05, 0.12, 0.97), 0, Color(0.25, 0.85, 1.0, 0.55), 0, 0)
	sst.border_width_top = 3
	sst.shadow_color = Color(0.0, 0.02, 0.08, 0.55)
	sst.shadow_size = 26
	shade.add_theme_stylebox_override("panel", sst)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_callout_nodes.clear()
	for c in ShipStats.CATS:
		var co := _tile(c)
		add_child(co)
		_callout_nodes[c] = co
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.offset_top = 604 + extra
	sc.offset_left = 20
	sc.offset_right = -20
	sc.offset_bottom = -212 - Dock.H
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var v := UI.vbox(12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	content = v
	_inv_header(v)
	_grid(v)
	_history(v)
	bottom = Control.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -206 - Dock.H
	bottom.offset_bottom = -Dock.H
	bottom.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(bottom)
	if selected >= 0 and not PartInventory.find(p(), selected).is_empty():
		inspecting = ""
		_part_actions()
	elif inspecting != "":
		selected = -1
		_equipped_panel(inspecting)
	else:
		selected = -1
		_draw_bar()
	_fresh_uids.clear()
	_fresh_cats.clear()
	_draw_up = false


func _levels() -> Dictionary:
	return Profile.equipped_levels(p())


# ───────────────────────── vista 3D ─────────────────────────

var _tap0 := Vector2(-1, -1)
var _tap_moved := false


## Arrastar gira a nave, pinça aproxima; toque curto: peça da nave ou alguém da equipe.
func _on_view_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_tap0 = ev.position
			_tap_moved = ev.index > 0
			main.touch_began(ev)
			return
		main.showroom_input(ev)
		if not _tap_moved and _tap0.x >= 0.0:
			_on_view_tap(ev.position + Vector2(0, 190))
		_tap0 = Vector2(-1, -1)
		return
	if ev is InputEventScreenDrag:
		if not _tap_moved and ev.position.distance_to(_tap0) < 14.0:
			return
		_tap_moved = true
	main.showroom_input(ev)


func _on_view_tap(pos: Vector2) -> void:
	var best := ""
	var bd := 86.0
	for c: String in ANCHORS:
		var d := anchor_screen_pos(c).distance_to(pos)
		if d < bd:
			bd = d
			best = c
	if best != "":
		_inspect(best)
		return
	if main.hangar and main.hangar.root.tap(main.cam, pos + Vector2(0, main.safe.x), Vector2.ONE):
		Audio.play("click", -8.0, 1.3)
	elif inspecting != "":
		_inspect("")


## Potência e atributos, soltos sobre a vista.
func _view_hud() -> void:
	var lv := _levels()
	var avg := 0.0
	for c in ShipStats.CATS:
		avg += float(lv[c])
	avg /= ShipStats.CATS.size()
	var pill := PanelContainer.new()
	var st := UI.box(Color(0.04, 0.06, 0.15, 0.78), 26, Color(1, 1, 1, 0.12), 2, 6)
	st.content_margin_left = 18
	st.content_margin_right = 20
	pill.add_theme_stylebox_override("panel", st)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(pill, Vector2.ZERO, Vector2(16, 206), Vector2(0, 54))
	var h := UI.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(h)
	var bolt := TextureRect.new()
	bolt.texture = MenuIcon.image("bolt")
	if bolt.texture:
		bolt.custom_minimum_size = Vector2(30, 30)
		bolt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bolt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(bolt)
	h.add_child(UI.label("Potência", 20, UI.METAL, "Bold"))
	h.add_child(UI.label(str(ShipStats.power(lv)), 30, UI.YELLOW, "Black"))
	h.add_child(UI.label("·  nível médio %s" % ("%.1f" % avg).replace(".", ","), 19, UI.METAL, "Bold"))
	add_child(pill)
	var ab := UI.button("Atributos", "secondary", 20, 54)
	UI.place(ab, Vector2(1, 0), Vector2(-160, 206), Vector2(144, 54))
	ab.pressed.connect(_stats_modal)
	add_child(ab)


func anchor_screen_pos(cat: String) -> Vector2:
	var w: Vector3 = main.car.global_transform * (ANCHORS[cat] as Vector3)
	if main.cam.is_position_behind(w):
		return Vector2(-999, -999)
	return main.cam.unproject_position(w) - Vector2(0, main.safe.x)


# ───────────────────────── peças instaladas ─────────────────────────

## Etiqueta de nível: pastilha na cor do nível com o número.
func _level_pill(lv: int, col: Color, fs := 22) -> Control:
	var pc := PanelContainer.new()
	var st := UI.box(col.darkened(0.12), 13, Color(1, 1, 1, 0.55), 2, 0)
	st.content_margin_left = 9
	st.content_margin_right = 9
	pc.add_theme_stylebox_override("panel", st)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.label(str(lv), fs, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	l.custom_minimum_size.x = 16
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(col.darkened(0.75), 0.9))
	pc.add_child(l)
	return pc


func _tile(cat: String) -> Control:
	var pr := p()
	var lv := int(PartInventory.find(pr, int(pr.equipped[cat])).level)
	var col := tier_color(lv)
	var r := tile_rect(cat)
	var sel := PartInventory.find(pr, selected)
	var target: bool = not sel.is_empty() and sel.cat == cat
	var focus := inspecting == cat
	var b := CalloutButton.new()
	b.screen = self
	b.cat = cat
	b.focus_mode = Control.FOCUS_NONE
	UI.place(b, Vector2.ZERO, r.position, r.size)
	var bg := col.darkened(0.55).lerp(Color("18245a"), 0.5)
	bg.a = 0.95
	var edge := UI.YELLOW if target else (Color.WHITE if focus else col.lightened(0.1))
	var st := SkinBox.make(bg, 22, edge, 4 if (target or focus) else 2, 6.0, 5.0, 0.12, 5)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st.tinted(bg.lightened(0.12), true))
	UI.press_fx(b)
	var halo := TextureRect.new()
	halo.texture = load("res://assets/textures/glow.png")
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.modulate = Color(col.lightened(0.25), 0.55)
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(halo, Vector2.ZERO, Vector2(4, -18), Vector2(124, 124))
	b.add_child(halo)
	var ic := MenuIcon.new().part(cat, lv)
	UI.place(ic, Vector2.ZERO, Vector2(18, -14), Vector2(96, 96))
	ic.pivot_offset = Vector2(48, 48)
	b.add_child(ic)
	var pill := _level_pill(lv, col)
	UI.place(pill, Vector2.ZERO, Vector2(8, 8), Vector2(0, 30))
	b.add_child(pill)
	var nl := UI.label(ShipStats.CAT_NAMES[cat], 20, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(nl, Vector2.ZERO, Vector2(0, 80), Vector2(r.size.x, 28))
	b.add_child(nl)
	var bl := UI.label("+%s%%" % _pct(ShipStats.part_bonus(cat, lv)), 21, col.lightened(0.45), "Black", HORIZONTAL_ALIGNMENT_CENTER)
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(bl, Vector2.ZERO, Vector2(0, 105), Vector2(r.size.x, 28))
	b.add_child(bl)
	b.pressed.connect(func(): _on_tile(cat))
	if _fresh_cats.has(cat):
		_bounce(b, col)
		_float_text(Vector2(clampf(r.get_center().x, 180.0, 540.0), r.position.y - 20.0), String(_fresh_cats[cat]), col.lightened(0.35))
	elif target or focus:
		var tw := ic.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		tw.tween_property(ic, "scale", Vector2(1.1, 1.1), 0.45)
		tw.tween_property(ic, "scale", Vector2.ONE, 0.45)
	return b


static func _pct(v: float) -> String:
	return ("%.1f" % v).replace(".", ",") if v < 10.0 else str(int(round(v)))


func _on_tile(cat: String) -> void:
	var pr := p()
	var sel := PartInventory.find(pr, selected)
	if not sel.is_empty() and sel.cat == cat:
		drop_on_slot(selected, int(pr.equipped[cat]))
		return
	_inspect("" if inspecting == cat else cat)


## Leva a câmera até a peça e abre a ficha dela embaixo ("" volta à visão geral).
func _inspect(cat: String) -> void:
	Audio.play("click", -6.0)
	selected = -1
	inspecting = cat
	main.focus_part(cat)
	refresh()


func _equipped_panel(cat: String) -> void:
	var pr := p()
	var lv := int(PartInventory.find(pr, int(pr.equipped[cat])).level)
	var v := _sheet(cat, lv, "Instalada · %s" % DESC[cat], UI.METAL)
	var row := UI.hbox(10)
	row.add_child(_bonus_box("Agora", lv, cat, false))
	var ar := UI.label("›", 40, UI.MUTED, "Black")
	ar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if lv < ShipStats.MAX_LEVEL:
		row.add_child(ar)
		row.add_child(_bonus_box("Nível %d" % (lv + 1), lv + 1, cat, true))
	v.add_child(row)
	var tip := "Nível máximo!" if lv >= ShipStats.MAX_LEVEL else "Junte outra peça %s nível %d para evoluir." % [ShipStats.CAT_NAMES[cat], lv]
	v.add_child(UI.label(tip, 18, UI.MUTED, "SemiBold"))


func _bonus_box(title: String, lv: int, cat: String, next: bool) -> Control:
	var col := tier_color(lv)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UI.box(Color(col.darkened(0.6), 0.85), 16, Color(col, 0.8 if next else 0.4), 2, 8))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UI.hbox(10)
	pc.add_child(h)
	var ic := MenuIcon.new().part(cat, lv)
	ic.custom_minimum_size = Vector2(46, 46)
	h.add_child(ic)
	var tv := UI.vbox(-4)
	tv.add_child(UI.label(title, 17, UI.METAL, "Bold"))
	tv.add_child(UI.label("+%s%% %s" % [_pct(ShipStats.part_bonus(cat, lv)), ShipStats.BONUS_NAMES[cat].to_lower()], 22, UI.GREEN if next else Color.WHITE, "Black"))
	h.add_child(tv)
	return pc


## Ficha da barra inferior: moldura na cor do nível, ícone grande, título, frase e fechar.
func _sheet(cat: String, lv: int, sub: String, sub_col: Color) -> VBoxContainer:
	var col := tier_color(lv)
	var pnl := UI.panel(Color(0.05, 0.07, 0.17, 0.98), 24, col, 3, 14)
	pnl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pnl.offset_left = 14
	pnl.offset_right = -14
	pnl.offset_bottom = -10
	bottom.add_child(pnl)
	var v := UI.vbox(8)
	pnl.add_child(v)
	var h := UI.hbox(12)
	var ic := MenuIcon.new().part(cat, lv)
	ic.custom_minimum_size = Vector2(66, 66)
	h.add_child(ic)
	var tv := UI.vbox(-2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label("%s nível %d" % [ShipStats.CAT_NAMES[cat], lv], 28, Color.WHITE, "Black"))
	tv.add_child(UI.label(sub, 19, sub_col, "Bold"))
	h.add_child(tv)
	var x := UI.button("✕", "ghost", 24, 52)
	x.custom_minimum_size.x = 56
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	x.pressed.connect(func():
		selected = -1
		_inspect(""))
	h.add_child(x)
	v.add_child(h)
	pnl.modulate.a = 0.0
	pnl.create_tween().tween_property(pnl, "modulate:a", 1.0, 0.16)
	return v


# ───────────────────────── inventário ─────────────────────────

func _inv_header(v: VBoxContainer) -> void:
	var pr := p()
	var h := UI.hbox(10)
	var full := Economy.inv_full(pr)
	h.add_child(UI.label("Inventário %d/%d" % [Economy.inv_count(pr), Economy.inv_slots(pr)], 26, Color("ff7070") if full else Color.WHITE, "Black"))
	h.add_child(UI.spacer())
	if Economy.inv_slots(pr) < Economy.INV_MAX_SLOTS:
		var eb := UI.button("", "secondary", 20, 56)
		eb.custom_minimum_size.x = 150
		var eh := UI.hbox(4)
		eh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		eh.alignment = BoxContainer.ALIGNMENT_CENTER
		eh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eh.add_child(UI.label("+5 vagas", 20, Color.WHITE, "Bold"))
		var chip := UI.currency_chip("diamonds", Economy.INV_EXPAND_COST, 18)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for ch in chip.get_children():
			ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eh.add_child(chip)
		eb.add_child(eh)
		eb.pressed.connect(func():
			confirm("Aumentar o inventário em 5 vagas por %d diamantes?" % Economy.INV_EXPAND_COST, func():
				if Economy.expand_inventory(p()):
					_changed("Inventário ampliado!")
				else:
					toast("Diamantes insuficientes.", "bad")
					Audio.play("error"), "AMPLIAR"))
		h.add_child(eb)
	v.add_child(h)


func _inv_parts() -> Array:
	var pr := p()
	var out: Array = []
	for part in pr.parts:
		if not PartInventory.is_equipped(pr, int(part.uid)):
			out.append(part)
	var order := {}
	for i in ShipStats.CATS.size():
		order[ShipStats.CATS[i]] = i
	out.sort_custom(func(a, b):
		if a.cat != b.cat:
			return int(order[a.cat]) < int(order[b.cat])
		if int(a.level) != int(b.level):
			return int(a.level) > int(b.level)
		return int(a.uid) < int(b.uid))
	return out


func _grid(v: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if main.root_ui.size.x > 740.0 else Control.SIZE_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var parts := _inv_parts()
	var slots := maxi(Economy.inv_slots(p()), parts.size())
	for i in slots:
		if i < parts.size():
			grid.add_child(_slot(parts[i]))
		else:
			var e := Panel.new()
			e.custom_minimum_size = Vector2(126, 126)
			e.add_theme_stylebox_override("panel", UI.box(Color(0.07, 0.10, 0.20, 0.75), 20, Color(0.4, 0.55, 0.9, 0.16), 2, 0))
			e.mouse_filter = Control.MOUSE_FILTER_IGNORE
			grid.add_child(e)
	if parts.is_empty():
		var tip := UI.label("Corra para juntar Moedas e sortear sua primeira peça. Duas iguais se fundem em uma melhor.", 20, UI.MUTED, "SemiBold")
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(tip)
	v.add_child(grid)


func upgrade_hint(part: Dictionary) -> bool:
	var pr := p()
	var eq := PartInventory.find(pr, int(pr.equipped[part.cat]))
	if int(part.level) > int(eq.level):
		return true
	if int(part.level) >= ShipStats.MAX_LEVEL:
		return false
	for o in pr.parts:
		if int(o.uid) != int(part.uid) and o.cat == part.cat and int(o.level) == int(part.level):
			return true
	return false


func _slot(part: Dictionary) -> Control:
	var uid := int(part.uid)
	var lv := int(part.level)
	var col := tier_color(lv)
	var sel := PartInventory.find(p(), selected)
	var is_sel := selected == uid
	var mergeable := not sel.is_empty() and not is_sel and PartInventory.merge_error(p(), selected, uid) == ""
	var b := PartSlot.new()
	b.screen = self
	b.uid = uid
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(126, 126)
	var bg := col.darkened(0.55).lerp(Color("18245a"), 0.5)
	bg.a = 0.97
	var st := SkinBox.make(bg, 20, UI.YELLOW if (is_sel or mergeable) else col.darkened(0.15), 4 if is_sel else (3 if mergeable else 2), 6.0, 5.0, 0.1, 4)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st.tinted(bg.lightened(0.12), true))
	UI.press_fx(b)
	var ic := MenuIcon.new().part(String(part.cat), lv)
	UI.place(ic, Vector2.ZERO, Vector2(20, 10), Vector2(86, 86))
	b.add_child(ic)
	var pill := _level_pill(lv, col, 20)
	UI.place(pill, Vector2.ZERO, Vector2(7, 7), Vector2(0, 28))
	b.add_child(pill)
	var cl := UI.label(ShipStats.CAT_NAMES[part.cat], 17, Color("dbe4f7"), "Bold", HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(cl, Vector2.ZERO, Vector2(0, 94), Vector2(126, 26))
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(cl)
	if upgrade_hint(part):
		var badge := Badge.new()
		UI.place(badge, Vector2.ZERO, Vector2(90, 6), Vector2(30, 30))
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(badge)
	if mergeable:
		var tw := b.create_tween().set_loops()
		tw.tween_property(b, "modulate", Color(1.3, 1.3, 1.05), 0.4)
		tw.tween_property(b, "modulate", Color.WHITE, 0.4)
	b.pressed.connect(func(): _on_slot(uid))
	if _fresh_uids.has(uid):
		_bounce(b, col)
	return b


## Destaque rápido no lugar (substitui os pop-ups): a peça salta e brilha na cor do nível.
func _bounce(c: Control, col: Color) -> void:
	c.pivot_offset = c.custom_minimum_size * 0.5 if c.size == Vector2.ZERO else c.size * 0.5
	c.scale = Vector2(0.55, 0.55)
	c.modulate = Color(1.0 + col.r, 1.0 + col.g, 1.0 + col.b) * 1.0
	var tw := c.create_tween().set_parallel(true)
	tw.tween_property(c, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate", Color.WHITE, 0.7).set_delay(0.1)


## Texto curto que sobe e some (ex.: "+3,2% velocidade") — não bloqueia nada.
func _float_text(pos: Vector2, text: String, col: Color) -> void:
	var l := UI.label(text, 26, col, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.08, 0.9))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(l, Vector2.ZERO, pos - Vector2(170, 30), Vector2(340, 36))
	add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 46, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.85)
	tw.chain().tween_callback(l.queue_free)


func _on_slot(uid: int) -> void:
	Audio.play("click", -6.0)
	if selected == uid:
		selected = -1
	elif selected >= 0 and PartInventory.merge_error(p(), selected, uid) == "":
		var a := selected
		selected = -1
		_do_merge(a, uid)
		return
	else:
		selected = uid
	inspecting = ""
	main.focus_part(String(PartInventory.find(p(), selected).cat) if selected >= 0 else "")
	refresh()


## Arrastar/tocar uma peça sobre outra (ou sobre a instalada).
func drop_on_slot(from_uid: int, to_uid: int) -> void:
	var pr := p()
	var a := PartInventory.find(pr, from_uid)
	var b := PartInventory.find(pr, to_uid)
	if a.is_empty() or b.is_empty() or from_uid == to_uid:
		return
	selected = -1
	if PartInventory.merge_error(pr, from_uid, to_uid) == "":
		_do_merge(from_uid, to_uid)
	elif a.cat == b.cat and PartInventory.is_equipped(pr, to_uid):
		_equip(from_uid)
	else:
		toast(PartInventory.merge_error(pr, from_uid, to_uid), "warn")
		Audio.play("error")
		refresh()


func _equip(uid: int) -> void:
	var pr := p()
	var part := PartInventory.find(pr, uid)
	var old := PartInventory.find(pr, int(pr.equipped[part.cat]))
	PartInventory.equip(pr, uid)
	selected = -1
	Audio.play("reward", -6.0)
	_install_fx(String(part.cat), int(part.level))
	var d := ShipStats.part_bonus(part.cat, int(part.level)) - ShipStats.part_bonus(part.cat, int(old.level))
	_fresh_cats[part.cat] = "%s%s%% %s" % ["+" if d >= 0.0 else "−", _pct(absf(d)), ShipStats.BONUS_NAMES[part.cat].to_lower()]
	_fresh_uids[int(old.uid)] = true
	_changed("")


# ───────────────────────── barra inferior ─────────────────────────

func _draw_bar() -> void:
	var pr := p()
	var v := UI.vbox(10)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 20
	v.offset_right = -20
	v.offset_bottom = -12
	v.offset_top = 8
	bottom.add_child(v)
	var h := UI.hbox(12)
	var cost := Economy.draw_cost(pr)
	var can := int(pr.currencies.credits) >= cost and not Economy.inv_full(pr)
	var db := UI.button("", "primary" if can else "disabled", 30, 98)
	db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var dv := UI.vbox(0)
	dv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dv.alignment = BoxContainer.ALIGNMENT_CENTER
	dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := Color("2b1a04")
	var t := UI.label("Sortear peça", 34, ink if can else Color("98a2bd"), "Black", HORIZONTAL_ALIGNMENT_CENTER)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_child(t)
	var ch := UI.currency_chip("credits", cost, 22)
	ch.alignment = BoxContainer.ALIGNMENT_CENTER
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in ch.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if c is Label:
			c.add_theme_color_override("font_color", Color("5a3a08") if can else Color("98a2bd"))
	dv.add_child(ch)
	db.add_child(dv)
	db.pressed.connect(_do_draw)
	draw_btn = db
	h.add_child(db)
	var crate_ok := int(pr.currencies.diamonds) >= Economy.CHOICE_COST and not Economy.inv_full(pr)
	var cb := UI.button("", "secondary" if crate_ok else "disabled", 22, 98)
	cb.custom_minimum_size.x = 190
	var cv := UI.vbox(2)
	cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ct := UI.label("Escolher peça", 23, Color.WHITE if crate_ok else Color("8a93ad"), "Black", HORIZONTAL_ALIGNMENT_CENTER)
	ct.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(ct)
	var cc := UI.currency_chip("diamonds", Economy.CHOICE_COST, 20)
	cc.alignment = BoxContainer.ALIGNMENT_CENTER
	for c in cc.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(cc)
	cb.add_child(cv)
	cb.pressed.connect(_choice_modal)
	h.add_child(cb)
	v.add_child(h)
	var d: Dictionary = pr.get("draw", {"level": 1, "count": 0})
	var dl := int(d.get("level", 1))
	var row := UI.hbox(10)
	var sl := RichTextLabel.new()
	sl.bbcode_enabled = true
	sl.fit_content = true
	sl.scroll_active = false
	sl.autowrap_mode = TextServer.AUTOWRAP_OFF
	sl.add_theme_font_override("normal_font", UI.font("Bold"))
	sl.add_theme_font_size_override("normal_font_size", 22)
	sl.text = "[color=#93a2c2]Sorteio Nv[/color] [color=#ffd23a]%d[/color]" % dl
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sl)
	var need := Economy.draws_to_next(dl)
	var rest := UI.label("nível máximo" if dl >= Economy.DRAW_MAX_LEVEL else "%d sorteios para o próximo nível" % (need - int(d.get("count", 0))), 19, UI.MUTED, "SemiBold")
	rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rest.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(rest)
	var pb := UI.button("Probabilidades", "secondary", 19, 46)
	pb.custom_minimum_size.x = 170
	pb.pressed.connect(_odds_modal)
	row.add_child(pb)
	v.add_child(row)
	var frac := 1.0 if dl >= Economy.DRAW_MAX_LEVEL else float(d.get("count", 0)) / float(need)
	v.add_child(UI.bar(frac, UI.YELLOW, 8))
	if _draw_up:
		sl.pivot_offset = Vector2(60, 14)
		_bounce(sl, UI.YELLOW)
		_float_text(Vector2(size.x * 0.5 if size.x > 0 else 360.0, (size.y if size.y > 0 else 1280.0) - 214.0 - Dock.H), "Sorteio Nv %d! Mais chance de peças fortes" % dl, UI.YELLOW)


func _part_actions() -> void:
	var pr := p()
	var part := PartInventory.find(pr, selected)
	var cat: String = part.cat
	var lv := int(part.level)
	var eq := PartInventory.find(pr, int(pr.equipped[cat]))
	var diff := ShipStats.part_bonus(cat, lv) - ShipStats.part_bonus(cat, int(eq.level))
	var cmp := "igual à equipada"
	var ccol := UI.MUTED
	if lv != int(eq.level):
		cmp = "%s %s%s%% vs equipada (nv %d)" % [ShipStats.BONUS_NAMES[cat], "+" if diff > 0 else "−", _pct(absf(diff)), int(eq.level)]
		ccol = UI.GREEN if diff > 0 else Color("ff7070")
	var v := _sheet(cat, lv, cmp, ccol)
	var acts := UI.hbox(10)
	var partner := -1
	for o in pr.parts:
		if int(o.uid) != selected and PartInventory.merge_error(pr, selected, int(o.uid)) == "":
			partner = int(o.uid)
			if PartInventory.is_equipped(pr, partner):
				break
	var mb := UI.button("Fundir", "gold" if partner >= 0 else "disabled", 24, 66)
	mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mb.pressed.connect(func():
		if partner < 0:
			toast("Precisa de outra peça %s nível %d." % [ShipStats.CAT_NAMES[cat], lv], "warn")
			return
		var a := selected
		selected = -1
		_do_merge(a, partner))
	acts.add_child(mb)
	var eb := UI.button("Equipar", "primary" if lv > int(eq.level) else "secondary", 24, 66)
	eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sid := selected
	eb.pressed.connect(func(): _equip(sid))
	acts.add_child(eb)
	var val := PartInventory.sell_value(lv)
	var sb := UI.button("Vender %s" % UI.fmt_int(val), "ghost", 22, 66)
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb.pressed.connect(func():
		confirm("Vender %s nível %d por %s moedas?" % [ShipStats.CAT_NAMES[cat], lv, UI.fmt_int(val)], func():
			PartInventory.sell(p(), sid)
			selected = -1
			Audio.play("reward", -6.0, 1.3)
			_changed("Peça vendida."), "VENDER"))
	acts.add_child(sb)
	v.add_child(acts)
	v.add_child(UI.label("Toque numa peça igual para fundir ou na peça instalada para equipar.", 17, UI.MUTED, "SemiBold"))
	for l in v.get_children():
		if l is Label:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


# ───────────────────────── ações ─────────────────────────

func _changed(msg: String) -> void:
	Save.mark_dirty()
	Events.currencies_changed.emit()
	main._refresh_car()
	if msg != "":
		toast(msg, "good")
	refresh()


func _do_draw() -> void:
	var pr := p()
	if Economy.inv_full(pr):
		toast("Inventário cheio: funda, equipe ou venda peças.", "warn")
		Audio.play("error")
		return
	var got := Economy.draw_part(pr)
	if got.is_empty():
		toast("Moedas insuficientes.", "bad")
		Audio.play("error")
		return
	Save.save_now()
	_got_part(got)


## Peça à escolha: as cinco categorias com o nível que a peça terá. Paga-se só depois de ver
## exatamente o que vem (nada comprado com diamantes é sorteado).
func _choice_modal() -> void:
	var pr := p()
	if Economy.inv_full(pr):
		toast("Inventário cheio: funda, equipe ou venda peças.", "warn")
		Audio.play("error")
		return
	var layer := _modal()
	var pnl: PanelContainer = layer.get_meta("panel")
	var v := UI.vbox(14)
	pnl.add_child(v)
	var lv := Economy.kit_level(pr)
	v.add_child(UI.label("Escolha sua peça", 32, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label("Nível %d · você leva exatamente a que tocar" % lv, 20, UI.MUTED, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER))
	var can := int(pr.currencies.diamonds) >= Economy.CHOICE_COST
	var levels := _levels()
	for cat: String in ShipStats.CATS:
		var b := UI.button("", "secondary", 24, 92)
		var h := UI.hbox(14)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 18
		h.offset_right = -18
		h.offset_bottom = -6
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := MenuIcon.new().part(cat, lv)
		ic.custom_minimum_size = Vector2(70, 70)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var tv := UI.vbox(0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_child(UI.label("%s nível %d" % [ShipStats.CAT_NAMES[cat], lv], 25, Color.WHITE, "Black"))
		var cur := int(levels[cat])
		var note := "igual à instalada: dá para fundir" if cur == lv else ("melhor que a instalada (nv %d)" % cur if cur < lv else "a instalada é nv %d" % cur)
		tv.add_child(UI.label(note, 18, UI.GREEN if cur <= lv else UI.MUTED, "Bold"))
		h.add_child(tv)
		var pc := UI.currency_chip("diamonds", Economy.CHOICE_COST, 24)
		pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pc.modulate = Color.WHITE if can else Color(1, 1, 1, 0.55)
		h.add_child(pc)
		for c in h.find_children("*", "Control", true, false):
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		b.pressed.connect(func():
			var got := Economy.buy_choice(pr, cat)
			if got.is_empty():
				toast("Diamantes insuficientes.", "bad")
				Audio.play("error")
				return
			Save.save_now()
			layer.queue_free()
			_got_part(got))
		v.add_child(b)
	var no := UI.button("FECHAR", "ghost", 24, 70)
	no.pressed.connect(layer.queue_free)
	v.add_child(no)
	UI.pop(pnl)


## Peça nova: sem pop-up — ela salta direto no inventário; subir o nível do sorteio faz a
## barra de sorteio brilhar.
func _got_part(got: Dictionary) -> void:
	Audio.play("reward", -4.0)
	_fresh_uids[int(got.uid)] = true
	if bool(got.get("level_up", false)):
		_draw_up = true
		Audio.play("win", -8.0)
	_changed("")
	main.coach_later(0.5)


func _odds_row(name: String, pct: float, delta: float) -> Control:
	var up := delta > 0.0005
	var pnl := UI.panel(Color("17472f") if up else Color(1, 1, 1, 0.06), 14, Color(0, 0, 0, 0), 0, 12)
	var h := UI.hbox(10)
	pnl.add_child(h)
	var n := UI.label(name, 26, UI.GREEN if up else UI.TEXT, "Bold")
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n)
	h.add_child(UI.label("%d%%" % int(round(pct * 100.0)), 30, UI.GREEN if up else Color.WHITE, "Black"))
	if absf(delta) > 0.0005:
		var dl := UI.label(("▲ +%dp" if up else "▼ %dp") % int(round(delta * 100.0)), 22, UI.GREEN if up else Color("ff7070"), "Bold", HORIZONTAL_ALIGNMENT_RIGHT)
		dl.custom_minimum_size.x = 110
		h.add_child(dl)
	return pnl


func _odds_modal() -> void:
	var pr := p()
	var dl := int(pr.get("draw", {}).get("level", 1))
	var layer := _modal()
	var pnl: PanelContainer = layer.get_meta("panel")
	var v := UI.vbox(12)
	pnl.add_child(v)
	v.add_child(UI.label("Probabilidades — Sorteio Nv %d" % dl, 30, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	var base := Economy.draw_base(pr)
	var o := Economy.draw_odds(dl)
	for i in 3:
		if o[i] > 0.0:
			v.add_child(_odds_row("Nível %d" % mini(base + i, ShipStats.MAX_LEVEL - 1), o[i], 0.0))
	var t := UI.label("Categoria: Propulsor, Casco, Asas, Escudo ou Reator — 20%% cada.\nO nível base sobe conforme você avança nas ligas. Cada sorteio conta para o próximo nível de sorteio (máx. %d)." % Economy.DRAW_MAX_LEVEL, 20, UI.MUTED, "SemiBold")
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var ok := UI.button("OK", "secondary", 26, 76)
	ok.pressed.connect(layer.queue_free)
	v.add_child(ok)
	UI.pop(pnl)


func _stats_modal() -> void:
	var layer := _modal()
	var pnl: PanelContainer = layer.get_meta("panel")
	var vv := UI.vbox(10)
	pnl.add_child(vv)
	var head := UI.hbox()
	head.add_child(UI.label("ATRIBUTOS", 28, Color.WHITE, "Black"))
	head.add_child(UI.spacer())
	var ph := ShipStats.physics(_levels())
	head.add_child(UI.label("%d km/h máx." % int(ph.v_top * 3.6), 24, UI.ORANGE, "Bold"))
	vv.add_child(head)
	var s := ShipStats.stats(_levels())
	for k in ["top", "accel", "grip", "stability", "control", "downforce", "durability"]:
		var lh := UI.hbox()
		lh.add_child(UI.label(ShipStats.STAT_NAMES[k], 22, UI.METAL, "SemiBold"))
		lh.add_child(UI.spacer())
		lh.add_child(UI.label(str(int(round(s[k]))), 22, Color.WHITE, "Bold"))
		vv.add_child(lh)
		vv.add_child(UI.bar(s[k] / 94.0, UI.ORANGE, 8))
	var ok := UI.button("OK", "secondary", 26, 76)
	ok.pressed.connect(layer.queue_free)
	vv.add_child(ok)
	UI.pop(pnl)


func _modal(border := UI.LINE) -> Control:
	var layer := modal_layer()
	var pnl := UI.panel(UI.PANEL2, 24, border, 3, 26)
	UI.place(pnl, Vector2(0.5, 0.5), Vector2(-310, -330), Vector2(620, 0))
	pnl.custom_minimum_size = Vector2(620, 0)
	layer.add_child(pnl)
	layer.set_meta("panel", pnl)
	return layer


func _history(v: VBoxContainer) -> void:
	var hist: Array = p().merge_history
	if hist.is_empty():
		return
	var pnl := UI.panel(UI.PANEL, 16, UI.LINE, 1, 16)
	var vv := UI.vbox(4)
	pnl.add_child(vv)
	vv.add_child(UI.label("HISTÓRICO DE FUSÕES", 20, UI.MUTED, "Black"))
	for i in mini(5, hist.size()):
		var e: Dictionary = hist[i]
		vv.add_child(UI.label("%s  %d + %d → %d   ·   %s" % [ShipStats.CAT_NAMES[e.cat], int(e.from), int(e.from), int(e.to), Time.get_datetime_string_from_unix_time(int(e.ts)).replace("T", " ").substr(0, 16)], 18, UI.METAL, "SemiBold"))
	v.add_child(pnl)


func _do_merge(a: int, b: int) -> void:
	var pr := p()
	var r := PartInventory.merge(pr, a, b, int(Time.get_unix_time_from_system()))
	if not r.ok:
		toast(r.error, "bad")
		return
	selected = -1
	Save.save_now()
	Events.part_merged.emit(r.cat, r.to)
	Audio.play("merge", 0.0, 1.0, 0.0)
	if PartInventory.is_equipped(pr, int(r.uid)):
		_install_fx(String(r.cat), int(r.to))
		var d := ShipStats.part_bonus(r.cat, int(r.to)) - ShipStats.part_bonus(r.cat, int(r.from))
		_fresh_cats[r.cat] = "+%s%% %s" % [_pct(d), ShipStats.BONUS_NAMES[r.cat].to_lower()]
	else:
		_fresh_uids[int(r.uid)] = true
		main.focus_part("")
		main.hangar.root.cheer()
	_changed("")


## Peça nova na nave: a câmera vai até ela, o braço solda, o aro varre e a equipe comemora.
func _install_fx(cat: String, lv: int) -> void:
	inspecting = ""
	var col := tier_color(lv)
	main.focus_part(cat, 2.9)
	main.car.flash(col, 1.8)
	main.hangar.root.work(main.part_point(ANCHORS[cat]), col)


# ───────────────────────── widgets ─────────────────────────

## Peça do inventário: toque seleciona; arrastar sobre outra igual funde.
class PartSlot extends Button:
	var screen
	var uid := -1

	func _get_drag_data(_pos: Vector2) -> Variant:
		var prev := duplicate(0) as Control
		prev.modulate.a = 0.85
		prev.size = size
		var holder := Control.new()
		holder.add_child(prev)
		prev.position = -size * 0.5
		set_drag_preview(holder)
		return {"part_uid": uid}

	func _can_drop_data(_pos: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("part_uid") and int(data.part_uid) != uid

	func _drop_data(_pos: Vector2, data: Variant) -> void:
		screen.drop_on_slot(int(data.part_uid), uid)


## Peça instalada: aceita peças arrastadas (equipar ou fundir).
class CalloutButton extends Button:
	var screen
	var cat := ""

	func _can_drop_data(_pos: Vector2, data: Variant) -> bool:
		if not (data is Dictionary and data.has("part_uid")):
			return false
		var part: Dictionary = PartInventory.find(Save.profile, int(data.part_uid))
		return not part.is_empty() and part.cat == cat

	func _drop_data(_pos: Vector2, data: Variant) -> void:
		screen.drop_on_slot(int(data.part_uid), int(Save.profile.equipped[cat]))


class Badge extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color("2ed47a"))
		draw_arc(c, r, 0, TAU, 20, Color(0, 0, 0, 0.35), 2.0, true)
		var w := r * 0.22
		draw_line(c + Vector2(0, r * 0.55), c + Vector2(0, -r * 0.5), Color.WHITE, w * 1.4, true)
		draw_line(c + Vector2(-r * 0.42, -r * 0.08), c + Vector2(0, -r * 0.55), Color.WHITE, w * 1.4, true)
		draw_line(c + Vector2(r * 0.42, -r * 0.08), c + Vector2(0, -r * 0.55), Color.WHITE, w * 1.4, true)
