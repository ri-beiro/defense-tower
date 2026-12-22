extends Screen
## Tela inicial: nave no grid de largada (showroom 3D), atalhos laterais (missões, Cosmos Prix,
## passe, circuitos), cartão da próxima corrida com a arte do circuito e o botão de correr.
## Loja, Hangar, Pilotos e Ligas ficam na barra de abas.

const TIER_COLORS := {"bronze": Color("cd7f45"), "prata": Color("c3cbd6"), "ouro": Color("ffc83d"), "platina": Color("7fe3d6"),
	"diamante": Color("6fb6ff"), "elite": Color("ff7a3d"), "campeao": Color("ff3d5a")}

var _rounds: Array[Control] = []
var _t := 0.0


func build() -> void:
	_rounds.clear()
	var pr := p()
	# arrastar na nave gira
	var drag := Control.new()
	UI.place(drag, Vector2(0, 0), Vector2(150, 230), Vector2(420, 480))
	drag.gui_input.connect(func(ev): main.showroom_input(ev))
	add_child(drag)
	# nome do jogo pequeno no topo dá identidade sem ocupar espaço
	var claim_m := MissionSystem.claimable_count(pr)
	var claim_p := PassSystem.claimable_count(pr)
	_round(Vector2(0, 0), Vector2(18, 150), "target", "Missões", claim_m, func(): go("missions"))
	var gp_open := LeagueSystem.gp_unlocked(pr)
	_round(Vector2(0, 0), Vector2(18, 312), "cup" if gp_open else "lock", "Cosmos Prix", 0, func(): go("gp"), not gp_open)
	var lv := PassSystem.levels()
	var pass_ratio := 1.0 if int(pr.pass.level) >= lv.size() else float(pr.pass.xp) / float(lv[int(pr.pass.level)].xp)
	_round(Vector2(1, 0), Vector2(-138, 150), "ticket", "Passe", claim_p, func(): go("pass"), false, pass_ratio)
	_round(Vector2(1, 0), Vector2(-138, 312), "map", "Circuitos", 0, func(): go("circuits"))
	# painel inferior
	var panel := UI.vbox(16)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 22
	panel.offset_right = -22
	panel.offset_top = -500 - Dock.H
	panel.offset_bottom = -34 - Dock.H
	panel.alignment = BoxContainer.ALIGNMENT_END
	add_child(panel)
	panel.add_child(_race_card(pr))
	var n := int(pr.leagues.unlocked)
	var play := UI.button("INICIAR CORRIDA", "primary", 44, 122)
	play.pressed.connect(func(): GameManager.start_league(n))
	panel.add_child(play)
	var tw := play.create_tween().set_loops()
	tw.tween_interval(1.6)
	tw.tween_callback(func(): play.pivot_offset = play.size * 0.5)
	tw.tween_property(play, "scale", Vector2(1.025, 1.04), 0.16).set_trans(Tween.TRANS_SINE)
	tw.tween_property(play, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if animate_entry:
		_intro(panel)


## Entrada: painel sobe, atalhos laterais deslizam das bordas.
func _intro(panel: Control) -> void:
	cascade(panel.get_children())
	for r in _rounds:
		var h: Control = r.get_meta("float")
		h.scale = Vector2(0.55, 0.55)
		h.pivot_offset = Vector2(60, 60)
		var tw2 := h.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var d := 0.08 + 0.05 * _rounds.find(r)
		tw2.tween_property(h, "scale", Vector2.ONE, 0.4).set_delay(d)


func _process(delta: float) -> void:
	_t += delta
	# flutuação suave dos atalhos (cada um em fase própria)
	for i in _rounds.size():
		var r := _rounds[i]
		if is_instance_valid(r):
			(r.get_meta("float") as Control).position.y = sin(_t * 1.6 + i * 1.3) * 3.5


## Próxima corrida: arte do circuito, traçado, liga e progresso. Tocar abre as Ligas.
func _race_card(pr: Dictionary) -> Control:
	var n := int(pr.leagues.unlocked)
	var st := DataDB.stage(n)
	var ci := DataDB.circuit(st.circuit)
	var tier_id: String = st.tier
	var col: Color = TIER_COLORS.get(tier_id, UI.ORANGE)
	var in_tier := 0
	var done_tier := 0
	for s in DataDB.stages():
		if s.tier == tier_id:
			in_tier += 1
			if int(pr.leagues.stages.get(str(int(s.n)), {}).get("stars", 0)) > 0:
				done_tier += 1
	var card := UI.panel(Color("16224a"), 28, col, 3, 0)
	var root := Control.new()
	root.custom_minimum_size = Vector2(0, 236)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(root)
	var art := ArtCard.new().setup(String(ci.get("style", "tecnico")), 23.0)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.offset_left = 5
	art.offset_right = -5
	art.offset_top = 5
	art.offset_bottom = -88
	art.focus_y = 0.25
	art.bottom = Color(0.8, 0.82, 0.95)
	root.add_child(art)
	# véu à esquerda para o texto
	var veil := GradientPanel.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.offset_left = 5
	veil.offset_top = 5
	veil.offset_right = -220
	veil.offset_bottom = -88
	root.add_child(veil)
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", SkinBox.make(UI.RED.lightened(0.08), 12, Color(0, 0, 0, 0), 0, 4.0, 3.0, 0.12, 12))
	tag.position = Vector2(20, 18)
	tag.add_child(UI.label("PRÓXIMA CORRIDA", 16, Color.WHITE, "Black"))
	root.add_child(tag)
	var nm := _outlined(UI.label(String(ci.name), 34, Color.WHITE, "Black"))
	nm.position = Vector2(22, 54)
	root.add_child(nm)
	var sub := _outlined(UI.label("Etapa %d · %s · chegue no top %d" % [n, st.name, int(st.objective.max)], 19, Color(0.92, 0.95, 1.0), "Bold"))
	sub.position = Vector2(23, 100)
	root.add_child(sub)
	var mm := TrackMinimap.new().setup(st.circuit, Color.WHITE)
	mm.width = 5.0
	UI.place(mm, Vector2(1, 0), Vector2(-190, 20), Vector2(166, 116))
	root.add_child(mm)
	# faixa da liga
	var h := UI.hbox(14)
	h.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	h.offset_left = 16
	h.offset_right = -18
	h.offset_top = -82
	h.offset_bottom = -10
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(h)
	var badge := TierBadge.new().setup(tier_id)
	badge.custom_minimum_size = Vector2(68, 72)
	h.add_child(badge)
	var v := UI.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var t := UI.hbox(8)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_child(UI.label("Liga %s" % st.tier_name, 27, Color.WHITE, "Black"))
	t.add_child(UI.label("%d/%d" % [done_tier, in_tier], 20, col.lightened(0.35), "Black"))
	t.add_child(UI.spacer())
	var pw := GameManager.player_power()
	var ok := pw >= int(st.recommended_power)
	t.add_child(ListKit.img("high_voltage", 26))
	t.add_child(UI.label("%d" % pw, 24, UI.GREEN if ok else Color("ff8a6a"), "Black"))
	t.add_child(UI.label("/ %d" % int(st.recommended_power), 18, UI.MUTED, "Bold"))
	v.add_child(t)
	v.add_child(UI.bar(float(done_tier) / float(maxi(1, in_tier)), col, 14))
	for c in t.get_children():
		if c is Control:
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and Rect2(Vector2.ZERO, card.size).has_point(ev.position):
			Audio.play("click", -5.0)
			go("leagues"))
	return card


