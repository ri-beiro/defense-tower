class_name MissionSystem
extends RefCounted
## Missões diárias (data do aparelho) e conquistas permanentes.
## Proteção contra mudança de data: o relógio efetivo nunca anda para trás (max_seen) e o
## progresso de cada missão é medido a partir do valor da estatística no momento em que ela
## foi criada — adiantar a data só gera missões novas, que ainda exigem corridas reais.

const CLOCK_BACK_TOLERANCE := 3600


static func stat_value(p: Dictionary, stat: String) -> int:
	match stat:
		"max_part_level":
			return PartInventory.max_level(p)
		"drivers_owned":
			var n := 0
			for id in p.drivers:
				if p.drivers[id].owned:
					n += 1
			return n
		"max_mastery":
			var m := 1
			for id in p.drivers:
				m = maxi(m, int(p.drivers[id].mastery))
			return m
		"stage_cleared":
			return LeagueSystem.cleared_count(p)
	return int(p.stats.get(stat, 0))


static func day_key(unix: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(unix + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]


## Relógio efetivo (monotônico). Retorna também se o relógio do aparelho voltou no tempo.
static func effective_now(p: Dictionary, now: int) -> Dictionary:
	var ms := int(p.missions.get("max_seen", 0))
	var back := now < ms - CLOCK_BACK_TOLERANCE
	var eff := maxi(now, ms)
	p.missions.max_seen = eff
	return {"now": eff, "clock_back": back}


## Gera as missões do dia se o dia mudou. Retorna true se houve nova rolagem.
static func refresh(p: Dictionary, now: int) -> bool:
	var e := effective_now(p, now)
	var key := day_key(e.now)
	if p.missions.day == key and not p.missions.list.is_empty():
		return false
	var tpl: Array = DataDB.progression().missions.templates
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var idx := range(tpl.size())
	# embaralha de forma determinística pelo dia
	for i in range(idx.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = idx[i]
		idx[i] = idx[j]
		idx[j] = tmp
	var list: Array = []
	for i in int(DataDB.progression().missions.per_day):
		var t: Dictionary = tpl[idx[i]]
		var target: int = t.targets[rng.randi_range(0, t.targets.size() - 1)]
		list.append({"id": t.id, "stat": t.stat, "target": target, "base": stat_value(p, t.stat),
			"desc": String(t.desc).format({"n": target}), "reward": t.reward, "claimed": false})
	var had_prev: bool = p.missions.day != ""
	p.missions.day = key
	p.missions.list = list
	if had_prev:
		p.missions.streak = int(p.missions.get("streak", 0)) + 1
	return true


static func progress(p: Dictionary, m: Dictionary) -> int:
	return clampi(stat_value(p, m.stat) - int(m.base), 0, int(m.target))


static func claim(p: Dictionary, i: int) -> Dictionary:
	if i < 0 or i >= p.missions.list.size():
		return {}
	var m: Dictionary = p.missions.list[i]
	if m.claimed or progress(p, m) < int(m.target):
		return {}
	m.claimed = true
	return Economy.grant(p, m.reward)


static func claimable_count(p: Dictionary) -> int:
	var n := 0
	for m in p.missions.list:
		if not m.claimed and progress(p, m) >= int(m.target):
			n += 1
	for a in DataDB.progression().achievements:
		if achievement_state(p, a) == "ready":
			n += 1
	return n


# ───────────── conquistas ─────────────

static func achievement_state(p: Dictionary, a: Dictionary) -> String:
	var rec: Dictionary = p.achievements.get(a.id, {})
	if rec.get("claimed", false):
		return "claimed"
	return "ready" if stat_value(p, a.stat) >= int(a.target) else "locked"


static func claim_achievement(p: Dictionary, id: String) -> Dictionary:
	for a in DataDB.progression().achievements:
		if a.id == id and achievement_state(p, a) == "ready":
			p.achievements[id] = {"claimed": true}
			return Economy.grant(p, a.reward)
	return {}
