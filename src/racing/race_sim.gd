class_name RaceSim
extends RefCounted
## Simulação determinística da corrida (passo fixo de 60 Hz). Não conhece nós nem gráficos:
## a cena de corrida lê o estado e consome a fila de eventos. Isso permite testes headless,
## simulações de balanceamento e garante que jogador e IA seguem exatamente as mesmas regras.

enum Phase { COUNTDOWN, RUNNING, GATE, FINISHED }

const DT := 1.0 / 60.0
const CAR_GAP := 5.3          ## distância mínima entre carros na mesma faixa (m)
const SIDE_OVERLAP := 2.4     ## sobreposição lateral que conta como mesma faixa (m)
const BRAKE := 22.0           ## desaceleração máxima (m/s²)
const COUNTDOWN := 3.0
const CHARGE_RATE := 1.0 / 1.25
const CHARGE_DECAY := 0.8
const WINDOW_CENTER := 0.81
const WINDOW_HALF := 0.09
const LANE_COOLDOWN := 0.15
const GATE_FRACTIONS: Array[float] = [0.2, 0.47, 0.74]   ## posição nominal dos portões em cada volta
const PAD_TOP := 0.07       ## placa de turbo: + velocidade máxima
const PAD_TIME := 1.6
const SLIP_RANGE := 32.0
const REAR_MIN := 3.0         ## diferença de velocidade (m/s) que conta como batida traseira
const REAR_LOSS := 0.10       ## perda mínima de velocidade de quem bate por trás
const SLIP_GAIN := 0.05
# direção livre do jogador (valores para asas de nível médio; peças melhores viram mais rápido)
const STEER_NUDGE := 1.7        ## cada toque desloca a nave ~meia faixa (m)
const STEER_HOLD_DELAY := 0.16  ## a partir daqui o toque vira "segurar" (s)
const STEER_NUDGE_W := 12.0     ## rigidez do desvio curto (mola crítica: sai e chega macio)
const STEER_V_HOLD0 := 7.0      ## velocidade lateral ao começar a segurar (m/s)
const STEER_V_HOLD1 := 14.0     ## velocidade lateral segurando por STEER_RAMP (m/s)
const STEER_RAMP := 0.65
const STEER_T_IN := 0.085       ## tempo de resposta ao entrar na curva (s)
const STEER_T_FLIP := 0.11      ## ao inverter o lado: passa pelo zero numa curva em S contínua
const STEER_T_OUT := 0.12       ## ao soltar: endireita planando um pouco, sem frear seco
const STEER_EDGE := 5.5         ## 1/s: perto da borda a nave desacelera de lado em vez de bater

var track: TrackData
var racers: Array[Racer] = []
var player: Racer = null
var laps := 2
var race_len := 0.0
var time := 0.0
var race_time := 0.0
var phase: Phase = Phase.COUNTDOWN
var countdown := COUNTDOWN
var gate_dists: Array[float] = []
var pad_dists: Array[float] = []
var missiles: Array[Dictionary] = []     ## mísseis em voo: {from, to, at, k, id}
var pad_lanes: Array[int] = []
var cards_enabled := true
var attacks_enabled := true
var difficulty := 1
var rng := RandomNumberGenerator.new()
var events: Array[Dictionary] = []
var offered: Array[String] = []
var player_hold := false
var finished_count := 0
var order: Array[Racer] = []
var _last_beep := 4


func setup(t: TrackData, racer_list: Array[Racer], n_laps: int, seed: int, cards := true, attacks := true) -> void:
	track = t
	racers = racer_list
	laps = n_laps
	race_len = track.length * laps
	rng.seed = seed
	cards_enabled = cards
	attacks_enabled = attacks
	gate_dists.clear()
	if cards_enabled:
		for l in laps:
			for f in track.gate_fracs():
				gate_dists.append((l + f) * track.length)
	pad_dists.clear()
	pad_lanes.clear()
	for l in laps:
		for pd in track.boost_pads():
			pad_dists.append(l * track.length + pd.x)
			pad_lanes.append(int(pd.y))
	for r in racers:
		if r.is_player:
			player = r
			r.free_steer = true
		r.first_attack_free = r.ability == "sangue_frio"
		r.x = r.lane_x(r.lane)
		r.lane_from = r.lane
		r.vt_cache = r.v_top
	order = racers.duplicate()
	_update_positions(false)


