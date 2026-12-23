class_name RaceCoach
extends Node
## Tutorial da primeira corrida. Congela a simulação na hora certa, pede o gesto e só segue quando o
## jogador faz: turbo da largada, virar para cada lado, desviar das naves, placa de turbo e cartas.

var scene: Node
var hud: RaceHUD
var sim: RaceSim
var coach: Coach
var frozen := false          ## a cena não avança a simulação enquanto true
var step := 0
var _logged := -1
var _t := 0.0                ## tempo de corrida no passo atual
var _dir := 0
var _held := 0.0


static func wanted() -> bool:
	return Coach.enabled() and not Coach.done("race") and int(Save.profile.stats.races) == 0


func setup(s: Node, h: RaceHUD, rs: RaceSim) -> RaceCoach:
	scene = s
	hud = h
	sim = rs
	process_mode = Node.PROCESS_MODE_PAUSABLE
	hud.steer.connect(func(dir: int, _fresh: bool): _dir = dir)
	hud.card_picked.connect(func(_i): _on_card())
	return self


func _show(free := false) -> Coach:
	_hide()
	coach = Coach.new()
	coach.free = free
	hud.add_child(coach)
	coach.skipped.connect(finish)
	return coach


func _hide() -> void:
	if is_instance_valid(coach):
		coach.queue_free()
	coach = null


func finish() -> void:
	_hide()
	frozen = false
	Coach.mark("race")
	hud.lane_hint_off()
	queue_free()


func _half(side: int) -> Rect2:
	var w := hud.size.x * 0.5
	return Rect2(Vector2(w + 14.0 if side > 0 else 14.0, 470.0), Vector2(w - 28.0, hud.size.y - 470.0 - 230.0))


func _process(delta: float) -> void:
	if sim == null or hud.pause_layer or hud.result_layer:
		return
	if step != _logged:
		_logged = step
		DeviceLog.mark("TUTORIAL %d" % step)
	match step:
		0:
			# faltando 1 s: é o instante certo de começar a segurar para largar no verde
			if sim.phase == RaceSim.Phase.COUNTDOWN and sim.countdown <= 1.0:
				frozen = true
				sim.player.charge = 0.0
				sim.player.overheated = false
				var c := _show(true)
				c.gesture = Coach.Gesture.HOLD
				c.bubble_y = 330.0
				c.hand_at = func() -> Vector2: return Vector2(hud.size.x * 0.5, hud.size.y - 420.0)
				c.target = func() -> Rect2: return Rect2(246.0, hud.size.y - 116.0, hud.size.x - 262.0, 62.0)
				c.say("Segure o dedo na tela até a largada. A barra precisa chegar no verde: é a largada perfeita!", "Carregue o turbo")
				step = 1
		1:
			hud.hint_lbl.visible = not frozen
			if sim.player_hold:
				frozen = false
				_hide()
			elif sim.phase == RaceSim.Phase.COUNTDOWN and not frozen:
				# soltou cedo demais: espera de novo, sem perder a largada
				frozen = true
				sim.countdown = 1.0
				step = 0
			if sim.phase == RaceSim.Phase.RUNNING:
				step = 2
				_t = 0.0
		2:
			_t += delta
			if _t > 1.5:
				_ask_steer(1)
		3, 4:
			if _dir == (1 if step == 3 else -1):
				frozen = false
				_hide()
				_held += delta
				if _held > 0.55:
					if step == 3:
						_ask_steer(-1)
					else:
						step = 5
						_t = 0.0
			elif not frozen:
				_ask_steer(1 if step == 3 else -1)   # soltou antes da hora: mostra de novo
		5:
			_t += delta
			if _t > 1.0:
				_tip("Bater na traseira de outra nave corta sua velocidade. Desvie e passe pelo lado!", "Ultrapasse sem bater", _rival_rect())
				step = 6
		7:
			# placa de turbo à vista
			var pd := _next_pad()
			if pd > 0.0 and pd < 27.0:
				_tip("As placas brilhantes no chão dão um empurrão. Passe por cima delas!", "Placa de turbo", _pad_rect())
				step = 8
		9:
			pass
	if step in [6, 7, 8, 9] and sim.phase == RaceSim.Phase.GATE and hud.card_layer and not has_meta("card"):
		set_meta("card", true)
		var c2 := _show(true)
		c2.gesture = Coach.Gesture.TAP
		c2.bubble_y = 200.0
		c2.hand_at = func() -> Vector2: return Vector2(hud.size.x * 0.5 + 40.0, 936.0)
		c2.say("No portão a corrida pausa. Toque numa carta: ela vale na hora, de velocidade a míssil e escudo.", "Escolha uma carta")


func _ask_steer(side: int) -> void:
	step = 3 if side > 0 else 4
	_held = 0.0
	frozen = true
	var c := _show(true)
	c.gesture = Coach.Gesture.HOLD
	c.bubble_y = 300.0
	c.target = func() -> Rect2: return _half(side)
	c.say("Segure o lado %s da tela. Toque curto desvia um pouco; segurar vira cada vez mais." % ("direito" if side > 0 else "esquerdo"),
		"Vire para a direita" if side > 0 else "Agora para a esquerda")


func _tip(text: String, title: String, spot := Rect2()) -> void:
	frozen = true
	hud.clear_steer()
	var c := _show()
	if spot.size.x > 1.0:
		c.target = func() -> Rect2: return spot
	c.tapped.connect(func():
		_hide()
		frozen = false
		step += 1, CONNECT_ONE_SHOT)
	c.say(text, title, "ENTENDI")


func _next_pad() -> float:
	var i := _pad_index()
	return sim.pad_dists[i] - sim.player.dist if i >= 0 else -1.0


func _pad_index() -> int:
	for i in sim.pad_dists.size():
		if sim.pad_dists[i] > sim.player.dist:
			return i
	return -1


## Área na tela em volta de um ponto da pista (vazia se estiver fora da vista).
func _spot(pos: Vector3, half_m: float, ratio: float) -> Rect2:
	var cam: Camera3D = scene.cam
	if cam.is_position_behind(pos):
		return Rect2()
	var c := cam.unproject_position(pos) - Vector2(0, hud.safe.x)
	var e := cam.unproject_position(pos + cam.global_basis.x * half_m) - Vector2(0, hud.safe.x)
	var w := clampf(c.distance_to(e), 46.0, 190.0)
	var r := Rect2(c - Vector2(w, w * ratio), Vector2(w, w * ratio) * 2.0)
	return r if Rect2(Vector2.ZERO, hud.size).encloses(r) else Rect2()


func _pad_rect() -> Rect2:
	var i := _pad_index()
	return _spot(scene.track.transform_at(sim.pad_dists[i], sim.player.lane_x(sim.pad_lanes[i])).origin, 2.6, 0.6)


## Nave rival logo à frente.
func _rival_rect() -> Rect2:
	var o: Racer = sim.nearest_ahead(sim.player, 60.0)
	return _spot((scene.cars[o.idx] as Node3D).global_position + Vector3.UP * 0.6, 2.4, 0.75) if o else Rect2()


func _on_card() -> void:
	if has_meta("card"):
		finish()
