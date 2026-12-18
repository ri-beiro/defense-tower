extends Screen
## Hangar: nave 3D numa plataforma holográfica com etiquetas das 5 peças equipadas (ligadas à
## nave por linhas), inventário em grade, fusão (toque em duas peças iguais ou arraste uma sobre
## a outra), equipar (toque na peça e depois na etiqueta, ou arraste até ela), venda,
## e sorteio de peças com nível de sorteio que melhora as chances.

const TIER_COLS: Array[Color] = [Color("9aa3b5"), Color("3d9bff"), Color("2ed47a"), Color("b46bff"), Color("ffb020")]
## Onde cada etiqueta fica na tela e o ponto da nave (espaço local) para onde a linha aponta.
const CALLOUTS := {
	"thruster": {"rect": Rect2(20, 200, 300, 92), "anchor": Vector3(0.0, 0.95, 1.65)},
	"wings": {"rect": Rect2(400, 200, 300, 92), "anchor": Vector3(1.15, 0.85, 0.35)},
	"hull": {"rect": Rect2(12, 498, 224, 92), "anchor": Vector3(-0.35, 1.0, -0.6)},
	"shield": {"rect": Rect2(248, 498, 224, 92), "anchor": Vector3(0.0, 1.25, -1.2)},
	"reactor": {"rect": Rect2(484, 498, 224, 92), "anchor": Vector3(0.0, 1.3, 0.55)},
}

var selected := -1
var extra := 0.0          ## altura extra da janela 3D em telas mais altas que 720×1280
var lines: Control
var bottom: Control
var _callout_nodes := {}


static func tier_color(level: int) -> Color:
	return TIER_COLS[ShipStats.visual_tier(level)]


## Retângulo da etiqueta já ajustado à altura da tela (a fileira de baixo desce em telas altas).
func callout_rect(cat: String) -> Rect2:
	var r: Rect2 = CALLOUTS[cat].rect
	if r.position.y > 400.0:
		r.position.y += extra
	return r


