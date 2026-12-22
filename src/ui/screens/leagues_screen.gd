extends Screen
## Ligas: 7 divisões (Bronze → Campeão), 30 etapas com desbloqueio progressivo, estrelas e recordes.
## Uma divisão por vez (fileira de medalhas no topo), cabeçalho com o progresso e a trilha das
## etapas: arte do circuito, nome, objetivo e estrelas. Só a etapa atual tem botão grande.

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
	v.add_child(_tier_strip(tiers))
	v.add_child(_tier_header(tier, col, stages, tiers.size()))
	var trail := Trail.new()
	trail.col = col
	trail.add_theme_constant_override("separation", 14)
	for st in stages:
		var row := _stage_row(st, col)
		trail.add_child(row)
		if LeagueSystem.is_unlocked(pr, int(st.n)):
			trail.open_rows += 1
	v.add_child(trail)
	if tier_idx + 1 < tiers.size():
		v.add_child(_next_tier(tiers[tier_idx + 1]))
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
	return pnl


## Fileira com as medalhas das 7 divisões: a escolhida cresce; as fechadas ficam apagadas.
func _tier_strip(tiers: Array) -> Control:
	var pr := p()
	var wrap := PanelContainer.new()
	var ws := UI.box(Color(0.015, 0.025, 0.075, 0.82), 24, Color(1, 1, 1, 0.12), 2, 8)
	wrap.add_theme_stylebox_override("panel", ws)
	var h := UI.hbox(0)
	wrap.add_child(h)
	for i in tiers.size():
		var t: Dictionary = tiers[i]
		var first_n := 1
		for st in DataDB.stages():
			if st.tier == t.id:
				first_n = int(st.n)
				break
		var open := LeagueSystem.is_unlocked(pr, first_n)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 78)
		for k in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
		var sel := i == tier_idx
		var sz := 74.0 if sel else 54.0
		if sel:
			var gl := Glow.new()
			gl.col = TIER_COLORS.get(t.id, UI.ORANGE)
			gl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			b.add_child(gl)
		var bd := TierBadge.new().setup(t.id)
		UI.place(bd, Vector2(0.5, 0.5), Vector2(-sz * 0.5, -sz * 0.5), Vector2(sz, sz))
		if not open:
			bd.modulate = Color(0.45, 0.5, 0.68, 0.8)
		b.add_child(bd)
		if not open:
			var lk := MenuIcon.new().setup("lock")
			UI.place(lk, Vector2(0.5, 0.5), Vector2(4, 4), Vector2(28, 28))
			b.add_child(lk)
		if sel and not get_meta("tier_pop", false):
			UI.pop(bd, 0.6)
		var ii := i
		b.pressed.connect(func():
			if ii == tier_idx:
				return
			tier_idx = ii
			Audio.play("tab", -6.0, 0.9 + 0.05 * ii)
			refresh()
			cascade())
		h.add_child(b)
	return wrap


## Convite para a próxima divisão no fim da trilha.
func _next_tier(t: Dictionary) -> Control:
	var col: Color = TIER_COLORS.get(t.id, UI.ORANGE)
	var pnl := UI.panel(col.darkened(0.76).lerp(UI.PANEL, 0.3), 24, col.darkened(0.35), 2, 18)
	var h := UI.hbox(16)
	pnl.add_child(h)
	var bd := TierBadge.new().setup(t.id)
	bd.custom_minimum_size = Vector2(84, 88)
	h.add_child(bd)
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(UI.label("A seguir", 18, UI.MUTED, "Bold"))
	v.add_child(UI.label("Liga " + String(t.name), 30, Color.WHITE, "Black"))
	v.add_child(UI.label("Vença a final desta divisão para subir", 18, col.lightened(0.4), "Bold"))
	h.add_child(v)
	return pnl


## Trilha: linha vertical ligando os discos das etapas (cheia até onde já abriu).
class Trail extends VBoxContainer:
	var col := Color.WHITE
	var open_rows := 0
	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			queue_redraw()
	func _draw() -> void:
		var x := 44.0
		for i in get_child_count() - 1:
			var a: Control = get_child(i)
			var b: Control = get_child(i + 1)
			var on := i + 1 < open_rows
			for dx in [0.0]:
				draw_line(Vector2(x + dx, a.position.y + a.size.y - 6), Vector2(x + dx, b.position.y + 6), Color(0.02, 0.03, 0.08), 16.0)
				draw_line(Vector2(x + dx, a.position.y + a.size.y - 6), Vector2(x + dx, b.position.y + 6), col if on else Color("3a4670"), 8.0)


class Glow extends Control:
	var col := Color.WHITE
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for i in 6:
			draw_circle(size * 0.5, 50.0 - i * 5.0, Color(col, 0.06))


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
	disc.add_theme_stylebox_override("panel", UI.box(dc.darkened(0.55), 26, dc, 3, 0))
	disc.custom_minimum_size = Vector2(52, 52)
	disc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	disc.add_child(UI.label(str(n), 24, Color.WHITE if unlocked else UI.MUTED, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	h.add_child(disc)
	var thumb := Control.new()
	thumb.custom_minimum_size = Vector2(116, 84)
	thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := ArtCard.new().setup(String(DataDB.circuit(st.circuit).get("style", "tecnico")), 14.0, unlocked)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.focus_y = 0.1
	thumb.add_child(art)
	var mm := TrackMinimap.new().setup(st.circuit, Color.WHITE if unlocked else Color(1, 1, 1, 0.4))
	mm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mm.offset_left = 18
	mm.offset_right = -18
	mm.offset_top = 8
	mm.offset_bottom = -8
	mm.width = 3.5
	thumb.add_child(mm)
	h.add_child(thumb)
	var info := UI.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nm := UI.label(String(st.name), 24, Color.WHITE if unlocked else UI.MUTED, "Black")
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
		var b := ListKit.action("CORRER", "primary", 132.0)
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