## Grade de largada: 3 por fileira, fileiras a cada 9 m, atrás da linha.
static func grid_slot(i: int) -> Dictionary:
	var row := i / 3
	var col := i % 3
	var lanes := [0, -1, 1]
	return {"lane": lanes[col], "dist": -6.0 - row * 9.0 - col * 2.2}


func push_event(e: Dictionary) -> void:
	events.append(e)


func drain_events() -> Array[Dictionary]:
	var e := events
	events = []
	return e


# ───────────────────────── entrada do jogador ─────────────────────────

func set_hold(h: bool) -> void:
	player_hold = h


func player_lane(dir: int) -> bool:
	if player == null or phase != Phase.RUNNING:
		return false
	return change_lane(player, dir)


## Direção do jogador: dir = -1/1 ao tocar (fresh = dedo novo → desvio curto), 0 ao soltar.
## Com fresh = false só retoma a direção (outro dedo continua segurando).
func player_steer(dir: int, fresh := true) -> bool:
	if player == null:
		return false
	var p := player
	if dir == 0 or phase != Phase.RUNNING or p.finished:
		p.steer_dir = 0
		return false
	if p.mods(true, false).lock:
		p.steer_dir = 0
		push_event({"type": "lane_denied", "racer": p.idx, "reason": "bloqueio"})
		return false
	p.steer_dir = dir
	if not fresh:
		p.steer_hold = STEER_HOLD_DELAY
		return true
	p.steer_hold = 0.0
	var base := p.x_target if p.has_target and signf(p.x_target - p.x) == float(dir) else p.x
	p.x_target = clampf(base + dir * STEER_NUDGE, -TrackData.X_MAX, TrackData.X_MAX)
	p.has_target = true
	if absf(p.x_target - p.x) < 0.05:
		p.has_target = false
		push_event({"type": "lane_denied", "racer": p.idx, "reason": "limite"})
		return false
	push_event({"type": "lane", "racer": p.idx, "dir": dir})
	return true


func pick_card(i: int) -> void:
	if phase != Phase.GATE or i < 0 or i >= offered.size():
		return
	var id := offered[i]
	offered = []
	if player != null:
		player.steer_dir = 0
	events.append_array(CardSystem.apply(self, player, id))
	phase = Phase.RUNNING
	push_event({"type": "gate_closed", "card": id})


# ───────────────────────── regras compartilhadas ─────────────────────────

func change_lane(r: Racer, dir: int) -> bool:
	if dir == 0 or r.finished:
		return false
	var nl := r.lane + dir
	if r.free_steer:
		# direção livre: "trocar de faixa" = desviar até o centro da faixa vizinha (piloto automático/testes)
		if absi(nl) > TrackData.LANE_MAX or r.is_changing() or r.has_target:
			return false
		if r.mods(true, false).lock:
			return false
		r.x_target = r.lane_x(nl)
		r.has_target = true
		push_event({"type": "lane", "racer": r.idx, "dir": dir})
		return true
	if absi(nl) > TrackData.LANE_MAX:
		if r.is_player:
			push_event({"type": "lane_denied", "racer": r.idx, "reason": "limite"})
		return false
	if r.is_changing() or r.lane_cd > 0.0:
		return false
	if r.mods(true, false).lock:
		if r.is_player:
			push_event({"type": "lane_denied", "racer": r.idx, "reason": "bloqueio"})
		return false
	r.lane_from = r.lane
	r.lane = nl
	r.lane_t = 0.0
	push_event({"type": "lane", "racer": r.idx, "dir": dir})
	return true


func nearest_ahead(r: Racer, max_d: float) -> Racer:
	var best: Racer = null
	for o in racers:
		if o == r or o.finished:
			continue
		var d := o.dist - r.dist
		if d > 0.0 and d <= max_d and (best == null or d < best.dist - r.dist):
			best = o
	return best


func nearest_behind(r: Racer, max_d: float) -> Racer:
	var best: Racer = null
	for o in racers:
		if o == r or o.finished:
			continue
		var d := r.dist - o.dist
		if d > 0.0 and d <= max_d and (best == null or d < r.dist - best.dist):
			best = o
	return best


## Carro mais próximo à frente cuja posição lateral ocupa a faixa `l`.
func nearest_in_lane(r: Racer, l: int, max_d: float) -> Racer:
	var lx := float(l) * TrackData.LANE_W
	var best: Racer = null
	for o in racers:
		if o == r:
			continue
		var d := o.dist - r.dist
		if d > 0.0 and d <= max_d and absf(o.x - lx) < SIDE_OVERLAP + 0.6 and (best == null or d < best.dist - r.dist):
			best = o
	return best


