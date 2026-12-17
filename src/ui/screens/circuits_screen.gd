extends Screen
## Circuitos: os 24 traçados originais com mapa, estilo, iluminação e corrida livre nos desbloqueados.

const STYLE_NAMES := {"urbano": "Estação orbital", "costeiro": "Mar de anéis", "montanha": "Cinturão de asteroides", "deserto": "Sol vermelho",
	"moderno": "Nebulosa neon", "noturno": "Buraco negro", "tecnico": "Lua de cristal", "velocidade": "Corredor estelar"}
const LIGHT_NAMES := {"manha": "Luz azul", "meio_dia": "Estrela forte", "tarde": "Luz dourada", "por_do_sol": "Eclipse", "nublado": "Poeira cósmica", "noite": "Escuridão"}


func build() -> void:
	var pr := p()
	var unlocked := LeagueSystem.unlocked_circuits(pr)
	var v := scroll_area(200, 20)
	var hl := UI.label("Corrida livre (sem progresso de liga, recompensa reduzida). Novos circuitos abrem conforme você avança nas ligas.", 20, UI.MUTED, "SemiBold")
	hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hl)
	v.add_child(UI.label("%d/24 desbloqueados" % unlocked.size(), 24, UI.ORANGE, "Black"))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	for c in DataDB.circuits():
		g.add_child(_card(c, unlocked.has(c.id)))
	v.add_child(g)
	v.add_child(UI.spacer(20))


func _first_stage(cid: String) -> int:
	for st in DataDB.stages():
		if st.circuit == cid:
			return int(st.n)
	return 0


func _card(c: Dictionary, open: bool) -> Control:
	var pnl := UI.panel(UI.PANEL2 if open else Color("0e0f12"), 16, UI.LINE, 1, 12)
	pnl.custom_minimum_size = Vector2(324, 0)
	pnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(4)
	pnl.add_child(v)
	var mm := TrackMinimap.new().setup(c.id, UI.ORANGE if open else UI.LINE)
	mm.custom_minimum_size = Vector2(0, 150)
	v.add_child(mm)
	var nm := UI.label(c.name, 21, Color.WHITE if open else UI.MUTED, "Black")
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size = Vector2(290, 0)
	v.add_child(nm)
	v.add_child(UI.label("%s · %s" % [STYLE_NAMES.get(c.style, c.style), LIGHT_NAMES.get(c.lighting, c.lighting)], 17, UI.ORANGE, "Bold"))
	v.add_child(UI.label("%.2f km · %d curvas · dific. %d" % [float(c.length) / 1000.0, int(c.corners), int(c.difficulty)], 17, UI.METAL, "SemiBold"))
	var best: Dictionary = p().stats.best_lap
	if best.has(c.id):
		v.add_child(UI.label("Recorde " + UI.fmt_time(float(best[c.id])), 17, UI.GOLD, "Bold"))
	var b := UI.button("CORRIDA LIVRE" if open else "Etapa %d" % _first_stage(c.id), "secondary" if open else "disabled", 19, 58)
	var cid: String = c.id
	b.pressed.connect(func():
		if not LeagueSystem.unlocked_circuits(p()).has(cid):
			toast("Desbloqueie na etapa %d da liga." % _first_stage(cid), "warn")
			Audio.play("error")
			return
		GameManager.start_free(cid))
	v.add_child(b)
	return pnl
