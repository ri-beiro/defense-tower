class_name RaceHUD
extends Control
## HUD da corrida (retrato): posição grande, volta e tempo, classificação ao vivo com diferenças,
## minimapa com portões e carros, nome do circuito, velocidade com barra, efeitos ativos,
## contagem com barra de turbo, seleção de cartas, pausa e resultados.
## Controle: toque em qualquer ponto da metade esquerda/direita da tela (ou deslize) troca de faixa;
## durante a contagem, segurar a tela carrega o turbo.

## Direção: dir -1/0/1; fresh = dedo novo (dá o desvio curto do toque).
signal steer(dir: int, fresh: bool)
signal hold(on: bool)
signal card_picked(i: int)
signal pause_toggled(paused: bool)
signal quit_requested
signal retry_requested
signal continue_requested

const NAVY := Color(0.075, 0.11, 0.2, 0.9)
const NAVY_LINE := Color(0.26, 0.35, 0.55, 0.9)
const STANDING_ROWS := 8

var sim: RaceSim
var pos_lbl: Label
var field_lbl: Label
var lap_lbl: Label
var time_lbl: Label
var dash: RaceDash
var boost_fx: TextureRect   ## brilho laranja nas bordas enquanto o turbo está ativo
var effects_box: HBoxContainer
var feed: VBoxContainer
var event_feed: VBoxContainer   ## feed lateral (abaixo do nome do circuito): ultrapassagens, cartas, batidas
const FEED_ROWS := 4
const FEED_LIFE := 4.2
var count_lbl: Label
var turbo_root: Control
var _boost_max := 0.0
var hint_lbl: Label
var lane_hint: Label
var card_layer: Control
var standings_panel: Control
var last_summary: Dictionary = {}
var pause_layer: Control
var _resume_layer: Control     ## contagem 3-2-1 ao sair da pausa
var _on_rewards := false
var result_layer: Control
var minimap: RaceMinimap
var circuit_name := ""
var circuit_color := Color("4fc3f7")
var _rows: Array = []          ## [{bg, bar, pos, name, gap}]
var _rows_t := 0.0
var _holding := false
const DRAG_FLIP := 52.0        ## px de interface
var _drag_x := {}              ## índice do dedo → ponto mais distante no lado atual
var _steer_touch := {}         ## índice do dedo → lado (-1/1)
var _touch_order: Array = []   ## dedos na ordem em que tocaram (vale o último)
var _hold_touch := {}          ## dedos segurando na contagem (turbo)
var _keys_down: Array = []
var _effect_cache := ""
var _lane_hint_shown := false
var safe := Vector2.ZERO
var _bleeds: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_safe()
	get_tree().create_timer(0.7).timeout.connect(_apply_safe)
	_build_top()
	_build_bottom()
	_build_count()
	feed = UI.vbox(6)
	UI.place(feed, Vector2(0.5, 0.5), Vector2(-300, -250), Vector2(600, 120))
	feed.alignment = BoxContainer.ALIGNMENT_BEGIN
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(feed)
	# em telas curtas (16:9) a mensagem desce para não cobrir a classificação
	var fit := func() -> void:
		var y := maxf(536.0, size.y * 0.5 - 250.0) - size.y * 0.5
		feed.offset_top = y
		feed.offset_bottom = y + 120.0
	resized.connect(fit)
	fit.call()


## Recua o painel para longe da câmera e da barra de gestos (o mundo 3D continua em tela cheia).
func _apply_safe() -> void:
	safe = SafeArea.insets(get_viewport())
	offset_top = safe.x
	offset_bottom = -safe.y
	for c in _bleeds:
		if is_instance_valid(c):
			_bleed(c)


