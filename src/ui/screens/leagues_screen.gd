extends Screen
## Ligas: 7 divisões (Bronze → Campeão), 30 etapas com desbloqueio progressivo, estrelas e recordes.

const TIER_COLORS := {"bronze": Color("c8814a"), "prata": Color("c3c9d4"), "ouro": Color("ffc83d"), "platina": Color("7fe3d6"),
	"diamante": Color("6fb6ff"), "elite": Color("ff5a1f"), "campeao": Color("e8112d")}


func build() -> void:
	var pr := p()
	var v := scroll_area(200, 20)
	var cleared := LeagueSystem.cleared_count(pr)
	var stars := 0
	for k in pr.leagues.stages:
		stars += int(pr.leagues.stages[k].stars)
	var head := UI.panel(UI.PANEL, 16, UI.LINE, 1, 16)
	var hv := UI.hbox()
	head.add_child(hv)
	hv.add_child(UI.label("%d/30 etapas" % cleared, 26, Color.WHITE, "Black"))
	hv.add_child(UI.spacer())
	var si := MenuIcon.new().setup("star")
	si.custom_minimum_size = Vector2(34, 34)
	si.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hv.add_child(si)
	hv.add_child(UI.label("%d/90" % stars, 26, UI.GOLD, "Black"))
	v.add_child(head)
	v.add_child(UI.bar(cleared / 30.0, UI.ORANGE, 10))
	var focus: Control = null
	for tier in DataDB.tiers():
		var col: Color = TIER_COLORS.get(tier.id, UI.ORANGE)
		var tl := UI.label("LIGA " + String(tier.name).to_upper(), 28, col, "Black")
		v.add_child(tl)
		for st in DataDB.stages():
			if st.tier != tier.id:
				continue
			var row := _stage_row(st, col)
			v.add_child(row)
			if int(st.n) == int(pr.leagues.unlocked):
				focus = row
	v.add_child(UI.spacer(20))
	if focus:
		_scroll_to.call_deferred(focus)


func _scroll_to(c: Control) -> void:
	var sc := content.get_parent() as ScrollContainer
	if sc and is_instance_valid(c):
		sc.scroll_vertical = int(maxf(0.0, c.position.y - 300.0))


func _stage_row(st: Dictionary, col: Color) -> Control:
	var pr := p()
	var n := int(st.n)
	var unlocked := LeagueSystem.is_unlocked(pr, n)
	var rec: Dictionary = pr.leagues.stages.get(str(n), {})
	var current := n == int(pr.leagues.unlocked)
	var pnl := UI.panel(UI.PANEL2 if unlocked else Color("0e0f12"), 14, col if current else UI.LINE, 2 if current else 1, 14)
	var h := UI.hbox(14)
	pnl.add_child(h)
	var num := UI.label(str(n), 40, col if unlocked else UI.LINE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	num.custom_minimum_size = Vector2(64, 0)
	h.add_child(num)
	var mm := TrackMinimap.new().setup(st.circuit, col if unlocked else UI.LINE)
	mm.custom_minimum_size = Vector2(96, 80)
	mm.width = 3.0
	h.add_child(mm)
	var info := UI.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UI.label(String(st.name) + ("  · FINAL" if st.final else ""), 24, Color.WHITE if unlocked else UI.MUTED, "Black"))
	info.add_child(UI.label("%s · %d voltas" % [DataDB.circuit(st.circuit).name, int(st.laps)], 18, UI.METAL, "SemiBold"))
	var pw := GameManager.player_power()
	var r2 := UI.hbox(10)
	r2.add_child(UI.label("Top %d" % int(st.objective.max), 18, UI.ORANGE, "Bold"))
	r2.add_child(UI.label("Pot. rec. %d" % int(st.recommended_power), 18, UI.GREEN if pw >= int(st.recommended_power) else Color("ff8a6a"), "Bold"))
	if int(rec.get("best", 0)) > 0:
		r2.add_child(UI.label("Melhor P%d" % int(rec.best), 18, UI.METAL, "Bold"))
	info.add_child(r2)
	h.add_child(info)
	var right := UI.vbox(4)
	var s := int(rec.get("stars", 0))
	var sr := StarRow.new().setup(s, 3, UI.GOLD, 26.0)
	sr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	right.add_child(sr)
	var b := UI.button("CORRER" if unlocked else "", "primary" if current else ("secondary" if unlocked else "disabled"), 20, 56)
	b.custom_minimum_size.x = 130
	if not unlocked:
		UI.button_icon(b, "lock", Color(1, 1, 1, 0.6), 30.0)
	b.pressed.connect(func():
		if not LeagueSystem.is_unlocked(p(), n):
			toast("Complete a etapa %d para desbloquear." % (n - 1), "warn")
			Audio.play("error")
			return
		GameManager.start_league(n))
	right.add_child(b)
	h.add_child(right)
	return pnl
