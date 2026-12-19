extends Screen
## Tela inicial: carro no grid de largada (showroom 3D), atalhos laterais redondos
## (missões, Cosmos Prix, Racing Pass, circuitos), cartão da liga com progresso, botão
## INICIAR CORRIDA e atalhos para garagem, pilotos e ligas.


func build() -> void:
	_rounds.clear()
	var pr := p()
	# zona de toque para girar o carro (arrastar abre a garagem girando)
	var drag := Control.new()
	UI.place(drag, Vector2(0, 0), Vector2(150, 230), Vector2(420, 520))
	drag.gui_input.connect(func(ev): main.showroom_input(ev))
	add_child(drag)
	# atalhos laterais
	var claim_m := MissionSystem.claimable_count(pr)
	var claim_p := PassSystem.claimable_count(pr)
	_round(Vector2(0, 0), Vector2(18, 220), "target", "Missões", claim_m, func(): go("missions"))
	var gp_open := LeagueSystem.gp_unlocked(pr)
	_round(Vector2(0, 0), Vector2(18, 380), "cup" if gp_open else "lock", "Cosmos Prix", 0, func(): go("gp"), not gp_open)
	var lv := PassSystem.levels()
	var pass_ratio := 1.0 if int(pr.pass.level) >= lv.size() else float(pr.pass.xp) / float(lv[int(pr.pass.level)].xp)
	_round(Vector2(1, 0), Vector2(-138, 220), "ticket", "Passe", claim_p, func(): go("pass"), false, pass_ratio)
	_round(Vector2(1, 0), Vector2(-138, 380), "map", "Circuitos", 0, func(): go("circuits"))
	_round(Vector2(0, 0), Vector2(18, 540), "shop", "Loja", ShopSystem.free_count(pr, GameManager.now()), func(): go("shop"))
	# painel inferior
	var panel := UI.vbox(14)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 24
	panel.offset_right = -24
	panel.offset_top = -500
	panel.offset_bottom = -28
	panel.alignment = BoxContainer.ALIGNMENT_END
	add_child(panel)
	panel.add_child(_league_card(pr))
	var n := int(pr.leagues.unlocked)
	var play := UI.button("Iniciar corrida", "primary", 40, 112)
	play.pressed.connect(func(): GameManager.start_league(n))
	panel.add_child(play)
	var row := UI.hbox(14)
	for it in [["wrench", "Hangar", "garage"], ["helmet", "Pilotos", "drivers"], ["trophy", "Ligas", "leagues"]]:
		row.add_child(_tile(it[0], it[1], it[2]))
	panel.add_child(row)
	if animate_entry:
		_intro(panel)


## Entrada da tela inicial: painel sobe, atalhos laterais deslizam das bordas.
func _intro(panel: Control) -> void:
	var items: Array = panel.get_children()
	for i in items.size():
		var c: Control = items[i]
		c.modulate.a = 0.0
		var tw := c.create_tween()
		tw.tween_interval(0.06 * i)
		tw.tween_callback(func():
			c.pivot_offset = Vector2(c.size.x * 0.5, c.size.y)
			c.scale = Vector2(0.9, 0.9))
		tw.set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.chain().tween_property(c, "modulate:a", 1.0, 0.2)
		tw.tween_property(c, "scale", Vector2.ONE, 0.4)
	for r in _rounds:
		var side := -1.0 if r.anchor_left < 0.5 else 1.0
		var x0: float = r.position.x
		r.position.x = x0 + side * 160.0
		var tw2 := r.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw2.tween_interval(0.1 + 0.07 * _rounds.find(r))
		tw2.tween_property(r, "position:x", x0, 0.45)


var _rounds: Array[Control] = []
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	# flutuação suave dos atalhos (cada um em fase própria)
	for i in _rounds.size():
		var r := _rounds[i]
		if not is_instance_valid(r):
			continue
		var ic: Control = r.get_meta("float")
		if ic:
			ic.position.y = sin(_t * 1.6 + i * 1.3) * 3.0


