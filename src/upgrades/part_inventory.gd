class_name PartInventory
extends RefCounted
## Inventário de peças e sistema de fusão (merge): duas peças idênticas (mesma categoria e nível)
## viram uma peça do nível seguinte, até o nível 13. Categorias diferentes nunca se fundem.

const MAX_HISTORY := 40


static func add_part(p: Dictionary, cat: String, level: int) -> int:
	var uid := int(p.get("next_uid", 1))
	p.next_uid = uid + 1
	p.parts.append({"uid": uid, "cat": cat, "level": clampi(level, 1, ShipStats.MAX_LEVEL)})
	return uid


static func find(p: Dictionary, uid: int) -> Dictionary:
	for part in p.parts:
		if int(part.uid) == uid:
			return part
	return {}


static func of_cat(p: Dictionary, cat: String) -> Array:
	var out: Array = []
	for part in p.parts:
		if part.cat == cat:
			out.append(part)
	out.sort_custom(func(a, b): return int(a.level) > int(b.level) or (int(a.level) == int(b.level) and int(a.uid) < int(b.uid)))
	return out


static func best_of(p: Dictionary, cat: String) -> Dictionary:
	var l := of_cat(p, cat)
	return {} if l.is_empty() else l[0]


static func is_equipped(p: Dictionary, uid: int) -> bool:
	for c in p.equipped:
		if int(p.equipped[c]) == uid:
			return true
	return false


## Motivo pelo qual a fusão não é possível ("" = possível).
static func merge_error(p: Dictionary, uid_a: int, uid_b: int) -> String:
	if uid_a == uid_b:
		return "Selecione duas peças diferentes."
	var a := find(p, uid_a)
	var b := find(p, uid_b)
	if a.is_empty() or b.is_empty():
		return "Peça não encontrada."
	if a.cat != b.cat:
		return "Só é possível fundir peças da mesma categoria."
	if int(a.level) != int(b.level):
		return "As peças precisam ter o mesmo nível."
	if int(a.level) >= ShipStats.MAX_LEVEL:
		return "Nível máximo (13) atingido."
	return ""


## Executa a fusão. Retorna {ok, uid, cat, from, to, error}. Se uma das peças estava equipada,
## a nova peça assume o lugar dela.
static func merge(p: Dictionary, uid_a: int, uid_b: int, now: int) -> Dictionary:
	var err := merge_error(p, uid_a, uid_b)
	if err != "":
		return {"ok": false, "error": err}
	var a := find(p, uid_a)
	var cat: String = a.cat
	var lv := int(a.level)
	var was_eq := is_equipped(p, uid_a) or is_equipped(p, uid_b)
	var keep: Array = []
	for part in p.parts:
		if int(part.uid) != uid_a and int(part.uid) != uid_b:
			keep.append(part)
	p.parts = keep
	var uid := add_part(p, cat, lv + 1)
	if was_eq or PartInventory.find(p, int(p.equipped.get(cat, -1))).is_empty():
		p.equipped[cat] = uid
	var hist: Array = p.get("merge_history", [])
	hist.push_front({"cat": cat, "from": lv, "to": lv + 1, "ts": now})
	if hist.size() > MAX_HISTORY:
		hist.resize(MAX_HISTORY)
	p.merge_history = hist
	p.stats.merges = int(p.stats.merges) + 1
	return {"ok": true, "uid": uid, "cat": cat, "from": lv, "to": lv + 1}


## Encontra um par fundível (mesma categoria/nível), priorizando níveis mais altos.
static func find_pair(p: Dictionary, cat: String) -> Array:
	var by_level := {}
	for part in of_cat(p, cat):
		var lv := int(part.level)
		if lv >= ShipStats.MAX_LEVEL:
			continue
		if not by_level.has(lv):
			by_level[lv] = []
		by_level[lv].append(int(part.uid))
	var levels := by_level.keys()
	levels.sort()
	levels.reverse()
	for lv in levels:
		if by_level[lv].size() >= 2:
			# se a equipada estiver no par, use-a
			var eq := int(p.equipped.get(cat, -1))
			var ids: Array = by_level[lv]
			if ids.has(eq):
				var other: int = ids[0] if ids[0] != eq else ids[1]
				return [eq, other]
			return [ids[0], ids[1]]
	return []


static func equip(p: Dictionary, uid: int) -> bool:
	var part := find(p, uid)
	if part.is_empty():
		return false
	p.equipped[part.cat] = uid
	return true


static func sell_value(level: int) -> int:
	# sempre bem abaixo do preço de um sorteio do mesmo nível: vender peça não vira fonte de renda
	return maxi(10, int(round(Economy.part_price(level) * 0.15 / 5.0)) * 5)


static func sell(p: Dictionary, uid: int) -> int:
	if is_equipped(p, uid):
		return 0
	var part := find(p, uid)
	if part.is_empty():
		return 0
	var v := sell_value(int(part.level))
	p.parts.erase(part)
	p.currencies.credits = int(p.currencies.credits) + v
	return v


static func max_level(p: Dictionary) -> int:
	var m := 1
	for part in p.parts:
		m = maxi(m, int(part.level))
	return m
