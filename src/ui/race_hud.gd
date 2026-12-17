class_name RaceHUD
extends Control
## HUD da corrida (retrato): posição grande, volta e tempo, classificação ao vivo com diferenças,
## minimapa com portões e carros, nome do circuito, velocidade com barra, efeitos ativos,
## contagem com barra de turbo, seleção de cartas, pausa e resultados.
## Controle: toque em qualquer ponto da metade esquerda/direita da tela (ou deslize) troca de faixa;
## durante a contagem, segurar a tela carrega o turbo.

signal lane(dir: int)
signal hold(on: bool)
signal card_picked(i: int)
signal pause_toggled(paused: bool)
signal quit_requested
signal retry_requested
signal continue_requested

const NAVY := Color(0.075, 0.11, 0.2, 0.9)
const NAVY_LINE := Color(0.26, 0.35, 0.55, 0.9)
const STANDING_ROWS := 8
const SWIPE_MIN := 60.0

var sim: RaceSim
var pos_lbl: Label
var field_lbl: Label
var lap_lbl: Label
var time_lbl: Label
var speed_lbl: Label
var speed_bar: SpeedBar
var effects_box: HBoxContainer
var feed: VBoxContainer
var count_lbl: Label
var turbo_root: Control
var turbo_bar: TurboBar
var hint_lbl: Label
var lane_hint: Label
var card_layer: Control
var pause_layer: Control
var result_layer: Control
var minimap: RaceMinimap
var circuit_name := ""
var circuit_color := Color("4fc3f7")
var _rows: Array = []          ## [{bg, bar, pos, name, gap}]
var _rows_t := 0.0
var _holding := false
var _touch_start := {}         ## índice → posição inicial
var _touch_swiped := {}
var _effect_cache := ""
var _lane_hint_shown := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_top()
	_build_bottom()
	_build_count()
	feed = UI.vbox(6)
	UI.place(feed, Vector2(0.5, 0.5), Vector2(-300, -120), Vector2(600, 260))
	feed.alignment = BoxContainer.ALIGNMENT_BEGIN
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(feed)


func _shadow(l: Label, s := 3) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", s)
	l.add_theme_constant_override("shadow_outline_size", 6)
	return l