## Faixa livre ao redor de r: ninguém entre -behind e +ahead metros (considera troca em andamento).
func lane_free(r: Racer, l: int, behind: float, ahead: float) -> bool:
	if absi(l) > TrackData.LANE_MAX:
		return false
	var lx := float(l) * TrackData.LANE_W
	for o in racers:
		if o == r:
			continue
		var occupies := absf(o.x - lx) < SIDE_OVERLAP + 0.6 or o.lane == l
		if not occupies:
			continue
		var d := o.dist - r.dist
		# quem vem atrás mais rápido precisa de mais espaço
		var extra := maxf(0.0, (o.speed - r.speed) * 0.6) if d < 0.0 else 0.0
		if d > -(behind + extra) and d < ahead:
			return false
	return true


# ───────────────────────── passo ─────────────────────────

func step(dt: float = DT) -> void:
	if phase == Phase.GATE or phase == Phase.FINISHED:
		return
	time += dt
	match phase:
		Phase.COUNTDOWN:
			_countdown(dt)
		Phase.RUNNING:
			race_time += dt
			_run(dt)
		_:
			pass


func _countdown(dt: float) -> void:
	countdown -= dt
	var beep := int(ceil(countdown))
	if beep < _last_beep and beep >= 1:
		_last_beep = beep
		push_event({"type": "count", "n": beep})
	if player != null:
		if player_hold:
			player.charge = minf(1.0, player.charge + CHARGE_RATE * dt)
			if player.charge >= 1.0 and not player.overheated:
				player.overheated = true
				push_event({"type": "overheat"})
		else:
			player.charge = maxf(0.0, player.charge - CHARGE_DECAY * dt)
	if countdown <= 0.0:
		_launch()
		phase = Phase.RUNNING
		push_event({"type": "go"})


func launch_window(r: Racer) -> Vector2:
	var half := WINDOW_HALF * float(r.drv.get("launch_window", 1.0))
	return Vector2(WINDOW_CENTER - half, minf(0.985, WINDOW_CENTER + half))


func _launch() -> void:
	for r in racers:
		var q := 0.0
		if r.is_player:
			var w := launch_window(r)
			if r.overheated:
				q = 0.75 if r.ability == "turbo_frio" else 0.15
			elif r.charge >= w.x and r.charge <= w.y:
				q = 1.0
			elif r.charge < w.x:
				q = 0.15 + 0.6 * r.charge / w.x
			else:
				q = 0.8 - (r.charge - w.y) / maxf(0.01, 1.0 - w.y) * 0.3
			push_event({"type": "launch", "q": q, "perfect": q >= 1.0, "overheat": r.overheated})
		else:
			var mean := 0.4 + float(r.drv.get("launch_window", 1.0)) * 0.25 + (r.ai.skill if r.ai else 0.5) * 0.12
			q = clampf(rng.randfn(mean, 0.18), 0.1, 1.0)
			if q > 0.93:
				q = 1.0
		r.launch_q = q
		var p := float(r.drv.get("launch_power", 1.0)) * r.energy
		r.speed = 9.0 * q * p
		r.add_effect({"id": "launch", "t": 2.6, "accel": 0.9 * q * p, "top": 0.03 * q})


func _run(dt: float) -> void:
	_missiles()
	for r in racers:
		if r.ai != null and not r.finished:
			r.ai.update(self, r, dt)
		_bursts(r)
		_move(r, dt)
	_contacts()
	_update_positions(true)
	_gates_and_finish()
	for r in racers:
		r.tick_effects(dt)
		if r.lane_cd > 0.0:
			r.lane_cd -= dt
		if r.contact_cd > 0.0:
			r.contact_cd -= dt


func _missiles() -> void:
	if missiles.is_empty():
		return
	var keep: Array[Dictionary] = []
	for m in missiles:
		if time >= float(m.at):
			events.append_array(CardSystem.missile_hit(self, racers[int(m.from)], racers[int(m.to)], float(m.k), String(m.id)))
		else:
			keep.append(m)
	missiles = keep


