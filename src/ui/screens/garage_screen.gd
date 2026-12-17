extends Screen
## Garagem 3D: carro no showroom (girar com o dedo, pinça para zoom), atributos, 5 categorias
## de peças, inventário, equipar, fusão (merge) com animação e comparação antes/depois,
## oficina (compra) e caixas de fragmentos.

var cat := "motor"
var selected: Array[int] = []
var fx_layer: Control


func build() -> void:
	if args.has("cat"):
		cat = args.cat
	var drag := Control.new()
	UI.place(drag, Vector2(0, 0), Vector2(0, 190), Vector2(720, 400))
	drag.gui_input.connect(func(ev): main.showroom_input(ev))
	add_child(drag)
	var hint := UI.label("Arraste para girar · pinça para zoom", 18, UI.MUTED, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(hint, Vector2(0.5, 0), Vector2(-300, 192), Vector2(600, 26))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.offset_top = 560
	sc.offset_left = 20
	sc.offset_right = -20
	sc.offset_bottom = -20
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var v := UI.vbox(12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	content = v
	_stats_panel(v)
	_tabs(v)
	_category_panel(v)
	_shop(v)
	_history(v)


func _levels() -> Dictionary:
	return Profile.equipped_levels(p())


func _stats_panel(v: VBoxContainer) -> void:
	var pnl := UI.panel(Color(0.07, 0.07, 0.09, 0.95), 16, UI.LINE, 1, 16)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 6)
	var vv := UI.vbox(8)
	pnl.add_child(vv)
	var head := UI.hbox()
	head.add_child(UI.label("POTÊNCIA", 22, UI.MUTED, "Bold"))
	head.add_child(UI.label(str(CarStats.power(_levels())), 30, Color.WHITE, "Black"))
	head.add_child(UI.spacer())
	var ph := CarStats.physics(_levels())
	head.add_child(UI.label("%d km/h máx." % int(ph.v_top * 3.6), 22, UI.ORANGE, "Bold"))
	vv.add_child(head)
	vv.add_child(g)
	var s := CarStats.stats(_levels())
	for k in ["top", "accel", "grip", "stability", "control", "downforce", "durability"]:
		var row := UI.vbox(2)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lh := UI.hbox()
		lh.add_child(UI.label(CarStats.STAT_NAMES[k], 19, UI.METAL, "SemiBold"))
		lh.add_child(UI.spacer())
		lh.add_child(UI.label(str(int(round(s[k]))), 19, Color.WHITE, "Bold"))
		row.add_child(lh)
		row.add_child(UI.bar(s[k] / 94.0, UI.ORANGE, 8))
		row.custom_minimum_size = Vector2(300, 0)
		g.add_child(row)
	v.add_child(pnl)


func _tabs(v: VBoxContainer) -> void:
	var h := UI.hbox(8)
	for c in CarStats.CATS:
		var lv := int(_levels()[c])
		var b := UI.button("%s\nnv %d" % [CarStats.CAT_NAMES[c].replace("Asa ", "Asa\n").split("\n")[0], lv], "primary" if c == cat else "secondary", 19, 84)
		if c in ["fwing", "rwing"]:
			b.text = "%s\nnv %d" % ["Asa diant." if c == "fwing" else "Asa tras.", lv]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pair := PartInventory.find_pair(p(), c)
		if not pair.is_empty():
			b.text += " •"
		var cc: String = c
		b.pressed.connect(func():
			cat = cc
			selected.clear()
			refresh())
		h.add_child(b)
	v.add_child(h)


func _category_panel(v: VBoxContainer) -> void:
	var pr := p()
	var pnl := UI.panel(UI.PANEL, 16, UI.LINE, 1, 16)
	var vv := UI.vbox(10)
	pnl.add_child(vv)
	var eq := PartInventory.find(pr, int(pr.equipped[cat]))
	var head := UI.hbox()
	head.add_child(UI.label(CarStats.CAT_NAMES[cat].to_upper(), 28, Color.WHITE, "Black"))
	head.add_child(UI.spacer())
	head.add_child(UI.label("Equipada: nível %d · visual %d/5" % [int(eq.level), CarStats.visual_tier(int(eq.level)) + 1], 20, UI.ORANGE, "Bold"))
	vv.add_child(head)
	var desc := {"motor": "Aceleração e velocidade máxima.", "body": "Peso, estabilidade e resistência.", "tires": "Aderência, curvas e estabilidade.",
		"fwing": "Controle e precisão (trocas de faixa).", "rwing": "Downforce e estabilidade em alta."}
	vv.add_child(UI.label(desc[cat], 20, UI.MUTED, "SemiBold"))
	var parts := PartInventory.of_cat(pr, cat)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for part in parts:
		grid.add_child(_part_chip(part))
	vv.add_child(grid)
	if parts.size() <= 1:
		vv.add_child(UI.label("Consiga peças iguais na Oficina, em caixas ou no pódio para fundir.", 20, UI.MUTED, "SemiBold"))
	# ações
	var act := UI.hbox(8)
	var can_merge := selected.size() == 2 and PartInventory.merge_error(pr, selected[0], selected[1]) == ""
	var mb := UI.button("FUNDIR", "gold" if can_merge else "disabled", 24, 76)
	mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mb.pressed.connect(func():
		if selected.size() < 2:
			toast("Selecione duas peças iguais (mesma categoria e nível).", "warn")
			return
		var err := PartInventory.merge_error(pr, selected[0], selected[1])
		if err != "":
			toast(err, "bad")
			Audio.play("error")
			return
		_do_merge(selected[0], selected[1]))
	act.add_child(mb)
	var pair := PartInventory.find_pair(pr, cat)
	var ab := UI.button("AUTO-FUNDIR", "secondary" if not pair.is_empty() else "disabled", 22, 76)
	ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ab.pressed.connect(func():
		var pp := PartInventory.find_pair(pr, cat)
		if pp.is_empty():
			toast("Nenhum par igual nesta categoria.", "warn")
		else:
			_do_merge(pp[0], pp[1]))
	act.add_child(ab)
	vv.add_child(act)
	if selected.size() == 1:
		var sel := PartInventory.find(pr, selected[0])
		var act2 := UI.hbox(8)
		if not PartInventory.is_equipped(pr, selected[0]):
			var eb := UI.button("EQUIPAR NV %d" % int(sel.level), "secondary", 22, 72)
			eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			eb.pressed.connect(func():
				PartInventory.equip(pr, selected[0])
				selected.clear()
				_changed("Peça equipada."))
			act2.add_child(eb)
			var sb := UI.button("VENDER +%s" % UI.fmt_int(PartInventory.sell_value(int(sel.level))), "ghost", 22, 72)
			sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sb.pressed.connect(func():
				confirm("Vender peça nível %d por %s créditos?" % [int(sel.level), UI.fmt_int(PartInventory.sell_value(int(sel.level)))], func():
					PartInventory.sell(pr, selected[0])
					selected.clear()
					_changed("Peça vendida."), "VENDER"))
			act2.add_child(sb)
		vv.add_child(act2)
	v.add_child(pnl)


func _part_chip(part: Dictionary) -> Control:
	var uid := int(part.uid)
	var lv := int(part.level)
	var is_sel := selected.has(uid)
	var eq := PartInventory.is_equipped(p(), uid)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(124, 108)
	var tier_cols := [Color("8a919c"), Color("3d8bff"), Color("2ed47a"), Color("b25cff"), Color("ffb020")]
	var col: Color = tier_cols[CarStats.visual_tier(lv)]
	var st := UI.box(Color("1b1d23") if not is_sel else col.darkened(0.55), 14, col if (is_sel or eq) else UI.LINE, 3 if is_sel else (2 if eq else 1), 6)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	var v := UI.vbox(0)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := UI.label(str(lv), 44, col.lightened(0.3), "Black", HORIZONTAL_ALIGNMENT_CENTER)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	var l2 := UI.label("EQUIPADA" if eq else "NÍVEL", 15, UI.ORANGE if eq else UI.MUTED, "Bold", HORIZONTAL_ALIGNMENT_CENTER)
	l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l2)
	b.add_child(v)
	b.pressed.connect(func():
		Audio.play("click", -6.0)
		if selected.has(uid):
			selected.erase(uid)
		else:
			selected.append(uid)
			if selected.size() > 2:
				selected.remove_at(0)
		refresh())
	return b