func _navy_panel(pad := 10, radius := 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(NAVY, radius, NAVY_LINE, 2, pad))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _build_top() -> void:
	# posição
	var pbox := UI.hbox(6)
	pbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(pbox, Vector2(0, 0), Vector2(22, 70), Vector2(300, 110))
	add_child(pbox)
	pos_lbl = _shadow(UI.label("8", 104, Color.WHITE, "Black"), 4)
	pos_lbl.add_theme_constant_override("outline_size", 8)
	pos_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.09, 0.18, 0.9))
	pbox.add_child(pos_lbl)
	field_lbl = UI.label("/8", 44, Color(0.75, 0.8, 0.9, 0.9), "Black")
	field_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	field_lbl.custom_minimum_size = Vector2(0, 96)
	pbox.add_child(field_lbl)
	# volta + tempo
	var lp := _navy_panel(14, 16)
	UI.place(lp, Vector2(0, 0), Vector2(18, 184), Vector2(300, 56))
	var lh := UI.hbox(8)
	lh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lp.add_child(lh)
	lh.add_child(UI.label("VOLTA", 17, UI.MUTED, "SemiBold"))
	lap_lbl = UI.label("1/2", 28, Color.WHITE, "Bold")
	lh.add_child(lap_lbl)
	lh.add_child(UI.spacer())
	time_lbl = UI.label("0:00,00", 28, Color.WHITE, "Bold")
	lh.add_child(time_lbl)
	add_child(lp)
	# classificação ao vivo
	var sp := _navy_panel(0, 16)
	UI.place(sp, Vector2(0, 0), Vector2(18, 250), Vector2(300, 0))
	var sv := UI.vbox(0)
	sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp.add_child(sv)
	for i in STANDING_ROWS:
		var row := PanelContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0), 4, Color(0, 0, 0, 0), 0, 0))
		var h := UI.hbox(8)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(h)
		var bar := ColorRect.new()
		bar.custom_minimum_size = Vector2(6, 34)
		h.add_child(bar)
		var pl := UI.label("1", 22, Color.WHITE, "Bold", HORIZONTAL_ALIGNMENT_RIGHT)
		pl.custom_minimum_size = Vector2(28, 34)
		h.add_child(pl)
		var nl := UI.label("", 22, Color.WHITE, "SemiBold")
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.clip_text = true
		h.add_child(nl)
		var gl := UI.label("", 20, Color(0.8, 0.85, 0.95), "Bold", HORIZONTAL_ALIGNMENT_RIGHT)
		gl.custom_minimum_size = Vector2(70, 34)
		h.add_child(gl)
		h.add_child(UI.spacer(0, 4))
		sv.add_child(row)
		_rows.append({"bg": row, "bar": bar, "pos": pl, "name": nl, "gap": gl})
	add_child(sp)
	# minimapa + circuito
	var mp := _navy_panel(8, 18)
	UI.place(mp, Vector2(1, 0), Vector2(-292, 70), Vector2(274, 220))
	minimap = RaceMinimap.new()
	minimap.custom_minimum_size = Vector2(256, 204)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp.add_child(minimap)
	add_child(mp)
	var cp := _navy_panel(12, 14)
	cp.name = "CircuitChip"
	UI.place(cp, Vector2(1, 0), Vector2(-292, 300), Vector2(274, 48))
	add_child(cp)
	# pausa
	var pb := Button.new()
	pb.text = "II"
	pb.focus_mode = Control.FOCUS_NONE
	pb.add_theme_font_override("font", UI.font("Black"))
	pb.add_theme_font_size_override("font_size", 24)
	pb.add_theme_stylebox_override("normal", UI.box(NAVY, 30, NAVY_LINE, 2, 0))
	pb.add_theme_stylebox_override("hover", UI.box(NAVY.lightened(0.1), 30, NAVY_LINE, 2, 0))
	pb.add_theme_stylebox_override("pressed", UI.box(NAVY.lightened(0.2), 30, NAVY_LINE, 2, 0))
	UI.place(pb, Vector2(1, 0), Vector2(-78, 6), Vector2(60, 60))
	pb.pressed.connect(func(): show_pause(true))
	add_child(pb)


func set_circuit(name: String, col: Color) -> void:
	circuit_name = name
	circuit_color = col
	var cp: PanelContainer = get_node("CircuitChip")
	for c in cp.get_children():
		c.queue_free()
	var h := UI.hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var flag := ColorRect.new()
	flag.color = col
	flag.custom_minimum_size = Vector2(26, 18)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(flag)
	var l := UI.label(name, 20, Color.WHITE, "SemiBold")
	l.clip_text = true
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	cp.add_child(h)


