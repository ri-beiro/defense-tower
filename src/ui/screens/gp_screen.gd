extends Screen
## Cosmos Prix: 16 competidores, 4 rodadas, sem cartas. Participantes, classificação, rodadas,
## resultados, próximo adversário e recompensas.


func build() -> void:
	var pr := p()
	var v := scroll_area(200, 20)
	var c := GrandPrix.cfg()
	if not LeagueSystem.gp_unlocked(pr):
		var need := int(c.unlock_stage)
		var have := LeagueSystem.cleared_count(pr)
		var pnl := _hero("Cosmos Prix fechado", "Conclua %d etapas da liga para entrar" % need, true)
		var vv: VBoxContainer = pnl.get_meta("box")
		var h := UI.hbox(8)
		for i in need:
			var ok := i < have
			var bx := PanelContainer.new()
			bx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bx.custom_minimum_size = Vector2(0, 58)
			bx.add_theme_stylebox_override("panel", UI.box(Color(UI.GREEN, 0.24) if ok else Color(0, 0, 0.03, 0.45), 14, UI.GREEN if ok else Color(1, 1, 1, 0.14), 2, 0))
			var cc := CenterContainer.new()
			if ok:
				cc.add_child(ListKit.done_mark(34.0))
			else:
				cc.add_child(UI.label(str(i + 1), 24, UI.MUTED, "Black"))
			bx.add_child(cc)
			h.add_child(bx)
		vv.add_child(h)
		var b := UI.button("IR PARA AS LIGAS", "primary", 28, 88)
		b.pressed.connect(func(): go("leagues"))
		vv.add_child(b)
		v.add_child(pnl)
		_rules(v, c)
		return
	var gp: Dictionary = pr.gp
	if not gp.active:
		var pnl := _hero("Novo Cosmos Prix", "%d pilotos · %d rodadas · %d voltas" % [int(c.field), int(c.rounds), int(c.laps)], false)
		var vv: VBoxContainer = pnl.get_meta("box")
		var l := UI.label("Só nave, piloto e pilotagem. A partir da 2ª rodada o grid é invertido pela classificação.", 20, UI.TEXT, "SemiBold")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vv.add_child(l)
		vv.add_child(UI.label("Títulos: %d  ·  Melhor colocação: %s" % [int(gp.wins), ("%dº" % int(gp.best)) if int(gp.best) > 0 else "—"], 20, UI.GOLD, "Black"))
		var b := UI.button("INICIAR COSMOS PRIX", "primary", 32)
		b.pressed.connect(func():
			GrandPrix.start(pr, GameManager.now())
			Save.save_now()
			refresh())
		vv.add_child(b)
		v.add_child(pnl)
		_rules(v, c)
		return
	# GP em andamento
	var rnd := int(gp.round)
	var head := UI.panel(UI.PANEL, 18, accent().darkened(0.3), 2, 18)
	var hv := UI.vbox(8)
	head.add_child(hv)
	var h1 := UI.hbox()
	h1.add_child(UI.label("TEMPORADA %d" % int(gp.season), 22, accent(), "Black"))
	h1.add_child(UI.spacer())
	h1.add_child(UI.label("Rodada %d/%d" % [rnd + 1, int(c.rounds)], 22, Color.WHITE, "Black"))
	hv.add_child(h1)
	# rodadas
	var rr := UI.hbox(8)
	for i in gp.circuits.size():
		var cid: String = gp.circuits[i]
		var cv := UI.vbox(2)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := UI.GREEN if i < rnd else (accent() if i == rnd else UI.LINE)
		var mm := TrackMinimap.new().setup(cid, col)
		mm.custom_minimum_size = Vector2(0, 80)
		mm.width = 3.0
		cv.add_child(mm)
		var txt := "R%d" % (i + 1)
		if i < gp.results.size():
			for e in gp.results[i]:
				if e.key == "player":
					txt += " · P%d" % int(e.pos)
		cv.add_child(UI.label(txt, 17, col, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
		rr.add_child(cv)
	hv.add_child(rr)
	var cid_next := GrandPrix.next_circuit(pr)
	hv.add_child(UI.label("Próxima: " + String(DataDB.circuit(cid_next).name), 24, Color.WHITE, "Bold"))
	var opp := GrandPrix.next_opponent(pr)
	if opp != "":
		var od := DataDB.driver(opp) if opp != "player" else {}
		var rank := GrandPrix.rank_of(pr, "player")
		hv.add_child(UI.label("Sua posição: %dº  ·  Adversário a bater: %s (%d pts)" % [rank, od.get("name", "—"), int(gp.standings.get(opp, 0))], 19, UI.METAL, "SemiBold"))
	var go_b := UI.button("CORRER RODADA %d" % (rnd + 1), "primary", 32)
	go_b.pressed.connect(func(): GameManager.start_gp_round())
	hv.add_child(go_b)
	var ab := UI.button("ABANDONAR COSMOS PRIX", "ghost", 20, 60)
	ab.pressed.connect(func():
		confirm("Abandonar o Cosmos Prix? Os pontos desta temporada serão perdidos.", func():
			pr.gp.active = false
			Save.save_now()
			refresh(), "ABANDONAR", "CONTINUAR NO COSMOS PRIX"))
	hv.add_child(ab)
	v.add_child(head)
	# classificação
	section("Classificação")
	var tbl := UI.panel(UI.PANEL, 16, UI.LINE, 1, 12)
	var tv := UI.vbox(2)
	tbl.add_child(tv)
	var rows := GrandPrix.table(pr)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var is_p: bool = r.key == "player"
		var name := "VOCÊ (%s)" % DataDB.driver(gp.get("driver", pr.active_driver)).name if is_p else String(DataDB.driver(r.key).get("name", r.key))
		var h := UI.hbox(10)
		var bg := PanelContainer.new()
		bg.add_theme_stylebox_override("panel", UI.box(accent().darkened(0.6) if is_p else Color(0, 0, 0, 0), 8, Color(0, 0, 0, 0), 0, 6))
		bg.add_child(h)
		var pl := UI.label("%d" % (i + 1), 22, UI.GOLD if i < 3 else UI.METAL, "Black", HORIZONTAL_ALIGNMENT_CENTER)
		pl.custom_minimum_size = Vector2(44, 0)
		h.add_child(pl)
		if not is_p:
			var sw := ColorRect.new()
			sw.color = Color(DataDB.driver(r.key).get("team_color", "#888888"))
			sw.custom_minimum_size = Vector2(8, 26)
			sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(sw)
		var nl := UI.label(name, 21, Color.WHITE if is_p else UI.TEXT, "Bold" if is_p else "SemiBold")
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.clip_text = true
		h.add_child(nl)
		if int(r.wins) > 0:
			h.add_child(UI.label("%dV" % int(r.wins), 18, UI.GOLD, "Bold"))
		h.add_child(UI.label("%d pts" % int(r.pts), 21, Color.WHITE, "Black"))
		tv.add_child(bg)
	v.add_child(tbl)
	_rules(v, c)


## Cartão de abertura com arte, troféu grande e título.
func _hero(title_txt: String, sub: String, locked: bool) -> PanelContainer:
	var pnl := UI.panel(accent().darkened(0.74).lerp(UI.PANEL, 0.3), 28, accent().darkened(0.05), 3, 0)
	var v := UI.vbox(0)
	pnl.add_child(v)
	var top := Control.new()
	top.custom_minimum_size = Vector2(0, 290)
	v.add_child(top)
	var art := ArtCard.new().setup("arena_horizonte", 23.0)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.offset_left = 5
	art.offset_right = -5
	art.offset_top = 5
	art.focus_y = 0.45
	art.bottom = Color(0.16, 0.1, 0.26)
	top.add_child(art)
	var tr := MenuIcon.new().setup("cup", Color(1, 1, 1, 0.75) if locked else Color.WHITE)
	UI.place(tr, Vector2(0.5, 0), Vector2(-85, 22), Vector2(170, 170))
	tr.pivot_offset = Vector2(85, 85)
	if not locked:
		UI.shine(tr, 3.5, 0.5, 0.6)
	top.add_child(tr)
	var tw := tr.create_tween().set_loops()
	tw.tween_property(tr, "offset_top", 14.0, 1.4).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(tr, "offset_bottom", 184.0, 1.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(tr, "offset_top", 24.0, 1.4).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(tr, "offset_bottom", 194.0, 1.4).set_trans(Tween.TRANS_SINE)
	var t := UI.label(title_txt, 38, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	t.add_theme_constant_override("outline_size", 10)
	t.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.14, 0.92))
	UI.place(t, Vector2(0.5, 0), Vector2(-320, 200), Vector2(640, 48))
	top.add_child(t)
	var s := UI.label(sub, 21, accent().lightened(0.5), "Bold", HORIZONTAL_ALIGNMENT_CENTER)
	s.add_theme_constant_override("outline_size", 7)
	s.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.14, 0.9))
	UI.place(s, Vector2(0.5, 0), Vector2(-320, 248), Vector2(640, 32))
	top.add_child(s)
	var mg := MarginContainer.new()
	for m in ["left", "right", "bottom", "top"]:
		mg.add_theme_constant_override("margin_" + m, 20)
	v.add_child(mg)
	var box := UI.vbox(14)
	mg.add_child(box)
	pnl.set_meta("box", box)
	return pnl


