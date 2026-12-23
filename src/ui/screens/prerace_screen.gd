extends Screen
## Preparação da corrida: carrossel de circuitos ilustrados que gira e para no circuito da corrida,
## lista dos competidores (com potência) e então carrega a pista.

const CARD_W := 170.0
const CARD_H := 230.0
const GAP := 14.0

var strip: Control
var _target_x := 0.0
var _status: Label
var _at := 0


func build() -> void:
	var req := GameManager.race_request
	if req.is_empty():
		go("home")
		return
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.1, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var pnl := UI.panel(UI.PANEL2, 28, UI.CYAN.darkened(0.15), 3, 22)
	UI.place(pnl, Vector2(0.5, 0.5), Vector2(-332, 0), Vector2(664, 0))
	pnl.grow_vertical = Control.GROW_DIRECTION_BOTH
	pnl.custom_minimum_size = Vector2(664, 0)
	add_child(pnl)
	var v := UI.vbox(16)
	pnl.add_child(v)
	var mode_txt := {"league": "CORRIDA DE LIGA", "free": "CORRIDA LIVRE", "gp": "COSMOS PRIX"}
	v.add_child(UI.label(mode_txt.get(req.mode, "CORRIDA"), 24, UI.ORANGE, "Black"))
	# carrossel
	var clip := Control.new()
	clip.clip_contents = true
	clip.custom_minimum_size = Vector2(620, CARD_H + 24)
	v.add_child(clip)
	var cbg := Panel.new()
	cbg.add_theme_stylebox_override("panel", UI.box(Color(0.04, 0.06, 0.12), 18, UI.LINE, 1, 0))
	cbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip.add_child(cbg)
	strip = Control.new()
	strip.position = Vector2(0, 12)
	clip.add_child(strip)
	var ids := _sequence(req.circuit)
	for i in ids.size():
		var c := _card(ids[i])
		c.position = Vector2(i * (CARD_W + GAP), 0)
		strip.add_child(c)
	var target := ids.size() - 3
	_target_x = 310.0 - (target * (CARD_W + GAP) + CARD_W * 0.5)
	strip.position.x = 310.0 - CARD_W * 0.5
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0), 18, UI.YELLOW, 5, 0))
	frame.position = Vector2(310 - CARD_W * 0.5 - 6, 6)
	frame.size = Vector2(CARD_W + 12, CARD_H + 12)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(frame)
	# status
	var sh := UI.hbox(14)
	var spin := Spinner.new()
	spin.custom_minimum_size = Vector2(40, 40)
	spin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh.add_child(spin)
	_status = UI.label("Preparando corrida...", 38, Color.WHITE, "Bold")
	sh.add_child(_status)
	v.add_child(sh)
	v.add_child(UI.label(String(req.get("label", "")), 22, UI.MUTED, "SemiBold"))
	# competidores
	var racers := RaceSetup.build(req.setup)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 8)
	var show := racers.duplicate()
	if show.size() > 8:
		show = show.slice(0, 8)
		var has_p := false
		for r in show:
			has_p = has_p or r.is_player
		if not has_p:
			show[7] = racers.filter(func(r): return r.is_player)[0]
	var ri := 0
	for r in show:
		var rw := _racer_row(r)
		g.add_child(rw)
		rw.modulate.a = 0.0
		rw.create_tween().tween_property(rw, "modulate:a", 1.0, 0.22).set_delay(0.15 + 0.07 * ri)
		ri += 1
	v.add_child(g)
	if racers.size() > 8:
		v.add_child(UI.label("+ %d competidores" % (racers.size() - 8), 20, UI.MUTED, "SemiBold"))
	Audio.play("gate", -6.0)
	var tw := create_tween()
	tw.tween_method(_roll, strip.position.x, _target_x, 2.4).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_status.text = DataDB.circuit(req.circuit).get("name", "")
		_status.add_theme_color_override("font_color", UI.YELLOW)
		spin.visible = false
		Audio.play("card", -2.0)
		UI.pop(frame, 1.12))
	tw.tween_interval(1.1)
	tw.tween_callback(func(): GameManager.go_race_now())


