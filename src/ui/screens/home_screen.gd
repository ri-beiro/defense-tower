extends Screen
## Tela inicial: logotipo, carro em destaque (showroom), próxima etapa e navegação principal.


func build() -> void:
	var pr := p()
	var title := UI.label("APEX RUSH", 96, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(title, Vector2(0.5, 0), Vector2(-360, 108), Vector2(720, 110))
	add_child(title)
	var sub := UI.label("3D  ·  CORRIDA ESTRATÉGICA", 24, UI.ORANGE, "Bold", HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(sub, Vector2(0.5, 0), Vector2(-360, 222), Vector2(720, 34))
	add_child(sub)
	# zona de toque para girar o carro
	var drag := Control.new()
	UI.place(drag, Vector2(0, 0), Vector2(0, 250), Vector2(720, 330))
	drag.gui_input.connect(func(ev): main.showroom_input(ev))
	add_child(drag)
	var drv := DataDB.driver(pr.active_driver)
	var info := UI.vbox(2)
	UI.place(info, Vector2(0, 0), Vector2(30, 262), Vector2(660, 40))
	info.add_child(UI.label("%s  ·  POTÊNCIA %d" % [String(drv.name).to_upper(), GameManager.player_power()], 24, UI.TEXT, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
	add_child(info)
	# painel inferior
	var panel := UI.vbox(14)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 26
	panel.offset_right = -26
	panel.offset_top = -650
	panel.offset_bottom = -30
	add_child(panel)
	var n := int(pr.leagues.unlocked)
	var st := DataDB.stage(n)
	var next_card := UI.panel(Color(0.07, 0.07, 0.09, 0.92), 18, UI.LINE, 1, 18)
	var nv := UI.vbox(4)
	next_card.add_child(nv)
	var hl := UI.hbox(10)
	hl.add_child(UI.label("LIGA %s · ETAPA %d" % [String(st.tier_name).to_upper(), n], 22, UI.ORANGE, "Black"))
	hl.add_child(UI.spacer())
	var rec := int(st.recommended_power)
	var pw := GameManager.player_power()
	hl.add_child(UI.label("Recom. %d" % rec, 20, UI.GREEN if pw >= rec else Color("ff8a6a"), "Bold"))
	nv.add_child(hl)
	nv.add_child(UI.label(String(st.name), 34, Color.WHITE, "Black"))
	nv.add_child(UI.label("%s  ·  objetivo: top %d" % [DataDB.circuit(st.circuit).name, int(st.objective.max)], 22, UI.METAL, "SemiBold"))
	panel.add_child(next_card)
	var play := UI.button("JOGAR", "primary", 44, 116)
	play.pressed.connect(func(): GameManager.start_league(n))
	panel.add_child(play)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	panel.add_child(grid)
	var claim_m := MissionSystem.claimable_count(pr)
	var claim_p := PassSystem.claimable_count(pr)
	var items := [["GARAGEM", "garage", 0], ["PILOTOS", "drivers", 0], ["LIGAS", "leagues", 0], ["CIRCUITOS", "circuits", 0],
		["GRAND PRIX", "gp", 0], ["RACING PASS", "pass", claim_p], ["MISSÕES", "missions", claim_m], ["CONFIGURAÇÕES", "settings", 0]]
	for it in items:
		var b := UI.button(it[0] + ("  •%d" % it[2] if it[2] > 0 else ""), "secondary", 24, 74)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if it[1] == "gp" and not LeagueSystem.gp_unlocked(pr):
			b.text = "GRAND PRIX 🔒"
		if it[2] > 0:
			b.add_theme_color_override("font_color", UI.GOLD)
		var target: String = it[1]
		b.pressed.connect(func(): go(target))
		grid.add_child(b)
