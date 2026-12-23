class_name Profile
extends RefCounted
## Estrutura do perfil salvo, valores padrão, validação e migração entre versões.

const VERSION := 4


static func create(now: int) -> Dictionary:
	var p := {
		"version": VERSION,
		"created": now,
		"updated": now,
		"currencies": {"credits": 0, "tokens": 0, "diamonds": 0},
		"xp": 0, "level": 1,
		"parts": [], "next_uid": 1,
		"equipped": {},
		"merge_history": [],
		"drivers": {},
		"active_driver": "rafa",
		"leagues": {"unlocked": 1, "stages": {}},
		"gp": {"active": false, "season": 0, "round": 0, "circuits": [], "standings": {}, "results": [], "wins": 0, "best": 0, "field": []},
		"pass": {"season": 0, "start": now, "xp": 0, "level": 0, "claimed": [], "premium": false, "claimed_premium": [], "queued": 0, "challenges_done": [], "base_stats": {}},
		"missions": {"day": "", "list": [], "max_seen": now, "streak": 0},
		"achievements": {},
		"settings": {"music": 0.7, "sfx": 0.9, "quality": "auto", "attacks": true, "vibration": true, "shake": true, "camera": "chase"},
		"stats": {"races": 0, "wins": 0, "podiums": 0, "overtakes": 0, "perfect_starts": 0, "cards_used": 0, "merges": 0,
			"collisions": 0, "clean_races": 0, "distance_km": 0.0, "gp_wins": 0, "best_lap": {}},
		"race_history": [],
		"shop": {"day": "", "offers": [], "bought": [], "ads": 0, "granted": [], "history": []},
		"draw": {"level": 1, "count": 0},
		"inv_slots": 20,
		"tutorial": {},          # passos já vistos (Coach): {"race": true, "hangar": true, ...}
		"review_at": 0,
	}
	for d in DataDB.drivers():
		p.drivers[d.id] = DriverSystem.new_state(bool(d.starter))
		p.drivers[d.id].cond_ts = now
	# começo do zero: só a nave básica (uma peça nível 1 de cada); o resto se conquista correndo
	for c in ShipStats.CATS:
		var uid := PartInventory.add_part(p, c, 1)
		p.equipped[c] = uid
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
	if v < 3:
		# v2 -> v3: carros viraram naves — categorias de peças renomeadas (níveis preservados)
		_migrate_cats(p)
	if p.has("currencies"):
		# v3 -> v4: só restam Moedas, Peças de piloto e Diamantes; Fragmentos e Materiais
		# guardados viram Moedas (mesma taxa das recompensas antigas).
		for k in Economy.LEGACY:
			if p.currencies.has(k):
				p.currencies.credits = int(p.currencies.get("credits", 0)) + int(p.currencies[k]) * int(Economy.LEGACY[k])
				p.currencies.erase(k)
	if not p.has("tutorial"):
		# quem já jogava antes do tutorial não precisa dele
		var played: bool = int(p.get("stats", {}).get("races", 0)) > 0
		p.tutorial = {"start": true, "race": true} if played else {}
		if played and int(p.get("draw", {}).get("count", 0)) > 0:
			p.tutorial.hangar = true
			p.tutorial.draw = true
			p.tutorial.parts = true
	p.erase("tutorial_done")
	var def := create(now)
	_fill(p, def)
	# pilotos novos adicionados em atualizações
	for d in DataDB.drivers():
		if not p.drivers.has(d.id):
			p.drivers[d.id] = def.drivers[d.id]
		else:
			_fill(p.drivers[d.id], def.drivers[d.id])
	# equipamento sempre válido
	for c in ShipStats.CATS:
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
	for c in ShipStats.CATS:
		var part := PartInventory.find(p, int(p.equipped.get(c, -1)))
		out[c] = int(part.get("level", 1))
	return out


static func _migrate_cats(p: Dictionary) -> void:
	var m: Dictionary = ShipStats.LEGACY_CATS
	for part in p.get("parts", []):
		if part is Dictionary and m.has(part.get("cat", "")):
			part.cat = m[part.cat]
	var eq: Dictionary = p.get("equipped", {})
	var neq := {}
	for k in eq:
		neq[m.get(k, k)] = eq[k]
	p.equipped = neq
	for e in p.get("merge_history", []):
		if e is Dictionary and m.has(e.get("cat", "")):
			e.cat = m[e.cat]
	var shop = p.get("shop", {})
	if shop is Dictionary:
		for o in shop.get("offers", []):
			if o is Dictionary and m.has(o.get("cat", "")):
				o.cat = m[o.cat]


## Ao apagar o progresso: diamantes, recibos e passe da temporada continuam com o jogador, assim como o
## limite diário de anúncios, o tutorial já visto e os ajustes. O resto recomeça do zero.
static func keep_purchases(fresh: Dictionary, old: Dictionary) -> Dictionary:
	if old.is_empty():
		return fresh
	fresh.currencies.diamonds = int(old.currencies.get("diamonds", 0))
	for k in ["day", "bought", "offers", "ads", "granted", "history"]:
		if old.shop.has(k):
			fresh.shop[k] = old.shop[k]
	fresh.missions.max_seen = maxi(int(fresh.missions.max_seen), int(old.missions.get("max_seen", 0)))
	if bool(old.pass.get("premium", false)):
		# a temporada inteira continua (senão os prêmios já resgatados voltariam); estatísticas recomeçam
		fresh.pass = (old.pass as Dictionary).duplicate(true)
		fresh.pass.base_stats = {}
	fresh.settings = (old.settings as Dictionary).duplicate(true)
	fresh.tutorial = (old.get("tutorial", {}) as Dictionary).duplicate(true)
	fresh.review_at = int(old.get("review_at", 0))
	return fresh
