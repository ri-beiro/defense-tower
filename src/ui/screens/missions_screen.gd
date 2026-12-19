extends Screen
## Missões diárias (renovam pela data do aparelho, com proteção contra voltar o relógio)
## e conquistas permanentes — em abas, com uma ação por linha e recompensas em ícones.

var tab := 0


func build() -> void:
	var pr := p()
	var now := GameManager.now()
	var eff := MissionSystem.effective_now(pr, now)
	if MissionSystem.refresh(pr, now):
		Save.mark_dirty()
	var v := scroll_area(200, 20)
	var ach: Array = DataDB.progression().achievements
	var ach_ready := 0
	for a in ach:
		if MissionSystem.achievement_state(pr, a) == "ready":
			ach_ready += 1
	v.add_child(ListKit.tabs(["DIÁRIAS", "CONQUISTAS"], tab, func(i):
		tab = i
		refresh(), [MissionSystem.claimable_count(pr) - ach_ready, ach_ready]))
	if tab == 0:
		_daily(v, eff)
	else:
		_achievements(v, ach)
	v.add_child(UI.spacer(20))


func _daily(v: VBoxContainer, eff: Dictionary) -> void:
	var pr := p()
	var tz := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var local := int(eff.now) + tz
	var left := 86400 - (local % 86400)
	var h := UI.hbox(10)
	h.add_child(ListKit.info_pill("stopwatch", "Novas em %dh %02dm" % [left / 3600, (left % 3600) / 60]))
	h.add_child(UI.spacer())
	var streak := int(pr.missions.get("streak", 0))
	if streak > 0:
		h.add_child(ListKit.info_pill("fire", "%d dia%s seguido%s" % [streak, "" if streak == 1 else "s", "" if streak == 1 else "s"], UI.ORANGE))
	v.add_child(h)
	if eff.clock_back:
		var w := UI.label("O relógio do aparelho voltou no tempo — as missões seguem o último horário válido.", 18, UI.GOLD, "SemiBold")
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(w)
	for i in pr.missions.list.size():
		v.add_child(_mission_row(i))


func _mission_row(i: int) -> Control:
	var pr := p()
	var m: Dictionary = pr.missions.list[i]
	var prog := MissionSystem.progress(pr, m)
	var ready: bool = prog >= int(m.target) and not m.claimed
	var state := "done" if m.claimed else ("ready" if ready else "normal")
	var pnl := ListKit.row(state)
	var h := UI.hbox(14)
	pnl.add_child(h)
	h.add_child(ListKit.badge(ListKit.STAT_ICON.get(String(m.get("stat", "")), "bullseye"), UI.GREEN if m.claimed else UI.ORANGE, 68.0, m.claimed))
	var info := UI.vbox(8)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var d := UI.label(m.desc, 23, Color.WHITE if not m.claimed else UI.MUTED, "Bold")
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(d)
	if m.claimed:
		info.add_child(UI.label("Concluída", 18, UI.GREEN, "Bold"))
	else:
		info.add_child(ListKit.progress(prog, int(m.target), UI.GOLD if ready else UI.ORANGE))
	h.add_child(info)
	var right := UI.vbox(6)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	if m.claimed:
		right.add_child(ListKit.done_mark(44.0))
	else:
		var rc := ListKit.reward_chips(m.reward, 22)
		rc.alignment = BoxContainer.ALIGNMENT_CENTER
		right.add_child(rc)
		if ready:
			var b := ListKit.action("RESGATAR", "gold", 150.0)
			b.pressed.connect(func():
				var r := MissionSystem.claim(pr, i)
				if not r.is_empty():
					_done("Missão concluída: " + UI.reward_text(r)))
			right.add_child(b)
	h.add_child(right)
	return pnl


func _achievements(v: VBoxContainer, ach: Array) -> void:
	var pr := p()
	var done := 0
	for a in ach:
		if MissionSystem.achievement_state(pr, a) == "claimed":
			done += 1
	var head := UI.panel(UI.PANEL, 18, UI.LINE, 1, 16)
	var hh := UI.hbox(14)
	head.add_child(hh)
	hh.add_child(ListKit.img("trophy", 56))
	var hv := UI.vbox(6)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := UI.hbox()
	t.add_child(UI.label("Conquistas", 26, Color.WHITE, "Black"))
	t.add_child(UI.spacer())
	t.add_child(UI.label("%d/%d" % [done, ach.size()], 24, UI.GOLD, "Black"))
	hv.add_child(t)
	hv.add_child(UI.bar(float(done) / float(maxi(1, ach.size())), UI.GOLD, 10))
	hh.add_child(hv)
	v.add_child(head)
	# prontas primeiro, depois as mais perto de completar; concluídas no fim
	var order := ach.duplicate()
	var score := func(a: Dictionary) -> float:
		var st := MissionSystem.achievement_state(pr, a)
		if st == "ready":
			return 2.0
		if st == "claimed":
			return -1.0
		return float(mini(MissionSystem.stat_value(pr, a.stat), int(a.target))) / float(a.target)
	order.sort_custom(func(a, b): return score.call(a) > score.call(b))
	for a in order:
		v.add_child(_ach_row(a))


func _ach_row(a: Dictionary) -> Control:
	var pr := p()
	var state := MissionSystem.achievement_state(pr, a)
	var cur := mini(MissionSystem.stat_value(pr, a.stat), int(a.target))
	var pnl := ListKit.row("ready" if state == "ready" else ("done" if state == "claimed" else "normal"))
	var h := UI.hbox(14)
	pnl.add_child(h)
	h.add_child(ListKit.badge(ListKit.STAT_ICON.get(String(a.stat), "sports_medal"), UI.GOLD if state != "claimed" else UI.GREEN, 60.0, state == "claimed"))
	var info := UI.vbox(6)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UI.label(a.name, 22, Color.WHITE if state != "claimed" else UI.MUTED, "Black"))
	if state == "claimed":
		info.add_child(UI.label(_ach_desc(a), 17, UI.MUTED, "SemiBold"))
	else:
		info.add_child(ListKit.progress(cur, int(a.target), UI.GOLD if state == "ready" else UI.ORANGE, 10))
	h.add_child(info)
	var right := UI.vbox(6)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if state == "claimed":
		right.add_child(ListKit.done_mark(40.0))
	else:
		var rc := ListKit.reward_chips(a.reward, 20)
		rc.alignment = BoxContainer.ALIGNMENT_CENTER
		right.add_child(rc)
		if state == "ready":
			var b := ListKit.action("RESGATAR", "gold", 150.0)
			var id: String = a.id
			b.pressed.connect(func():
				var r := MissionSystem.claim_achievement(pr, id)
				if not r.is_empty():
					_done("Conquista: " + UI.reward_text(r)))
			right.add_child(b)
	h.add_child(right)
	return pnl


func _ach_desc(a: Dictionary) -> String:
	if a.has("desc"):
		return a.desc
	var names := {"races": "corridas", "wins": "vitórias", "podiums": "pódios", "overtakes": "ultrapassagens", "perfect_starts": "largadas perfeitas",
		"cards_used": "cartas usadas", "merges": "fusões", "clean_races": "corridas limpas", "gp_wins": "títulos do Cosmos Prix",
		"max_part_level": "nível máx. de peça", "drivers_owned": "pilotos", "max_mastery": "maestria máx.", "stage_cleared": "etapas"}
	return "%d %s" % [int(a.target), String(names.get(a.stat, a.stat))]


func _done(msg: String) -> void:
	Audio.play("reward")
	Save.save_now()
	Events.currencies_changed.emit()
	toast(msg, "good")
	refresh()