func _shop(v: VBoxContainer) -> void:
	var pr := p()
	var pnl := UI.panel(UI.PANEL, 16, UI.LINE, 1, 16)
	var vv := UI.vbox(10)
	pnl.add_child(vv)
	var sl := Economy.shop_level(pr)
	vv.add_child(UI.label("OFICINA", 26, UI.ORANGE, "Black"))
	vv.add_child(UI.label("Peças até o nível %d (sobe conforme você avança nas ligas)." % sl, 20, UI.MUTED, "SemiBold"))
	var h := UI.hbox(8)
	for lv in [maxi(1, sl - 1), sl]:
		var price := Economy.part_price(lv)
		var ok := int(pr.currencies.credits) >= price
		var b := UI.button("%s nv %d\n%s cr" % [CarStats.CAT_NAMES[cat].replace("Asa dianteira", "Asa diant.").replace("Asa traseira", "Asa tras."), lv, UI.fmt_int(price)], "secondary" if ok else "disabled", 21, 88)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lvv: int = lv
		b.pressed.connect(func():
			if Economy.buy_part(pr, cat, lvv) < 0:
				toast("Créditos insuficientes.", "bad")
				Audio.play("error")
			else:
				Audio.play("reward", -3.0)
				_changed("Peça nível %d comprada!" % lvv))
		h.add_child(b)
		if sl == 1:
			break
	var crate_ok := int(pr.currencies.fragments) >= Economy.CRATE_COST
	var cb := UI.button("CAIXA DE PEÇA\n%d fragmentos" % Economy.CRATE_COST, "gold" if crate_ok else "disabled", 21, 88)
	cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb.pressed.connect(func():
		var got := Economy.buy_crate(pr)
		if got.is_empty():
			toast("Fragmentos insuficientes.", "bad")
			Audio.play("error")
		else:
			Audio.play("reward", -2.0)
			cat = got.cat
			_changed("Caixa: %s nível %d!" % [CarStats.CAT_NAMES[got.cat], int(got.level)]))
	h.add_child(cb)
	vv.add_child(h)
	v.add_child(pnl)


