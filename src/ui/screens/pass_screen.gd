extends Screen
## Racing Pass offline: temporadas de 28 dias, XP, 30 níveis com recompensas gratuitas e desafios.


func build() -> void:
	var pr := p()
	var now := GameManager.now()
	PassSystem.refresh(pr, now)
	var v := scroll_area(200, 20)
	var lv := PassSystem.levels()
	var level := int(pr.pass.level)
	var head := UI.panel(UI.PANEL, 18, UI.GOLD.darkened(0.4), 2, 18)
	var hv := UI.vbox(8)
	head.add_child(hv)
	var h1 := UI.hbox()
	h1.add_child(UI.label("TEMPORADA %d" % int(pr.pass.season), 30, Color.WHITE, "Black"))
	h1.add_child(UI.spacer())
	var left := PassSystem.season_end(int(pr.pass.season)) - maxi(now, int(pr.missions.get("max_seen", now)))
	h1.add_child(UI.label("termina em %dd %dh" % [left / 86400, (left % 86400) / 3600], 20, UI.METAL, "Bold"))
	hv.add_child(h1)
	var h2 := UI.hbox()
	h2.add_child(UI.label("NÍVEL %d/%d" % [level, lv.size()], 26, UI.GOLD, "Black"))
	h2.add_child(UI.spacer())
	if level < lv.size():
		h2.add_child(UI.label("%d/%d XP" % [int(pr.pass.xp), int(lv[level].xp)], 20, UI.TEXT, "Bold"))
	hv.add_child(h2)
	hv.add_child(UI.bar(1.0 if level >= lv.size() else float(pr.pass.xp) / float(lv[level].xp), UI.GOLD, 12))
	hv.add_child(UI.label("Ganhe XP do passe correndo, vencendo e completando desafios. Tudo gratuito.", 18, UI.MUTED, "SemiBold"))
	var claimable := PassSystem.claimable_count(pr)
	if claimable > 0:
		var cb := UI.button("RESGATAR TUDO (%d)" % claimable, "gold", 24, 72)
		cb.pressed.connect(func():
			var total := {}
			for i in lv.size():
				if PassSystem.can_claim(pr, i + 1):
					var r := PassSystem.claim(pr, i + 1)
					for k in r:
						if typeof(r[k]) == TYPE_INT or typeof(r[k]) == TYPE_FLOAT:
							total[k] = int(total.get(k, 0)) + int(r[k])
			_done("Recompensas: " + UI.reward_text(total)))
		hv.add_child(cb)
	v.add_child(head)
	section("DESAFIOS DA TEMPORADA")
	for c in DataDB.progression().pass.challenges:
		var done: bool = pr.pass.challenges_done.has(c.id)
		var prog := PassSystem.challenge_progress(pr, c)
		var pnl := UI.panel(UI.PANEL2, 14, UI.GREEN.darkened(0.4) if done else UI.LINE, 1, 12)
		var cv := UI.vbox(4)
		pnl.add_child(cv)
		var ch := UI.hbox()
		ch.add_child(UI.label(c.desc, 21, Color.WHITE, "Bold"))
		ch.add_child(UI.spacer())
		if done:
			var ck := MenuIcon.new().setup("check")
			ck.custom_minimum_size = Vector2(24, 24)
			ck.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ch.add_child(ck)
		ch.add_child(UI.label("+%d XP" % int(c.xp), 19, UI.GREEN if done else UI.GOLD, "Black"))
		cv.add_child(ch)
		cv.add_child(UI.bar(float(prog) / float(c.target), UI.GREEN if done else UI.ORANGE, 8))
		cv.add_child(UI.label("%d/%d" % [prog, int(c.target)], 17, UI.MUTED, "SemiBold"))
		v.add_child(pnl)
	section("RECOMPENSAS")
	for i in lv.size():
		v.add_child(_level_row(i + 1, lv[i]))
	v.add_child(UI.spacer(20))


func _level_row(n: int, l: Dictionary) -> Control:
	var pr := p()
	var reached := n <= int(pr.pass.level)
	var claimed: bool = pr.pass.claimed.has(n)
	var pnl := UI.panel(UI.PANEL2 if reached else Color("0e0f12"), 12, UI.GOLD if reached and not claimed else UI.LINE, 2 if reached and not claimed else 1, 10)
	var h := UI.hbox(12)
	pnl.add_child(h)
	var nl := UI.label(str(n), 30, UI.GOLD if reached else UI.LINE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	nl.custom_minimum_size = Vector2(56, 0)
	h.add_child(nl)
	var rt := UI.label(UI.reward_text(l.reward), 19, Color.WHITE if reached else UI.MUTED, "SemiBold")
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(rt)
	var b := UI.button("" if claimed else ("RESGATAR" if reached else ""), "gold" if reached and not claimed else "disabled", 18, 52)
	b.custom_minimum_size.x = 140
	if claimed:
		UI.button_icon(b, "check", Color.WHITE, 30.0)
	elif not reached:
		UI.button_icon(b, "lock", Color(1, 1, 1, 0.6), 28.0)
	b.pressed.connect(func():
		if not PassSystem.can_claim(pr, n):
			toast("Já resgatado." if pr.pass.claimed.has(n) else "Alcance o nível %d do passe." % n, "warn")
			return
		var r := PassSystem.claim(pr, n)
		_done("Nível %d: %s" % [n, UI.reward_text(r)]))
	h.add_child(b)
	return pnl


func _done(msg: String) -> void:
	Audio.play("reward")
	Save.save_now()
	Events.currencies_changed.emit()
	toast(msg, "good")
	refresh()