## Gira a roleta e estala a cada cartão que passa pela moldura.
func _roll(x: float) -> void:
	strip.position.x = x
	var n := int(round((310.0 - CARD_W * 0.5 - x) / (CARD_W + GAP)))
	if n != _at:
		_at = n
		Audio.play("tick", -8.0, 1.0, 0.05)


## Sequência do carrossel: circuitos variados terminando no circuito da corrida (e mais dois depois).
func _sequence(target: String) -> Array:
	var all := DataDB.circuits().map(func(c): return c.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(target) + Time.get_ticks_msec()
	var out: Array = []
	for i in 12:
		var c: String = all[rng.randi() % all.size()]
		if c == target or (not out.is_empty() and out[-1] == c):
			c = all[(all.find(c) + 1) % all.size()]
		out.append(c)
	out.append(target)
	out.append(all[rng.randi() % all.size()])
	out.append(all[rng.randi() % all.size()])
	return out


func _card(cid: String) -> Control:
	var c := DataDB.circuit(cid)
	var root := Panel.new()
	root.size = Vector2(CARD_W, CARD_H)
	root.clip_contents = true
	root.add_theme_stylebox_override("panel", UI.box(Color(0.1, 0.14, 0.24), 16, Color(1, 1, 1, 0.15), 2, 0))
	var art := TextureRect.new()
	art.texture = ArtCard.texture_of(cid)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.position = Vector2(2, 2)
	art.size = Vector2(CARD_W - 4, CARD_H - 4)
	root.add_child(art)
	var mm := TrackMinimap.new().setup(cid, Color.WHITE)
	mm.position = Vector2(14, 16)
	mm.size = Vector2(CARD_W - 28, 104)
	mm.width = 4.0
	root.add_child(mm)
	var l := UI.label(c.get("name", cid), 18, Color.WHITE, "Bold", HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.1, 0.9))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = Vector2(6, CARD_H - 70)
	l.size = Vector2(CARD_W - 12, 62)
	root.add_child(l)
	return root


## Ficha do competidor: nave (cada rival tem a sua), nome e potência; o ás da liga vem marcado.
func _racer_row(r: Racer) -> Control:
	var col := UI.YELLOW if r.is_player else r.team_color
	var pnl := PanelContainer.new()
	var st := UI.box(Color(0.1, 0.14, 0.24).lerp(col, 0.12), 14, UI.GOLD if r.is_ace else Color(col.r, col.g, col.b, 0.35), 2, 6)
	pnl.add_theme_stylebox_override("panel", st)
	pnl.custom_minimum_size = Vector2(304, 100)
	var h := UI.hbox(8)
	pnl.add_child(h)
	if r.is_player:
		h.add_child(ListKit.img("pilots", 76))
	else:
		var t := ListKit.img("", 92)
		t.texture = load("res://assets/icons/ships/%s.png" % r.driver_id)
		h.add_child(t)
	var v := UI.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var n := UI.label("VOCÊ" if r.is_player else r.name, 21, Color.WHITE, "Bold")
	n.clip_text = true
	v.add_child(n)
	var h2 := UI.hbox(6)
	h2.add_child(UI.label("Pot. %d" % r.power, 18, UI.ORANGE, "Bold"))
	if r.is_ace:
		h2.add_child(ListKit.img("star", 22))
		h2.add_child(UI.label("Ás da liga", 17, UI.GOLD, "Bold"))
	v.add_child(h2)
	h.add_child(v)
	return pnl


class Spinner extends Control:
	var a := 0.0
	func _process(dt: float) -> void:
		a += dt * 6.0
		queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 3.0
		draw_arc(c, r, 0, TAU, 32, Color(1, 1, 1, 0.15), 5.0, true)
		draw_arc(c, r, a, a + PI * 0.6, 16, Color("ffd23a"), 5.0, true)