func _bursts(r: Racer) -> void:
	if r.bursts.is_empty():
		return
	var keep: Array[Dictionary] = []
	for b in r.bursts:
		if time >= float(b.at):
			r.speed += r.v_top * float(b.amount) * 0.35
			r.add_effect({"id": b.id, "t": float(b.dur), "top": b.amount, "accel": float(b.amount) * 3.0})
			push_event({"type": "burst", "racer": r.idx})
		else:
			keep.append(b)
	r.bursts = keep


func _move(r: Racer, dt: float) -> void:
	var k_here := track.curvature_at(r.dist)
	var straight := absf(k_here) < 0.004
	# saída de curva: janela curta em que as cartas de "Ignição de Saída" valem
	if absf(k_here) > 0.006:
		r.in_corner = true
	elif r.in_corner and straight:
		r.in_corner = false
		r.exit_t = CardSystem.EXIT_TIME
		if r.has_exit_card():
			push_event({"type": "exit_boost", "racer": r.idx})
	if r.exit_t > 0.0:
		r.exit_t -= dt
	var ahead_any := nearest_ahead(r, 25.0)
	var m := r.mods(straight, ahead_any != null)
	var top_mul: float = 1.0 + m.top
	if r.ability == "reta_forte" and straight:
		top_mul += 0.025
	if r.ability == "ultima_volta" and r.lap >= laps:
		top_mul += 0.03
	if r.ability == "caçador" and nearest_ahead(r, 15.0) != null:
		top_mul += 0.04
	if r.finished:
		top_mul *= 0.8
	var vt: float = r.v_top * top_mul
	# vácuo: carro à frente na mesma faixa
	var magnet := false
	for e in r.effects:
		if e.get("magnet", false):
			magnet = true
	var srange := SLIP_RANGE * (2.0 if magnet else 1.0)
	var lead := nearest_in_lane(r, r.lane, srange)
	if lead != null and not r.finished:
		var gap := lead.dist - r.dist
		if gap > 5.5:
			var slip_mul: float = 1.0 + m.slip + (0.4 if r.ability == "vacuo_mestre" else 0.0)
			vt *= 1.0 + SLIP_GAIN * (1.0 - gap / srange) * slip_mul
	r.vt_cache = vt
	var grip: float = r.grip * (1.0 + m.grip)
	var v_allow := _allowed_speed(r, grip)
	var target := minf(vt, v_allow)
	# IA segura atrás de nave mais lenta na mesma faixa (não bate por trás de propósito);
	# o jogador humano precisa trocar de faixa para não bater.
	if r.ai != null and not r.finished:
		var lead2 := nearest_in_lane(r, r.lane, 16.0)
		if lead2 != null and lead2.speed < r.speed:
			var room := lead2.dist - r.dist - CAR_GAP
			target = minf(target, lead2.speed + REAR_MIN * 0.7 + maxf(0.0, room) * 2.2)
	var acc: float = r.accel * (1.0 + m.accel)
	if r.ability == "recuperador" and r.speed < vt * 0.85:
		acc *= 1.15
	if r.speed < target:
		var ratio: float = r.speed / vt
		r.speed = minf(target, r.speed + acc * maxf(0.08, 1.0 - ratio * ratio) * dt)
	else:
		r.speed = maxf(target, r.speed - BRAKE * dt)
	# troca de faixa (IA) ou direção livre (jogador)
	if r.free_steer:
		_steer_move(r, m, dt)
	elif r.lane_t < 1.0:
		var lt: float = r.lane_time * (1.0 - m.lane)
		r.lane_t = minf(1.0, r.lane_t + dt / maxf(0.15, lt))
		var s := r.lane_t * r.lane_t * r.lane_t * (r.lane_t * (r.lane_t * 6.0 - 15.0) + 10.0)
		r.x = lerpf(r.lane_x(r.lane_from), r.lane_x(r.lane), s)
		if r.lane_t >= 1.0:
			r.lane_cd = LANE_COOLDOWN
			r.lane_from = r.lane
	# fator de trajetória: faixa interna percorre menos asfalto por metro de pista
	var pf := clampf(1.0 / (1.0 - k_here * r.x), 0.9, 1.1)
	r.dist += r.speed * dt * pf
	r.max_speed_seen = maxf(r.max_speed_seen, r.speed)