## Prêmios em pódio (1º ao 3º) e pontos por rodada em fichas.
func _rules(v: VBoxContainer, c: Dictionary) -> void:
	section("Prêmios finais")
	var rw: Array = c.reward_by_rank.map(func(r): return Economy.resolve(p(), r))
	var row := UI.hbox(12)
	var medals := ["place_1", "place_2", "place_3"]
	var cols := [Color("ffc83d"), Color("c3cbd6"), Color("cd7f45")]
	for i in mini(3, rw.size()):
		var pn := UI.panel((cols[i] as Color).darkened(0.76).lerp(UI.PANEL, 0.4), 22, cols[i], 2, 14)
		pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pv := UI.vbox(6)
		pn.add_child(pv)
		var im := ListKit.img(medals[i], 74)
		im.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pv.add_child(im)
		for k in ["credits", "tokens", "diamonds", "xp"]:
			if int(rw[i].get(k, 0)) <= 0:
				continue
			if k == "xp":
				var x := ListKit.xp_chip(int(rw[i].xp), 19)
				x.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				pv.add_child(x)
			else:
				var ch := UI.currency_chip(k, int(rw[i][k]), 25)
				ch.alignment = BoxContainer.ALIGNMENT_CENTER
				pv.add_child(ch)
		row.add_child(pn)
	v.add_child(row)
	if rw.size() > 3:
		var rest := UI.panel(UI.PANEL, 18, UI.LINE, 1, 14)
		var rv := UI.vbox(6)
		rest.add_child(rv)
		for i in range(3, rw.size()):
			var h := UI.hbox(12)
			var n := UI.label("%dº" % (i + 1), 22, UI.METAL, "Black")
			n.custom_minimum_size.x = 48
			h.add_child(n)
			h.add_child(ListKit.reward_chips(rw[i], 20))
			rv.add_child(h)
		v.add_child(rest)
	section("Pontos por rodada")
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	var pts: Array = c.points
	for i in pts.size():
		var pb := PanelContainer.new()
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cc: Color = cols[i] if i < 3 else UI.LINE
		pb.add_theme_stylebox_override("panel", UI.box(Color(cc, 0.16) if i < 3 else Color(UI.PANEL, 0.92), 14, cc, 2, 8))
		var pv2 := UI.vbox(-4)
		pv2.add_child(UI.label("%dº" % (i + 1), 17, UI.MUTED, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
		pv2.add_child(UI.label(str(int(pts[i])), 28, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
		pb.add_child(pv2)
		g.add_child(pb)
	v.add_child(g)
	v.add_child(UI.spacer(20))
