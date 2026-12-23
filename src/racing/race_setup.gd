class_name RaceSetup
extends RefCounted
## Monta a lista de competidores (jogador + IA) para uma etapa de liga, corrida livre ou Cosmos Prix.

const RARITY_IDX := {"comum": 0, "incomum": 1, "raro": 2, "epico": 3, "lendario": 4, "mitico": 5}
## Dificuldade da etapa (data/leagues.json): "ai_level" é o nível de peças recomendado ao jogador;
## os rivais ficam em ai_level + "ai_offset" (calibrado por simulação, sobe a cada liga), espalhados
## por "ai_spread" (pelotão mais parelho nas ligas altas). O rival mais forte do grid é o ás da liga e
## recebe mais "ai_ace" níveis. Mais "difficulty" = rivais que erram menos, largam e leem melhor a pista.
const DEFAULT_OFFSET := -0.9


## Perda de velocidade máxima por nível abaixo de 1 (rivais novatos das primeiras etapas).
const ROOKIE_SLOW := 0.007


static func make_racer(idx: int, driver_id: String, levels: Dictionary, mastery: int, condition: float) -> Racer:
	var r := Racer.new()
	var d := DataDB.driver(driver_id)
	r.idx = idx
	r.driver_id = driver_id
	r.name = d.get("name", "Piloto")
	r.team_color = Color(d.get("team_color", "#cc2222"))
	r.helmet_color = Color(d.get("helmet", "#ffcc00"))
	r.part_levels = levels.duplicate()
	r.ship = d.get("ship", "")
	r.power = ShipStats.power(levels)
	r.drv = DriverSystem.race_mods(driver_id, mastery, condition)
	r.ability = r.drv.ability
	var ph := ShipStats.physics(levels, r.drv)
	r.v_top = ph.v_top
	r.accel = ph.accel
	r.grip = ph.grip
	r.lane_time = ph.lane_time
	r.col_loss = ph.col_loss
	r.debuff_res = ph.debuff_res
	r.energy = ph.energy
	return r


## Níveis das peças de um rival: média da liga ± dispersão, com pequena variação por categoria.
static func ai_levels(base: float, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	for c in ShipStats.CATS:
		out[c] = clampi(int(round(base + rng.randf_range(-0.6, 0.6))), 1, ShipStats.MAX_LEVEL)
	return out


## Escolhe os pilotos rivais: raridade compatível com a dificuldade, determinístico pela semente.
static func pick_ai_drivers(count: int, exclude: String, difficulty: int, rng: RandomNumberGenerator) -> Array[String]:
	var pool: Array = []
	for d in DataDB.drivers():
		# míticos são raríssimos: não aparecem como rivais
		if d.id != exclude and d.rarity != "mitico":
			pool.append(d)
	var scored: Array = []
	for d in pool:
		var ri: int = RARITY_IDX.get(d.rarity, 0)
		# dificuldade baixa favorece comuns; alta favorece lendários
		var fit := -absf(float(ri) - float(difficulty - 1) * 0.45) + rng.randf_range(-1.4, 1.4)
		scored.append([fit, d.id])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	# cada rival com uma nave diferente: só repete modelo quando o grid é maior que a coleção
	var out: Array[String] = []
	var seen := {}
	for pass_n in 2:
		for s in scored:
			var ship: String = DataDB.driver(s[1]).get("ship", "")
			if out.size() >= count or out.has(s[1]) or (pass_n == 0 and seen.has(ship)):
				continue
			seen[ship] = true
			out.append(s[1])
	return out


## Ás da liga: o rival de maior raridade (e ritmo) entre os sorteados.
static func _ace_of(ids: Array[String]) -> String:
	var best := ""
	var top := -1.0
	for id in ids:
		var d := DataDB.driver(id)
		var v := float(RARITY_IDX.get(d.rarity, 0)) * 100.0 + float(d.attrs.ritmo)
		if v > top:
			top = v
			best = id
	return best


## cfg: field, laps, circuit, seed, difficulty, ai_level, ai_spread, player_grid (1-based),
##      player: {driver, levels, mastery, condition}
static func build(cfg: Dictionary) -> Array[Racer]:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg.get("seed", 1)) * 7919 + 13
	var field: int = cfg.get("field", 8)
	var p: Dictionary = cfg.player
	var ai_list: Array = cfg.get("ai_list", [])
	var ai_ids: Array[String] = []
	if ai_list.is_empty():
		ai_ids = pick_ai_drivers(field - 1, p.driver, int(cfg.get("difficulty", 1)), rng)
	else:
		for a in ai_list:
			ai_ids.append(a.driver)
	var grid: int = clampi(int(cfg.get("player_grid", 6)), 1, field)
	var racers: Array[Racer] = []
	var slot := 0
	var ai_i := 0
	var ace := _ace_of(ai_ids) if ai_list.is_empty() and float(cfg.get("ai_ace", 0.0)) > 0.0 else ""
	for i in field:
		var r: Racer
		if i == grid - 1:
			r = make_racer(i, p.driver, p.levels, int(p.get("mastery", 1)), float(p.get("condition", 100.0)))
			r.is_player = true
		else:
			var did := ai_ids[ai_i]
			ai_i += 1
			var dd := DataDB.driver(did)
			var bonus := 0.15 * float(RARITY_IDX.get(dd.rarity, 0))
			var base := float(cfg.get("ai_level", 1.0)) + float(cfg.get("ai_offset", DEFAULT_OFFSET)) + bonus + rng.randf_range(-1.0, 1.0) * float(cfg.get("ai_spread", 1.0))
			if did == ace:
				# o ás anda sempre na frente da média, nunca por sorte
				base = maxf(base, float(cfg.ai_level) + float(cfg.get("ai_offset", DEFAULT_OFFSET)) + bonus) + float(cfg.ai_ace)
			var mastery := clampi(1 + int((int(cfg.get("difficulty", 1)) - 1) * 0.7), 1, 10)
			var lv: Dictionary = ai_levels(base, rng) if ai_list.is_empty() else ai_list[ai_i - 1].levels
			r = make_racer(i, did, lv, mastery, 100.0)
			if ai_list.is_empty() and base < 1.0:
				# peça não existe abaixo do nível 1: nas primeiras etapas o rival novato é só um pouco mais lento
				r.v_top *= 1.0 - ROOKIE_SLOW * minf(1.0 - base, 2.0)
			r.ai = AIBrain.from_driver(dd, int(cfg.get("difficulty", 1)))
			r.is_ace = did == ace
		var gs := RaceSim.grid_slot(slot)
		slot += 1
		r.lane = gs.lane
		r.dist = gs.dist
		racers.append(r)
	return racers