## Direção livre: toque curto desloca ~STEER_NUDGE; segurando, a velocidade lateral cresce até
## STEER_V_HOLD1 (curva mais rápida). Ao soltar a nave para em poucos décimos (pouca deriva).
## Asas melhores (lane_time menor) e cartas de "troca" (m.lane) viram mais rápido.
func _steer_move(r: Racer, m: Dictionary, dt: float) -> void:
	var mul: float = (1.0 + float(m.lane)) * clampf(0.5 / maxf(0.2, r.lane_time), 0.75, 1.4)
	var v_des := 0.0
	var holding := false
	if m.lock or r.finished:
		r.steer_dir = 0
		r.has_target = false
	elif r.steer_dir != 0:
		# dedo na tela: mesma aceleração macia desde o primeiro instante (sem "engasgo" entre
		# tocar e segurar); passado o atraso, o alvo do toque curto deixa de valer
		r.steer_hold += dt
		holding = true
		if r.steer_hold >= STEER_HOLD_DELAY:
			r.has_target = false
		var ramp := clampf(r.steer_hold / STEER_RAMP, 0.0, 1.0)
		ramp = ramp * ramp * (3.0 - 2.0 * ramp)
		v_des = r.steer_dir * lerpf(STEER_V_HOLD0, STEER_V_HOLD1, ramp) * mul
	if not holding and r.has_target:
		# desvio curto: mola criticamente amortecida até o alvo
		var err := r.x_target - r.x
		var w := STEER_NUDGE_W * sqrt(mul)
		if absf(err) < 0.02 and absf(r.vx) < 0.15:
			r.has_target = false
			r.vx = 0.0
			r.ax = 0.0
		else:
			r.ax = lerpf(r.ax, w * w * err - 2.0 * w * r.vx, 0.35)
			r.vx += r.ax * dt
	else:
		# borda: quanto mais perto, menor a velocidade lateral permitida para fora
		if v_des != 0.0:
			var room := TrackData.X_MAX - r.x * signf(v_des)
			v_des = signf(v_des) * minf(absf(v_des), maxf(0.0, room) * STEER_EDGE + 0.8)
		var t_resp := STEER_T_OUT if v_des == 0.0 else (STEER_T_FLIP if v_des * r.vx < -0.5 else STEER_T_IN)
		_smooth_vx(r, v_des, t_resp / mul, dt)
	r.x += r.vx * dt
	var out := absf(r.x) >= TrackData.X_MAX - 0.001
	if out:
		r.x = clampf(r.x, -TrackData.X_MAX, TrackData.X_MAX)
		if r.vx * signf(r.x) > 0.0:
			r.vx = 0.0
			r.ax = 0.0
			r.has_target = false
		if not r.at_edge:
			push_event({"type": "edge", "racer": r.idx})
	if out or absf(r.x) < TrackData.X_MAX - 0.8:
		r.at_edge = out
	r.lane = clampi(roundi(r.x / TrackData.LANE_W), -TrackData.LANE_MAX, TrackData.LANE_MAX)
	r.lane_from = r.lane
	r.lane_t = 1.0


## Aproxima vx de v_des com aceleração contínua (mola crítica): sem trancos ao começar, parar
## ou inverter o lado. t = tempo de resposta aproximado.
func _smooth_vx(r: Racer, v_des: float, t: float, dt: float) -> void:
	var w := 2.0 / maxf(0.02, t)
	var x := w * dt
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var d := r.vx - v_des
	var tmp := (r.ax + w * d) * dt
	r.ax = (r.ax - w * tmp) * e
	r.vx = v_des + (d + tmp) * e
	if v_des == 0.0 and absf(r.vx) < 0.02:
		r.vx = 0.0
		r.ax = 0.0


func _allowed_speed(r: Racer, grip: float) -> float:
	var best := INF
	var d := 0.0
	while d <= 150.0:
		var k := track.curvature_at(r.dist + d)
		var ak := absf(k)
		if ak > 0.0015:
			var radius := 1.0 / ak - r.x * signf(k)
			var vc := sqrt(grip * maxf(10.0, radius))
			best = minf(best, sqrt(vc * vc + 2.0 * BRAKE * d))
		d += 7.5
	return best