## Fundo que cobre a tela inteira, inclusive atrás do entalhe.
func _bleed(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.offset_top = -safe.x
	c.offset_bottom = safe.y
	if not c in _bleeds:
		_bleeds.append(c)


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
	standings_panel = sp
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
	# feed de eventos da corrida (como um "kill feed"): itens curtos que entram pela direita
	# e somem sozinhos, sem cobrir a pista
	event_feed = UI.vbox(5)
	event_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(event_feed, Vector2(1, 0), Vector2(-292, 356), Vector2(274, 0))
	add_child(event_feed)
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
	UI.button_icon(pb, "pause", Color.WHITE, 30.0)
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
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	g.colors = PackedColorArray([Color(1, 0.55, 0.1, 0.0), Color(1, 0.55, 0.1, 0.0), Color(1, 0.45, 0.05, 0.85)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	gt.width = 128
	gt.height = 256
	boost_fx = TextureRect.new()
	boost_fx.texture = gt
	boost_fx.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	boost_fx.stretch_mode = TextureRect.STRETCH_SCALE
	_bleed(boost_fx)
	boost_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boost_fx.modulate.a = 0.0
	add_child(boost_fx)
	move_child(boost_fx, 0)
	dash = RaceDash.new()
	dash.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dash.offset_top = -196
	dash.offset_bottom = 0
	add_child(dash)
	effects_box = UI.hbox(8)
	effects_box.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.place(effects_box, Vector2(0.5, 1), Vector2(-320, -262), Vector2(640, 60))
	effects_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(effects_box)
	lane_hint = _shadow(UI.label("TOQUE PARA DESVIAR UM POUCO\nSEGURE PARA VIRAR MAIS RÁPIDO", 26, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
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
	UI.place(turbo_root, Vector2(0.5, 1), Vector2(-300, -330), Vector2(600, 120))
	turbo_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(turbo_root)
	hint_lbl = _shadow(UI.label("SEGURE A TELA PARA CARREGAR O TURBO\nSOLTE NA LARGADA DENTRO DA FAIXA VERDE", 22, UI.TEXT, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
	hint_lbl.custom_minimum_size = Vector2(600, 60)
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


func lane_hint_off() -> void:
	_lane_hint_shown = true
	lane_hint.visible = false


# ───────────────────────── entrada ─────────────────────────
# Direção livre: tocar na metade esquerda/direita desvia um pouco para aquele lado; segurar vira
# continuamente e cada vez mais rápido; soltar endireita a nave planando. Arrastar o dedo no
# sentido contrário troca o lado na hora. Vários dedos: vale o último que tocou. Na contagem, qualquer dedo na tela
# carrega o turbo.

func _gui_input(ev: InputEvent) -> void:
	if card_layer or pause_layer or result_layer:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_press(ev.position, ev.index)
		else:
			_release(ev.index)
		accept_event()
	elif ev is InputEventScreenDrag:
		if _steer_touch.has(ev.index):
			# arrastar: inverter o dedo ~50 px já troca o lado (não precisa cruzar o meio da tela)
			var cur := int(_steer_touch[ev.index])
			var far: float = _drag_x.get(ev.index, ev.position.x)
			far = maxf(far, ev.position.x) if cur > 0 else minf(far, ev.position.x)
			_drag_x[ev.index] = far
			var d := cur
			if (far - ev.position.x) * cur > DRAG_FLIP:
				d = -cur
				_drag_x[ev.index] = ev.position.x
			if d != cur:
				_steer_touch[ev.index] = d
				_touch_order.erase(ev.index)
				_touch_order.append(ev.index)
				steer.emit(d, false)
		accept_event()
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not _emulated_mouse(ev):
		# desktop/editor sem tela de toque
		if ev.pressed:
			_press(ev.position, -1)
		else:
			_release(-1)
		accept_event()


func _emulated_mouse(ev: InputEvent) -> bool:
	return DisplayServer.is_touchscreen_available() or ev.device == InputEvent.DEVICE_ID_EMULATION


func _is_running() -> bool:
	return sim != null and sim.phase == RaceSim.Phase.RUNNING


func _side(p: Vector2) -> int:
	return -1 if p.x < size.x * 0.5 else 1


func _press(p: Vector2, idx: int) -> void:
	if sim and sim.phase == RaceSim.Phase.COUNTDOWN:
		_holding = true
		_hold_touch[idx] = true
		hold.emit(true)
		return
	if not _is_running():
		return
	var d := _side(p)
	_steer_touch[idx] = d
	_drag_x[idx] = p.x
	_touch_order.erase(idx)
	_touch_order.append(idx)
	steer.emit(d, true)


func _release(idx: int) -> void:
	_hold_touch.erase(idx)
	if _hold_touch.is_empty() and _holding:
		_holding = false
		hold.emit(false)
	if not _steer_touch.has(idx):
		return
	_steer_touch.erase(idx)
	_touch_order.erase(idx)
	if _touch_order.is_empty():
		steer.emit(0, false)
	else:
		# outro dedo continua na tela: volta a virar para o lado dele
		steer.emit(int(_steer_touch[_touch_order.back()]), false)


## Solta todos os dedos de direção (ao abrir cartas/pausa).
func clear_steer() -> void:
	_steer_touch.clear()
	_touch_order.clear()
	_keys_down.clear()
	steer.emit(0, false)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and not ev.echo:
		var k: Key = ev.keycode
		if card_layer and ev.pressed and k >= KEY_1 and k <= KEY_4:
			_pick(k - KEY_1)
			return
		if k == KEY_SPACE:
			if sim and sim.phase == RaceSim.Phase.COUNTDOWN:
				hold.emit(ev.pressed)
		elif k in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
			var d := -1 if k in [KEY_LEFT, KEY_A] else 1
			if ev.pressed:
				_keys_down.erase(d)
				_keys_down.append(d)
				steer.emit(d, true)
			else:
				_keys_down.erase(d)
				steer.emit(0 if _keys_down.is_empty() else int(_keys_down.back()), false)
		elif ev.pressed and k == KEY_ESCAPE:
			go_back()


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
	dash.kmh = int(round(p.speed * 3.6))
	dash.ratio = p.speed / maxf(1.0, p.v_top)
	dash.max_kmh = maxf(100.0, p.v_top * 3.6 * 1.1)
	dash.countdown = s.phase == RaceSim.Phase.COUNTDOWN
	_update_boost(p)
	var want := 0.0 if dash.countdown or p.finished else dash.boost * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.012))
	boost_fx.modulate.a = lerpf(boost_fx.modulate.a, want * 0.55, 0.15)
	minimap.sim = s
	minimap.queue_redraw()
	_rows_t -= get_process_delta_time()
	if _rows_t <= 0.0:
		_rows_t = 0.25
		_update_standings(s)
	if s.phase == RaceSim.Phase.COUNTDOWN:
		turbo_root.visible = true
		dash.charge = p.charge
		dash.window = s.launch_window(p)
		dash.overheat = p.overheated
	_update_effects(p)


## Turbo ativo para o painel: maior efeito de velocidade máxima com prazo (placa, carta,
## largada boa). A barra enche quando um turbo começa e esvazia até ele acabar.
func _update_boost(p: Racer) -> void:
	var best := 0.0
	var label := "TURBO"
	for e in p.effects:
		var t := float(e.get("t", 0.0))
		if t > 1.0e8 or float(e.get("top", 0.0)) <= 0.0 and float(e.get("accel", 0.0)) <= 0.0:
			continue
		if e.id == "launch":
			continue   # a largada já tem o aviso próprio; a barra fica só para turbos da corrida
		if e.get("debuff", false) or e.has("fx") or e.has("cond"):
			continue
		if t > best:
			best = t
			label = "PLACA" if e.id == "turbo_pad" else "TURBO"
	if p.exit_t > 0.0 and p.has_exit_card() and p.exit_t > best:
		best = p.exit_t
		label = "SAÍDA"
	if best <= 0.0:
		_boost_max = 0.0
		dash.boost = 0.0
		return
	if best > _boost_max + 0.05:
		if _boost_max <= 0.0 or best > _boost_max + 0.3:
			dash.kick()
		_boost_max = best
	dash.boost = clampf(best / maxf(0.01, _boost_max), 0.0, 1.0)
	dash.boost_label = label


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
		if e.id == "impulso_pass":
			c = DataDB.card("impulso")
		var col: Color = CardSystem.type_color(c) if not c.is_empty() else UI.GOLD
		if e.get("debuff", false):
			col = Color("ff3b3b")
		var chip := PanelContainer.new()
		var cst := UI.box(Color(0.03, 0.05, 0.13, 0.82), 24, Color(col.r, col.g, col.b, 0.9), 2, 0)
		cst.content_margin_left = 6
		cst.content_margin_right = 12
		cst.content_margin_top = 3
		cst.content_margin_bottom = 3
		cst.shadow_color = Color(col.r, col.g, col.b, 0.35)
		cst.shadow_size = 6
		chip.add_theme_stylebox_override("panel", cst)
		var h := UI.hbox(4)
		var ic := CardIcon.new()
		ic.icon = "warning" if e.get("debuff", false) else c.get("icon", "x")
		ic.color = col
		ic.custom_minimum_size = Vector2(40, 40)
		h.add_child(ic)
		var t := float(e.t)
		var tl := UI.label("∞" if t > 1.0e8 else "%d" % int(ceil(t)), 24, Color.WHITE, "Black")
		tl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		tl.add_theme_constant_override("outline_size", 4)
		h.add_child(tl)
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
		message("LARGADA PERFEITA!", UI.GREEN, 40, "sparkles")
	elif overheat:
		message("REATOR AFOGADO", Color("ff4040"), 36, "warning")
	else:
		message("Turbo %d%%" % int(round(q * 100)), UI.GOLD, 32, "bolt")
	var tw := create_tween()
	tw.tween_interval(0.55)
	tw.tween_property(count_lbl, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func(): count_lbl.text = "")


func _punch(c: Control) -> void:
	c.modulate.a = 1.0
	c.pivot_offset = c.custom_minimum_size * 0.5
	c.scale = Vector2(1.6, 1.6)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.35)


func message(text: String, col := UI.TEXT, size := 34, icon := "") -> void:
	# uma "pílula" por vez (no máximo 2 empilhadas), sem poluir a pista
	var pill := PanelContainer.new()
	var st := UI.box(Color(0.03, 0.05, 0.13, 0.78), 22, Color(col.r, col.g, col.b, 0.75), 2, 0)
	st.content_margin_left = 22
	st.content_margin_right = 22
	st.content_margin_top = 4
	st.content_margin_bottom = 6
	pill.add_theme_stylebox_override("panel", st)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UI.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon != "":
		var ic := CardIcon.new()
		ic.icon = icon
		ic.color = col
		ic.custom_minimum_size = Vector2(38, 38)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)
		st.content_margin_left = 12
	var l := UI.label(text, clampi(int(size * 0.72), 20, 30), col, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	pill.add_child(row)
	feed.add_child(pill)
	while feed.get_child_count() > 2:
		var old := feed.get_child(0)
		feed.remove_child(old)
		old.queue_free()
	pill.modulate.a = 0.0
	var tw := pill.create_tween()
	tw.tween_property(pill, "modulate:a", 1.0, 0.12)
	tw.tween_interval(1.3)
	tw.tween_property(pill, "modulate:a", 0.0, 0.35)
	tw.tween_callback(pill.queue_free)


## Item do feed lateral: barra na cor do evento, ícone e texto curto. O mais novo entra no topo.
func feed_event(text: String, col: Color, icon := "", strong := false) -> void:
	if event_feed == null:
		return
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bgc := Color(0.04, 0.06, 0.14, 0.86).lerp(col, 0.16 if strong else 0.07)
	var st := UI.box(bgc, 12, Color(col.r, col.g, col.b, 0.55 if strong else 0.3), 2, 0)
	st.content_margin_left = 6
	st.content_margin_right = 10
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	st.shadow_color = Color(0, 0, 0, 0.35)
	st.shadow_size = 4
	st.shadow_offset = Vector2(0, 2)
	row.add_theme_stylebox_override("panel", st)
	var h := UI.hbox(7)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar := ColorRect.new()
	bar.color = col
	bar.custom_minimum_size = Vector2(4, 28)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(bar)
	if icon != "":
		var ic := CardIcon.new()
		ic.icon = icon
		ic.color = col
		ic.custom_minimum_size = Vector2(30, 30)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(ic)
	var l := UI.label(text, 18, Color.WHITE if strong else Color(0.9, 0.93, 1.0), "Bold")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = 2
	l.custom_minimum_size = Vector2(194.0 if icon != "" else 230.0, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("line_spacing", -3)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	row.add_child(h)
	event_feed.add_child(row)
	event_feed.move_child(row, 0)
	while event_feed.get_child_count() > FEED_ROWS:
		var old := event_feed.get_child(event_feed.get_child_count() - 1)
		event_feed.remove_child(old)
		old.queue_free()
	# entra deslizando da direita, fica, e some
	row.modulate.a = 0.0
	row.position.x = 60.0
	var tw := row.create_tween()
	tw.set_parallel(true)
	tw.tween_property(row, "modulate:a", 1.0, 0.18)
	tw.tween_method(func(v: float): row.get_child(0).position.x = v, 40.0, 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(FEED_LIFE)
	tw.chain().tween_property(row, "modulate:a", 0.0, 0.45)
	tw.chain().tween_callback(row.queue_free)


## Nome curto de um competidor para o feed ("Você" para o jogador).
func racer_name(r: Racer) -> String:
	return "Você" if r.is_player else _short(r.name)


# ───────────────────────── cartas ─────────────────────────

func show_cards(ids: Array, gate_idx: int, total: int) -> void:
	clear_steer()
	if card_layer:
		card_layer.queue_free()
	card_layer = Control.new()
	card_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(card_layer)
	if standings_panel:
		standings_panel.visible = false
	for m in feed.get_children():
		m.queue_free()
	# escurece só a faixa das cartas: a corrida continua visível (pausada) atrás
	var dim := TextureRect.new()
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	grad.colors = PackedColorArray([Color(0.01, 0.02, 0.06, 0.0), Color(0.01, 0.02, 0.06, 0.62), Color(0.01, 0.02, 0.06, 0.62), Color(0.01, 0.02, 0.06, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	gt.width = 4
	gt.height = 128
	dim.texture = gt
	dim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dim.stretch_mode = TextureRect.STRETCH_SCALE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.offset_top = 330
	dim.offset_bottom = -170
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_layer.add_child(dim)
	var n := ids.size()
	var cols := 3 if n <= 3 else 2
	var cw := 216.0 if cols == 3 else 300.0
	var ch := 430.0 if n <= 3 else 300.0
	var top := 520.0 if n <= 3 else 440.0
	var head := UI.hbox(8)
	UI.place(head, Vector2(0.5, 0), Vector2(-334, top - 56), Vector2(668, 44))
	head.add_child(_shadow(UI.label("Escolha uma carta de habilidade", 28, Color.WHITE, "Bold")))
	head.add_child(UI.spacer())
	head.add_child(_shadow(UI.label("PORTÃO %d/%d · PAUSADO" % [gate_idx, total], 20, UI.CYAN, "Black")))
	card_layer.add_child(head)
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	var gw := cols * cw + (cols - 1) * 12
	UI.place(grid, Vector2(0.5, 0), Vector2(-gw * 0.5, top), Vector2(gw, 0))
	card_layer.add_child(grid)
	for i in n:
		var card := _card_widget(ids[i], i, Vector2(cw, ch))
		grid.add_child(card)
		card.modulate.a = 0.0
		card.pivot_offset = Vector2(cw, ch) * 0.5
		card.scale = Vector2(0.7, 0.7)
		var tw := card.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(card, "modulate:a", 1.0, 0.18).set_delay(0.07 * i)
		tw.tween_property(card, "scale", Vector2.ONE, 0.32).set_delay(0.07 * i)
	var tip := _shadow(UI.label("Raridade: Comum ★ · Raro ★★ · Ultrarraro ★★★ · Lendário ★★★★", 19, UI.MUTED, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER))
	UI.place(tip, Vector2(0.5, 0), Vector2(-360, top + (ch if n <= 3 else ch * 2 + 12) + 14), Vector2(720, 30))
	card_layer.add_child(tip)


func _card_value(c: Dictionary) -> String:
	match String(c.type):
		"missil":
			return "Instantâneo · %d m" % int(c.power2)
		"escudo":
			return "%d bloqueio%s · %d s" % [int(c.intensity), "s" if int(c.intensity) > 1 else "", int(c.duration)]
	return "Dura %d s" % int(c.duration)


func _card_widget(id: String, i: int, sz: Vector2) -> Control:
	var c := DataDB.card(id)
	var col: Color = CardSystem.type_color(c)
	var rcol: Color = CardSystem.RARITY_COLORS.get(c.rarity, Color.WHITE)
	var is_drv: bool = sim != null and sim.player != null and sim.player.drv.get("cards", []).has(c.type)
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = sz
	var bg := Color("141a2e").lerp(rcol, 0.12)
	var st := SkinBox.make(bg, 20, rcol, 3, 10.0, 0.0, 0.08, 0)
	st.face.shadow_color = Color(rcol.r, rcol.g, rcol.b, 0.45)
	btn.add_theme_stylebox_override("normal", st)
	var hv := st.tinted(bg.lightened(0.08))
	hv.face.shadow_color = st.face.shadow_color
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)
	UI.press_fx(btn)
	var v := UI.vbox(6)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12
	v.offset_right = -12
	v.offset_top = 12
	v.offset_bottom = -12
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(v)
	# selo de raridade/categoria
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UI.box(rcol, 14, Color(0, 0, 0, 0), 0, 4))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pl := UI.label("%s · %s" % [CardSystem.RARITY_NAMES[c.rarity], CardSystem.CATEGORY_NAMES[c.category]], 17 if sz.x < 250 else 19, UI.INK if c.rarity in ["comum", "lendario"] else Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	pl.clip_text = true
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(pl)
	v.add_child(pill)
	var isz := 104.0 if sz.y > 380 else 72.0
	var halo := PanelContainer.new()
	var hs := UI.box(col.darkened(0.55), int(isz * 0.62), col.lightened(0.1), 3, 6)
	hs.shadow_color = Color(col.r, col.g, col.b, 0.55)
	hs.shadow_size = 14
	halo.add_theme_stylebox_override("panel", hs)
	halo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := CardIcon.new()
	ic.icon = c.icon
	ic.color = col.lightened(0.45)
	ic.custom_minimum_size = Vector2(isz, isz)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.add_child(ic)
	v.add_child(halo)
	var nm := UI.label(String(c.name), 25 if sz.x < 250 else 28, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	nm.add_theme_constant_override("line_spacing", -8)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nm)
	var d := UI.label(String(c.desc), 18, UI.METAL, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER)
	d.add_theme_constant_override("line_spacing", -5)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(d)
	if is_drv:
		var dh := UI.hbox(4)
		dh.alignment = BoxContainer.ALIGNMENT_CENTER
		dh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var di := MenuIcon.new().setup("star")
		di.custom_minimum_size = Vector2(22, 22)
		dh.add_child(di)
		dh.add_child(UI.label("Carta do piloto +15%", 17, UI.GOLD, "Bold"))
		v.add_child(dh)
	v.add_child(UI.label(_card_value(c), 21, rcol.lightened(0.25), "Black", HORIZONTAL_ALIGNMENT_CENTER))
	# estrelas de raridade (1 a 4)
	var lv: int = CardSystem.RARITY_LEVEL.get(c.rarity, 1)
	var stars := StarRow.new().setup(lv, 4, rcol.lightened(0.2), 26.0 if sz.x < 250 else 30.0)
	stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(stars)
	if c.rarity in ["ultrarraro", "lendario"]:
		# brilho pulsando nas cartas raras
		st.shadow = 16.0
		var pulse := func(v: float):
			st.face.shadow_size = int(v)
			btn.queue_redraw()
		var tw := btn.create_tween().set_loops()
		tw.tween_method(pulse, 8.0, 22.0, 0.6)
		tw.tween_method(pulse, 22.0, 8.0, 0.6)
		Shine.attach(btn, 20.0, 0.22 if c.rarity == "ultrarraro" else 0.32)
	btn.pressed.connect(func(): _pick(i))
	return btn


## Banner da carta escolhida: aparece no centro e voa até a barra de efeitos.
func card_banner(c: Dictionary) -> void:
	var col: Color = CardSystem.type_color(c)
	var rcol: Color = CardSystem.RARITY_COLORS.get(c.rarity, Color.WHITE)
	var p := PanelContainer.new()
	var st := UI.box(Color("141a2e").lerp(col, 0.25), 18, rcol, 3, 10)
	st.shadow_color = Color(col.r, col.g, col.b, 0.6)
	st.shadow_size = 16
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UI.hbox(10)
	var ic := CardIcon.new()
	ic.icon = c.icon
	ic.color = col.lightened(0.4)
	ic.custom_minimum_size = Vector2(56, 56)
	h.add_child(ic)
	var v := UI.vbox(0)
	v.add_child(UI.label(String(c.name).to_upper(), 26, Color.WHITE, "Black"))
	var lv: int = CardSystem.RARITY_LEVEL.get(c.rarity, 1)
	var rh := UI.hbox(6)
	rh.add_child(StarRow.new().setup(lv, lv, rcol.lightened(0.2), 20.0))
	rh.add_child(UI.label(CardSystem.RARITY_NAMES[c.rarity], 18, rcol.lightened(0.25), "Bold"))
	v.add_child(rh)
	h.add_child(v)
	p.add_child(h)
	add_child(p)
	p.reset_size()
	p.position = Vector2(maxf(size.x, 720.0) * 0.5 - p.size.x * 0.5, 905)
	p.pivot_offset = p.size * 0.5
	p.scale = Vector2(0.4, 0.4)
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.set_parallel(true)
	tw.tween_property(p, "scale", Vector2(1.1, 1.1), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(p, "modulate:a", 1.0, 0.15)
	tw.chain().tween_property(p, "scale", Vector2.ONE, 0.1)
	tw.chain().tween_interval(0.7)
	var target := effects_box.position + Vector2(20, 10) if effects_box else Vector2(40, 1000)
	tw.chain().set_parallel(true)
	tw.tween_property(p, "position", target - p.size * 0.5, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(p, "scale", Vector2(0.25, 0.25), 0.35)
	tw.tween_property(p, "modulate:a", 0.0, 0.35).set_delay(0.15)
	tw.chain().tween_callback(p.queue_free)


func _pick(i: int) -> void:
	if card_layer == null:
		return
	card_layer.queue_free()
	card_layer = null
	if standings_panel:
		standings_panel.visible = true
	card_picked.emit(i)


# ───────────────────────── pausa ─────────────────────────

## Botão voltar: pausa/continua na corrida; nos resultados, avança como o botão principal.
func go_back() -> void:
	if result_layer:
		if _on_rewards:
			continue_requested.emit()
		else:
			_rewards_page(last_summary)
	elif _resume_layer == null:
		show_pause(pause_layer == null)


func show_pause(on: bool) -> void:
	if result_layer:
		return
	clear_steer()
	if not on:
		if pause_layer:
			pause_layer.queue_free()
			pause_layer = null
			if _is_running():
				_resume_count()
				return
		pause_toggled.emit(false)
		return
	if _resume_layer:
		_resume_layer.queue_free()
		_resume_layer = null
	if pause_layer:
		return
	pause_layer = Control.new()
	pause_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pause_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	_bleed(dim)
	pause_layer.add_child(dim)
	var pn := UI.panel(UI.PANEL2, 30, UI.CYAN.darkened(0.1), 3, 30)
	UI.place(pn, Vector2(0.5, 0.5), Vector2(-280, -300), Vector2(560, 0))
	pn.custom_minimum_size = Vector2(560, 0)
	pause_layer.add_child(pn)
	Audio.play("open", -6.0)
	var v := UI.vbox(20)
	pn.add_child(v)
	UI.pop(pn, 0.8)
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


## Volta da pausa com 3, 2, 1: dá tempo de pôr o dedo na tela antes de a nave acelerar.
func _resume_count() -> void:
	_resume_layer = Control.new()
	_resume_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_resume_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resume_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_resume_layer)
	var l := _shadow(UI.label("3", 200, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER), 6)
	UI.place(l, Vector2(0.5, 0.5), Vector2(-300, -160), Vector2(600, 260))
	l.pivot_offset = Vector2(300, 130)
	_resume_layer.add_child(l)
	var me := _resume_layer
	var tw := l.create_tween()
	for n in [3, 2, 1]:
		tw.tween_callback(func():
			l.text = str(n)
			l.scale = Vector2(1.5, 1.5)
			Audio.play("count", -6.0, 1.0, 0.0))
		tw.tween_property(l, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		if _resume_layer == me:
			_resume_layer = null
			me.queue_free()
			pause_toggled.emit(false))


# ───────────────────────── resultados ─────────────────────────

func show_results(s: Dictionary) -> void:
	if card_layer:
		card_layer.queue_free()
		card_layer = null
	if result_layer:
		result_layer.queue_free()
	for c in get_children():
		if c is Control:
			c.visible = false
	result_layer = Control.new()
	result_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(result_layer)
	# fundo espacial (o mesmo dos menus) cobrindo quase toda a pista: dourado no pódio
	var dim := ColorRect.new()
	var bm := ShaderMaterial.new()
	bm.shader = load("res://assets/shaders/space_backdrop.gdshader")
	bm.set_shader_parameter("tex", load("res://assets/ui/tex/nebula.png"))
	var good := int(s.pos) <= 3
	bm.set_shader_parameter("accent", Color("ffa52e") if good else Color("4a86ff"))
	bm.set_shader_parameter("accent2", Color("c03dff") if good else Color("5a3dff"))
	bm.set_shader_parameter("planet_y", 1.02)
	dim.material = bm
	_bleed(dim)
	dim.resized.connect(func(): bm.set_shader_parameter("aspect", dim.size.x / maxf(1.0, dim.size.y)))
	result_layer.add_child(dim)
	dim.modulate.a = 0.0
	dim.create_tween().tween_property(dim, "modulate:a", 0.96, 0.45)
	last_summary = s
	_podium_page(s)
	Audio.play("win" if good else "lose", -2.0, 1.0, 0.0)
	Audio.duck(-12.0, 1.6)


func _page() -> Control:
	for c in result_layer.get_children():
		if c is ColorRect:
			continue
		c.queue_free()
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_layer.add_child(page)
	page.modulate.a = 0.0
	page.create_tween().tween_property(page, "modulate:a", 1.0, 0.2)
	return page


static func _gap_text(t: float, best: float) -> String:
	if t <= 0.0 or t >= 1e8:
		return "—"
	return ("+%.2f" % (t - best)).replace(".", ",")


## Página 1: pódio com os três primeiros (retratos, coroa, blocos) e a lista do resto.
func _podium_page(s: Dictionary) -> void:
	_on_rewards = false
	var page := _page()
	var results: Array = s.results
	var pos := int(s.pos)
	var best := float(results[0].time) if not results.is_empty() else 0.0
	var head := UI.vbox(0)
	UI.place(head, Vector2.ZERO, Vector2(32, 70), Vector2(656, 120))
	page.add_child(head)
	head.add_child(UI.label(String(s.label).to_upper() + " · CLASSIFICAÇÃO", 20, UI.YELLOW, "Black"))
	var hh := UI.hbox()
	hh.add_child(_shadow(UI.label("Classificação", 48, Color.WHITE, "Black")))
	hh.add_child(UI.spacer())
	hh.add_child(_shadow(UI.label("Sua posição #%d" % pos, 34, UI.YELLOW if pos <= 3 else Color.WHITE, "Black")))
	head.add_child(hh)
	# raios de luz girando atrás do vencedor
	var rays := Rays.new()
	rays.col = UI.GOLD if pos <= 3 else Color("7fb0ff")
	UI.place(rays, Vector2.ZERO, Vector2(-20, -60), Vector2(760, 760))
	page.add_child(rays)
	# pódio (2º, 1º, 3º)
	var slots := [[1, 30, 150, 260, Color("c9d1de")], [0, 255, 180, 230, UI.GOLD], [2, 480, 150, 290, Color("d98a4e")]]
	for sl in slots:
		var i: int = sl[0]
		if i >= results.size():
			continue
		var r: Dictionary = results[i]
		var x: float = sl[1]
		var ps: float = sl[2]
		var y: float = sl[3]
		var col: Color = sl[4]
		var w := 210.0
		var d := DataDB.driver(String(r.driver))
		var por := DriverPortrait.new().setup(d)
		UI.place(por, Vector2.ZERO, Vector2(x + (w - ps) * 0.5, y), Vector2(ps, ps))
		por.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(por)
		if bool(r.player):
			var ring := Panel.new()
			ring.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0), 20, UI.YELLOW, 4, 0))
			UI.place(ring, Vector2.ZERO, Vector2(x + (w - ps) * 0.5 - 5, y - 5), Vector2(ps + 10, ps + 10))
			ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
			page.add_child(ring)
			ring.modulate.a = 0.0
			ring.create_tween().tween_property(ring, "modulate:a", 1.0, 0.25).set_delay(0.22 * (2 - i) + 0.5)
		if i == 0:
			var crown := Crown.new()
			UI.place(crown, Vector2.ZERO, Vector2(x + w * 0.5 - 40, y - 62), Vector2(80, 60))
			crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
			page.add_child(crown)
		var nv := UI.vbox(0)
		UI.place(nv, Vector2.ZERO, Vector2(x - 10, y + ps + 6), Vector2(w + 20, 90))
		page.add_child(nv)
		nv.add_child(_shadow(UI.label(String(r.name) + (" (você)" if bool(r.player) else ""), 24, UI.YELLOW if bool(r.player) else Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)))
		nv.add_child(UI.label(UI.fmt_time(float(r.time)) if i == 0 else _gap_text(float(r.time), best), 21, UI.METAL, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
		var bh: float = [150.0, 110.0, 86.0][i]
		var blk := PanelContainer.new()
		var bst := SkinBox.make(col.darkened(0.1), 16, col.lightened(0.25), 2, 12.0, 10.0, 0.16, 0)
		blk.add_theme_stylebox_override("panel", bst)
		UI.place(blk, Vector2.ZERO, Vector2(x, 640 - bh), Vector2(w, bh))
		var nl := UI.label(str(i + 1), 72, Color(0.1, 0.1, 0.16, 0.85), "Black", HORIZONTAL_ALIGNMENT_CENTER)
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		blk.add_child(nl)
		page.add_child(blk)
		blk.pivot_offset = Vector2(w * 0.5, bh)
		blk.scale = Vector2(1, 0.05)
		# sobem na ordem 3º → 2º → 1º; o piloto cai em cima do bloco com um quique
		var dl := 0.22 * (2 - i)
		blk.create_tween().tween_property(blk, "scale", Vector2.ONE, 0.45).set_delay(dl).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		por.pivot_offset = Vector2(ps * 0.5, ps)
		por.scale = Vector2(0.2, 0.2)
		por.modulate.a = 0.0
		var pt := por.create_tween().set_parallel(true)
		pt.tween_property(por, "scale", Vector2.ONE, 0.55).set_delay(dl + 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pt.tween_property(por, "modulate:a", 1.0, 0.15).set_delay(dl + 0.12)
		pt.tween_callback(func(): Audio.play("star", -9.0, 0.8 + 0.2 * (2 - i), 0.0)).set_delay(dl + 0.15)
	# lista do 4º em diante
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.offset_top = 660
	sc.offset_left = 30
	sc.offset_right = -30
	sc.offset_bottom = -150
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(sc)
	var lv := UI.vbox(8)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(lv)
	for i in range(3, results.size()):
		var r: Dictionary = results[i]
		var me := bool(r.player)
		var d := DataDB.driver(String(r.driver))
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", SkinBox.make(Color("2a3f86") if me else Color(0.07, 0.105, 0.23, 0.92), 16, UI.YELLOW if me else Color(1, 1, 1, 0.14), 2, 4.0, 0.0, 0.06, 12))
		var h := UI.hbox(14)
		row.add_child(h)
		var bar := ColorRect.new()
		bar.color = Color(d.get("team_color", "#888888"))
		bar.custom_minimum_size = Vector2(6, 52)
		h.add_child(bar)
		var pl := UI.label(str(i + 1), 30, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
		pl.custom_minimum_size = Vector2(44, 0)
		h.add_child(pl)
		var nm := UI.label(String(r.name) + ("  (você)" if me else ""), 27, UI.YELLOW if me else Color.WHITE, "Black")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		h.add_child(nm)
		h.add_child(UI.label(_gap_text(float(r.time), best), 24, UI.METAL, "Bold"))
		lv.add_child(row)
		row.modulate.a = 0.0
		row.create_tween().tween_property(row, "modulate:a", 1.0, 0.2).set_delay(0.6 + 0.06 * i)
		row.scale = Vector2(0.9, 0.9)
		row.resized.connect(func(): row.pivot_offset = row.size * 0.5)
		row.create_tween().tween_property(row, "scale", Vector2.ONE, 0.32).set_delay(0.6 + 0.06 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if pos <= 3:
		_confetti(page)
	var bb := UI.button("Ver recompensas", "primary", 32, 100)
	bb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bb.offset_left = 34
	bb.offset_right = -34
	bb.offset_top = -130
	bb.offset_bottom = -30
	bb.pressed.connect(func(): _rewards_page(s))
	page.add_child(bb)


func _confetti(page: Control) -> void:
	var cp := CPUParticles2D.new()
	cp.position = Vector2(360, -20)
	cp.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	cp.emission_rect_extents = Vector2(380, 10)
	cp.amount = 90
	cp.lifetime = 3.2
	cp.preprocess = 0.6
	cp.direction = Vector2(0, 1)
	cp.spread = 25.0
	cp.initial_velocity_min = 120.0
	cp.initial_velocity_max = 260.0
	cp.gravity = Vector2(0, 160)
	cp.angular_velocity_min = -360.0
	cp.angular_velocity_max = 360.0
	cp.angle_min = 0.0
	cp.angle_max = 360.0
	cp.scale_amount_min = 5.0
	cp.scale_amount_max = 11.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	g.colors = PackedColorArray([UI.GOLD, Color("ff4d6d"), UI.CYAN, UI.GREEN, Color("b46bff"), Color.WHITE])
	cp.color_initial_ramp = g
	page.add_child(cp)


## Página 2: resultado, objetivo e recompensas em cartões.
func _rewards_page(s: Dictionary) -> void:
	_on_rewards = true
	var page := _page()
	var pos := int(s.pos)
	var v := UI.vbox(14)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 34
	v.offset_right = -34
	v.offset_top = 150
	v.offset_bottom = -250
	page.add_child(v)
	var rays := Rays.new()
	rays.col = UI.GOLD if pos <= 3 else Color("7fb0ff")
	UI.place(rays, Vector2.ZERO, Vector2(-230, -90), Vector2(640, 640))
	page.add_child(rays)
	page.move_child(rays, 0)
	v.add_child(UI.label("RESULTADO", 22, UI.YELLOW, "Black"))
	var h := UI.hbox(26)
	var big := _shadow(UI.label("#%d" % pos, 110, UI.GOLD if pos <= 3 else Color.WHITE, "Black"), 5)
	h.add_child(big)
	var tv := UI.vbox(0)
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := "Vitória!" if pos == 1 else ("Pódio!" if pos <= 3 else "%dº lugar" % pos)
	tv.add_child(UI.label(title, 54, Color.WHITE, "Black"))
	var sub := "%s · %s" % [String(s.label), UI.fmt_time(float(s.time))]
	var sl := UI.label(sub, 22, UI.METAL, "SemiBold")
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sl.custom_minimum_size.x = 420
	tv.add_child(sl)
	if s.get("record", false):
		tv.add_child(UI.label("NOVO RECORDE!", 24, UI.CYAN, "Black"))
	h.add_child(tv)
	v.add_child(h)
	v.add_child(UI.label("Ultrapassagens %d   ·   Colisões %d   ·   Largada %d%%" % [s.overtakes, s.collisions, int(round(float(s.launch_q) * 100))], 21, UI.MUTED, "SemiBold"))
	if not s.league.is_empty():
		var lg: Dictionary = s.league
		var txt := "Objetivo cumprido" if lg.completed else "Objetivo não cumprido — tente de novo!"
		var oh := UI.hbox(12)
		oh.add_child(UI.label(txt, 30, UI.GOLD if lg.completed else Color("ff7070"), "Black"))
		if lg.completed:
			var sr := StarRow.new().setup(int(lg.stars), 3, UI.GOLD, 34.0)
			sr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sr.pop_in(0.45)
			oh.add_child(sr)
		v.add_child(oh)
		if lg.unlocked_next:
			v.add_child(UI.label("Próxima etapa liberada!", 24, UI.GREEN, "Bold"))
	if not s.gp.is_empty():
		var gp: Dictionary = s.gp
		v.add_child(UI.label(("COSMOS PRIX ENCERRADO — %dº no geral" % gp.rank) if gp.finished else ("Classificação geral: %dº" % gp.rank), 28, UI.GOLD, "Black"))
	v.add_child(UI.spacer(10))
	v.add_child(UI.label("Recompensas", 34, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	var cards: Array[Control] = []
	for k in ["credits", "tokens", "diamonds"]:
		if int(s.granted.get(k, 0)) > 0:
			var ic := CurrencyIcon.new()
			ic.kind = k
			cards.append(_reward_card(Economy.NAMES[k], ic, "+" + UI.fmt_int(int(s.granted[k])), Economy.COLORS[k]))
	if int(s.granted.get("xp", 0)) > 0:
		var xl := UI.label("XP", 54, UI.CYAN, "Black", HORIZONTAL_ALIGNMENT_CENTER)
		cards.append(_reward_card("Experiência" + (" · Nv %d!" % int(GameManager.p().level) if int(s.get("level_ups", 0)) > 0 else ""), xl, "+%d" % int(s.granted.xp), UI.CYAN))
	if s.has("driver"):
		var d := DataDB.driver(String(GameManager.p().active_driver))
		var por := DriverPortrait.new().setup(d)
		cards.append(_reward_card("Maestria", por, "+%d" % int(s.driver.mastery_xp), Color("b46bff")))
	if int(s.get("pass_ups", 0)) > 0:
		var fl := MenuIcon.new().setup("ticket")
		cards.append(_reward_card("Passe", fl, "+%d nível" % int(s.pass_ups), UI.GOLD))
	for part in s.get("parts", []):
		var col := Color("9aa3b5")
		var lvl := int(part.level)
		col = [Color("9aa3b5"), Color("3d9bff"), Color("2ed47a"), Color("b46bff"), Color("ffb020")][ShipStats.visual_tier(lvl)]
		var pi := MenuIcon.new().part(String(part.cat), int(part.level))
		cards.append(_reward_card("Nova peça", pi, "%s %d" % [ShipStats.CAT_NAMES[part.cat], lvl], col))
	if cards.size() in [2, 4]:
		grid.columns = 2      # 2×2 em vez de deixar um cartão sozinho na linha de baixo
	var k := 0
	for c in cards:
		grid.add_child(c)
		c.modulate.a = 0.0
		c.pivot_offset = Vector2(100, 110)
		c.scale = Vector2(0.6, 0.6)
		var tw := c.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var dl := 0.35 + 0.16 * k
		tw.tween_property(c, "modulate:a", 1.0, 0.2).set_delay(dl)
		tw.tween_property(c, "scale", Vector2.ONE, 0.42).set_delay(dl)
		if c.has_meta("count"):
			# o valor conta de 0 até o prêmio, com o som das moedas
			var info: Array = c.get_meta("count")
			var lb: Label = info[0]
			var total: int = info[1]
			lb.text = "+0"
			tw.tween_method(func(x: float): lb.text = "+" + UI.fmt_int(int(round(x))), 0.0, float(total), 0.7).set_delay(dl + 0.1).set_trans(Tween.TRANS_CUBIC)
			tw.tween_callback(func(): Audio.play("coins", -8.0, 0.95 + 0.06 * k, 0.0)).set_delay(dl + 0.1)
		k += 1
	var gw := 3 * 200 + 2 * 14
	var gc := CenterContainer.new()
	gc.custom_minimum_size = Vector2(gw, 0)
	gc.add_child(grid)
	v.add_child(gc)
	if size.y > 1330.0:
		v.add_child(UI.spacer(4))
		v.add_child(_next_goals(s))
	UI.pop(big, 0.5)
	var bb := UI.vbox(12)
	bb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bb.offset_left = 34
	bb.offset_right = -34
	bb.offset_top = -226
	bb.offset_bottom = -30
	page.add_child(bb)
	var cont := UI.button("Continuar", "primary", 32, 100)
	cont.pressed.connect(func(): continue_requested.emit())
	bb.add_child(cont)
	var row := UI.hbox(12)
	var back := UI.button("Classificação", "secondary", 24, 76)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(func(): _podium_page(s))
	row.add_child(back)
	if s.mode != "gp":
		var rep := UI.button("Repetir corrida", "secondary", 24, 76)
		rep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rep.pressed.connect(func(): retry_requested.emit())
		row.add_child(rep)
	bb.add_child(row)
	Audio.play("reward", -4.0)


## O que esta corrida aproximou: próximo sorteio, passe e missão do dia. Objetivo não cumprido vem
## com uma dica prática. (Só em telas altas, onde sobra espaço.)
func _next_goals(s: Dictionary) -> Control:
	var pr := GameManager.p()
	var box := UI.vbox(10)
	var rows: Array = []
	var cost := Economy.draw_cost(pr)
	var have := int(pr.currencies.credits)
	rows.append(["wrench", "Sorteio de peça pronto!" if have >= cost else "Próximo sorteio de peça", clampf(float(have) / cost, 0.0, 1.0), "%s / %s" % [UI.fmt_int(mini(have, cost)), UI.fmt_int(cost)], UI.GOLD])
	var lv := PassSystem.levels()
	var pl := int(pr.pass.level)
	if pl < lv.size():
		rows.append(["ticket", "Passe: nível %d" % (pl + 1), clampf(float(pr.pass.xp) / float(lv[pl].xp), 0.0, 1.0), "%d / %d XP" % [int(pr.pass.xp), int(lv[pl].xp)], Color("a06bff")])
	var best := {}
	var bk := -1.0
	for m in pr.missions.list:
		var q := clampf(float(MissionSystem.progress(pr, m)) / maxf(1.0, float(m.target)), 0.0, 1.0)
		if not m.claimed and q > bk:
			bk = q
			best = m
	if not best.is_empty():
		rows.append(["target", String(best.desc) if bk < 1.0 else "Missão pronta para resgatar!", bk, "%d / %d" % [mini(int(MissionSystem.progress(pr, best)), int(best.target)), int(best.target)], UI.GREEN])
	if not s.league.is_empty() and not s.league.completed:
		var rec := int(DataDB.stage(int(GameManager.race_request.get("stage", 1))).get("recommended_power", 0))
		var pw := GameManager.player_power()
		var tip := "Dica: sua nave tem potência %d e a etapa pede %d. Sorteie e funda peças no Hangar." % [pw, rec] if pw < rec else "Dica: segure o turbo na largada até o verde e passe por cima das placas brilhantes."
		var tl := UI.label(tip, 21, UI.YELLOW, "Bold")
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(tl)
	for i in rows.size():
		var r: Array = rows[i]
		var pnl := PanelContainer.new()
		pnl.add_theme_stylebox_override("panel", SkinBox.make(Color(0.07, 0.105, 0.23, 0.92), 18, Color(1, 1, 1, 0.12), 2, 4.0, 0.0, 0.06, 12))
		var h := UI.hbox(14)
		pnl.add_child(h)
		var ic := MenuIcon.new().setup(r[0])
		ic.custom_minimum_size = Vector2(52, 52)
		h.add_child(ic)
		var vv := UI.vbox(5)
		vv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vv.alignment = BoxContainer.ALIGNMENT_CENTER
		var th := UI.hbox(8)
		var nm := UI.label(r[1], 22, Color.WHITE, "Bold")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		th.add_child(nm)
		th.add_child(UI.label(r[3], 20, (r[4] as Color).lightened(0.3), "Black"))
		vv.add_child(th)
		var b := UI.bar(0.0, r[4], 14)
		vv.add_child(b)
		b.create_tween().tween_property(b, "value", float(r[2]), 0.8).set_delay(0.7 + 0.15 * i).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		h.add_child(vv)
		box.add_child(pnl)
	return box


func _reward_card(title: String, icon: Control, amount: String, col: Color) -> Control:
	var pnl := PanelContainer.new()
	var st := SkinBox.make(col.darkened(0.7).lerp(Color("17244a"), 0.45), 22, col.darkened(0.05), 3, 8.0, 0.0, 0.07, 12)
	st.face.shadow_color = Color(col.r, col.g, col.b, 0.3)
	pnl.add_theme_stylebox_override("panel", st)
	pnl.custom_minimum_size = Vector2(200, 220)
	var v := UI.vbox(6)
	pnl.add_child(v)
	var t := UI.label(title, 19, UI.METAL, "Bold", HORIZONTAL_ALIGNMENT_CENTER)
	t.clip_text = true
	v.add_child(t)
	icon.custom_minimum_size = Vector2(96, 96)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(icon)
	var a := UI.label(amount, 30 if amount.length() < 9 else 22, col.lightened(0.2), "Black", HORIZONTAL_ALIGNMENT_CENTER)
	a.clip_text = true
	var plain := amount.trim_prefix("+").replace(".", "")
	if amount.begins_with("+") and plain.is_valid_int():
		pnl.set_meta("count", [a, int(plain)])
	v.add_child(a)
	return pnl


class Crown extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var pts := PackedVector2Array([Vector2(w * 0.06, h * 0.9), Vector2(w * 0.02, h * 0.25), Vector2(w * 0.3, h * 0.55), Vector2(w * 0.5, h * 0.05),
			Vector2(w * 0.7, h * 0.55), Vector2(w * 0.98, h * 0.25), Vector2(w * 0.94, h * 0.9)])
		draw_colored_polygon(pts, Color("ffc83d"))
		var o := pts.duplicate()
		o.append(pts[0])
		draw_polyline(o, Color("b9771a"), 3.0, true)
		draw_rect(Rect2(w * 0.06, h * 0.78, w * 0.88, h * 0.14), Color("e0a127"))
		for x in [0.02, 0.5, 0.98]:
			draw_circle(Vector2(w * x, h * (0.05 if x == 0.5 else 0.25)), w * 0.06, Color("fff1b8"))
		draw_circle(Vector2(w * 0.5, h * 0.62), w * 0.08, Color("3dc3ff"))


# ───────────────────────── widgets desenhados ─────────────────────────


## Raios de luz que giram devagar atrás do destaque.
class Rays extends Control:
	var col := Color.WHITE
	var _r := 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(dt: float) -> void:
		_r += dt * 0.18
		queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var rad := minf(size.x, size.y) * 0.5
		for i in 12:
			var a := _r + TAU * i / 12.0
			var w := 0.12 if i % 2 == 0 else 0.07
			draw_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - w) * rad, c + Vector2.from_angle(a + w) * rad]),
				PackedColorArray([Color(col, 0.34), Color(col, 0.0), Color(col, 0.0)]))