func _history(v: VBoxContainer) -> void:
	var hist: Array = p().merge_history
	if hist.is_empty():
		return
	var pnl := UI.panel(UI.PANEL, 16, UI.LINE, 1, 16)
	var vv := UI.vbox(4)
	pnl.add_child(vv)
	vv.add_child(UI.label("HISTÓRICO DE FUSÕES", 22, UI.MUTED, "Black"))
	for i in mini(6, hist.size()):
		var e: Dictionary = hist[i]
		vv.add_child(UI.label("%s  %d + %d → %d   ·   %s" % [CarStats.CAT_NAMES[e.cat], int(e.from), int(e.from), int(e.to), Time.get_datetime_string_from_unix_time(int(e.ts)).replace("T", " ").substr(0, 16)], 19, UI.METAL, "SemiBold"))
	v.add_child(pnl)


func _changed(msg: String) -> void:
	Save.mark_dirty()
	Events.currencies_changed.emit()
	main._refresh_car()
	toast(msg, "good")
	refresh()


func _do_merge(a: int, b: int) -> void:
	var pr := p()
	var before := CarStats.stats(_levels())
	var pw0 := CarStats.power(_levels())
	var r := PartInventory.merge(pr, a, b, int(Time.get_unix_time_from_system()))
	if not r.ok:
		toast(r.error, "bad")
		return
	selected.clear()
	Save.save_now()
	Events.part_merged.emit(r.cat, r.to)
	var after := CarStats.stats(_levels())
	main._refresh_car()
	main.car.flash(UI.GOLD, 2.5)
	_merge_fx(r, before, after, pw0, CarStats.power(_levels()))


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
	# duas peças voam e se fundem
	var chips: Array[Control] = []
	for s in [-1, 1]:
		var c := UI.panel(Color("1b1d23"), 16, UI.GOLD, 3, 10)
		c.add_child(UI.label(str(int(r.from)), 56, UI.GOLD, "Black", HORIZONTAL_ALIGNMENT_CENTER))
		c.custom_minimum_size = Vector2(120, 120)
		c.position = center + Vector2(s * 230 - 60, -60)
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
	parts.color = UI.GOLD
	layer.add_child(parts)
	var result := UI.vbox(10)
	result.modulate.a = 0.0
	UI.place(result, Vector2(0.5, 0), Vector2(-320, 330), Vector2(640, 0))
	layer.add_child(result)
	var big := UI.label("%s NÍVEL %d" % [CarStats.CAT_NAMES[r.cat].to_upper(), int(r.to)], 46, UI.GOLD, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	result.add_child(big)
	if CarStats.visual_tier(int(r.to)) != CarStats.visual_tier(int(r.from)):
		result.add_child(UI.label("NOVO VISUAL DESBLOQUEADO!", 26, UI.CYAN, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	var pnl := UI.panel(UI.PANEL2, 16, UI.LINE, 1, 18)
	var vv := UI.vbox(6)
	pnl.add_child(vv)
	vv.add_child(UI.label("ANTES  →  DEPOIS", 20, UI.MUTED, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	vv.add_child(_diff_row("Potência", pw0, pw1))
	for k in ["top", "accel", "grip", "stability", "control", "downforce", "durability"]:
		if absf(after[k] - before[k]) > 0.05:
			vv.add_child(_diff_row(CarStats.STAT_NAMES[k], before[k], after[k]))
	if pw0 == pw1:
		vv.add_child(UI.label("Peça nova no inventário (a equipada não mudou).", 20, UI.METAL, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER))
	result.add_child(pnl)
	var ok := UI.button("CONTINUAR", "primary")
	ok.pressed.connect(func():
		layer.queue_free()
		refresh()
		Events.currencies_changed.emit())
	result.add_child(ok)
	var tw := layer.create_tween()
	tw.set_parallel(true)
	for c in chips:
		tw.tween_property(c, "position", center - Vector2(60, 60), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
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