func _contacts() -> void:
	var n := racers.size()
	for i in n:
		var a := racers[i]
		for j in range(i + 1, n):
			var b := racers[j]
			var dd := b.dist - a.dist
			if absf(dd) >= CAR_GAP:
				continue
			if absf(a.x - b.x) >= SIDE_OVERLAP:
				continue
			var front := b if dd >= 0.0 else a
			var back := a if dd >= 0.0 else b
			# direção livre: lado a lado = empurrão lateral; atrás = mesma regra de bloqueio
			if (a.free_steer or b.free_steer) and absf(dd) < CAR_GAP * 0.75:
				var f := a if a.free_steer else b
				var o := b if f == a else a
				if o.ai != null and o.is_changing() and not _steering_into(f, o):
					_side_contact(o, f)
				else:
					_steer_contact(f, o)
				continue
			var changer: Racer = null
			if a.is_changing() and not b.is_changing():
				changer = a
			elif b.is_changing() and not a.is_changing():
				changer = b
			elif a.is_changing() and b.is_changing():
				changer = back
			if changer != null and absf(dd) < CAR_GAP * 0.92:
				_side_contact(changer, b if changer == a else a)
			else:
				# bloqueio na mesma faixa: quem vem atrás não atravessa o da frente
				back.dist = front.dist - CAR_GAP
				if back.speed > front.speed:
					var closing := back.speed - front.speed
					back.speed = front.speed
					if closing > REAR_MIN and back.contact_cd <= 0.0:
						_rear_hit(back, front, closing)


## Batida por trás: quem bateu perde velocidade (mais quanto maior a diferença); quem levou
## a batida ganha um empurrãozinho. Escudo/armadura reduzem a perda.
func _rear_hit(back: Racer, front: Racer, closing: float) -> void:
	var m: Dictionary = back.mods(true, false)
	var loss: float = clampf(REAR_LOSS + closing * 0.006, REAR_LOSS, 0.26) * (1.0 - float(m.armor))
	var shielded := back.shields() > 0
	if shielded:
		loss *= 0.5
	back.speed = front.speed * (1.0 - loss)
	front.speed += minf(closing * 0.15, 2.5)
	back.contact_cd = 0.9
	back.collisions += 1
	push_event({"type": "rear_hit", "racer": back.idx, "other": front.idx, "loss": loss, "shield": shielded})


func _side_contact(changer: Racer, other: Racer) -> void:
	# o carro que trocou de faixa volta para a faixa de origem (reposicionamento seguro)
	var from := changer.lane_from
	changer.lane_from = changer.lane
	changer.lane = from
	changer.lane_t = 1.0 - changer.lane_t
	changer.lane_cd = 0.6
	if changer.contact_cd > 0.0 and other.contact_cd > 0.0:
		return
	for r in [changer, other]:
		var m: Dictionary = r.mods(true, false)
		if r.consume_shield():
			push_event({"type": "shield_save", "racer": r.idx})
			continue
		var loss: float = r.col_loss * (1.0 - float(m.armor)) * (1.0 if r == changer else 0.6)
		r.speed *= 1.0 - loss
		r.contact_cd = 0.8
		r.collisions += 1
	push_event({"type": "collision", "racer": changer.idx, "other": other.idx})


## Contato lateral da nave com direção livre: as naves se afastam de lado (sem atravessar)
## e quem estava se movendo perde mais velocidade.
func _steer_contact(f: Racer, o: Racer) -> void:
	var s := signf(f.x - o.x)
	if s == 0.0:
		s = -signf(f.vx) if f.vx != 0.0 else 1.0
	var moving := _steering_into(f, o)
	f.x = clampf(o.x + s * SIDE_OVERLAP, -TrackData.X_MAX, TrackData.X_MAX)
	if absf(f.x - o.x) < SIDE_OVERLAP - 0.01:
		# encostado na borda: o rival é que é empurrado
		o.x = clampf(f.x - s * SIDE_OVERLAP, -TrackData.X_MAX, TrackData.X_MAX)
	f.vx = s * 3.0
	f.ax = 0.0
	f.has_target = false
	if not moving or (f.contact_cd > 0.0 and o.contact_cd > 0.0):
		return
	for r in [f, o]:
		var m: Dictionary = r.mods(true, false)
		if r.consume_shield():
			push_event({"type": "shield_save", "racer": r.idx})
			continue
		var loss: float = r.col_loss * (1.0 - float(m.armor)) * (1.0 if r == f else 0.6)
		r.speed *= 1.0 - loss
		r.contact_cd = 0.8
		r.collisions += 1
	push_event({"type": "collision", "racer": f.idx, "other": o.idx})


## A nave de direção livre está indo na direção do rival (quem fecha o outro paga o contato).
func _steering_into(f: Racer, o: Racer) -> bool:
	return f.vx * signf(o.x - f.x) > 0.6