func _league_card(pr: Dictionary) -> Control:
	var n := int(pr.leagues.unlocked)
	var st := DataDB.stage(n)
	var tier_id: String = st.tier
	var in_tier := 0
	var done_tier := 0
	for s in DataDB.stages():
		if s.tier == tier_id:
			in_tier += 1
			if pr.leagues.stages.get(str(s.n), {}).get("completed", false):
				done_tier += 1
	var card := UI.panel(Color(0.07, 0.1, 0.2, 0.95), 24, UI.LINE, 2, 20)
	var h := UI.hbox(18)
	card.add_child(h)
	var badge := TierBadge.new().setup(tier_id)
	badge.custom_minimum_size = Vector2(112, 120)
	h.add_child(badge)
	var v := UI.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var t := UI.hbox(12)
	t.add_child(UI.label("Liga %s" % st.tier_name, 38, Color.WHITE, "Black"))
	var lvl := UI.label("Nível %d" % int(pr.level), 22, UI.YELLOW, "Bold")
	lvl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.add_child(lvl)
	t.add_child(UI.spacer())
	t.add_child(UI.label("%d/%d etapas" % [done_tier, in_tier], 20, UI.MUTED, "Bold"))
	v.add_child(t)
	v.add_child(UI.bar(float(done_tier) / float(maxi(1, in_tier)), UI.YELLOW, 12))
	var nx := UI.label("Etapa %d · %s · %s · top %d" % [n, st.name, DataDB.circuit(st.circuit).name, int(st.objective.max)], 19, Color(0.85, 0.9, 1.0), "SemiBold")
	nx.clip_text = true
	nx.custom_minimum_size = Vector2(380, 0)
	v.add_child(nx)
	var info := UI.hbox(22)
	var pw := GameManager.player_power()
	var rec := int(st.recommended_power)
	info.add_child(_stat("Potência", str(pw), UI.GREEN if pw >= rec else Color("ff8a6a")))
	info.add_child(_stat("Corridas", str(int(pr.stats.races))))
	info.add_child(_stat("Vitórias", str(int(pr.stats.wins))))
	v.add_child(info)
	return card


func _stat(name: String, val: String, col := Color.WHITE) -> Control:
	var h := UI.hbox(6)
	h.add_child(UI.label(name, 20, UI.MUTED, "SemiBold"))
	h.add_child(UI.label(val, 22, col, "Bold"))
	return h


func _tile(icon: String, text: String, screen: String) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 128)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var base := Color("1c2a5a")
	var st := SkinBox.make(base, 22, Color(0, 0, 0, 0), 0, 8.0, 6.0, 0.12, 6)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st.tinted(base.lightened(0.06)))
	b.add_theme_stylebox_override("pressed", st.tinted(base.lightened(0.12), true))
	UI.press_fx(b)
	var v := UI.vbox(4)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_bottom = -7
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := MenuIcon.new().setup(icon)
	ic.custom_minimum_size = Vector2(0, 80)
	UI.shine(ic, 6.0, randf() * 6.0, 0.4)
	v.add_child(ic)
	var l := UI.label(text, 25, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_shadow_color", Color(0, 0.02, 0.08, 0.7))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	b.add_child(v)
	b.pressed.connect(func():
		Audio.play("click", -4.0)
		go(screen))
	return b


## Botão redondo lateral com ícone, rótulo, selo de pendências e anel de progresso opcional.
func _round(anchor: Vector2, pos: Vector2, icon: String, text: String, badge: int, on_press: Callable, locked := false, ring := -1.0) -> void:
	var root := Control.new()
	UI.place(root, anchor, pos, Vector2(120, 150))
	add_child(root)
	_rounds.append(root)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = Vector2(120, 150)
	root.add_child(holder)
	root.set_meta("float", holder)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.position = Vector2(12, 0)
	b.size = Vector2(96, 96)
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())

	b.pressed.connect(func():
		Audio.play("click", -4.0)
		on_press.call())
	UI.press_fx(b)
	b.button_down.connect(func():
		holder.pivot_offset = Vector2(60, 48)
		holder.create_tween().tween_property(holder, "scale", Vector2(0.92, 0.92), 0.07))
	b.button_up.connect(func():
		holder.create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).tween_property(holder, "scale", Vector2.ONE, 0.5))
	holder.add_child(b)
	root = holder
	if ring >= 0.0:
		var rg := Ring.new()
		rg.value = ring
		rg.position = Vector2(4, -8) + Vector2(8, 8)
		rg.size = Vector2(112, 112)
		rg.position = Vector2(4, -8)
		rg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(rg)
	var ic := MenuIcon.new().setup(icon, Color(1, 1, 1, 0.55) if locked else Color.WHITE)
	ic.position = Vector2(10, -2)
	ic.size = Vector2(100, 100)
	if not locked:
		UI.shine(ic, 5.0, randf() * 5.0, 0.5)
	root.add_child(ic)
	var l := _outlined(UI.label(text, 21, Color.WHITE, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
	l.position = Vector2(-10, 98)
	l.size = Vector2(140, 34)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	if badge > 0:
		var bd := PanelContainer.new()
		bd.add_theme_stylebox_override("panel", UI.box(UI.RED, 16, Color.WHITE, 2, 6))
		bd.position = Vector2(80, -6)
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bd.add_child(UI.label(str(badge), 18, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
		root.add_child(bd)
		# selo pulsa para chamar atenção
		bd.pivot_offset = Vector2(14, 14)
		var tw := bd.create_tween().set_loops()
		tw.tween_property(bd, "scale", Vector2(1.18, 1.18), 0.35).set_trans(Tween.TRANS_SINE)
		tw.tween_property(bd, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_SINE)
		tw.tween_interval(1.4)


func _outlined(l: Label) -> Label:
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.13, 0.9))
	return l


class Ring extends Control:
	var value := 0.0
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 3.0
		draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU, 48, Color(1, 1, 1, 0.12), 6.0, true)
		if value > 0.0:
			draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * clampf(value, 0.0, 1.0), 48, Color("ffd23a"), 6.0, true)
