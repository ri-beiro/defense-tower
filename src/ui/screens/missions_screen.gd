extends Screen
## Missões diárias (renovam pela data do aparelho, com proteção contra voltar o relógio)
## e conquistas permanentes.


func build() -> void:
	var pr := p()
	var now := GameManager.now()
	var eff := MissionSystem.effective_now(pr, now)
	if MissionSystem.refresh(pr, now):
		Save.mark_dirty()
	var v := scroll_area(200, 20)
	var h := UI.hbox()
	h.add_child(UI.label("MISSÕES DIÁRIAS", 26, UI.ORANGE, "Black"))
	h.add_child(UI.spacer())
	var tz := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var local := int(eff.now) + tz
	var left := 86400 - (local % 86400)
	h.add_child(UI.label("novas em %dh %02dm" % [left / 3600, (left % 3600) / 60], 19, UI.METAL, "Bold"))
	v.add_child(h)
	if eff.clock_back:
		var w := UI.label("O relógio do aparelho voltou no tempo — as missões seguem o último horário válido.", 18, UI.GOLD, "SemiBold")
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(w)
	for i in pr.missions.list.size():
		v.add_child(_mission_row(i))
	v.add_child(UI.label("Sequência: %d dia(s)" % int(pr.missions.get("streak", 0)), 18, UI.MUTED, "SemiBold"))
	var ach: Array = DataDB.progression().achievements
	var done := 0
	for a in ach:
		if MissionSystem.achievement_state(pr, a) == "claimed":
			done += 1
	var sh := UI.hbox()
	sh.add_child(UI.label("CONQUISTAS", 26, UI.ORANGE, "Black"))
	sh.add_child(UI.spacer())
	sh.add_child(UI.label("%d/%d" % [done, ach.size()], 22, UI.TEXT, "Black"))
	v.add_child(sh)
	var order := ach.duplicate()
	var rank := {"ready": 0, "locked": 1, "claimed": 2}
	order.sort_custom(func(a, b): return rank[MissionSystem.achievement_state(pr, a)] < rank[MissionSystem.achievement_state(pr, b)])
	for a in order:
		v.add_child(_ach_row(a))
	v.add_child(UI.spacer(20))


func _mission_row(i: int) -> Control:
	var pr := p()
	var m: Dictionary = pr.missions.list[i]
	var prog := MissionSystem.progress(pr, m)
	var ready: bool = prog >= int(m.target) and not m.claimed
	var pnl := UI.panel(UI.PANEL2, 14, UI.GOLD if ready else UI.LINE, 2 if ready else 1, 14)
	var vv := UI.vbox(6)
	pnl.add_child(vv)
	var h := UI.hbox()
	var d := UI.label(m.desc, 22, Color.WHITE, "Bold")
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(d)
	h.add_child(UI.label(UI.reward_text(m.reward), 18, UI.GOLD, "Bold"))
	vv.add_child(h)
	var h2 := UI.hbox(10)
	var br := UI.bar(float(prog) / float(m.target), UI.GREEN if m.claimed else UI.ORANGE, 10)
	br.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h2.add_child(br)
	h2.add_child(UI.label("%d/%d" % [prog, int(m.target)], 18, UI.METAL, "Bold"))
	var b := UI.button("" if m.claimed else "RESGATAR", "gold" if ready else "disabled", 18, 50)
	b.custom_minimum_size.x = 140
	if m.claimed:
		UI.button_icon(b, "check", Color.WHITE, 28.0)
	b.pressed.connect(func():
		var r := MissionSystem.claim(pr, i)
		if r.is_empty():
			toast("Missão já resgatada." if m.claimed else "Complete a missão primeiro.", "warn")
			return
		_done("Missão concluída: " + UI.reward_text(r)))
	h2.add_child(b)
	vv.add_child(h2)
	return pnl


func _ach_row(a: Dictionary) -> Control:
	var pr := p()
	var state := MissionSystem.achievement_state(pr, a)
	var cur := mini(MissionSystem.stat_value(pr, a.stat), int(a.target))
	var pnl := UI.panel(UI.PANEL2 if state != "claimed" else Color("0e1310"), 12, UI.GOLD if state == "ready" else UI.LINE, 2 if state == "ready" else 1, 10)
	var h := UI.hbox(10)
	pnl.add_child(h)
	var icon := MenuIcon.new().setup("trophy" if state == "claimed" else "medal", Color.WHITE if state != "locked" else Color(1, 1, 1, 0.5))
	icon.custom_minimum_size = Vector2(46, 46)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(icon)
	var info := UI.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UI.label(a.name, 21, Color.WHITE if state != "locked" else UI.METAL, "Bold"))
	info.add_child(UI.label("%s  ·  %d/%d  ·  %s" % [_ach_desc(a), cur, int(a.target), UI.reward_text(a.reward)], 16, UI.MUTED, "SemiBold"))
	h.add_child(info)
	if state == "ready":
		var b := UI.button("RESGATAR", "gold", 18, 50)
		b.custom_minimum_size.x = 140
		var id: String = a.id
		b.pressed.connect(func():
			var r := MissionSystem.claim_achievement(pr, id)
			if not r.is_empty():
				_done("Conquista: " + UI.reward_text(r)))
		h.add_child(b)
	return pnl


func _ach_desc(a: Dictionary) -> String:
	if a.has("desc"):
		return a.desc
	var names := {"races": "corridas", "wins": "vitórias", "podiums": "pódios", "overtakes": "ultrapassagens", "perfect_starts": "largadas perfeitas",
		"cards_used": "cartas usadas", "merges": "fusões", "clean_races": "corridas limpas", "gp_wins": "títulos de GP",
		"max_part_level": "nível máx. de peça", "drivers_owned": "pilotos", "max_mastery": "maestria máx.", "stage_cleared": "etapas"}
	return String(names.get(a.stat, a.stat))


func _done(msg: String) -> void:
	Audio.play("reward")
	Save.save_now()
	Events.currencies_changed.emit()
	toast(msg, "good")
	refresh()
