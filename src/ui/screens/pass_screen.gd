extends Screen
## Racing Pass offline: temporadas de 28 dias, XP, 30 níveis com recompensas gratuitas e desafios.
## Cabeçalho com o nível atual e abas (Recompensas / Desafios) para não misturar listas.

var tab := 0


func build() -> void:
	var pr := p()
	var now := GameManager.now()
	PassSystem.refresh(pr, now)
	var v := scroll_area(200, 20)
	var lv := PassSystem.levels()
	var level := int(pr.pass.level)
	v.add_child(_header(pr, lv, level, now))
	var ch_left := 0
	for c in DataDB.progression().pass.challenges:
		if not pr.pass.challenges_done.has(c.id):
			ch_left += 1
	v.add_child(ListKit.tabs(["RECOMPENSAS", "DESAFIOS"], tab, func(i):
		tab = i
		refresh(), [PassSystem.claimable_count(pr), 0], accent()))
	var focus: Control = null
	if tab == 0:
		for i in lv.size():
			var r := _level_row(i + 1, lv[i])
			v.add_child(r)
			if focus == null and (PassSystem.can_claim(pr, i + 1) or i + 1 == level + 1):
				focus = r
	else:
		var note := UI.label("%d desafio%s em aberto nesta temporada" % [ch_left, "" if ch_left == 1 else "s"], 19, UI.MUTED, "Bold")
		v.add_child(note)
		var list: Array = DataDB.progression().pass.challenges.duplicate()
		list.sort_custom(func(a, b): return int(pr.pass.challenges_done.has(a.id)) < int(pr.pass.challenges_done.has(b.id)))
		for c in list:
			v.add_child(_challenge_row(c))
	v.add_child(UI.spacer(20))
	if focus and tab == 0:
		_scroll_to.call_deferred(focus)


func _scroll_to(c: Control) -> void:
	var sc := content.get_parent() as ScrollContainer
	if sc and is_instance_valid(c) and c.position.y > 700.0:
		sc.scroll_vertical = int(c.position.y - 420.0)


func _header(pr: Dictionary, lv: Array, level: int, now: int) -> Control:
	var head := UI.card(Color("1b1640"), 22, UI.GOLD.darkened(0.25), 2, 18, 14.0)
	var pnl := PanelContainer.new()
	pnl.add_theme_stylebox_override("panel", head)
	var hv := UI.vbox(12)
	pnl.add_child(hv)
	var top := UI.hbox(12)
	top.add_child(ListKit.img("ticket", 46))
	top.add_child(UI.label("TEMPORADA %d" % int(pr.pass.season), 28, Color.WHITE, "Black"))
	top.add_child(UI.spacer())
	var left := PassSystem.season_end(int(pr.pass.season)) - maxi(now, int(pr.missions.get("max_seen", now)))
	top.add_child(ListKit.info_pill("stopwatch", "%dd %dh" % [left / 86400, (left % 86400) / 3600]))
	hv.add_child(top)
	var mid := UI.hbox(16)
	# disco com o nível
	var disc := PanelContainer.new()
	var ds := UI.box(Color("ffc233"), 44, Color("fff1b8"), 3, 0)
	ds.shadow_color = Color(1, 0.7, 0.1, 0.45)
	ds.shadow_size = 10
	disc.add_theme_stylebox_override("panel", ds)
	disc.custom_minimum_size = Vector2(88, 88)
	disc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var dv := UI.vbox(-10)
	dv.alignment = BoxContainer.ALIGNMENT_CENTER
	dv.add_child(UI.label("NÍVEL", 14, UI.INK, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	dv.add_child(UI.label(str(level), 40, UI.INK, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	disc.add_child(dv)
	mid.add_child(disc)
	var xv := UI.vbox(8)
	xv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var xl := UI.hbox()
	if level < lv.size():
		xl.add_child(UI.label("Próximo: nível %d" % (level + 1), 21, UI.TEXT, "Bold"))
		xl.add_child(UI.spacer())
		xl.add_child(UI.label("%d/%d XP" % [int(pr.pass.xp), int(lv[level].xp)], 21, UI.GOLD, "Black"))
	else:
		xl.add_child(UI.label("Passe completo!", 22, UI.GOLD, "Black"))
	xv.add_child(xl)
	xv.add_child(UI.bar(1.0 if level >= lv.size() else float(pr.pass.xp) / float(lv[level].xp), UI.GOLD, 16))
	xv.add_child(UI.label("%d de %d níveis · tudo gratuito" % [level, lv.size()], 17, UI.MUTED, "SemiBold"))
	mid.add_child(xv)
	hv.add_child(mid)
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
	return pnl


func _level_row(n: int, l: Dictionary) -> Control:
	var pr := p()
	var reached := n <= int(pr.pass.level)
	var claimed: bool = pr.pass.claimed.has(n)
	var ready := reached and not claimed
	var nxt := n == int(pr.pass.level) + 1
	var pnl := ListKit.row("ready" if ready else ("done" if claimed or not reached and not nxt else "normal"))
	var h := UI.hbox(16)
	pnl.add_child(h)
	# número do nível num disco (dourado = alcançado)
	var disc := PanelContainer.new()
	var col := UI.GOLD if reached else (UI.METAL if nxt else UI.LINE)
	disc.add_theme_stylebox_override("panel", UI.box(Color(col.r, col.g, col.b, 0.22 if reached else 0.1), 28, col, 2, 0))
	disc.custom_minimum_size = Vector2(56, 56)
	disc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	disc.add_child(UI.label(str(n), 26, Color.WHITE if reached or nxt else UI.MUTED, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	h.add_child(disc)
	var rc := ListKit.reward_chips(l.reward, 24, not reached and not nxt)
	rc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(rc)
	if claimed:
		h.add_child(ListKit.done_mark(40.0))
	elif ready:
		var b := ListKit.action("RESGATAR", "gold", 150.0)
		b.pressed.connect(func():
			if PassSystem.can_claim(pr, n):
				var r := PassSystem.claim(pr, n)
				_done("Nível %d: %s" % [n, UI.reward_text(r)]))
		h.add_child(b)
	else:
		var lk := MenuIcon.new().setup("lock", Color(1, 1, 1, 0.55))
		lk.custom_minimum_size = Vector2(34, 34)
		lk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(lk)
	return pnl


func _challenge_row(c: Dictionary) -> Control:
	var pr := p()
	var done: bool = pr.pass.challenges_done.has(c.id)
	var prog := PassSystem.challenge_progress(pr, c)
	var pnl := ListKit.row("done" if done else "normal")
	var h := UI.hbox(14)
	pnl.add_child(h)
	h.add_child(ListKit.badge(ListKit.STAT_ICON.get(String(c.get("stat", "")), "bullseye"), UI.GREEN if done else Color("8f7bff"), 60.0, done))
	var info := UI.vbox(6)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UI.label(c.desc, 22, Color.WHITE if not done else UI.MUTED, "Bold"))
	if done:
		info.add_child(UI.label("Concluído", 18, UI.GREEN, "Bold"))
	else:
		info.add_child(ListKit.progress(prog, int(c.target), Color("8f7bff"), 10))
	h.add_child(info)
	h.add_child(ListKit.xp_chip(int(c.xp), 22, done))
	return pnl


func _done(msg: String) -> void:
	Audio.play("reward")
	Save.save_now()
	Events.currencies_changed.emit()
	toast(msg, "good")
	refresh()