## Botão lateral com ícone, rótulo, selo de pendências e anel de progresso opcional.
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
	b.position = Vector2(4, -4)
	b.size = Vector2(112, 132)
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(func():
		Audio.play("click", -4.0)
		on_press.call())
	b.button_down.connect(func():
		holder.pivot_offset = Vector2(60, 48)
		holder.create_tween().tween_property(holder, "scale", Vector2(0.88, 0.88), 0.07))
	b.button_up.connect(func():
		holder.create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).tween_property(holder, "scale", Vector2.ONE, 0.5))
	holder.add_child(b)
	if ring >= 0.0:
		var rg := Ring.new()
		rg.value = ring
		rg.position = Vector2(2, -10)
		rg.size = Vector2(116, 116)
		rg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(rg)
	var ic := MenuIcon.new().setup(icon, Color(1, 1, 1, 0.55) if locked else Color.WHITE)
	ic.position = Vector2(8, -4)
	ic.size = Vector2(104, 104)
	if not locked:
		UI.shine(ic, 5.0, randf() * 5.0, 0.5)
	holder.add_child(ic)
	# etiqueta escura: legível sobre qualquer cenário
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", UI.box(Color(0.02, 0.035, 0.1, 0.82), 14, Color(1, 1, 1, 0.16), 2, 8))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.label(text, 18, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.custom_minimum_size = Vector2(98, 0)
	tag.add_child(l)
	tag.position = Vector2(3, 98)
	tag.size = Vector2(114, 34)
	holder.add_child(tag)
	if badge > 0:
		var bd := UI.badge_dot(badge)
		bd.position = Vector2(82, -8)
		holder.add_child(bd)


func _outlined(l: Label) -> Label:
	l.add_theme_constant_override("outline_size", 9)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.045, 0.13, 0.92))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


class GradientPanel extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var pts := SkinBox._rrect(Rect2(Vector2.ZERO, size), 23.0, 8)
		var cols := PackedColorArray()
		for q in pts:
			cols.append(Color(0.03, 0.05, 0.16, 0.72 * (1.0 - clampf(q.x / size.x, 0.0, 1.0))))
		draw_polygon(pts, cols)


class Ring extends Control:
	var value := 0.0
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 4.0
		draw_arc(c, r, 0, TAU, 48, Color(0.03, 0.05, 0.14, 0.75), 11.0, true)
		draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.14), 6.0, true)
		if value > 0.0:
			draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * clampf(value, 0.0, 1.0), 48, Color("ffd23a"), 6.0, true)
