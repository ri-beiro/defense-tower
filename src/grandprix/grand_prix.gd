class_name GrandPrix
extends RefCounted
## Cosmos Prix: 16 competidores, sem cartas, 4 rodadas em circuitos diferentes, pontuação por
## posição e classificação acumulada. O grid de rivais é fixo durante todo o evento.


static func cfg() -> Dictionary:
	return DataDB.grand_prix()


## Nível médio dos rivais: acompanha a etapa mais alta liberada (um nível acima do pelotão da liga,
## porque aqui não há cartas e são 16 naves).
static func ai_level(p: Dictionary) -> float:
	var st := DataDB.stage(int(p.leagues.unlocked))
	return float(st.get("ai_level", 1.0)) + float(st.get("ai_offset", -0.9)) + 1.0


static func start(p: Dictionary, now: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = now
	var circuits := DataDB.circuits().map(func(c): return c.id)
	var chosen: Array = []
	while chosen.size() < int(cfg().rounds):
		var c: String = circuits[rng.randi() % circuits.size()]
		if not chosen.has(c):
			chosen.append(c)
	var field: Array = []
	var base := ai_level(p)
	var diff := clampi(int(DataDB.stage(int(p.leagues.unlocked)).get("difficulty", 1)) + 1, 1, 10)
	for did in RaceSetup.pick_ai_drivers(int(cfg().field) - 1, p.active_driver, diff, rng):
		var dd := DataDB.driver(did)
		var lv := RaceSetup.ai_levels(base + 0.15 * float(RaceSetup.RARITY_IDX.get(dd.rarity, 0)) + rng.randf_range(-1.0, 1.0), rng)
		field.append({"driver": did, "levels": lv})
	var standings := {"player": 0}
	for f in field:
		standings[f.driver] = 0
	p.gp = {"active": true, "season": int(p.gp.get("season", 0)) + 1, "round": 0, "circuits": chosen, "standings": standings,
		"results": [], "wins": int(p.gp.get("wins", 0)), "best": int(p.gp.get("best", 0)), "field": field,
		"difficulty": diff, "seed": now % 100000, "driver": p.active_driver}


static func next_circuit(p: Dictionary) -> String:
	if not p.gp.active or int(p.gp.round) >= p.gp.circuits.size():
		return ""
	return p.gp.circuits[int(p.gp.round)]


## Configuração do RaceSetup para a rodada atual.
static func race_cfg(p: Dictionary, player: Dictionary) -> Dictionary:
	var rnd := int(p.gp.round)
	# grid invertido pela classificação: líder larga atrás (só a partir da 2ª rodada)
	var grid := 9
	if rnd > 0:
		grid = 16 - rank_of(p, "player") + 1
	return {"field": int(cfg().field), "seed": int(p.gp.seed) + rnd * 101, "difficulty": int(p.gp.difficulty),
		"player_grid": clampi(grid, 1, 16), "player": player, "ai_list": p.gp.field}


static func points_for(pos: int) -> int:
	var pts: Array = cfg().points
	return int(pts[pos - 1]) if pos <= pts.size() else 0


## Registra a rodada. results: Array de {driver, pos, player}. Retorna {finished, rank, reward}.
static func record_round(p: Dictionary, results: Array) -> Dictionary:
	var rnd_res: Array = []
	for r in results:
		var key: String = "player" if r.player else r.driver
		var pts := points_for(int(r.pos))
		p.gp.standings[key] = int(p.gp.standings.get(key, 0)) + pts
		rnd_res.append({"key": key, "pos": int(r.pos), "pts": pts})
	p.gp.results.append(rnd_res)
	p.gp.round = int(p.gp.round) + 1
	var out := {"finished": false, "rank": rank_of(p, "player")}
	if int(p.gp.round) >= int(cfg().rounds):
		out.finished = true
		var rank := rank_of(p, "player")
		var rw: Array = cfg().reward_by_rank
		out.reward = rw[rank - 1] if rank <= rw.size() else {"draws": 0.2, "xp": 100}
		if rank == 1:
			p.gp.wins = int(p.gp.wins) + 1
			p.stats.gp_wins = int(p.stats.gp_wins) + 1
		if int(p.gp.best) == 0 or rank < int(p.gp.best):
			p.gp.best = rank
		p.gp.active = false
	return out


## Classificação ordenada: [{key, pts, wins}], desempate por vitórias e melhor resultado.
static func table(p: Dictionary) -> Array:
	var rows: Array = []
	for key in p.gp.standings:
		var wins := 0
		var best := 99
		for rr in p.gp.results:
			for e in rr:
				if e.key == key:
					if int(e.pos) == 1:
						wins += 1
					best = mini(best, int(e.pos))
		rows.append({"key": key, "pts": int(p.gp.standings[key]), "wins": wins, "best": best})
	rows.sort_custom(func(a, b):
		if a.pts != b.pts:
			return a.pts > b.pts
		if a.wins != b.wins:
			return a.wins > b.wins
		return a.best < b.best)
	return rows


static func rank_of(p: Dictionary, key: String) -> int:
	var t := table(p)
	for i in t.size():
		if t[i].key == key:
			return i + 1
	return t.size()


## Rival direto: quem está imediatamente acima do jogador na tabela (ou abaixo, se líder).
static func next_opponent(p: Dictionary) -> String:
	var t := table(p)
	var r := rank_of(p, "player")
	if r > 1:
		return t[r - 2].key
	return t[1].key if t.size() > 1 else ""
