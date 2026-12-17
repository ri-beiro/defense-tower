class_name RaceHUD
extends Control
## HUD da corrida (retrato): posição, volta, progresso com indicadores dos rivais, velocidade,
## efeitos ativos, distância para rivais, contagem com barra de turbo, seleção de cartas,
## pausa e tela de resultados. Toque esquerdo/direito troca de faixa.

signal lane(dir: int)
signal hold(on: bool)
signal card_picked(i: int)
signal pause_toggled(paused: bool)
signal quit_requested
signal retry_requested
signal continue_requested

var sim: RaceSim
var pos_lbl: Label
var field_lbl: Label
var lap_lbl: Label
var time_lbl: Label
var speed_lbl: Label
var gap_ahead: Label
var gap_behind: Label
var progress: RaceProgress
var effects_box: HBoxContainer
var feed: VBoxContainer
var count_lbl: Label
var turbo_root: Control
var turbo_bar: TurboBar
var hint_lbl: Label
var card_layer: Control
var pause_layer: Control
var result_layer: Control
var _holding := false
var _touch_ids := {}
var _effect_cache := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_top()
	_build_bottom()
	_build_count()
	feed = UI.vbox(6)
	UI.place(feed, Vector2(0.5, 0.0), Vector2(-300, 260), Vector2(600, 300))
	feed.alignment = BoxContainer.ALIGNMENT_BEGIN
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(feed)


func _shadow(l: Label, s := 3) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", s)
	l.add_theme_constant_override("shadow_outline_size", 6)
	return l


func _build_top() -> void:
	var top := Control.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.custom_minimum_size = Vector2(0, 220)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.6))
	g.set_color(1, Color(0, 0, 0, 0))
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	grad.texture = gt
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(grad)
	# posição
	var pbox := UI.hbox(2)
	pbox.position = Vector2(28, 26)
	pbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(pbox)
	pos_lbl = _shadow(UI.label("P8", 84, Color.WHITE, "Black"))
	pbox.add_child(pos_lbl)
	field_lbl = _shadow(UI.label("/8", 36, UI.METAL, "Bold"))
	field_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	field_lbl.custom_minimum_size = Vector2(0, 100)
	pbox.add_child(field_lbl)
	lap_lbl = _shadow(UI.label("VOLTA 1/2", 26, UI.TEXT, "Bold"))
	lap_lbl.position = Vector2(32, 128)
	top.add_child(lap_lbl)
	time_lbl = _shadow(UI.label("0:00.000", 24, UI.METAL, "SemiBold"))
	time_lbl.position = Vector2(32, 160)
	top.add_child(time_lbl)
	# progresso
	progress = RaceProgress.new()
	progress.position = Vector2(220, 46)
	progress.size = Vector2(380, 40)
	top.add_child(progress)
	gap_ahead = _shadow(UI.label("", 24, UI.GREEN, "Bold"))
	gap_ahead.position = Vector2(222, 92)
	top.add_child(gap_ahead)
	gap_behind = _shadow(UI.label("", 24, Color("ff8a8a"), "Bold"))
	gap_behind.position = Vector2(222, 124)
	top.add_child(gap_behind)
	# pausa
	var pb := Button.new()
	pb.text = "II"
	pb.focus_mode = Control.FOCUS_NONE
	pb.custom_minimum_size = Vector2(84, 84)
	pb.add_theme_font_override("font", UI.font("Black"))
	pb.add_theme_font_size_override("font_size", 30)
	pb.add_theme_stylebox_override("normal", UI.box(Color(0, 0, 0, 0.45), 42, Color(1, 1, 1, 0.25), 2, 0))
	pb.add_theme_stylebox_override("hover", UI.box(Color(0, 0, 0, 0.6), 42, Color(1, 1, 1, 0.35), 2, 0))
	pb.add_theme_stylebox_override("pressed", UI.box(Color(0.2, 0.2, 0.2, 0.6), 42, Color(1, 1, 1, 0.35), 2, 0))
	UI.place(pb, Vector2(1, 0), Vector2(-108, 26), Vector2(84, 84))
	pb.pressed.connect(func(): show_pause(true))
	add_child(pb)


