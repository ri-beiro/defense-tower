class_name LeagueSystem
extends RefCounted
## 30 etapas em 7 ligas. Desbloqueio progressivo: cumprir o objetivo de uma etapa libera a próxima.


static func is_unlocked(p: Dictionary, n: int) -> bool:
	return n >= 1 and n <= int(p.leagues.unlocked)


static func record(p: Dictionary, n: int) -> Dictionary:
	var key := str(n)
	if not p.leagues.stages.has(key):
		p.leagues.stages[key] = {"best": 0, "stars": 0, "completed": false, "attempts": 0}
	return p.leagues.stages[key]


static func stars_for(stage: Dictionary, pos: int) -> int:
	var obj := int(stage.objective.max)
	if pos > obj:
		return 0
	if pos == 1:
		return 3
	if pos <= 2:
		return 2
	return 1


## Registra o resultado. Retorna {completed, first_clear, unlocked_next, stars, tier_done}.
static func complete(p: Dictionary, n: int, pos: int) -> Dictionary:
	var st := DataDB.stage(n)
	var rec := record(p, n)
	rec.attempts = int(rec.attempts) + 1
	if int(rec.best) == 0 or pos < int(rec.best):
		rec.best = pos
	var stars := stars_for(st, pos)
	rec.stars = maxi(int(rec.stars), stars)
	var out := {"completed": stars > 0, "first_clear": false, "unlocked_next": false, "stars": stars, "tier_done": false}
	if stars > 0 and not rec.completed:
		rec.completed = true
		out.first_clear = true
		out.tier_done = bool(st.final)
		if n == int(p.leagues.unlocked) and n < DataDB.stages().size():
			p.leagues.unlocked = n + 1
			out.unlocked_next = true
	return out


static func cleared_count(p: Dictionary) -> int:
	var c := 0
	for k in p.leagues.stages:
		if p.leagues.stages[k].completed:
			c += 1
	return c


static func unlocked_circuits(p: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for i in int(p.leagues.unlocked):
		var cid: String = DataDB.stage(i + 1).circuit
		if not out.has(cid):
			out.append(cid)
	return out


static func gp_unlocked(p: Dictionary) -> bool:
	return cleared_count(p) >= int(DataDB.grand_prix().unlock_stage)
