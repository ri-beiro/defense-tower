extends Screen
## Ligas: 7 divisões (Bronze → Campeão), 30 etapas com desbloqueio progressivo, estrelas e recordes.
## Uma divisão por vez (setas ‹ ›), cabeçalho com a medalha e o progresso, linhas enxutas:
## número, traçado, nome, objetivo e estrelas. Só a etapa atual tem botão grande de correr.

const TIER_COLORS := {"bronze": Color("c8814a"), "prata": Color("c3c9d4"), "ouro": Color("ffc83d"), "platina": Color("7fe3d6"),
	"diamante": Color("6fb6ff"), "elite": Color("ff5a1f"), "campeao": Color("e8112d")}
const TIER_ICONS := {"bronze": "3rd_place_medal", "prata": "2nd_place_medal", "ouro": "1st_place_medal", "platina": "military_medal",
	"diamante": "gem_stone", "elite": "trophy", "campeao": "crown"}

var tier_idx := -1


func build() -> void:
	var pr := p()
	var tiers := DataDB.tiers()
	if tier_idx < 0:
		var cur := DataDB.stage(clampi(int(pr.leagues.unlocked), 1, DataDB.stages().size()))
		tier_idx = 0
		for i in tiers.size():
			if tiers[i].id == cur.get("tier", ""):
				tier_idx = i
	var tier: Dictionary = tiers[tier_idx]
	var col: Color = TIER_COLORS.get(tier.id, UI.ORANGE)
	var v := scroll_area(200, 20)
	var stages: Array = []
	for st in DataDB.stages():
		if st.tier == tier.id:
			stages.append(st)
	v.add_child(_tier_header(tier, col, stages, tiers.size()))
	for st in stages:
		v.add_child(_stage_row(st, col))
	# resumo geral discreto no fim
	var cleared := LeagueSystem.cleared_count(pr)
	var stars := 0
	for k in pr.leagues.stages:
		stars += int(pr.leagues.stages[k].stars)
	var foot := UI.hbox(10)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_child(UI.label("Total: %d/%d etapas" % [cleared, DataDB.stages().size()], 19, UI.MUTED, "Bold"))
	foot.add_child(ListKit.img("star", 24))
	foot.add_child(UI.label("%d/%d" % [stars, DataDB.stages().size() * 3], 19, UI.MUTED, "Bold"))
	v.add_child(UI.spacer(4))
	v.add_child(foot)
	v.add_child(UI.spacer(20))


func _tier_header(tier: Dictionary, col: Color, stages: Array, n_tiers: int) -> Control:
	var pr := p()
	var done := 0
	var stars := 0
	for st in stages:
		var rec: Dictionary = pr.leagues.stages.get(str(int(st.n)), {})
		stars += int(rec.get("stars", 0))
		if int(rec.get("stars", 0)) > 0:
			done += 1
	var open := LeagueSystem.is_unlocked(pr, int(stages[0].n)) if not stages.is_empty() else false
	var pnl := PanelContainer.new()
	pnl.add_theme_stylebox_override("panel", UI.card(col.darkened(0.72), 24, col.darkened(0.1), 2, 14, 14.0))
	var h := UI.hbox(10)
	pnl.add_child(h)
	h.add_child(_arrow("back", tier_idx > 0, -1))
	var mid := UI.vbox(6)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UI.hbox(12)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(ListKit.img(TIER_ICONS.get(tier.id, "sports_medal"), 64, not open))
	var tv := UI.vbox(-4)
	tv.add_child(UI.label("LIGA " + String(tier.name).to_upper(), 30, Color.WHITE if open else UI.METAL, "Black"))
	tv.add_child(UI.label("Divisão %d de %d" % [tier_idx + 1, n_tiers], 17, col.lightened(0.3), "Bold"))
	top.add_child(tv)
	mid.add_child(top)
	var pr_row := UI.hbox(10)
	var br := UI.bar(float(done) / float(maxi(1, stages.size())), col.lightened(0.1), 12)
	br.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pr_row.add_child(br)
	pr_row.add_child(UI.label("%d/%d" % [done, stages.size()], 19, UI.TEXT, "Black"))
	pr_row.add_child(ListKit.img("star", 26))
	pr_row.add_child(UI.label("%d/%d" % [stars, stages.size() * 3], 19, UI.GOLD, "Black"))
	mid.add_child(pr_row)
	h.add_child(mid)
	h.add_child(_arrow("next", tier_idx < n_tiers - 1, 1))
	return pnl