func _build_bottom() -> void:
	var bot := Control.new()
	bot.set_anchors_preset(Control.PRESET_FULL_RECT)
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bot)
	speed_lbl = _shadow(UI.label("0", 92, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_RIGHT))
	UI.place(speed_lbl, Vector2(1, 1), Vector2(-300, -190), Vector2(220, 110))
	bot.add_child(speed_lbl)
	var kmh := _shadow(UI.label("KM/H", 24, UI.ORANGE, "Bold"))
	UI.place(kmh, Vector2(1, 1), Vector2(-74, -112), Vector2(70, 30))
	bot.add_child(kmh)
	effects_box = UI.hbox(8)
	UI.place(effects_box, Vector2(0, 1), Vector2(26, -96), Vector2(420, 60))
	bot.add_child(effects_box)
	# setas de faixa (indicação de toque)
	for side in [-1, 1]:
		var a := LaneArrow.new()
		a.dir = side
		UI.place(a, Vector2(0 if side < 0 else 1, 1), Vector2(28 if side < 0 else -118, -118 if side < 0 else -300), Vector2(90, 90))
		a.mouse_filter = Control.MOUSE_FILTER_IGNORE
		a.modulate.a = 0.5
		bot.add_child(a)


func _build_count() -> void:
	count_lbl = _shadow(UI.label("", 220, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER), 6)
	UI.place(count_lbl, Vector2(0.5, 0.5), Vector2(-300, -360), Vector2(600, 260))
	count_lbl.custom_minimum_size = Vector2(600, 260)
	count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(count_lbl)
	turbo_root = Control.new()
	UI.place(turbo_root, Vector2(0.5, 1), Vector2(-280, -360), Vector2(560, 140))
	turbo_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(turbo_root)
	turbo_bar = TurboBar.new()
	turbo_bar.size = Vector2(560, 46)
	turbo_root.add_child(turbo_bar)
	hint_lbl = _shadow(UI.label("SEGURE A TELA PARA CARREGAR O TURBO\nSOLTE NA LARGADA DENTRO DA FAIXA VERDE", 22, UI.TEXT, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
	hint_lbl.position = Vector2(0, 58)
	hint_lbl.custom_minimum_size = Vector2(560, 60)
	turbo_root.add_child(hint_lbl)


# ───────────────────────── entrada ─────────────────────────

func _gui_input(ev: InputEvent) -> void:
	if card_layer or pause_layer or result_layer:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_touch_ids[ev.index] = true
			_press(ev.position)
		else:
			_touch_ids.erase(ev.index)
			if _touch_ids.is_empty() and _holding:
				_holding = false
				hold.emit(false)
		accept_event()
	elif ev is InputEventMouseButton and not DisplayServer.is_touchscreen_available():
		# mouse puro (desktop sem emulação)
		pass


func _press(p: Vector2) -> void:
	if sim and sim.phase == RaceSim.Phase.COUNTDOWN:
		_holding = true
		hold.emit(true)
		return
	lane.emit(-1 if p.x < size.x * 0.5 else 1)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and not ev.echo:
		var k: Key = ev.keycode
		if card_layer and ev.pressed and k >= KEY_1 and k <= KEY_4:
			_pick(k - KEY_1)
			return
		if k == KEY_SPACE:
			if sim and sim.phase == RaceSim.Phase.COUNTDOWN:
				hold.emit(ev.pressed)
		elif ev.pressed and (k == KEY_LEFT or k == KEY_A):
			lane.emit(-1)
		elif ev.pressed and (k == KEY_RIGHT or k == KEY_D):
			lane.emit(1)
		elif ev.pressed and k == KEY_ESCAPE:
			show_pause(pause_layer == null)


# ───────────────────────── atualização ─────────────────────────

func update_hud(s: RaceSim) -> void:
	sim = s
	var p := s.player
	if p == null:
		return
	pos_lbl.text = "P%d" % p.position
	field_lbl.text = "/%d" % s.racers.size()
	lap_lbl.text = "VOLTA %d/%d" % [mini(p.lap, s.laps), s.laps]
	time_lbl.text = UI.fmt_time(s.race_time if not p.finished else p.finish_time)
	speed_lbl.text = str(int(round(p.speed * 3.6)))
	progress.sim = s
	progress.queue_redraw()
	# distância/tempo para os vizinhos
	var a := s.nearest_ahead(p, 400.0)
	var b := s.nearest_behind(p, 400.0)
	gap_ahead.text = ("▲ %s  +%.1fs" % [_short(a.name), (a.dist - p.dist) / maxf(10.0, p.speed)]) if a else ""
	gap_behind.text = ("▼ %s  -%.1fs" % [_short(b.name), (p.dist - b.dist) / maxf(10.0, p.speed)]) if b else ""
	if s.phase == RaceSim.Phase.COUNTDOWN:
		turbo_root.visible = true
		turbo_bar.charge = p.charge
		turbo_bar.window = s.launch_window(p)
		turbo_bar.overheat = p.overheated
		turbo_bar.queue_redraw()
	_update_effects(p)


func _short(n: String) -> String:
	var parts := n.split(" ")
	return parts[parts.size() - 1].replace("\"", "").to_upper()


func _update_effects(p: Racer) -> void:
	var key := ""
	for e in p.effects:
		if e.id != "launch" and float(e.t) < 1.0e8:
			key += "%s%d," % [e.id, int(ceil(float(e.t)))]
		elif e.id != "launch":
			key += e.id + ","
	if p.shields() > 0:
		key += "S%d" % p.shields()
	if key == _effect_cache:
		return
	_effect_cache = key
	for c in effects_box.get_children():
		c.queue_free()
	var shown := 0
	for e in p.effects:
		if e.id == "launch" or shown >= 5:
			continue
		var c := DataDB.card(e.id)
		var col: Color = CardSystem.CATEGORY_COLORS.get(c.get("category", ""), UI.GOLD)
		if e.get("debuff", false):
			col = Color("ff3b3b")
		var chip := UI.panel(Color(0, 0, 0, 0.55), 10, col, 2, 8)
		var h := UI.hbox(4)
		var ic := CardIcon.new()
		ic.icon = c.get("icon", "x")
		ic.color = col
		ic.custom_minimum_size = Vector2(30, 30)
		h.add_child(ic)
		var t := float(e.t)
		h.add_child(UI.label("∞" if t > 1.0e8 else "%d" % int(ceil(t)), 22, UI.TEXT, "Bold"))
		chip.add_child(h)
		effects_box.add_child(chip)
		shown += 1


# ───────────────────────── eventos visuais ─────────────────────────

func countdown(n: int) -> void:
	count_lbl.text = str(n)
	count_lbl.add_theme_color_override("font_color", Color.WHITE)
	_punch(count_lbl)


func go(q: float, perfect: bool, overheat: bool) -> void:
	turbo_root.visible = false
	count_lbl.text = "LARGADA!"
	count_lbl.add_theme_font_size_override("font_size", 120)
	var col := UI.GREEN if perfect else (Color("ff4040") if overheat else UI.GOLD)
	count_lbl.add_theme_color_override("font_color", col)
	_punch(count_lbl)
	if perfect:
		message("LARGADA PERFEITA!", UI.GREEN, 40)
	elif overheat:
		message("MOTOR AFOGADO", Color("ff4040"), 36)
	else:
		message("Turbo %d%%" % int(round(q * 100)), UI.GOLD, 32)
	var tw := create_tween()
	tw.tween_interval(0.8)
	tw.tween_property(count_lbl, "modulate:a", 0.0, 0.4)


func _punch(c: Control) -> void:
	c.modulate.a = 1.0
	c.pivot_offset = c.custom_minimum_size * 0.5
	c.scale = Vector2(1.6, 1.6)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.35)


func message(text: String, col := UI.TEXT, size := 34) -> void:
	var l := _shadow(UI.label(text, size, col, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	l.custom_minimum_size = Vector2(600, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feed.add_child(l)
	if feed.get_child_count() > 4:
		feed.get_child(0).queue_free()
	l.pivot_offset = Vector2(300, 20)
	l.scale = Vector2(0.6, 0.6)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.4)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


# ───────────────────────── cartas ─────────────────────────

func show_cards(ids: Array, gate_idx: int, total: int) -> void:
	if card_layer:
		card_layer.queue_free()
	card_layer = Control.new()
	card_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(card_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.04, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_layer.add_child(dim)
	var v := UI.vbox(18)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 30
	v.offset_right = -30
	v.offset_top = 200
	v.offset_bottom = -80
	card_layer.add_child(v)
	v.add_child(UI.label("PORTÃO DE HABILIDADE %d/%d" % [gate_idx, total], 26, UI.CYAN, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label("ESCOLHA UMA CARTA", 52, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	if sim and sim.player:
		var syn := sim.player.categories
		var parts: Array[String] = []
		for cat in syn:
			parts.append("%s ×%d" % [CardSystem.CATEGORY_NAMES[cat], int(syn[cat])])
		if not parts.is_empty():
			v.add_child(UI.label("Usadas: " + "  ·  ".join(parts), 22, UI.MUTED, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER))
	for i in ids.size():
		var card := _card_widget(ids[i], i)
		v.add_child(card)
		card.modulate.a = 0.0
		var tw := card.create_tween()
		tw.tween_interval(0.06 * i)
		tw.tween_property(card, "modulate:a", 1.0, 0.2)
	if ids.size() <= 3:
		v.add_child(UI.label("Dica: combine 2 cartas da mesma categoria para ativar uma sinergia.", 21, UI.MUTED, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER))


func _card_widget(id: String, i: int) -> Control:
	var c := DataDB.card(id)
	var col: Color = CardSystem.CATEGORY_COLORS.get(c.category, Color.WHITE)
	var rcol: Color = CardSystem.RARITY_COLORS.get(c.rarity, Color.WHITE)
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 176)
	var st := UI.box(Color("15161b"), 18, col, 3, 16)
	st.border_width_left = 12
	btn.add_theme_stylebox_override("normal", st)
	var hv := st.duplicate()
	hv.bg_color = Color("1f2128")
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)
	var h := UI.hbox(18)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 30
	h.offset_right = -20
	h.offset_top = 14
	h.offset_bottom = -14
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(h)
	var icon_bg := PanelContainer.new()
	icon_bg.add_theme_stylebox_override("panel", UI.box(col.darkened(0.6), 16, col, 2, 0))
	icon_bg.custom_minimum_size = Vector2(120, 120)
	icon_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := CardIcon.new()
	ic.icon = c.icon
	ic.color = col.lightened(0.2)
	ic.custom_minimum_size = Vector2(110, 110)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_bg.add_child(ic)
	h.add_child(icon_bg)
	var tv := UI.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(tv)
	var head := UI.hbox(10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(UI.label(String(c.name).to_upper(), 32, Color.WHITE, "Black"))
	tv.add_child(head)
	var tags := UI.label("%s  ·  %s" % [CardSystem.CATEGORY_NAMES[c.category].to_upper(), CardSystem.RARITY_NAMES[c.rarity].to_upper()], 20, rcol, "Bold")
	tv.add_child(tags)
	var d := UI.label(c.desc, 22, UI.METAL, "SemiBold")
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(420, 0)
	tv.add_child(d)
	if sim and sim.player and sim.player.drv.get("cards", []).has(id):
		tv.add_child(UI.label("★ Carta do piloto: +15% intensidade", 19, UI.GOLD, "Bold"))
	btn.pressed.connect(func(): _pick(i))
	return btn


func _pick(i: int) -> void:
	if card_layer == null:
		return
	card_layer.queue_free()
	card_layer = null
	card_picked.emit(i)


# ───────────────────────── pausa ─────────────────────────

func show_pause(on: bool) -> void:
	if result_layer:
		return
	if not on:
		if pause_layer:
			pause_layer.queue_free()
			pause_layer = null
		pause_toggled.emit(false)
		return
	if pause_layer:
		return
	pause_layer = Control.new()
	pause_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pause_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_layer.add_child(dim)
	var v := UI.vbox(20)
	UI.place(v, Vector2(0.5, 0.5), Vector2(-260, -280), Vector2(520, 0))
	v.custom_minimum_size = Vector2(520, 0)
	pause_layer.add_child(v)
	v.add_child(UI.label("PAUSA", 72, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	var b1 := UI.button("CONTINUAR", "primary")
	b1.pressed.connect(func(): show_pause(false))
	v.add_child(b1)
	var b2 := UI.button("REINICIAR CORRIDA", "secondary")
	b2.pressed.connect(func(): retry_requested.emit())
	v.add_child(b2)
	var b3 := UI.button("SAIR (SEM RECOMPENSA)", "ghost")
	b3.pressed.connect(func(): quit_requested.emit())
	v.add_child(b3)
	pause_toggled.emit(true)


# ───────────────────────── resultados ─────────────────────────

func show_results(s: Dictionary) -> void:
	if card_layer:
		card_layer.queue_free()
		card_layer = null
	result_layer = Control.new()
	result_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(result_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.9)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_layer.add_child(dim)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 28
	scroll.offset_right = -28
	scroll.offset_top = 60
	scroll.offset_bottom = -210
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	result_layer.add_child(scroll)
	var v := UI.vbox(14)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	var pos: int = s.pos
	var title := "VITÓRIA!" if pos == 1 else ("PÓDIO!" if pos <= 3 else "%dº LUGAR" % pos)
	var tcol := UI.GOLD if pos == 1 else (UI.METAL if pos <= 3 else UI.TEXT)
	v.add_child(UI.label(String(s.label).to_upper(), 24, UI.MUTED, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
	var big := UI.label(title, 92, tcol, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(big)
	v.add_child(UI.label("P%d de %d   ·   %s" % [pos, s.field, UI.fmt_time(s.time)] + ("   ·   RECORDE!" if s.get("record", false) else ""), 30, UI.TEXT, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
	var st := "Ultrapassagens %d   ·   Colisões %d   ·   Largada %d%%" % [s.overtakes, s.collisions, int(round(float(s.launch_q) * 100))]
	v.add_child(UI.label(st, 22, UI.METAL, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER))
	# objetivo / liga / GP
	if not s.league.is_empty():
		var lg: Dictionary = s.league
		var stars := "★".repeat(int(lg.stars)) + "☆".repeat(3 - int(lg.stars))
		var txt := "Objetivo cumprido  %s" % stars if lg.completed else "Objetivo não cumprido — tente de novo!"
		v.add_child(UI.label(txt, 30, UI.GOLD if lg.completed else Color("ff7070"), "Black", HORIZONTAL_ALIGNMENT_CENTER))
		if lg.unlocked_next:
			v.add_child(UI.label("Próxima etapa liberada!", 24, UI.GREEN, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
	if not s.gp.is_empty():
		var g: Dictionary = s.gp
		v.add_child(UI.label(("GRAND PRIX ENCERRADO — %dº no geral" % g.rank) if g.finished else ("Classificação geral: %dº" % g.rank), 28, UI.GOLD, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	# recompensas
	var rp := UI.panel(UI.PANEL, 16, UI.LINE, 1, 18)
	var rv := UI.vbox(10)
	rp.add_child(rv)
	rv.add_child(UI.label("RECOMPENSAS", 24, UI.ORANGE, "Black"))
	var rh := UI.hbox(22)
	for k in ["credits", "fragments", "materials", "tokens"]:
		if int(s.granted.get(k, 0)) > 0:
			rh.add_child(UI.currency_chip(k, int(s.granted[k]), 30))
	rv.add_child(rh)
	var xp_line := "+%d XP" % int(s.granted.get("xp", 0))
	if int(s.get("level_ups", 0)) > 0:
		xp_line += "   ·   NÍVEL %d!" % int(GameManager.p().level)
	if int(s.get("pass_ups", 0)) > 0:
		xp_line += "   ·   Passe +%d nível" % int(s.pass_ups)
	rv.add_child(UI.label(xp_line, 24, UI.TEXT, "Bold"))
	for part in s.get("parts", []):
		rv.add_child(UI.label("Nova peça: %s nível %d" % [CarStats.CAT_NAMES[part.cat], int(part.level)], 24, UI.CYAN, "Bold"))
	if s.has("driver"):
		rv.add_child(UI.label("Maestria do piloto +%d XP" % int(s.driver.mastery_xp), 22, UI.METAL, "SemiBold"))
	v.add_child(rp)
	# classificação
	var cp := UI.panel(UI.PANEL, 16, UI.LINE, 1, 14)
	var cv := UI.vbox(4)
	cp.add_child(cv)
	for r in s.results:
		var row := UI.hbox(10)
		var me: bool = r.player
		row.add_child(UI.label("%d" % r.pos, 24, UI.GOLD if r.pos <= 3 else UI.MUTED, "Black"))
		var nm := UI.label(r.name + ("  (VOCÊ)" if me else ""), 24, UI.ORANGE if me else UI.TEXT, "Bold")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		row.add_child(nm)
		row.add_child(UI.label(UI.fmt_time(r.time), 22, UI.METAL, "SemiBold"))
		cv.add_child(row)
	v.add_child(cp)
	# botões
	var bb := UI.vbox(12)
	bb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bb.offset_left = 30
	bb.offset_right = -30
	bb.offset_top = -196
	bb.offset_bottom = -20
	result_layer.add_child(bb)
	var cont := UI.button("CONTINUAR", "primary")
	cont.pressed.connect(func(): continue_requested.emit())
	bb.add_child(cont)
	if s.mode != "gp":
		var rep := UI.button("REPETIR CORRIDA", "secondary", 26, 76)
		rep.pressed.connect(func(): retry_requested.emit())
		bb.add_child(rep)
	UI.pop(big, 0.5)
	Audio.play("win" if pos <= 3 else "lose", -2.0, 1.0, 0.0)


# ───────────────────────── widgets desenhados ─────────────────────────

class RaceProgress extends Control:
	var sim: RaceSim

	func _draw() -> void:
		var w := size.x
		var y := size.y * 0.5
		draw_line(Vector2(0, y), Vector2(w, y), Color(1, 1, 1, 0.25), 6.0, true)
		if sim == null:
			return
		var L := sim.race_len
		for gd in sim.gate_dists:
			var gx := clampf(gd / L, 0, 1) * w
			draw_line(Vector2(gx, y - 12), Vector2(gx, y + 12), UI.CYAN, 3.0)
		for l in range(1, sim.laps):
			var lx := float(l) / sim.laps * w
			draw_line(Vector2(lx, y - 9), Vector2(lx, y + 9), Color(1, 1, 1, 0.6), 2.0)
		draw_line(Vector2(w, y - 14), Vector2(w, y + 14), Color.WHITE, 4.0)
		for r in sim.racers:
			if r.is_player:
				continue
			var x := clampf(r.dist / L, 0, 1) * w
			draw_circle(Vector2(x, y), 7.0, r.team_color)
			draw_arc(Vector2(x, y), 7.0, 0, TAU, 12, Color(0, 0, 0, 0.6), 1.5)
		var p := sim.player
		if p:
			var px := clampf(p.dist / L, 0, 1) * w
			draw_line(Vector2(0, y), Vector2(px, y), UI.ORANGE, 6.0, true)
			draw_circle(Vector2(px, y), 12.0, Color.WHITE)
			draw_circle(Vector2(px, y), 8.0, UI.RED)


class TurboBar extends Control:
	var charge := 0.0
	var window := Vector2(0.72, 0.9)
	var overheat := false

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(Vector2(size.x * window.x, 0), Vector2(size.x * (window.y - window.x), size.y)), Color(0.18, 0.83, 0.48, 0.45))
		draw_rect(Rect2(Vector2(size.x * 0.97, 0), Vector2(size.x * 0.03, size.y)), Color(1, 0.2, 0.2, 0.55))
		var col := Color("ff3b3b") if overheat else (UI.GREEN if charge >= window.x and charge <= window.y else UI.ORANGE)
		draw_rect(Rect2(Vector2(4, 6), Vector2(maxf(0.0, (size.x - 8) * charge), size.y - 12)), col)
		draw_rect(r, Color(1, 1, 1, 0.5), false, 2.0)
		var lbl := "SUPERAQUECIDO!" if overheat else "TURBO"
		draw_string(UI.font("Black"), Vector2(14, size.y * 0.72), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)


class LaneArrow extends Control:
	var dir := 1

	func _draw() -> void:
		var c := size * 0.5
		var s := float(dir)
		draw_circle(c, 44, Color(0, 0, 0, 0.35))
		var pts := PackedVector2Array([c + Vector2(-14 * s, -24), c + Vector2(16 * s, 0), c + Vector2(-14 * s, 24)])
		draw_polyline(pts, Color.WHITE, 8.0, true)
