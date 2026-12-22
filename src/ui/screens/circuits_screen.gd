extends Screen
## Circuitos: os 24 traçados originais com mapa, estilo, iluminação e corrida livre nos desbloqueados.

const STYLE_NAMES := {"urbano": "Estação orbital", "costeiro": "Mar de anéis", "montanha": "Cinturão de asteroides", "deserto": "Sol vermelho",
	"moderno": "Nebulosa neon", "noturno": "Buraco negro", "tecnico": "Lua de cristal", "velocidade": "Corredor estelar"}


func build() -> void:
	var pr := p()
	var unlocked := LeagueSystem.unlocked_circuits(pr)
	var v := scroll_area(200, 20)
	var head := UI.panel(UI.PANEL, 24, accent(), 2, 18)
	var hh := UI.hbox(14)
	head.add_child(hh)
	hh.add_child(ListKit.img("ringed_planet", 68))
	var hv := UI.vbox(6)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ht := UI.hbox(8)
	ht.add_child(UI.label("Pistas abertas", 26, Color.WHITE, "Black"))
	ht.add_child(UI.spacer())
	ht.add_child(UI.label("%d/%d" % [unlocked.size(), DataDB.circuits().size()], 26, accent().lightened(0.35), "Black"))
	hv.add_child(ht)
	hv.add_child(UI.bar(float(unlocked.size()) / float(DataDB.circuits().size()), accent(), 14))
	var hl := UI.label("Corrida livre: treine sem progresso de liga e com prêmio menor. Avance nas ligas para abrir mais.", 17, UI.MUTED, "SemiBold")
	hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(hl)
	hh.add_child(hv)
	v.add_child(head)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	# abertas primeiro, depois na ordem em que as ligas abrem
	var list := DataDB.circuits().duplicate()
	list.sort_custom(func(a, b):
		var oa: bool = unlocked.has(a.id)
		var ob: bool = unlocked.has(b.id)
		if oa != ob:
			return oa
		return _first_stage(a.id) < _first_stage(b.id))
	for c in list:
		g.add_child(_card(c, unlocked.has(c.id)))
	v.add_child(g)
	v.add_child(UI.spacer(20))


func _first_stage(cid: String) -> int:
	for st in DataDB.stages():
		if st.circuit == cid:
			return int(st.n)
	return 0


func _card(c: Dictionary, open: bool) -> Control:
	var pnl := UI.panel(Color("17244a") if open else Color("0f1734"), 22, accent().darkened(0.1) if open else UI.LINE.darkened(0.3), 2, 0)
	pnl.custom_minimum_size = Vector2(324, 0)
	pnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(0)
	pnl.add_child(v)
	# arte do circuito com o traçado por cima
	var top := Control.new()
	top.custom_minimum_size = Vector2(0, 178)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var art := ArtCard.new().setup(String(c.style), 18.0, open)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for sd in ["offset_left", "offset_top"]:
		art.set(sd, 4.0)
	art.offset_right = -4
	art.focus_y = 0.1
	top.add_child(art)
	var mm := TrackMinimap.new().setup(c.id, Color.WHITE if open else Color(1, 1, 1, 0.45))
	mm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mm.offset_left = 40
	mm.offset_right = -40
	mm.offset_top = 18
	mm.offset_bottom = -16
	mm.width = 5.0
	top.add_child(mm)
	var diff := UI.hbox(3)
	UI.place(diff, Vector2(0, 0), Vector2(14, 12), Vector2(100, 22))
	diff.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in int(c.difficulty):
		diff.add_child(ListKit.img("fire", 20, not open))
	top.add_child(diff)
	if not open:
		var lk := MenuIcon.new().setup("lock")
		UI.place(lk, Vector2(0.5, 0.5), Vector2(-34, -34), Vector2(68, 68))
		top.add_child(lk)
	var body := MarginContainer.new()
	for m in ["left", "right", "bottom"]:
		body.add_theme_constant_override("margin_" + m, 14)
	body.add_theme_constant_override("margin_top", 8)
	v.add_child(body)
	var bv := UI.vbox(3)
	body.add_child(bv)
	var nm := UI.label(c.name, 23, Color.WHITE if open else UI.MUTED, "Black")
	nm.clip_text = true
	bv.add_child(nm)
	bv.add_child(UI.label("%.1f km · %d curvas" % [float(c.length) / 1000.0, int(c.corners)], 18, UI.METAL if open else UI.MUTED, "Bold"))
	var best: Dictionary = p().stats.best_lap
	var rec := UI.hbox(5)
	rec.custom_minimum_size.y = 28
	if best.has(c.id):
		rec.add_child(ListKit.img("stopwatch", 24))
		rec.add_child(UI.label(UI.fmt_time(float(best[c.id])), 19, UI.GOLD, "Black"))
	else:
		rec.add_child(UI.label(STYLE_NAMES.get(c.style, c.style), 17, accent().lightened(0.3) if open else UI.MUTED, "Bold"))
	bv.add_child(rec)
	bv.add_child(UI.spacer(4))
	var b := UI.button("CORRER" if open else "Etapa %d" % _first_stage(c.id), "secondary" if open else "disabled", 22, 62)
	var cid: String = c.id
	b.pressed.connect(func():
		if not LeagueSystem.unlocked_circuits(p()).has(cid):
			toast("Desbloqueie na etapa %d da liga." % _first_stage(cid), "warn")
			Audio.play("error")
			return
		GameManager.start_free(cid))
	bv.add_child(b)
	return pnl
