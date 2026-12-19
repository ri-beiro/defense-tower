extends Screen
## Cosmos Prix: 16 competidores, 4 rodadas, sem cartas. Participantes, classificação, rodadas,
## resultados, próximo adversário e recompensas.


func build() -> void:
	var pr := p()
	var v := scroll_area(200, 20)
	var c := GrandPrix.cfg()
	if not LeagueSystem.gp_unlocked(pr):
		var pnl := UI.panel(UI.PANEL, 18, UI.LINE, 1, 24)
		var vv := UI.vbox(12)
		pnl.add_child(vv)
		vv.add_child(UI.label("COSMOS PRIX BLOQUEADO", 32, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
		var l := UI.label("Conclua %d etapas da liga para disputar o Cosmos Prix (%d/%d)." % [int(c.unlock_stage), LeagueSystem.cleared_count(pr), int(c.unlock_stage)], 22, UI.METAL, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vv.add_child(l)
		vv.add_child(UI.bar(float(LeagueSystem.cleared_count(pr)) / float(c.unlock_stage), UI.ORANGE, 12))
		var b := UI.button("IR PARA LIGAS", "secondary")
		b.pressed.connect(func(): go("leagues"))
		vv.add_child(b)
		v.add_child(pnl)
		_rules(v, c)
		return
	var gp: Dictionary = pr.gp
	if not gp.active:
		var pnl := UI.panel(UI.PANEL, 18, UI.ORANGE.darkened(0.3), 2, 22)
		var vv := UI.vbox(12)
		pnl.add_child(vv)
		vv.add_child(UI.label("NOVO COSMOS PRIX", 34, Color.WHITE, "Black"))
		vv.add_child(UI.label("%d pilotos · %d rodadas · %d voltas · sem cartas" % [int(c.field), int(c.rounds), int(c.laps)], 22, UI.ORANGE, "Bold"))
		var l := UI.label("Só nave, piloto e pilotagem: largada, trocas de faixa e rastro decidem. A partir da 2ª rodada o grid é invertido pela classificação.", 20, UI.METAL, "SemiBold")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vv.add_child(l)
		vv.add_child(UI.label("Títulos: %d  ·  Melhor colocação: %s" % [int(gp.wins), ("%dº" % int(gp.best)) if int(gp.best) > 0 else "—"], 20, UI.GOLD, "Bold"))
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
	var head := UI.panel(UI.PANEL, 18, UI.ORANGE.darkened(0.3), 2, 18)
	var hv := UI.vbox(8)
	head.add_child(hv)
	var h1 := UI.hbox()
	h1.add_child(UI.label("TEMPORADA %d" % int(gp.season), 22, UI.ORANGE, "Black"))
	h1.add_child(UI.spacer())
	h1.add_child(UI.label("Rodada %d/%d" % [rnd + 1, int(c.rounds)], 22, Color.WHITE, "Black"))
	hv.add_child(h1)
	# rodadas
	var rr := UI.hbox(8)
	for i in gp.circuits.size():
		var cid: String = gp.circuits[i]
		var cv := UI.vbox(2)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := UI.GREEN if i < rnd else (UI.ORANGE if i == rnd else UI.LINE)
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
			refresh(), "ABANDONAR"))
	hv.add_child(ab)
	v.add_child(head)
	# classificação
	section("CLASSIFICAÇÃO")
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
		bg.add_theme_stylebox_override("panel", UI.box(UI.ORANGE.darkened(0.6) if is_p else Color(0, 0, 0, 0), 8, Color(0, 0, 0, 0), 0, 6))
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


func _rules(v: VBoxContainer, c: Dictionary) -> void:
	section("PONTOS E PRÊMIOS")
	var pnl := UI.panel(UI.PANEL, 16, UI.LINE, 1, 14)
	var vv := UI.vbox(4)
	pnl.add_child(vv)
	var pts: Array = c.points
	var s: Array = []
	for i in pts.size():
		s.append("%dº %d" % [i + 1, int(pts[i])])
	var pl := UI.label("Pontos por rodada: " + "  ".join(s), 18, UI.METAL, "SemiBold")
	pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vv.add_child(pl)
	var rw: Array = c.reward_by_rank
	for i in rw.size():
		vv.add_child(UI.label("%dº lugar final: %s" % [i + 1, UI.reward_text(rw[i])], 18, UI.GOLD if i == 0 else UI.TEXT, "SemiBold"))
	v.add_child(pnl)
	v.add_child(UI.spacer(20))