func build() -> void:
	var vis_h := get_viewport().get_visible_rect().size.y if get_viewport() else 1280.0
	extra = clampf((vis_h - 1280.0) * 0.75, 0.0, 420.0)
	# a nave fica centrada na janela entre as duas fileiras de etiquetas
	main.screen_focus_y = (292.0 + 498.0 + extra) * 0.5 + 6.0
	var drag := Control.new()
	UI.place(drag, Vector2(0, 0), Vector2(0, 190), Vector2(720, 410 + extra))
	drag.gui_input.connect(func(ev): main.showroom_input(ev))
	add_child(drag)
	var shade := Panel.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.offset_top = 596 + extra
	var sst := UI.box(Color(0.03, 0.05, 0.11, 0.94), 0, Color(0.2, 0.85, 1.0, 0.5), 0, 0)
	sst.border_width_top = 2
	shade.add_theme_stylebox_override("panel", sst)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	lines = LinesOverlay.new()
	lines.screen = self
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lines)
	_callout_nodes.clear()
	for c in ShipStats.CATS:
		var co := _callout(c)
		add_child(co)
		_callout_nodes[c] = co
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.offset_top = 604 + extra
	sc.offset_left = 20
	sc.offset_right = -20
	sc.offset_bottom = -212
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var v := UI.vbox(12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	content = v
	_info_row(v)
	_inv_header(v)
	_grid(v)
	_history(v)
	bottom = Control.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -206
	bottom.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(bottom)
	if selected >= 0 and not PartInventory.find(p(), selected).is_empty():
		_part_actions()
	else:
		selected = -1
		_draw_bar()


func _process(_d: float) -> void:
	if lines:
		lines.queue_redraw()


func _levels() -> Dictionary:
	return Profile.equipped_levels(p())


# ───────────────────────── etiquetas das peças equipadas ─────────────────────────

func _callout(cat: String) -> Control:
	var pr := p()
	var eq := PartInventory.find(pr, int(pr.equipped[cat]))
	var lv := int(eq.level)
	var col := tier_color(lv)
	var r: Rect2 = callout_rect(cat)
	var sel := PartInventory.find(pr, selected)
	var target: bool = not sel.is_empty() and sel.cat == cat
	var b := CalloutButton.new()
	b.screen = self
	b.cat = cat
	b.focus_mode = Control.FOCUS_NONE
	UI.place(b, Vector2.ZERO, r.position, r.size)
	var st := UI.box(Color(0.04, 0.07, 0.15, 0.86), 18, UI.YELLOW if target else col, 3 if target else 2, 10)
	st.shadow_color = Color(col.r, col.g, col.b, 0.35)
	st.shadow_size = 8
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	var ps := st.duplicate()
	ps.bg_color = Color(0.1, 0.14, 0.26, 0.95)
	b.add_theme_stylebox_override("pressed", ps)
	var h := UI.hbox(12)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_right = -8
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ib := PanelContainer.new()
	ib.add_theme_stylebox_override("panel", UI.box(col.darkened(0.7), 14, col, 2, 4))
	ib.custom_minimum_size = Vector2(62, 62)
	ib.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ib.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := MenuIcon.new().setup(cat, col.lightened(0.35))
	ic.custom_minimum_size = Vector2(50, 50)
	ib.add_child(ic)
	h.add_child(ib)
	var tv := UI.vbox(0)
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(tv)
	var nl := RichTextLabel.new()
	nl.bbcode_enabled = true
	nl.fit_content = true
	nl.scroll_active = false
	nl.autowrap_mode = TextServer.AUTOWRAP_OFF
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nl.add_theme_font_override("normal_font", UI.font("Bold"))
	nl.add_theme_font_size_override("normal_font_size", 24 if r.size.x > 250 else 22)
	nl.text = "%s [color=#%s]%d[/color]" % [ShipStats.CAT_NAMES[cat], col.lightened(0.25).to_html(false), lv]
	tv.add_child(nl)
	var bonus := ShipStats.part_bonus(cat, lv)
	var bl := UI.label("+%s%%" % _pct(bonus), 28, Color.WHITE, "Black")
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if r.size.x > 250:
		bl.text += "  " + ShipStats.BONUS_NAMES[cat].to_lower()
		bl.add_theme_font_size_override("font_size", 26)
	tv.add_child(bl)
	b.pressed.connect(func(): _on_callout(cat))
	if target:
		var tw := b.create_tween().set_loops()
		tw.tween_property(b, "modulate", Color(1.25, 1.25, 1.0), 0.45)
		tw.tween_property(b, "modulate", Color.WHITE, 0.45)
	return b


static func _pct(v: float) -> String:
	return ("%.1f" % v).replace(".", ",") if v < 10.0 else str(int(round(v)))


func anchor_screen_pos(cat: String) -> Vector2:
	var car: Node3D = main.car
	var w: Vector3 = car.global_transform * (CALLOUTS[cat].anchor as Vector3)
	if main.cam.is_position_behind(w):
		return Vector2(-1, -1)
	var vp := get_viewport().get_visible_rect().size
	return main.cam.unproject_position(w) * (size / vp) if vp.x > 0 else Vector2.ZERO


func _on_callout(cat: String) -> void:
	var pr := p()
	var sel := PartInventory.find(pr, selected)
	if not sel.is_empty() and sel.cat == cat:
		drop_on_slot(selected, int(pr.equipped[cat]))
		return
	_equipped_info(cat)


func _equipped_info(cat: String) -> void:
	var pr := p()
	var eq := PartInventory.find(pr, int(pr.equipped[cat]))
	var lv := int(eq.level)
	var layer := _modal()
	var pnl: PanelContainer = layer.get_meta("panel")
	var v := UI.vbox(12)
	pnl.add_child(v)
	var h := UI.hbox(16)
	var ic := MenuIcon.new().setup(cat, tier_color(lv).lightened(0.3))
	ic.custom_minimum_size = Vector2(76, 76)
	h.add_child(ic)
	var tv := UI.vbox(2)
	tv.add_child(UI.label("%s nível %d" % [ShipStats.CAT_NAMES[cat], lv], 34, Color.WHITE, "Black"))
	tv.add_child(UI.label("Equipada · visual %d/5" % (ShipStats.visual_tier(lv) + 1), 22, tier_color(lv), "Bold"))
	h.add_child(tv)
	v.add_child(h)
	var desc := {"thruster": "Velocidade máxima e aceleração.", "hull": "Resistência a batidas e estabilidade.", "wings": "Curvas e agilidade nas trocas de faixa.",
		"shield": "Escudo defletor: estabilidade e defesa contra ataques.", "reactor": "Energia: largada turbo mais forte e agilidade."}
	v.add_child(UI.label(desc[cat], 22, UI.MUTED, "SemiBold"))
	v.add_child(UI.label("%s +%s%% em relação ao nível 1." % [ShipStats.BONUS_NAMES[cat], _pct(ShipStats.part_bonus(cat, lv))], 22, UI.TEXT, "Bold"))
	if lv < ShipStats.MAX_LEVEL:
		v.add_child(UI.label("Funda com outra peça nível %d de %s para chegar ao nível %d (+%s%%)." % [lv, ShipStats.CAT_NAMES[cat], lv + 1, _pct(ShipStats.part_bonus(cat, lv + 1))], 21, UI.CYAN, "SemiBold"))
	for l in v.get_children():
		if l is Label:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var ok := UI.button("OK", "secondary", 26, 76)
	ok.pressed.connect(layer.queue_free)
	v.add_child(ok)
	UI.pop(pnl)


# ───────────────────────── informação e inventário ─────────────────────────

func _info_row(v: VBoxContainer) -> void:
	var h := UI.hbox(12)
	var lv := _levels()
	var avg := 0.0
	for c in ShipStats.CATS:
		avg += float(lv[c])
	avg /= ShipStats.CATS.size()
	h.add_child(UI.label("Potência", 22, UI.MUTED, "SemiBold"))
	h.add_child(UI.label(str(ShipStats.power(lv)), 28, UI.YELLOW, "Black"))
	h.add_child(UI.label("  Nível médio", 22, UI.MUTED, "SemiBold"))
	h.add_child(UI.label(("%.1f" % avg).replace(".", ","), 28, Color.WHITE, "Black"))
	h.add_child(UI.spacer())
	var ab := UI.button("Atributos", "secondary", 22, 60)
	ab.custom_minimum_size.x = 150
	ab.pressed.connect(_stats_modal)
	h.add_child(ab)
	v.add_child(h)


func _inv_header(v: VBoxContainer) -> void:
	var pr := p()
	var h := UI.hbox(10)
	var full := Economy.inv_full(pr)
	h.add_child(UI.label("Inventário %d/%d" % [Economy.inv_count(pr), Economy.inv_slots(pr)], 26, Color("ff7070") if full else Color.WHITE, "Black"))
	h.add_child(UI.spacer())
	var any_pair := false
	for c in ShipStats.CATS:
		if not PartInventory.find_pair(pr, c).is_empty():
			any_pair = true
	var mb := UI.button("Fundir tudo", "gold" if any_pair else "disabled", 21, 56)
	mb.custom_minimum_size.x = 160
	mb.pressed.connect(_merge_all)
	h.add_child(mb)
	if Economy.inv_slots(pr) < Economy.INV_MAX_SLOTS:
		var eb := UI.button("", "secondary", 20, 56)
		eb.custom_minimum_size.x = 150
		var eh := UI.hbox(4)
		eh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		eh.alignment = BoxContainer.ALIGNMENT_CENTER
		eh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eh.add_child(UI.label("+5 vagas", 20, Color.WHITE, "Bold"))
		var chip := UI.currency_chip("materials", Economy.INV_EXPAND_COST, 18)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for ch in chip.get_children():
			ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eh.add_child(chip)
		eb.add_child(eh)
		eb.pressed.connect(func():
			confirm("Aumentar o inventário em 5 vagas por %d materiais?" % Economy.INV_EXPAND_COST, func():
				if Economy.expand_inventory(p()):
					_changed("Inventário ampliado!")
				else:
					toast("Materiais insuficientes.", "bad")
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
			e.add_theme_stylebox_override("panel", UI.box(Color(0.06, 0.09, 0.17, 0.85), 16, UI.LINE, 1, 0))
			e.mouse_filter = Control.MOUSE_FILTER_IGNORE
			grid.add_child(e)
	v.add_child(grid)
	if parts.is_empty():
		v.add_child(UI.label("Inventário vazio. Sorteie peças ou ganhe no pódio para fundir e evoluir a nave.", 20, UI.MUTED, "SemiBold"))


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
	var bg := col.darkened(0.72)
	bg.a = 0.95
	var st := SkinBox.make(bg, 16, UI.YELLOW if (is_sel or mergeable) else col.darkened(0.15), 4 if is_sel else (3 if mergeable else 2), 6.0, 5.0, 0.1, 4)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st.tinted(bg.lightened(0.12), true))
	UI.press_fx(b)
	var ic := MenuIcon.new().setup(String(part.cat), col.lightened(0.3))
	UI.place(ic, Vector2.ZERO, Vector2(28, 22), Vector2(70, 70))
	b.add_child(ic)
	var nl := UI.label(str(lv), 30, col.lightened(0.35), "Black")
	UI.place(nl, Vector2.ZERO, Vector2(10, 2), Vector2(50, 36))
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nl.add_theme_constant_override("outline_size", 6)
	nl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	b.add_child(nl)
	var cl := UI.label(ShipStats.CAT_NAMES[part.cat], 17, UI.METAL, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER)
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
	return b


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
	refresh()


## Arrastar/tocar uma peça sobre outra (ou sobre a etiqueta da equipada).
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
	main.car.flash(UI.CYAN, 1.5)
	Audio.play("reward", -6.0)
	_changed("%s nível %d equipada (a nível %d voltou ao inventário)." % [ShipStats.CAT_NAMES[part.cat], int(part.level), int(old.level)])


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
	var t := UI.label("Sortear peça", 34, Color.WHITE if can else Color("8a93ad"), "Black", HORIZONTAL_ALIGNMENT_CENTER)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if can:
		t.add_theme_color_override("font_outline_color", UI.YELLOW.darkened(0.62))
		t.add_theme_constant_override("outline_size", 8)
	dv.add_child(t)
	var ch := UI.currency_chip("credits", cost, 22)
	ch.alignment = BoxContainer.ALIGNMENT_CENTER
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in ch.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if c is Label:
			c.add_theme_color_override("font_color", Color.WHITE if can else Color("8a93ad"))
			if can:
				c.add_theme_color_override("font_outline_color", UI.YELLOW.darkened(0.62))
				c.add_theme_constant_override("outline_size", 6)
	dv.add_child(ch)
	db.add_child(dv)
	db.pressed.connect(_do_draw)
	h.add_child(db)
	var crate_ok := int(pr.currencies.fragments) >= Economy.CRATE_COST and not Economy.inv_full(pr)
	var cb := UI.button("", "secondary" if crate_ok else "disabled", 22, 98)
	cb.custom_minimum_size.x = 190
	var cv := UI.vbox(2)
	cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ct := UI.label("Caixa", 24, Color.WHITE if crate_ok else Color("8a93ad"), "Black", HORIZONTAL_ALIGNMENT_CENTER)
	ct.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(ct)
	var cc := UI.currency_chip("fragments", Economy.CRATE_COST, 20)
	cc.alignment = BoxContainer.ALIGNMENT_CENTER
	for c in cc.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(cc)
	cb.add_child(cv)
	cb.pressed.connect(_do_crate)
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


func _part_actions() -> void:
	var pr := p()
	var part := PartInventory.find(pr, selected)
	var cat: String = part.cat
	var lv := int(part.level)
	var eq := PartInventory.find(pr, int(pr.equipped[cat]))
	var pnl := UI.panel(Color(0.05, 0.08, 0.16, 0.97), 20, tier_color(lv), 2, 14)
	pnl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pnl.offset_left = 16
	pnl.offset_right = -16
	pnl.offset_bottom = -14
	bottom.add_child(pnl)
	var v := UI.vbox(10)
	pnl.add_child(v)
	var h := UI.hbox(12)
	var ic := MenuIcon.new().setup(cat, tier_color(lv).lightened(0.3))
	ic.custom_minimum_size = Vector2(56, 56)
	h.add_child(ic)
	var tv := UI.vbox(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label("%s nível %d" % [ShipStats.CAT_NAMES[cat], lv], 28, Color.WHITE, "Black"))
	var diff := ShipStats.part_bonus(cat, lv) - ShipStats.part_bonus(cat, int(eq.level))
	var cmp := "igual à equipada"
	var ccol := UI.MUTED
	if lv != int(eq.level):
		cmp = "%s %s%s%% vs equipada (nv %d)" % [ShipStats.BONUS_NAMES[cat], "+" if diff > 0 else "−", _pct(absf(diff)), int(eq.level)]
		ccol = UI.GREEN if diff > 0 else Color("ff7070")
	tv.add_child(UI.label(cmp, 20, ccol, "Bold"))
	h.add_child(tv)
	var x := UI.button("✕", "ghost", 24, 52)
	x.custom_minimum_size.x = 56
	x.pressed.connect(func():
		selected = -1
		refresh())
	h.add_child(x)
	v.add_child(h)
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
		confirm("Vender %s nível %d por %s créditos?" % [ShipStats.CAT_NAMES[cat], lv, UI.fmt_int(val)], func():
			PartInventory.sell(p(), sid)
			selected = -1
			Audio.play("reward", -6.0, 1.3)
			_changed("Peça vendida."), "VENDER"))
	acts.add_child(sb)
	v.add_child(acts)
	v.add_child(UI.label("Toque numa peça igual para fundir ou na etiqueta da nave para equipar.", 17, UI.MUTED, "SemiBold"))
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
		toast("Créditos insuficientes.", "bad")
		Audio.play("error")
		return
	Save.save_now()
	Events.currencies_changed.emit()
	_reveal(got, "Peça sorteada!")


func _do_crate() -> void:
	var pr := p()
	if Economy.inv_full(pr):
		toast("Inventário cheio: funda, equipe ou venda peças.", "warn")
		Audio.play("error")
		return
	var got := Economy.buy_crate(pr)
	if got.is_empty():
		toast("Fragmentos insuficientes.", "bad")
		Audio.play("error")
		return
	Save.save_now()
	Events.currencies_changed.emit()
	_reveal(got, "Caixa aberta!")


## Revela a peça obtida (carta que gira e cresce) e, se for o caso, o novo nível do sorteio.
func _reveal(got: Dictionary, title: String) -> void:
	Audio.play("reward", -2.0)
	var lv := int(got.level)
	var col := tier_color(lv)
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.74)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var rays := Rays.new()
	rays.color = col
	UI.place(rays, Vector2(0.5, 0.5), Vector2(-360, -460), Vector2(720, 720))
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rays)
	var v := UI.vbox(14)
	UI.place(v, Vector2(0.5, 0.5), Vector2(-220, -380), Vector2(440, 0))
	layer.add_child(v)
	v.add_child(UI.label(title, 30, UI.MUTED, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
	var card := PanelContainer.new()
	var st := UI.box(col.darkened(0.7), 26, col, 4, 22)
	st.shadow_color = Color(col.r, col.g, col.b, 0.5)
	st.shadow_size = 26
	card.add_theme_stylebox_override("panel", st)
	card.custom_minimum_size = Vector2(440, 400)
	var cv := UI.vbox(8)
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(cv)
	var ic := MenuIcon.new().setup(String(got.cat), col.lightened(0.35))
	ic.custom_minimum_size = Vector2(170, 170)
	cv.add_child(ic)
	cv.add_child(UI.label(ShipStats.CAT_NAMES[got.cat], 40, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	cv.add_child(UI.label("Nível %d" % lv, 46, col.lightened(0.3), "Black", HORIZONTAL_ALIGNMENT_CENTER))
	var eq := PartInventory.find(p(), int(p().equipped[got.cat]))
	var note := "Melhor que a equipada!" if lv > int(eq.level) else ("Pode fundir com a equipada!" if lv == int(eq.level) else "Guarde para fundir")
	cv.add_child(UI.label(note, 22, UI.GREEN if lv >= int(eq.level) else UI.MUTED, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(card)
	v.add_child(UI.label("Toque para continuar", 22, UI.MUTED, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER))
	card.pivot_offset = Vector2(220, 200)
	card.scale = Vector2(0.05, 0.05)
	card.rotation = -0.6
	var tw := card.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", Vector2.ONE, 0.45)
	tw.tween_property(card, "rotation", 0.0, 0.45)
	var close := func():
		layer.queue_free()
		if bool(got.get("level_up", false)):
			_draw_level_up(int(got.draw_level))
		else:
			_changed("")
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			close.call())
	card.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			close.call())


func _draw_level_up(dl: int) -> void:
	Audio.play("win", -4.0)
	var layer := _modal(UI.GOLD)
	var pnl: PanelContainer = layer.get_meta("panel")
	var v := UI.vbox(14)
	pnl.add_child(v)
	v.add_child(UI.label("Nível de sorteio aumentado!", 26, UI.MUTED, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
	var big := RichTextLabel.new()
	big.bbcode_enabled = true
	big.fit_content = true
	big.scroll_active = false
	big.add_theme_font_override("normal_font", UI.font("Black"))
	big.add_theme_font_size_override("normal_font_size", 72)
	big.text = "[center]Nv %d → [color=#ffd23a]%d[/color][/center]" % [dl - 1, dl]
	v.add_child(big)
	v.add_child(UI.label("Mais chances de peças de nível alto", 24, UI.TEXT, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER))
	var o0 := Economy.draw_odds(dl - 1)
	var o1 := Economy.draw_odds(dl)
	var base := Economy.draw_base(p())
	for i in 3:
		if o1[i] <= 0.0 and o0[i] <= 0.0:
			continue
		v.add_child(_odds_row("Nível %d" % mini(base + i, ShipStats.MAX_LEVEL - 1), o1[i], o1[i] - o0[i]))
	var ok := UI.button("Continuar", "primary", 28, 80)
	ok.pressed.connect(func():
		layer.queue_free()
		_changed(""))
	v.add_child(ok)
	UI.pop(pnl)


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
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var pnl := UI.panel(UI.PANEL2, 24, border, 3, 26)
	UI.place(pnl, Vector2(0.5, 0.5), Vector2(-310, -330), Vector2(620, 0))
	pnl.custom_minimum_size = Vector2(620, 0)
	layer.add_child(pnl)
	layer.set_meta("panel", pnl)
	return layer


func _merge_all() -> void:
	var pr := p()
	var n := 0
	var best := {}
	var guard := 0
	var pw0 := ShipStats.power(_levels())
	while guard < 200:
		guard += 1
		var did := false
		for c in ShipStats.CATS:
			var pair := PartInventory.find_pair(pr, c)
			if pair.is_empty():
				continue
			var r := PartInventory.merge(pr, pair[0], pair[1], int(Time.get_unix_time_from_system()))
			if r.ok:
				n += 1
				did = true
				Events.part_merged.emit(r.cat, r.to)
				if best.is_empty() or int(r.to) > int(best.to):
					best = r
		if not did:
			break
	if n == 0:
		toast("Nenhuma peça igual para fundir.", "warn")
		return
	selected = -1
	Save.save_now()
	main._refresh_car()
	main.car.flash(UI.GOLD, 2.5)
	Audio.play("merge", 0.0, 1.0, 0.0)
	var pw1 := ShipStats.power(_levels())
	_changed("%d fusões! Melhor: %s nível %d · Potência %d → %d" % [n, ShipStats.CAT_NAMES[best.cat], int(best.to), pw0, pw1])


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
	var before := ShipStats.stats(_levels())
	var pw0 := ShipStats.power(_levels())
	var r := PartInventory.merge(pr, a, b, int(Time.get_unix_time_from_system()))
	if not r.ok:
		toast(r.error, "bad")
		return
	selected = -1
	Save.save_now()
	Events.part_merged.emit(r.cat, r.to)
	var after := ShipStats.stats(_levels())
	main._refresh_car()
	main.car.flash(UI.GOLD, 2.5)
	_merge_fx(r, before, after, pw0, ShipStats.power(_levels()))


func _merge_fx(r: Dictionary, before: Dictionary, after: Dictionary, pw0: int, pw1: int) -> void:
	Audio.play("merge", 0.0, 1.0, 0.0)
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := Vector2(360, 470)
	var c0 := tier_color(int(r.from))
	var c1 := tier_color(int(r.to))
	var chips: Array[Control] = []
	for s in [-1, 1]:
		var c := UI.panel(c0.darkened(0.7), 18, c0, 3, 10)
		var ic := MenuIcon.new().setup(String(r.cat), c0.lightened(0.3))
		ic.custom_minimum_size = Vector2(90, 90)
		c.add_child(ic)
		c.custom_minimum_size = Vector2(126, 126)
		c.position = center + Vector2(s * 230 - 63, -63)
		layer.add_child(c)
		chips.append(c)
	var parts := CPUParticles2D.new()
	parts.position = center
	parts.emitting = false
	parts.one_shot = true
	parts.amount = 70
	parts.lifetime = 0.9
	parts.explosiveness = 1.0
	parts.spread = 180.0
	parts.initial_velocity_min = 220.0
	parts.initial_velocity_max = 560.0
	parts.gravity = Vector2(0, 400)
	parts.scale_amount_min = 4.0
	parts.scale_amount_max = 9.0
	parts.color = c1.lightened(0.2)
	layer.add_child(parts)
	var result := UI.vbox(10)
	result.modulate.a = 0.0
	UI.place(result, Vector2(0.5, 0), Vector2(-320, 300), Vector2(640, 0))
	layer.add_child(result)
	var ic1 := MenuIcon.new().setup(String(r.cat), c1.lightened(0.35))
	ic1.custom_minimum_size = Vector2(120, 120)
	result.add_child(ic1)
	var big := UI.label("%s nível %d" % [ShipStats.CAT_NAMES[r.cat], int(r.to)], 46, c1.lightened(0.3), "Black", HORIZONTAL_ALIGNMENT_CENTER)
	result.add_child(big)
	if ShipStats.visual_tier(int(r.to)) != ShipStats.visual_tier(int(r.from)):
		result.add_child(UI.label("NOVO VISUAL DESBLOQUEADO!", 26, UI.CYAN, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	var pnl := UI.panel(UI.PANEL2, 16, UI.LINE, 1, 18)
	var vv := UI.vbox(6)
	pnl.add_child(vv)
	vv.add_child(UI.label("ANTES  →  DEPOIS", 20, UI.MUTED, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	vv.add_child(_diff_row("Potência", pw0, pw1))
	for k in ["top", "accel", "grip", "stability", "control", "downforce", "durability"]:
		if absf(after[k] - before[k]) > 0.05:
			vv.add_child(_diff_row(ShipStats.STAT_NAMES[k], before[k], after[k]))
	if pw0 == pw1:
		vv.add_child(UI.label("Peça nova no inventário (a equipada não mudou).", 20, UI.METAL, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER))
	result.add_child(pnl)
	var ok := UI.button("Continuar", "primary")
	ok.pressed.connect(func():
		layer.queue_free()
		refresh()
		Events.currencies_changed.emit())
	result.add_child(ok)
	var tw := layer.create_tween()
	tw.set_parallel(true)
	for c in chips:
		tw.tween_property(c, "position", center - Vector2(63, 63), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func():
		for c in chips:
			c.queue_free()
		parts.restart()
		parts.emitting = true)
	tw.chain().tween_property(result, "modulate:a", 1.0, 0.25)


func _diff_row(name: String, a: float, b: float) -> Control:
	var h := UI.hbox()
	h.add_child(UI.label(name, 22, UI.TEXT, "Bold"))
	h.add_child(UI.spacer())
	h.add_child(UI.label("%d  →  %d" % [int(round(a)), int(round(b))], 22, UI.GREEN if b > a else UI.METAL, "Black"))
	if b > a:
		h.add_child(UI.label("+%d" % int(round(b - a)), 20, UI.GREEN, "Bold"))
	return h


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


## Etiqueta da peça equipada: aceita peças arrastadas (equipar ou fundir).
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


## Linhas ligando as etiquetas às peças da nave.
class LinesOverlay extends Control:
	var screen

	func _draw() -> void:
		if screen == null or not is_instance_valid(screen.main) or screen.main.car == null:
			return
		var pr: Dictionary = Save.profile
		for cat in ShipStats.CATS:
			var r: Rect2 = screen.callout_rect(cat)
			var tgt: Vector2 = screen.anchor_screen_pos(cat)
			if tgt.x < 0:
				continue
			var lv := int(PartInventory.find(pr, int(pr.equipped[cat])).get("level", 1))
			var col: Color = screen.tier_color(lv)
			col = col.lerp(Color(0.3, 0.9, 1.0), 0.45)
			col.a = 0.9
			var start := Vector2(r.get_center().x, r.end.y) if r.position.y < 400 else Vector2(r.get_center().x, r.position.y)
			var mid := Vector2(start.x, tgt.y if absf(tgt.y - start.y) < 120 else start.y + signf(tgt.y - start.y) * 40.0)
			draw_polyline(PackedVector2Array([start, mid, tgt]), col, 3.0, true)
			draw_circle(tgt, 7.0, Color(col.r, col.g, col.b, 0.35))
			draw_circle(tgt, 4.0, Color.WHITE)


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


class Rays extends Control:
	var color := Color.WHITE
	var t := 0.0

	func _process(d: float) -> void:
		t += d
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var R := minf(size.x, size.y) * 0.5
		for i in 12:
			var a := t * 0.4 + TAU * i / 12.0
			var pts := PackedVector2Array([c, c + Vector2.from_angle(a - 0.12) * R, c + Vector2.from_angle(a + 0.12) * R])
			draw_colored_polygon(pts, Color(color.r, color.g, color.b, 0.14))
		draw_circle(c, R * 0.42, Color(color.r, color.g, color.b, 0.12))
