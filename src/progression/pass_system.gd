class_name PassSystem
extends RefCounted
## Racing Pass offline: temporadas locais de 28 dias (pelo relógio efetivo), 30 níveis com
## recompensas gratuitas, XP vindo das corridas e de desafios da temporada.

const EPOCH := 1767225600  # 2026-01-01 00:00 UTC


static func season_of(unix: int) -> int:
	var days := int(DataDB.progression().pass.season_days)
	return maxi(1, int(floor(float(unix - EPOCH) / (days * 86400.0))) + 1)


static func season_end(season: int) -> int:
	var days := int(DataDB.progression().pass.season_days)
	return EPOCH + season * days * 86400


static func refresh(p: Dictionary, now: int) -> bool:
	var eff := maxi(now, int(p.missions.get("max_seen", now)))
	var s := season_of(eff)
	if int(p.pass.season) == s:
		return false
	p.pass.season = s
	p.pass.start = eff
	p.pass.xp = 0
	p.pass.level = 0
	p.pass.claimed = []
	p.pass.challenges_done = []
	var base := {}
	for c in DataDB.progression().pass.challenges:
		base[c.stat] = MissionSystem.stat_value(p, c.stat)
	p.pass.base_stats = base
	return true


static func levels() -> Array:
	return DataDB.progression().pass.levels


static func add_xp(p: Dictionary, xp: int) -> int:
	var ups := 0
	p.pass.xp = int(p.pass.xp) + xp
	var lv := levels()
	while int(p.pass.level) < lv.size() and int(p.pass.xp) >= int(lv[int(p.pass.level)].xp):
		p.pass.xp = int(p.pass.xp) - int(lv[int(p.pass.level)].xp)
		p.pass.level = int(p.pass.level) + 1
		ups += 1
	if int(p.pass.level) >= lv.size():
		p.pass.xp = 0
	return ups


static func can_claim(p: Dictionary, level: int) -> bool:
	return level <= int(p.pass.level) and not p.pass.claimed.has(level)


static func claim(p: Dictionary, level: int) -> Dictionary:
	if not can_claim(p, level):
		return {}
	p.pass.claimed.append(level)
	return Economy.grant(p, levels()[level - 1].reward)


static func challenge_progress(p: Dictionary, c: Dictionary) -> int:
	var base := int(p.pass.base_stats.get(c.stat, 0))
	return clampi(MissionSystem.stat_value(p, c.stat) - base, 0, int(c.target))


## Concede XP de desafios concluídos (uma vez cada). Retorna lista de ids concluídos agora.
static func check_challenges(p: Dictionary) -> Array[String]:
	var done: Array[String] = []
	for c in DataDB.progression().pass.challenges:
		if p.pass.challenges_done.has(c.id):
			continue
		if challenge_progress(p, c) >= int(c.target):
			p.pass.challenges_done.append(c.id)
			add_xp(p, int(c.xp))
			done.append(c.id)
	return done


static func claimable_count(p: Dictionary) -> int:
	var n := 0
	for i in int(p.pass.level):
		if not p.pass.claimed.has(i + 1):
			n += 1
	return n
