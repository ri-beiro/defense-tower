class_name RaceSetup
extends RefCounted
## Monta a lista de competidores (jogador + IA) para uma etapa de liga, corrida livre ou Cosmos Prix.

const RARITY_IDX := {"comum": 0, "incomum": 1, "raro": 2, "epico": 3, "lendario": 4, "mitico": 5}
## Deslocamento do nível dos rivais em relação ao "ai_level" da etapa. O nível recomendado da etapa
## é round(ai_level); com este deslocamento quem chega com o carro recomendado e pilota bem
## (largada no verde, boas cartas) cumpre o objetivo na maioria das vezes. Ajustado por simulação
## (tests/test_race.gd::test_balance_winrates).
static var level_offset := -0.9


static func make_racer(idx: int, driver_id: String, levels: Dictionary, mastery: int, condition: float) -> Racer:
	var r := Racer.new()
	var d := DataDB.driver(driver_id)
	r.idx = idx
	r.driver_id = driver_id
	r.name = d.get("name", "Piloto")
	r.team_color = Color(d.get("team_color", "#cc2222"))
	r.helmet_color = Color(d.get("helmet", "#ffcc00"))
	r.part_levels = levels.duplicate()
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
	var out: Array[String] = []
	for i in mini(count, scored.size()):
		out.append(scored[i][1])
	return out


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
			var base := float(cfg.get("ai_level", 1.0)) + level_offset + bonus + rng.randf_range(-1.0, 1.0) * float(cfg.get("ai_spread", 1.0))
			var mastery := clampi(1 + int((int(cfg.get("difficulty", 1)) - 1) * 0.7), 1, 10)
			var lv: Dictionary = ai_levels(base, rng) if ai_list.is_empty() else ai_list[ai_i - 1].levels
			r = make_racer(i, did, lv, mastery, 100.0)
			r.ai = AIBrain.from_driver(dd, int(cfg.get("difficulty", 1)))
		var gs := RaceSim.grid_slot(slot)
		slot += 1
		r.lane = gs.lane
		r.dist = gs.dist
		racers.append(r)
	return racers