func _update_positions(detect: bool) -> void:
	var prev: Array[Racer] = order.duplicate()
	order.sort_custom(func(p: Racer, q: Racer) -> bool:
		if p.finished != q.finished:
			return p.finished
		if p.finished:
			return p.finish_time < q.finish_time
		return p.dist > q.dist)
	for i in order.size():
		order[i].position = i + 1
	if not detect or player == null or player.finished:
		return
	var old_pos := prev.find(player)
	var new_pos := order.find(player)
	if new_pos < old_pos:
		for i in range(new_pos + 1, old_pos + 1):
			var o := order[i]
			if prev.find(o) < old_pos:
				player.overtakes += 1
				push_event({"type": "overtake", "racer": player.idx, "other": o.idx, "pos": new_pos + 1})
				CardSystem.on_overtake(self, player)
				if player.ability == "cometa":
					player.add_effect({"id": "cometa", "t": 1.5, "top": 0.04, "accel": 0.15})
	elif new_pos > old_pos:
		for i in range(old_pos, new_pos):
			push_event({"type": "overtaken", "racer": player.idx, "other": order[i].idx, "pos": new_pos + 1})
	# ultrapassagens da IA (estatística + habilidade Cometa)
	for i in order.size():
		var r := order[i]
		if r.is_player or r.finished:
			continue
		var pi := prev.find(r)
		if i < pi:
			r.overtakes += pi - i
			CardSystem.on_overtake(self, r)
			if r.ability == "cometa":
				r.add_effect({"id": "cometa", "t": 1.5, "top": 0.04, "accel": 0.15})


func _gates_and_finish() -> void:
	for r in racers:
		if r.finished:
			continue
		var lap := int(floor(maxf(0.0, r.dist) / track.length)) + 1
		if lap != r.lap and lap <= laps:
			r.lap = lap
			if r.is_player:
				push_event({"type": "lap", "lap": lap})
		while r.pad_idx < pad_dists.size() and r.dist >= pad_dists[r.pad_idx]:
			if absf(r.x - r.lane_x(pad_lanes[r.pad_idx])) < 1.9:
				r.speed = minf(r.speed + r.v_top * 0.04, r.v_top * 1.12)
				r.add_effect({"id": "turbo_pad", "t": PAD_TIME, "top": PAD_TOP, "accel": 0.8})
				r.pads_hit += 1
				push_event({"type": "pad", "racer": r.idx})
			r.pad_idx += 1
		while r.gate_idx < gate_dists.size() and r.dist >= gate_dists[r.gate_idx]:
			r.gate_idx += 1
			if r.is_player:
				var n := 3 + r.extra_choice
				if r.ability == "carta_extra" and r.gate_idx == 1:
					n = 4
				r.extra_choice = 0
				offered = CardSystem.offer(r, n, attacks_enabled, rng)
				phase = Phase.GATE
				push_event({"type": "gate", "cards": offered.duplicate(), "index": r.gate_idx})
			else:
				var o := CardSystem.offer(r, 3, attacks_enabled, rng)
				var pick := CardSystem.ai_pick(self, r, o)
				if pick != "":
					events.append_array(CardSystem.apply(self, r, pick))
		if r.dist >= race_len:
			r.finished = true
			# interpolação do instante exato de cruzamento
			var over := (r.dist - race_len) / maxf(1.0, r.speed)
			r.finish_time = race_time - over
			finished_count += 1
			r.position = finished_count
			push_event({"type": "finish", "racer": r.idx, "pos": finished_count, "time": r.finish_time})
	if finished_count >= racers.size():
		phase = Phase.FINISHED


## Avança a simulação até todos cruzarem a linha (usado após o jogador terminar, e nos testes).
## Portões do jogador são resolvidos automaticamente pela lógica da IA.
func run_to_end(max_time := 600.0, autopilot_player := true) -> void:
	var limit := time + max_time
	while phase != Phase.FINISHED and time < limit:
		if phase == Phase.COUNTDOWN and autopilot_player:
			player_hold = player != null and player.charge < 0.8
		if phase == Phase.GATE:
			var pick := CardSystem.ai_pick(self, player, offered)
			pick_card(offered.find(pick))
		step(DT)
	_update_positions(false)


func results() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in order:
		out.append({"idx": r.idx, "name": r.name, "driver": r.driver_id, "pos": r.position, "time": r.finish_time,
			"player": r.is_player, "overtakes": r.overtakes, "collisions": r.collisions, "power": r.power})
	return out
