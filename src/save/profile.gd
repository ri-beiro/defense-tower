class_name Profile
extends RefCounted
## Estrutura do perfil salvo, valores padrão, validação e migração entre versões.

const VERSION := 2


static func create(now: int) -> Dictionary:
	var p := {
		"version": VERSION,
		"created": now,
		"updated": now,
		"currencies": {"credits": 1500, "fragments": 10, "materials": 4, "tokens": 2},
		"xp": 0, "level": 1,
		"parts": [], "next_uid": 1,
		"equipped": {},
		"merge_history": [],
		"drivers": {},
		"active_driver": "rafa",
		"leagues": {"unlocked": 1, "stages": {}},
		"gp": {"active": false, "season": 0, "round": 0, "circuits": [], "standings": {}, "results": [], "wins": 0, "best": 0, "field": []},
		"pass": {"season": 0, "start": now, "xp": 0, "level": 0, "claimed": [], "challenges_done": [], "base_stats": {}},
		"missions": {"day": "", "list": [], "max_seen": now, "streak": 0},
		"achievements": {},
		"settings": {"music": 0.7, "sfx": 0.9, "quality": "auto", "attacks": true, "vibration": true, "shake": true, "camera": "chase"},
		"stats": {"races": 0, "wins": 0, "podiums": 0, "overtakes": 0, "perfect_starts": 0, "cards_used": 0, "merges": 0,
			"collisions": 0, "clean_races": 0, "distance_km": 0.0, "gp_wins": 0, "best_lap": {}},
		"race_history": [],
		"shop": {"day": "", "offers": []},
		"tutorial_done": false,
	}
	for d in DataDB.drivers():
		p.drivers[d.id] = DriverSystem.new_state(bool(d.starter))
		p.drivers[d.id].cond_ts = now
	# peças iniciais: um conjunto nível 1 equipado + peças sobressalentes para as primeiras fusões
	for c in CarStats.CATS:
		var uid := PartInventory.add_part(p, c, 1)
		p.equipped[c] = uid
	for c in ["motor", "tires", "motor"]:
		PartInventory.add_part(p, c, 1)
	return p


## Garante que todas as chaves existam (perfis antigos/corrompidos parcialmente) e migra versões.
static func migrate(p: Dictionary, now: int) -> Dictionary:
	var v := int(p.get("version", 1))
	if v < 2:
		# v1 -> v2: estatísticas de corrida limpa e câmera nas configurações
		if p.has("stats") and not p.stats.has("clean_races"):
			p.stats.clean_races = 0
		if p.has("settings") and not p.settings.has("camera"):
			p.settings.camera = "chase"
	var def := create(now)
	_fill(p, def)
	# pilotos novos adicionados em atualizações
	for d in DataDB.drivers():
		if not p.drivers.has(d.id):
			p.drivers[d.id] = def.drivers[d.id]
		else:
			_fill(p.drivers[d.id], def.drivers[d.id])
	# equipamento sempre válido
	for c in CarStats.CATS:
		var uid = p.equipped.get(c, -1)
		if PartInventory.find(p, int(uid)).is_empty():
			var best := PartInventory.best_of(p, c)
			if best.is_empty():
				p.equipped[c] = PartInventory.add_part(p, c, 1)
			else:
				p.equipped[c] = int(best.uid)
		else:
			p.equipped[c] = int(uid)
	if not p.drivers.has(p.active_driver) or not p.drivers[p.active_driver].owned:
		p.active_driver = "rafa"
	p.version = VERSION
	return p


static func _fill(dst: Dictionary, def: Dictionary) -> void:
	for k in def:
		if not dst.has(k) or typeof(dst[k]) != typeof(def[k]):
			# números int/float vindos do JSON são equivalentes
			if dst.has(k) and (typeof(dst[k]) in [TYPE_INT, TYPE_FLOAT]) and (typeof(def[k]) in [TYPE_INT, TYPE_FLOAT]):
				continue
			dst[k] = def[k] if typeof(def[k]) not in [TYPE_DICTIONARY, TYPE_ARRAY] else def[k].duplicate(true)
		elif typeof(def[k]) == TYPE_DICTIONARY and k not in ["drivers", "stages", "standings", "achievements", "best_lap", "equipped", "base_stats"]:
			_fill(dst[k], def[k])


static func equipped_levels(p: Dictionary) -> Dictionary:
	var out := {}
	for c in CarStats.CATS:
		var part := PartInventory.find(p, int(p.equipped.get(c, -1)))
		out[c] = int(part.get("level", 1))
	return out
