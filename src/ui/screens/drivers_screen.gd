extends Screen
## Pilotos: 26 pilotos originais (6 míticos) com retrato, nação fictícia, raridade, atributos, habilidade,
## cartas associadas, maestria, condição física e histórico. Recrutar, ativar, subir maestria.

var sel := ""


func build() -> void:
	var pr := p()
	if sel == "":
		sel = args.get("id", pr.active_driver)
	var now := GameManager.now()
	for id in pr.drivers:
		DriverSystem.regen(pr.drivers[id], now)
	var v := scroll_area(200, 20)
	_detail(v, sel)
	section("Elenco  ·  %d de %d" % [MissionSystem.stat_value(pr, "drivers_owned"), DataDB.drivers().size()])
	var cols := clampi(int((main.root_ui.size.x - 30.0) / 168.0), 4, 8)   # tablets: mais retratos por linha
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	var myth: Array = []
	for d in DataDB.drivers():
		if d.rarity == "mitico":
			myth.append(d)
		else:
			g.add_child(_tile(d))
	v.add_child(g)
	if not myth.is_empty():
		section("Míticos  ·  os mais raros do universo")
		var gm := GridContainer.new()
		gm.columns = cols
		gm.add_theme_constant_override("h_separation", 10)
		gm.add_theme_constant_override("v_separation", 10)
		for d in myth:
			gm.add_child(_tile(d))
		v.add_child(gm)
	v.add_child(UI.spacer(20))


func _tile(d: Dictionary) -> Control:
	var pr := p()
	var st: Dictionary = pr.drivers[d.id]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(158, 214)
	var col: Color = DriverSystem.RARITY_COLORS[d.rarity]
	var stb := SkinBox.make(Color("1a2750") if d.id != sel else col.darkened(0.6), 16, col if d.id == sel else UI.LINE, 3 if d.id == sel else 1, 6.0, 5.0, 0.09, 6)
	b.add_theme_stylebox_override("normal", stb)
	b.add_theme_stylebox_override("hover", stb)
	b.add_theme_stylebox_override("pressed", stb.tinted(Color("1a2750").lightened(0.1) if d.id != sel else col.darkened(0.5), true))
	UI.press_fx(b)
	var v := UI.vbox(2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 6
	v.offset_right = -6
	v.offset_top = 6
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var por := DriverPortrait.new().setup(d, not st.owned)
	por.custom_minimum_size = Vector2(0, 128)
	por.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(por)
	var n := UI.label(String(d.name).split(" ")[0], 20, Color.WHITE, "Bold", HORIZONTAL_ALIGNMENT_CENTER)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(n)
	var sub := "M%d" % int(st.mastery) if st.owned else ("Grátis" if int(d.cost_tokens) == 0 else "%d peças" % int(d.cost_tokens))
	var req := int(d.get("unlock_stage", 0))
	if not st.owned and req > 0 and MissionSystem.stat_value(pr, "stage_cleared") < req:
		sub = "%d etapas" % req
	if d.id == pr.active_driver:
		sub = "ATIVO · M%d" % int(st.mastery)
	var l2 := UI.label(sub, 16, UI.ORANGE if d.id == pr.active_driver else col, "Bold", HORIZONTAL_ALIGNMENT_CENTER)
	l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l2)
	b.add_child(v)
	var id: String = d.id
	b.pressed.connect(func():
		Audio.play("click", -6.0)
		sel = id
		refresh())
	return b


