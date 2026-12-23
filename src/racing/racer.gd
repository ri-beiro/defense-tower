class_name Racer
extends RefCounted
## Estado de um competidor na simulação (jogador ou IA). Sem nós/visual: puro dado.

const INF_T := 1.0e9

var idx := 0
var name := ""
var driver_id := ""
var is_player := false
var ship := ""              ## modelo da nave quando é rival (DataDB.ship)
var is_ace := false          ## ás da liga: o rival a bater
var team_color := Color.RED
var helmet_color := Color.YELLOW
var part_levels: Dictionary = {}
var power := 0

# física base (ShipStats.physics + piloto)
var v_top := 70.0
var accel := 8.0
var grip := 22.0
var lane_time := 0.5
var col_loss := 0.15
var debuff_res := 0.0
var energy := 1.0              # reator: multiplica a largada turbo
var drv: Dictionary = {}       # DriverSystem.race_mods
var ability := ""

# IA (null para o jogador)
var ai: AIBrain = null

# estado dinâmico
var dist := 0.0
var speed := 0.0
var lane := 0
var lane_from := 0
var lane_t := 1.0
var x := 0.0
var lane_cd := 0.0
# direção livre (jogador): toque = desvio curto, segurar = curva contínua e mais rápida
var free_steer := false
var steer_dir := 0              # -1 esquerda, 0 solto, 1 direita
var steer_hold := 0.0           # há quanto tempo o dedo está segurando (s)
var vx := 0.0                   # velocidade lateral (m/s)
var ax := 0.0                   # aceleração lateral (m/s²): suaviza a curva e inclina a nave
var at_edge := false
var has_target := false         # desvio curto em andamento
var x_target := 0.0
var contact_cd := 0.0
var finished := false
var finish_time := 0.0
var position := 0
var lap := 1
var gate_idx := 0
var pad_idx := 0
var in_corner := false
var exit_t := 0.0                    # janela de saída de curva (s)
var pads_hit := 0
var launch_q := 0.0
var charge := 0.0
var overheated := false
var effects: Array[Dictionary] = []
var bursts: Array[Dictionary] = []   # {at, amount, top, dur}
var cards_used: Array[String] = []
var categories: Dictionary = {}       # categoria -> quantidade
var synergies: Array[String] = []
var pending_mult := 1.0
var extra_choice := 0
var first_attack_free := false
var overtakes := 0
var collisions := 0
var attacks_hit := 0
var max_speed_seen := 0.0
var stuck_t := 0.0
var vt_cache := 70.0                  # máxima efetiva no último passo (para IA/HUD)


func lane_x(l: int) -> float:
	return float(l) * TrackData.LANE_W


func is_changing() -> bool:
	if free_steer:
		return absf(vx) > 0.6
	return lane_t < 1.0


func add_effect(e: Dictionary) -> void:
	effects.append(e)


## Soma dos modificadores ativos. `straight` = pista reta no ponto atual; `chase` = rival próximo à frente.
func mods(straight: bool, chase: bool) -> Dictionary:
	var m := {"top": 0.0, "accel": 0.0, "grip": 0.0, "lane": 0.0, "slip": 0.0, "armor": 0.0, "immune": false, "lock": false}
	for e in effects:
		var cond: String = e.get("cond", "")
		if cond == "straight" and not straight:
			continue
		if cond == "chase" and not chase:
			continue
		if cond == "recover" and speed > vt_cache * 0.9:
			continue
		for k in ["top", "accel", "grip", "lane", "slip", "armor"]:
			if e.has(k):
				m[k] += float(e[k])
		if exit_t > 0.0 and e.has("exit_accel"):
			m.accel += float(e.exit_accel)
			m.top += float(e.get("exit_top", 0.0))
		if e.get("immune", false):
			m.immune = true
		if e.get("lock", false):
			m.lock = true
	# limites: nenhuma combinação decide a corrida sozinha
	m.top = clampf(m.top, -0.15, 0.24)
	m.accel = clampf(m.accel, -0.5, 1.8)
	m.grip = clampf(m.grip, -0.15, 0.32)
	m.lane = clampf(m.lane, 0.0, 0.6)
	m.armor = clampf(m.armor, 0.0, 0.85)
	return m


func has_exit_card() -> bool:
	for e in effects:
		if e.has("exit_accel"):
			return true
	return false


## Efeito visual ativo mais relevante de uma carta ("reta", "curva", "saida", "escudo", "impulso").
func active_fx() -> Array[String]:
	var out: Array[String] = []
	for e in effects:
		var f: String = e.get("fx", "")
		if f != "" and not out.has(f):
			out.append(f)
	return out


func shields() -> int:
	var n := 0
	for e in effects:
		n += int(e.get("shield", 0))
	return n


func consume_shield() -> bool:
	for e in effects:
		if int(e.get("shield", 0)) > 0:
			e.shield = int(e.shield) - 1
			return true
	return false


func consume_reflect() -> bool:
	for e in effects:
		if int(e.get("reflect", 0)) > 0:
			e.reflect = int(e.reflect) - 1
			return true
	return false


func tick_effects(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for e in effects:
		e.t = float(e.t) - dt
		var alive: bool = float(e.t) > 0.0
		if e.has("shield") and int(e.shield) <= 0 and not e.has("top") and not e.has("grip") and not e.has("armor"):
			alive = false
		if e.has("reflect") and int(e.reflect) <= 0:
			alive = false
		if alive:
			keep.append(e)
	effects = keep