func _build_bottom() -> void:
	speed_lbl = _shadow(UI.label("0", 96, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER), 4)
	speed_lbl.add_theme_constant_override("outline_size", 8)
	speed_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.09, 0.18, 0.85))
	UI.place(speed_lbl, Vector2(0.5, 1), Vector2(-160, -196), Vector2(320, 110))
	speed_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(speed_lbl)
	var kmh := _shadow(UI.label("KM/H", 20, Color(0.85, 0.9, 1.0, 0.85), "Bold", HORIZONTAL_ALIGNMENT_CENTER))
	UI.place(kmh, Vector2(0.5, 1), Vector2(-60, -94), Vector2(120, 26))
	kmh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(kmh)
	speed_bar = SpeedBar.new()
	UI.place(speed_bar, Vector2(0.5, 1), Vector2(-200, -58), Vector2(400, 14))
	speed_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(speed_bar)
	effects_box = UI.hbox(8)
	effects_box.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.place(effects_box, Vector2(0.5, 1), Vector2(-320, -272), Vector2(640, 60))
	effects_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(effects_box)
	lane_hint = _shadow(UI.label("TOQUE À ESQUERDA OU À DIREITA\nPARA TROCAR DE FAIXA", 26, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	UI.place(lane_hint, Vector2(0.5, 1), Vector2(-320, -420), Vector2(640, 90))
	lane_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lane_hint.visible = false
	add_child(lane_hint)


func _build_count() -> void:
	count_lbl = _shadow(UI.label("", 220, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER), 6)
	UI.place(count_lbl, Vector2(0.5, 0.5), Vector2(-300, -60), Vector2(600, 260))
	count_lbl.custom_minimum_size = Vector2(600, 260)
	count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(count_lbl)
	turbo_root = Control.new()
	UI.place(turbo_root, Vector2(0.5, 1), Vector2(-280, -420), Vector2(560, 140))
	turbo_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(turbo_root)
	turbo_bar = TurboBar.new()
	turbo_bar.size = Vector2(560, 46)
	turbo_root.add_child(turbo_bar)
	hint_lbl = _shadow(UI.label("SEGURE A TELA PARA CARREGAR O TURBO\nSOLTE NA LARGADA DENTRO DA FAIXA VERDE", 22, UI.TEXT, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
	hint_lbl.position = Vector2(0, 58)
	hint_lbl.custom_minimum_size = Vector2(560, 60)
	turbo_root.add_child(hint_lbl)


func show_lane_hint() -> void:
	if _lane_hint_shown:
		return
	_lane_hint_shown = true
	lane_hint.visible = true
	lane_hint.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(lane_hint, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func(): lane_hint.visible = false)


# ───────────────────────── entrada ─────────────────────────
# Toque na metade esquerda/direita = troca de faixa no momento do toque (resposta imediata).
# Deslizar para o lado também troca (vale o primeiro deslize do dedo). Durante a contagem,
# qualquer dedo na tela carrega o turbo.

func _gui_input(ev: InputEvent) -> void:
	if card_layer or pause_layer or result_layer:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_touch_start[ev.index] = ev.position
			_touch_swiped.erase(ev.index)
			_press(ev.position)
		else:
			_touch_start.erase(ev.index)
			_touch_swiped.erase(ev.index)
			if _touch_start.is_empty() and _holding:
				_holding = false
				hold.emit(false)
		accept_event()
	elif ev is InputEventScreenDrag:
		# deslize forte para o lado contrário ao do toque inicial também troca
		var st: Vector2 = _touch_start.get(ev.index, ev.position)
		var dx: float = ev.position.x - st.x
		if not _touch_swiped.has(ev.index) and absf(dx) > SWIPE_MIN and absf(dx) > absf(ev.position.y - st.y):
			_touch_swiped[ev.index] = true
			var tap_dir := -1 if st.x < size.x * 0.5 else 1
			var swipe_dir := -1 if dx < 0.0 else 1
			if swipe_dir != tap_dir and _is_running():
				lane.emit(swipe_dir)
		accept_event()
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not _emulated_mouse(ev):
		# desktop/editor sem tela de toque
		if ev.pressed:
			_press(ev.position)
		elif _holding:
			_holding = false
			hold.emit(false)
		accept_event()


func _emulated_mouse(ev: InputEvent) -> bool:
	return DisplayServer.is_touchscreen_available() or ev.device == InputEvent.DEVICE_ID_EMULATION


func _is_running() -> bool:
	return sim != null and sim.phase == RaceSim.Phase.RUNNING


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
	pos_lbl.text = str(p.position)
	field_lbl.text = "/%d" % s.racers.size()
	lap_lbl.text = "%d/%d" % [mini(p.lap, s.laps), s.laps]
	time_lbl.text = _clock(s.race_time if not p.finished else p.finish_time)
	speed_lbl.text = str(int(round(p.speed * 3.6)))
	speed_bar.value = clampf(p.speed / maxf(1.0, p.v_top * 1.1), 0.0, 1.0)
	speed_bar.queue_redraw()
	minimap.sim = s
	minimap.queue_redraw()
	_rows_t -= get_process_delta_time()
	if _rows_t <= 0.0:
		_rows_t = 0.25
		_update_standings(s)
	if s.phase == RaceSim.Phase.COUNTDOWN:
		turbo_root.visible = true
		turbo_bar.charge = p.charge
		turbo_bar.window = s.launch_window(p)
		turbo_bar.overheat = p.overheated
		turbo_bar.queue_redraw()
	_update_effects(p)


static func _clock(t: float) -> String:
	var m := int(t / 60.0)
	var sec := t - m * 60.0
	return "%d:%s" % [m, ("%05.2f" % sec).replace(".", ",")]


func _short(n: String) -> String:
	var parts := n.split(" ")
	if parts.size() < 2:
		return n
	return "%s. %s" % [parts[0].substr(0, 1), parts[parts.size() - 1]]


## Linhas exibidas: até 8. Com 16 carros mostra o pódio e a vizinhança do jogador.
func _standing_order(s: RaceSim) -> Array:
	var order := s.racers.duplicate()
	order.sort_custom(func(a, b): return a.position < b.position)
	if order.size() <= STANDING_ROWS:
		return order
	var pi := s.player.position - 1
	var out: Array = [order[0], order[1], order[2]]
	var lo := clampi(pi - 2, 3, order.size() - (STANDING_ROWS - 3))
	for i in range(lo, lo + STANDING_ROWS - 3):
		out.append(order[i])
	return out


func _update_standings(s: RaceSim) -> void:
	var order := _standing_order(s)
	var leader: Racer = null
	for r in s.racers:
		if r.position == 1:
			leader = r
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		var bg: PanelContainer = row.bg
		if i >= order.size():
			bg.visible = false
			continue
		bg.visible = true
		var r: Racer = order[i]
		(row.bar as ColorRect).color = r.team_color
		(row.pos as Label).text = str(r.position)
		(row.name as Label).text = "VOCÊ" if r.is_player else _short(r.name)
		var gap := ""
		if r.position == 1:
			gap = "LÍDER"
		elif r.finished and leader and leader.finished:
			gap = "+%s" % ("%.1f" % (r.finish_time - leader.finish_time)).replace(".", ",")
		elif leader:
			gap = "+%s" % ("%.1f" % ((leader.dist - r.dist) / maxf(12.0, r.speed))).replace(".", ",")
		(row.gap as Label).text = gap
		var fg := UI.INK if r.is_player else Color.WHITE
		(row.pos as Label).add_theme_color_override("font_color", fg)
		(row.name as Label).add_theme_color_override("font_color", fg)
		(row.gap as Label).add_theme_color_override("font_color", UI.INK if r.is_player else (UI.MUTED if r.position == 1 else Color(0.82, 0.87, 0.96)))
		bg.add_theme_stylebox_override("panel", UI.box(UI.YELLOW if r.is_player else Color(0, 0, 0, 0), 6, Color(0, 0, 0, 0), 0, 0))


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
		message("REATOR AFOGADO", Color("ff4040"), 36)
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
		rv.add_child(UI.label("Nova peça: %s nível %d" % [ShipStats.CAT_NAMES[part.cat], int(part.level)], 24, UI.CYAN, "Bold"))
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

class SpeedBar extends Control:
	var value := 0.0
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(UI.box(Color(0.06, 0.09, 0.18, 0.75), int(size.y * 0.5), Color(0, 0, 0, 0), 0, 0), r)
		var w := size.x * value
		if w < 2.0:
			return
		var n := 24
		for i in n:
			var x0 := size.x * float(i) / n
			if x0 >= w:
				break
			var t := float(i) / (n - 1)
			var c := Color("2ed47a").lerp(Color("ffd23a"), clampf(t * 2.0, 0, 1)) if t < 0.5 else Color("ffd23a").lerp(Color("ff4b2b"), (t - 0.5) * 2.0)
			draw_rect(Rect2(x0, 2, minf(size.x / n + 0.5, w - x0), size.y - 4), c)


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