func _detail(v: VBoxContainer, id: String) -> void:
	var pr := p()
	var d := DataDB.driver(id)
	var st: Dictionary = pr.drivers[id]
	var col: Color = DriverSystem.RARITY_COLORS[d.rarity]
	var pnl := UI.panel(UI.PANEL, 18, col.darkened(0.2), 2, 18)
	var vv := UI.vbox(10)
	pnl.add_child(vv)
	var top := UI.hbox(16)
	var por := DriverPortrait.new().setup(d, not st.owned).set_alive(true)
	por.custom_minimum_size = Vector2(190, 230)
	top.add_child(por)
	var info := UI.vbox(4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UI.label(String(d.name).to_upper(), 34, Color.WHITE, "Black"))
	var nh := UI.hbox(8)
	var flag := ColorRect.new()
	flag.color = Color(d.nation_color)
	flag.custom_minimum_size = Vector2(30, 20)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nh.add_child(flag)
	nh.add_child(UI.label(d.nation_name, 21, UI.METAL, "SemiBold"))
	info.add_child(nh)
	# selo da raridade: pílula colorida com estrelas
	var tiers := ["comum", "incomum", "raro", "epico", "lendario", "mitico"]
	var stars := "★".repeat(tiers.find(String(d.rarity)) + 1)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UI.box(col.darkened(0.55), 12, col, 2, 4))
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var pl := UI.label("%s  %s" % [DriverSystem.RARITY_NAMES[d.rarity].to_upper(), stars], 18, col.lightened(0.35), "Black")
	pl.add_theme_constant_override("outline_size", 0)
	pill.add_child(pl)
	info.add_child(pill)
	var a := DriverSystem.attrs(id, int(st.mastery))
	var bi := 0
	for k in DriverSystem.ATTRS:
		var h := UI.hbox(8)
		var ln := UI.label(DriverSystem.ATTR_NAMES[k], 18, UI.MUTED, "SemiBold")
		ln.custom_minimum_size = Vector2(118, 0)
		h.add_child(ln)
		var br := UI.bar(0.0, col.lightened(0.1), 10)
		br.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		br.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(br)
		# barras enchem em cascata ao abrir o piloto
		br.create_tween().tween_property(br, "value", float(a[k]) / 99.0, 0.55).set_delay(0.08 * bi).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		bi += 1
		h.add_child(UI.label(str(a[k]), 18, Color.WHITE, "Bold"))
		info.add_child(h)
	top.add_child(info)
	vv.add_child(top)
	var ab := UI.panel(UI.PANEL2, 12, UI.LINE, 1, 12)
	var abv := UI.vbox(2)
	ab.add_child(abv)
	abv.add_child(UI.label("HABILIDADE · " + String(d.ability_name).to_upper(), 20, UI.ORANGE, "Black"))
	var ad := UI.label(d.ability_desc, 20, UI.TEXT, "SemiBold")
	ad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	abv.add_child(ad)
	var cn: Array = []
	for cid in d.cards:
		cn.append(DataDB.card(cid).get("name", cid))
	var fav := UI.label("Cartas favoritas (+chance e força): " + ", ".join(cn), 18, UI.METAL, "SemiBold")
	fav.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	abv.add_child(fav)
	vv.add_child(ab)
	if not st.owned:
		var cost := int(d.cost_tokens)
		var req := int(d.get("unlock_stage", 0))
		var done := MissionSystem.stat_value(pr, "stage_cleared")
		if req > 0 and done < req:
			var lb := UI.button("MÍTICO · CONCLUA %d ETAPAS (%d/%d)" % [req, done, req], "disabled", 22, 84)
			lb.disabled = true
			vv.add_child(lb)
			vv.add_child(UI.label("Depois custa %d peças de piloto. Míticos não aparecem como rivais." % cost, 18, UI.MUTED, "SemiBold"))
			v.add_child(pnl)
			return
		var ok := int(pr.currencies.tokens) >= cost
		var rb := UI.button("RECRUTAR · GRÁTIS" if cost == 0 else "RECRUTAR · %d PEÇAS" % cost, "gold" if ok else "disabled", 26, 84)
		rb.pressed.connect(func():
			var err := DriverSystem.recruit(pr, id)
			if err != "":
				toast(err, "bad")
				Audio.play("error")
				return
			Audio.play("reward")
			_saved("%s entrou para a equipe!" % d.name))
		vv.add_child(rb)
		if not ok:
			vv.add_child(UI.label("Ganhe peças de piloto em etapas finais de liga, Cosmos Prix, Racing Pass e conquistas.", 18, UI.MUTED, "SemiBold"))
		v.add_child(pnl)
		return
	# maestria
	var m := int(st.mastery)
	var mh := UI.hbox(10)
	mh.add_child(UI.label("MAESTRIA %d/%d" % [m, DriverSystem.MAX_MASTERY], 22, Color.WHITE, "Black"))
	mh.add_child(UI.spacer())
	if m < DriverSystem.MAX_MASTERY:
		mh.add_child(UI.label("%d/%d XP" % [int(st.mastery_xp), DriverSystem.mastery_xp_needed(m)], 19, UI.METAL, "Bold"))
	vv.add_child(mh)
	vv.add_child(UI.bar(1.0 if m >= DriverSystem.MAX_MASTERY else float(st.mastery_xp) / DriverSystem.mastery_xp_needed(m), UI.GOLD, 10))
	# condição
	var cond := float(st.condition)
	var ch := UI.hbox(10)
	ch.add_child(UI.label("CONDIÇÃO FÍSICA", 20, Color.WHITE, "Black"))
	ch.add_child(UI.spacer())
	var pen := DriverSystem.condition_penalty(cond)
	ch.add_child(UI.label("%d%%%s" % [int(cond), "  (−%.1f%% ritmo)" % (pen * 100.0) if pen > 0.0 else ""], 19, UI.GREEN if cond >= 50 else (UI.GOLD if cond >= 25 else Color("ff6a5a")), "Bold"))
	vv.add_child(ch)
	vv.add_child(UI.bar(cond / 100.0, UI.GREEN if cond >= 50 else UI.GOLD, 8))
	vv.add_child(UI.label("Recupera %d%%/hora sozinho. Cada corrida gasta %d%%." % [int(DriverSystem.COND_REGEN_PER_HOUR), int(DriverSystem.COND_PER_RACE)], 17, UI.MUTED, "SemiBold"))
	var acts := UI.hbox(8)
	if id != pr.active_driver:
		var ub := UI.button("USAR PILOTO", "primary", 22, 76)
		ub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ub.pressed.connect(func():
			pr.active_driver = id
			Events.profile_changed.emit()
			_saved("%s é o piloto ativo." % d.name))
		acts.add_child(ub)
	if m < DriverSystem.MAX_MASTERY:
		var can := DriverSystem.can_level_mastery(st, int(pr.currencies.diamonds))
		var lb := _price_button("MAESTRIA +1", "diamonds", DriverSystem.mastery_cost(m), "gold" if can else "disabled", Color("3a2200") if can else Color.WHITE)
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.pressed.connect(func():
			var err := DriverSystem.level_mastery(pr, id)
			if err != "":
				toast(err, "bad")
				Audio.play("error")
				return
			Audio.play("merge")
			_saved("Maestria %d alcançada!" % int(st.mastery)))
		acts.add_child(lb)
	if cond < 99.5:
		var price := Economy.recover_cost(pr, cond)
		var rc := _price_button("RECUPERAR", "credits", price, "secondary", Color.WHITE)
		rc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rc.pressed.connect(func():
			var err := DriverSystem.recover(pr, id, GameManager.now(), price)
			if err != "":
				toast(err, "bad")
				Audio.play("error")
				return
			Audio.play("reward", -3.0)
			_saved("Condição restaurada."))
		acts.add_child(rc)
	vv.add_child(acts)
	# histórico
	var hist: Array = st.get("history", [])
	var hh := UI.hbox()
	hh.add_child(UI.label("Corridas %d · Vitórias %d · Pódios %d" % [int(st.races), int(st.wins), int(st.podiums)], 19, UI.METAL, "Bold"))
	vv.add_child(hh)
	for i in mini(4, hist.size()):
		var e: Dictionary = hist[i]
		vv.add_child(UI.label("  P%d/%d  ·  %s" % [int(e.pos), int(e.field), e.label], 18, UI.GOLD if int(e.pos) <= 3 else UI.MUTED, "SemiBold"))
	v.add_child(pnl)


func _saved(msg: String) -> void:
	Save.mark_dirty()
	Events.currencies_changed.emit()
	toast(msg, "good")
	refresh()


## Botão "AÇÃO  [moeda] preço" em uma linha.
func _price_button(txt: String, kind: String, price: int, style: String, col: Color) -> Button:
	var b := UI.button("", style, 20, 76)
	var h := UI.hbox(12)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(UI.label(txt, 22, col, "Black"))
	var chip := UI.currency_chip(kind, price, 25)
	(chip.get_node("Amount") as Label).add_theme_color_override("font_color", col)
	h.add_child(chip)
	for it in h.get_children() + chip.get_children():
		(it as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	return b