func _arrow(kind: String, enabled: bool, step: int) -> Control:
	var b := UI.button("", "secondary" if enabled else "disabled", 20, 64)
	b.custom_minimum_size = Vector2(58, 64)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ic := UI.button_icon(b, "back", Color(1, 1, 1, 1.0 if enabled else 0.5), 28.0)
	if kind == "next":
		ic.pivot_offset = Vector2(14, 14)
		ic.rotation = PI
	b.pressed.connect(func():
		if not enabled:
			return
		tier_idx += step
		Audio.play("click", -6.0)
		refresh())
	return b


func _stage_row(st: Dictionary, col: Color) -> Control:
	var pr := p()
	var n := int(st.n)
	var unlocked := LeagueSystem.is_unlocked(pr, n)
	var rec: Dictionary = pr.leagues.stages.get(str(n), {})
	var current := n == int(pr.leagues.unlocked)
	var s := int(rec.get("stars", 0))
	var pnl := ListKit.row("current" if current else ("locked" if not unlocked else "normal"))
	var h := UI.hbox(14)
	pnl.add_child(h)
	# número da etapa num disco na cor da liga
	var disc := PanelContainer.new()
	var dc := col if unlocked else UI.LINE
	disc.add_theme_stylebox_override("panel", UI.box(Color(dc.r, dc.g, dc.b, 0.2), 26, dc, 2, 0))
	disc.custom_minimum_size = Vector2(52, 52)
	disc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	disc.add_child(UI.label(str(n), 24, Color.WHITE if unlocked else UI.MUTED, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	h.add_child(disc)
	var mm := TrackMinimap.new().setup(st.circuit, col if unlocked else UI.LINE)
	mm.custom_minimum_size = Vector2(76, 62)
	mm.width = 3.0
	mm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(mm)
	var info := UI.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nm := UI.label(String(st.name), 23, Color.WHITE if unlocked else UI.MUTED, "Black")
	nm.clip_text = true
	info.add_child(nm)
	if unlocked:
		var pw := GameManager.player_power()
		var ok := pw >= int(st.recommended_power)
		var sub := "%sTop %d · Potência %d" % ["FINAL · " if st.final else "", int(st.objective.max), int(st.recommended_power)]
		info.add_child(UI.label(sub, 17, UI.GREEN if ok else Color("ff9a7a"), "Bold"))
	else:
		info.add_child(UI.label("FINAL" if st.final else "Bloqueada", 17, UI.LINE.lightened(0.2), "Bold"))
	h.add_child(info)
	if current:
		var b := ListKit.action("CORRER", "gold", 140.0)
		b.pressed.connect(func(): GameManager.start_league(n))
		h.add_child(b)
	elif unlocked:
		var right := UI.vbox(4)
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		right.add_child(StarRow.new().setup(s, 3, UI.GOLD, 26.0))
		var b2 := UI.button("JOGAR", "secondary", 17, 44)
		b2.custom_minimum_size.x = 100
		b2.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b2.pressed.connect(func(): GameManager.start_league(n))
		right.add_child(b2)
		h.add_child(right)
	else:
		var lk := MenuIcon.new().setup("lock", Color(1, 1, 1, 0.5))
		lk.custom_minimum_size = Vector2(36, 36)
		lk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(lk)
	return pnl
