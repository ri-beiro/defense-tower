class_name Economy
extends RefCounted
## Moedas offline: Créditos, Fragmentos de peças, Materiais de evolução e Tokens especiais.
## Sem compras reais, sem recursos infinitos e sem esperas longas: tudo vem de corridas,
## missões, passe, conquistas e Grand Prix.

const CURRENCIES: Array[String] = ["credits", "fragments", "materials", "tokens"]
const NAMES := {"credits": "Créditos", "fragments": "Fragmentos", "materials": "Materiais", "tokens": "Tokens"}
const COLORS := {"credits": Color("ffc83d"), "fragments": Color("4fc3f7"), "materials": Color("b388ff"), "tokens": Color("ff6d3a")}
const POS_MULT: Array[float] = [1.0, 0.8, 0.68, 0.58, 0.5, 0.44, 0.38, 0.33, 0.3, 0.28, 0.26, 0.24, 0.22, 0.21, 0.2, 0.2]
const CRATE_COST := 25
const COND_RECOVER_COST := 400


static func can_afford(p: Dictionary, cost: Dictionary) -> bool:
	for k in cost:
		if int(p.currencies.get(k, 0)) < int(cost[k]):
			return false
	return true


static func spend(p: Dictionary, cost: Dictionary) -> bool:
	if not can_afford(p, cost):
		return false
	for k in cost:
		p.currencies[k] = int(p.currencies[k]) - int(cost[k])
	return true


## Aplica uma recompensa. Retorna a lista de itens concedidos (inclui peças de caixas).
static func grant(p: Dictionary, reward: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	var out := {"parts": [], "level_ups": 0}
	for k in reward:
		if k in CURRENCIES:
			p.currencies[k] = int(p.currencies.get(k, 0)) + int(reward[k])
			out[k] = int(reward[k])
		elif k == "xp":
			out.level_ups = add_xp(p, int(reward.xp))
			out.xp = int(reward.xp)
		elif k == "part_crate":
			for i in int(reward.part_crate):
				out.parts.append(open_crate(p, rng))
		elif k == "part":
			var part: Dictionary = reward.part
			var uid := PartInventory.add_part(p, part.cat, int(part.level))
			out.parts.append({"uid": uid, "cat": part.cat, "level": int(part.level)})
	return out


static func xp_needed(level: int) -> int:
	return 200 + 90 * (level - 1)


static func add_xp(p: Dictionary, xp: int) -> int:
	p.xp = int(p.xp) + xp
	var ups := 0
	while int(p.xp) >= xp_needed(int(p.level)) and int(p.level) < 99:
		p.xp = int(p.xp) - xp_needed(int(p.level))
		p.level = int(p.level) + 1
		ups += 1
		p.currencies.credits = int(p.currencies.credits) + 250 * int(p.level)
		if int(p.level) % 5 == 0:
			p.currencies.tokens = int(p.currencies.tokens) + 2
	return ups


## Nível das peças vendidas na Oficina: um abaixo do recomendado para a etapa mais alta liberada.
static func shop_level(p: Dictionary) -> int:
	var st := DataDB.stage(int(p.leagues.unlocked))
	return clampi(int(round(float(st.get("ai_level", 1.0)))) - 1, 1, ShipStats.MAX_LEVEL - 1)


static func part_price(level: int) -> int:
	return int(round(150.0 * pow(1.55, level - 1) / 10.0)) * 10


static func buy_part(p: Dictionary, cat: String, level: int) -> int:
	if level > shop_level(p) or not spend(p, {"credits": part_price(level)}):
		return -1
	return PartInventory.add_part(p, cat, level)


static func open_crate(p: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var cat: String = ShipStats.CATS[rng.randi() % ShipStats.CATS.size()]
	var lv := shop_level(p)
	# 20% de chance de vir um nível acima (nunca acima de 12)
	if rng.randf() < 0.2:
		lv = mini(lv + 1, ShipStats.MAX_LEVEL - 1)
	var uid := PartInventory.add_part(p, cat, lv)
	return {"uid": uid, "cat": cat, "level": lv}


static func buy_crate(p: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	if not spend(p, {"fragments": CRATE_COST}):
		return {}
	return open_crate(p, rng)


## Recompensa de uma corrida de liga/livre conforme posição.
static func race_reward(stage: Dictionary, pos: int, field: int, free_race: bool) -> Dictionary:
	var m: float = POS_MULT[clampi(pos - 1, 0, POS_MULT.size() - 1)]
	if field > 8:
		m = POS_MULT[clampi(int((pos - 1) * 8.0 / field), 0, 7)]
	var r: Dictionary = stage.reward
	var f := 0.6 if free_race else 1.0
	var out := {
		"credits": int(round(float(r.credits) * m * f / 10.0)) * 10,
		"fragments": maxi(1, int(round(float(r.fragments) * m * f))),
		"xp": int(round(float(r.xp) * (0.5 + 0.5 * m))),
	}
	if pos <= 3:
		out.materials = maxi(1, int(round(float(r.materials) * m * f)))
	return out


## Peça bônus para pódio (nível da Oficina − 1, mínimo 1).
static func podium_part(p: Dictionary, pos: int, rng: RandomNumberGenerator) -> Dictionary:
	if pos > 3:
		return {}
	var lv := maxi(1, shop_level(p) - (0 if pos == 1 else 1))
	return {"cat": ShipStats.CATS[rng.randi() % 5], "level": lv}
