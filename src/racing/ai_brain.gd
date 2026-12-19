class_name AIBrain
extends RefCounted
## Comportamento de um rival. Decide a cada 0,25 s: troca de faixa para ultrapassar, escolha de
## faixa interna antes das curvas, preferência de faixa e erros ocasionais. Não recebe bônus
## ocultos: usa a mesma física e as mesmas regras do jogador.

const THINK_DT := 0.25

var aggression := 0.5     ## 0..1: aceita espaços menores para trocar de faixa
var consistency := 0.7    ## 0..1: menos erros
var style := "equilibrado"
var lane_pref := 0
var skill := 0.5          ## leitura de corrida (sobe com a liga)
var _t := 0.0


static func from_driver(d: Dictionary, difficulty: int) -> AIBrain:
	var b := AIBrain.new()
	var ai: Dictionary = d.get("ai", {})
	b.aggression = float(ai.get("aggression", 0.5))
	var df := float(difficulty) / 10.0
	b.consistency = clampf(float(ai.get("consistency", 0.7)) * (0.8 + 0.2 * df), 0.3, 0.97)
	b.style = ai.get("style", "equilibrado")
	b.lane_pref = int(ai.get("lane_pref", 0))
	b.skill = clampf(0.35 + 0.6 * df, 0.3, 0.95)
	return b


func update(sim: RaceSim, r: Racer, dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = THINK_DT * sim.rng.randf_range(0.8, 1.2)
	if r.finished:
		return
	# erro ocasional: travada leve (menos frequente com consistência alta)
	if sim.rng.randf() < (1.0 - consistency) * 0.012:
		r.speed *= 0.95
		sim.push_event({"type": "ai_error", "racer": r.idx})
	if r.is_changing() or r.lane_cd > 0.0:
		return
	# nave com direção livre guiada pelo cérebro (piloto automático): depois de um empurrão
	# lateral, volta ao centro da faixa para não ficar ocupando duas
	if r.free_steer and not r.has_target and absf(r.x - r.lane_x(r.lane)) > 0.3:
		r.x_target = r.lane_x(r.lane)
		r.has_target = true
		return
	if r.mods(true, false).lock:
		return
	var ahead := sim.nearest_in_lane(r, r.lane, 45.0)
	var gap := 999.0
	if ahead != null:
		gap = ahead.dist - r.dist
	var margin := lerpf(10.0, 6.0, aggression)
	# 1) tráfego: carro mais lento à frente na mesma faixa
	var blocked := ahead != null and gap < 10.0 + r.speed * 0.25 and r.vt_cache > ahead.speed * 1.005
	if blocked:
		# estrategistas esperam o vácuo encher antes de sair
		if style == "estrategia" and gap > 9.0 and sim.rng.randf() < 0.6:
			return
		var best := -99
		var best_space := -1.0
		for l in [r.lane - 1, r.lane + 1]:
			if absi(l) > TrackData.LANE_MAX:
				continue
			if not sim.lane_free(r, l, margin * 0.8, margin):
				continue
			var nxt := sim.nearest_in_lane(r, l, 60.0)
			var space := 60.0 if nxt == null else nxt.dist - r.dist
			if l == lane_pref:
				space += 4.0
			if space > best_space:
				best_space = space
				best = l
		if best != -99 and best_space > gap + 3.0:
			sim.change_lane(r, best - r.lane)
			return
		# agressivos às vezes forçam a troca sem espaço (podem colidir)
		if sim.rng.randf() < (1.0 - consistency) * aggression * 0.06:
			var l2 := r.lane + (1 if sim.rng.randf() < 0.5 else -1)
			if absi(l2) <= TrackData.LANE_MAX:
				sim.change_lane(r, l2 - r.lane)
		return
	# 1b) placa de turbo à frente: os mais habilidosos mudam de faixa para pegá-la
	var pi := r.pad_idx
	if pi < sim.pad_dists.size():
		var pgap: float = sim.pad_dists[pi] - r.dist
		var pl: int = sim.pad_lanes[pi]
		if pgap > 20.0 and pgap < 95.0 and pl != r.lane and sim.rng.randf() < skill * 0.45:
			var ps := signi(pl - r.lane)
			if sim.lane_free(r, r.lane + ps, margin, margin):
				sim.change_lane(r, ps)
				return
	# 2) curva à frente: procurar a faixa interna (caminho mais curto)
	var c := sim.track.tightest_ahead(r.dist, 140.0)
	if c.x < 140.0 and sim.rng.randf() < skill:
		var k := sim.track.curvature_at(r.dist + c.y)
		var inside := 1 if k > 0.0 else -1
		if r.lane != inside:
			var step := signi(inside - r.lane)
			if sim.lane_free(r, r.lane + step, margin, margin):
				sim.change_lane(r, step)
				return
	# 3) reta livre: volta à faixa preferida sem pressa
	if r.lane != lane_pref and sim.rng.randf() < 0.05:
		var s2 := signi(lane_pref - r.lane)
		if sim.lane_free(r, r.lane + s2, margin, margin):
			sim.change_lane(r, s2)
