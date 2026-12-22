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
		refresh(), [MissionSystem.claimable_count(pr) - ach_ready, ach_ready], accent()))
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
	v.add_child(_day_card(pr, left))
	if eff.clock_back:
		var w := UI.label("O relógio do aparelho voltou no tempo — as missões seguem o último horário válido.", 18, UI.GOLD, "SemiBold")
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(w)
	for i in pr.missions.list.size():
		v.add_child(_mission_row(i))
	# atalho para o que falta pouco: a conquista mais perto e os desafios do passe
	var near := {}
	var best := -1.0
	for a in DataDB.progression().achievements:
		if MissionSystem.achievement_state(pr, a) in ["ready", "claimed"]:
			continue
		var k := float(mini(MissionSystem.stat_value(pr, a.stat), int(a.target))) / float(a.target)
		if k > best:
			best = k
			near = a
	if not near.is_empty():
		section("Falta pouco")
		v.add_child(_ach_row(near))
	section("Mais recompensas")
	v.add_child(_link_card("ticket", "Desafios do passe", "Ganhe XP de temporada e suba de nível", Color("a06bff"), func(): go("pass")))
	v.add_child(_link_card("wrapped_gift", "Presente diário", "Grátis todos os dias na loja", Color("ff58c4"), func(): go("shop")))


## Cartão do dia: anel com as missões concluídas, tempo para renovar e sequência de 7 dias.
func _day_card(pr: Dictionary, left: int) -> Control:
	var done := 0
	var total: int = pr.missions.list.size()
	for m in pr.missions.list:
		if m.claimed or MissionSystem.progress(pr, m) >= int(m.target):
			done += 1
	var pnl := UI.panel(accent().darkened(0.72).lerp(UI.PANEL, 0.35), 26, accent().darkened(0.1), 2, 20)
	var h := UI.hbox(20)
	pnl.add_child(h)
	var ring := DayRing.new()
	ring.col = accent()
	ring.done = done
	ring.total = maxi(1, total)
	ring.custom_minimum_size = Vector2(128, 128)
	ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ring)
	if animate_entry:
		ring.k = 0.0
		ring.create_tween().tween_method(func(x: float):
			ring.k = x
			ring.queue_redraw(), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var vv := UI.vbox(10)
	vv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(vv)
	var top := UI.hbox(8)
	top.add_child(UI.label("Missões de hoje", 28, Color.WHITE, "Black"))
	top.add_child(UI.spacer())
	top.add_child(ListKit.info_pill("stopwatch", "%dh %02dm" % [left / 3600, (left % 3600) / 60]))
	vv.add_child(top)
	var streak := int(pr.missions.get("streak", 0))
	var fl := UI.hbox(6)
	var lit := ((streak - 1) % 7) + 1 if streak > 0 else 0
	for i in 7:
		var on := i < lit
		var bx := PanelContainer.new()
		bx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bx.custom_minimum_size = Vector2(0, 52)
		bx.add_theme_stylebox_override("panel", UI.box(Color(1.0, 0.55, 0.12, 0.28) if on else Color(0, 0, 0.03, 0.4), 13, Color("ffb43a") if on else Color(1, 1, 1, 0.1), 2, 0))
		var c := CenterContainer.new()
		c.add_child(ListKit.img("fire", 32 if on else 26, not on))
		bx.add_child(c)
		fl.add_child(bx)
	vv.add_child(fl)
	vv.add_child(UI.label("%d dia%s seguido%s jogando" % [streak, "" if streak == 1 else "s", "" if streak == 1 else "s"] if streak > 0 else "Jogue hoje para começar uma sequência", 18, UI.TEXT, "Bold"))
	return pnl


func _link_card(icon: String, title_txt: String, sub: String, col: Color, on_press: Callable) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 96)
	var base := col.darkened(0.6).lerp(UI.PANEL, 0.3)
	var st := SkinBox.make(base, 22, Color(0, 0, 0, 0), 0, 8.0, 6.0, 0.12, 14)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st.tinted(base.lightened(0.05)))
	b.add_theme_stylebox_override("pressed", st.tinted(base.lightened(0.08), true))
	UI.press_fx(b)
	var h := UI.hbox(16)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 18
	h.offset_right = -18
	h.offset_bottom = -7
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ListKit.img(icon, 60))
	var v := UI.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for l: Label in [UI.label(title_txt, 25, Color.WHITE, "Black"), UI.label(sub, 18, col.lightened(0.55), "Bold")]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	h.add_child(v)
	var ar := MenuIcon.new().setup("back")
	ar.custom_minimum_size = Vector2(26, 26)
	var flip := Control.new()
	flip.custom_minimum_size = Vector2(26, 26)
	flip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	flip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ar.size = Vector2(26, 26)
	ar.pivot_offset = Vector2(13, 13)
	ar.rotation = PI
	flip.add_child(ar)
	h.add_child(flip)
	b.add_child(h)
	b.pressed.connect(func():
		Audio.play("click", -5.0)
		on_press.call())
	return b


class DayRing extends Control:
	var col := Color.WHITE
	var done := 0
	var total := 3
	var k := 1.0
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 9.0
		draw_circle(c, r + 8.0, Color(0.01, 0.02, 0.06, 0.55), true, -1.0, true)
		for i in total:
			var gap := 0.10
			var a0 := -PI / 2.0 + TAU * i / total + gap
			var a1 := -PI / 2.0 + TAU * (i + 1) / total - gap
			draw_arc(c, r, a0, a1, 32, Color(1, 1, 1, 0.13), 13.0, true)
			var f := clampf(k * total - i, 0.0, 1.0)
			if i < done and f > 0.0:
				draw_arc(c, r, a0, lerpf(a0, a1, f), 32, col, 13.0, true)
				draw_arc(c, r + 3.0, a0, lerpf(a0, a1, f), 32, Color(1, 1, 1, 0.4), 3.0, true)
		var f := UI.font("Black")
		var t := "%d/%d" % [done, total]
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		draw_string(f, c + Vector2(-w * 0.5, 14), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color.WHITE)


func _mission_row(i: int) -> Control:
	var pr := p()
	var m: Dictionary = pr.missions.list[i]
	var prog := MissionSystem.progress(pr, m)
	var ready: bool = prog >= int(m.target) and not m.claimed
	var state := "done" if m.claimed else ("ready" if ready else "normal")
	var pnl := ListKit.row(state)
	var h := UI.hbox(14)
	pnl.add_child(h)
	h.add_child(ListKit.badge(ListKit.STAT_ICON.get(String(m.get("stat", "")), "bullseye"), UI.GREEN if m.claimed else UI.ORANGE, 78.0, m.claimed))
	var info := UI.vbox(8)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var d := UI.label(_plural(m.desc), 24, Color.WHITE if not m.claimed else UI.MUTED, "Bold")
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
		var rc := ListKit.reward_chips(Economy.resolve(p(), m.reward), 22)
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


## "2 corrida(s)" → "2 corridas" (os textos trazem as duas formas).
static func _plural(t: String) -> String:
	var one := RegEx.create_from_string("\\b1 ").search(t) != null
	return t.replace("(s)", "" if one else "s").replace("(ns)", "" if one else "ns")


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
		var rc := ListKit.reward_chips(Economy.resolve(p(), a.reward), 20)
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
