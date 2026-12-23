class_name Economy
extends RefCounted
## Só existem três moedas:
## - Moedas ("credits"): vêm das corridas, missões, passe e conquistas; sorteiam e compram peças.
## - Peças de piloto ("tokens", chave antiga mantida para o save): juntam-se para recrutar pilotos.
## - Diamantes: premium, só por compra real ou anúncios (ver ShopSystem). Tudo o que antes era
##   pago com Fragmentos ou Materiais (peça à escolha, vagas no inventário, maestria) custa diamantes.
##   REGRA: nada pago com diamantes ou dinheiro tem resultado aleatório (ECA Digital, Lei
##   15.211/2025, art. 20). O sorteio do Hangar só aceita Moedas, que não estão à venda nem são
##   prêmio da trilha paga do passe.

const CURRENCIES: Array[String] = ["credits", "tokens", "diamonds"]
## Moedas antigas que deixaram de existir: recompensas e saves antigos viram Moedas por esta taxa.
const LEGACY := {"fragments": 15, "materials": 40}
const NAMES := {"credits": "Moedas", "tokens": "Peças de piloto", "diamonds": "Diamantes"}
## Para que serve cada moeda (aparece ao tocar na moeda da barra superior).
const USES := {"credits": "Moedas: sorteiam e compram peças da nave.", "tokens": "Peças de piloto: junte para recrutar novos pilotos.",
	"diamonds": "Diamantes: peça à escolha, vagas, maestria e tudo da Loja."}
const COLORS := {"credits": Color("ffc83d"), "tokens": Color("ff6a2a"), "diamonds": Color("5ee7ff")}
const POS_MULT: Array[float] = [1.0, 0.8, 0.68, 0.58, 0.5, 0.44, 0.38, 0.33, 0.3, 0.28, 0.26, 0.24, 0.22, 0.21, 0.2, 0.2]
const CHOICE_COST := 25  ## diamantes: peça à escolha do jogador (sem sorteio)
## Quanto vale cada ganho fora das corridas, em "sorteios" (fração do custo de um sorteio de peça).
## Assim o prêmio acompanha o avanço nas ligas sem nunca encher o bolso do jogador.
const LEVEL_UP_DRAWS := 0.15
## Recuperar o piloto do zero custa meio sorteio; paga-se só a parte que falta.
const COND_RECOVER_DRAWS := 0.5
const DRAW_MAX_LEVEL := 10
const INV_BASE_SLOTS := 20
const INV_MAX_SLOTS := 40
const INV_EXPAND_COST := 10  ## diamantes por +5 vagas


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


## Moedas equivalentes a `f` sorteios no nível atual do jogador (arredonda de 5 em 5).
static func draws_value(p: Dictionary, f: float) -> int:
	return maxi(5, int(round(draw_cost(p) * f / 5.0)) * 5)


## Converte "draws" (fração de sorteio) em Moedas para mostrar ou conceder.
static func resolve(p: Dictionary, reward: Dictionary) -> Dictionary:
	if not reward.has("draws"):
		return reward
	var r := reward.duplicate()
	r.erase("draws")
	r.credits = int(r.get("credits", 0)) + draws_value(p, float(reward.draws))
	return r


static func recover_cost(p: Dictionary, condition := 0.0) -> int:
	return draws_value(p, COND_RECOVER_DRAWS * clampf(1.0 - condition / DriverSystem.COND_MAX, 0.0, 1.0))


## Aplica uma recompensa. Retorna a lista de itens concedidos (inclui as peças de um "kit").
static func grant(p: Dictionary, reward: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	var out := {"parts": [], "level_ups": 0}
	reward = resolve(p, reward)
	for k in reward:
		if k in CURRENCIES:
			p.currencies[k] = int(p.currencies.get(k, 0)) + int(reward[k])
			out[k] = int(out.get(k, 0)) + int(reward[k])
		elif k in LEGACY:
			var cr := int(reward[k]) * int(LEGACY[k])
			p.currencies.credits = int(p.currencies.credits) + cr
			out.credits = int(out.get("credits", 0)) + cr
		elif k == "xp":
			out.level_ups = add_xp(p, int(reward.xp))
			out.xp = int(reward.xp)
		elif k == "kit":
			for cat in reward.kit:
				out.parts.append(add_kit_part(p, String(cat)))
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
		p.currencies.credits = int(p.currencies.credits) + draws_value(p, LEVEL_UP_DRAWS)
		if int(p.level) % 5 == 0:
			p.currencies.tokens = int(p.currencies.tokens) + 1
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


# ───────────── sorteio de peças (Hangar) ─────────────

## Sorteios necessários para sair do nível `lv` do sorteio.
static func draws_to_next(lv: int) -> int:
	return 4 * lv + 2


## Chances de o sorteio vir no nível base, base+1 e base+2, conforme o nível do sorteio.
static func draw_odds(draw_level: int) -> Array[float]:
	var l := clampi(draw_level, 1, DRAW_MAX_LEVEL)
	var p1 := minf(0.04 * l, 0.32)
	var p2 := clampf(0.01 * (l - 4), 0.0, 0.06)
	return [1.0 - p1 - p2, p1, p2]


## Nível base das peças sorteadas (o mesmo da Oficina).
static func draw_base(p: Dictionary) -> int:
	return shop_level(p)


static func draw_cost(p: Dictionary) -> int:
	return part_price(draw_base(p))


## Peças fora do equipamento (ocupam vagas do inventário).
static func inv_count(p: Dictionary) -> int:
	return p.parts.size() - p.equipped.size()


static func inv_slots(p: Dictionary) -> int:
	return clampi(int(p.get("inv_slots", INV_BASE_SLOTS)), INV_BASE_SLOTS, INV_MAX_SLOTS)


static func inv_full(p: Dictionary) -> bool:
	return inv_count(p) >= inv_slots(p)


static func expand_inventory(p: Dictionary) -> bool:
	if inv_slots(p) >= INV_MAX_SLOTS or not spend(p, {"diamonds": INV_EXPAND_COST}):
		return false
	p.inv_slots = inv_slots(p) + 5
	return true


## Sorteia uma peça (categoria aleatória). Retorna {} se faltar crédito ou vaga; senão
## {uid, cat, level, level_up, draw_level}.
static func draw_part(p: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	if inv_full(p):
		return {}
	if not spend(p, {"credits": draw_cost(p)}):
		return {}
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var d: Dictionary = p.get("draw", {"level": 1, "count": 0})
	var dl := clampi(int(d.get("level", 1)), 1, DRAW_MAX_LEVEL)
	var odds := draw_odds(dl)
	var roll := rng.randf()
	var bonus := 0 if roll < odds[0] else (1 if roll < odds[0] + odds[1] else 2)
	var lv := mini(draw_base(p) + bonus, ShipStats.MAX_LEVEL - 1)
	var cat: String = ShipStats.CATS[rng.randi() % ShipStats.CATS.size()]
	var uid := PartInventory.add_part(p, cat, lv)
	var up := false
	var cnt := int(d.get("count", 0)) + 1
	if dl < DRAW_MAX_LEVEL and cnt >= draws_to_next(dl):
		dl += 1
		cnt = 0
		up = true
	p.draw = {"level": dl, "count": cnt}
	return {"uid": uid, "cat": cat, "level": lv, "level_up": up, "draw_level": dl}


## Peça definida (kit do passe, peça à escolha): no nível atual do Hangar, sem sorteio.
static func add_kit_part(p: Dictionary, cat: String) -> Dictionary:
	var lv := kit_level(p)
	var uid := PartInventory.add_part(p, cat, lv)
	return {"uid": uid, "cat": cat, "level": lv}


static func kit_level(p: Dictionary) -> int:
	return draw_base(p)


## Peça à escolha: o jogador vê a categoria e o nível antes de pagar.
static func buy_choice(p: Dictionary, cat: String) -> Dictionary:
	if not cat in ShipStats.CATS or inv_full(p) or not spend(p, {"diamonds": CHOICE_COST}):
		return {}
	return add_kit_part(p, cat)


## Parte do custo de um sorteio paga em Moedas por posição (1º = cerca de um terço de sorteio).
const CREDIT_SHARE: Array[float] = [0.38, 0.29, 0.22, 0.17, 0.13, 0.10, 0.07, 0.04]
const FREE_RACE_MULT := 0.5
## Chance de o pódio trazer uma peça de bônus (1º, 2º, 3º).
const PODIUM_PART_CHANCE: Array[float] = [0.15, 0.08, 0.04]


## Moedas da corrida: uma fração do custo de um sorteio no Hangar; cada posição abaixo recebe menos (campos de 16 usam a escala de 8 esticada).
static func race_credits(draw_price: int, pos: int, field: int) -> int:
	var i := clampi(pos - 1, 0, CREDIT_SHARE.size() - 1)
	if field > CREDIT_SHARE.size():
		i = clampi(int((pos - 1) * float(CREDIT_SHARE.size()) / field), 0, CREDIT_SHARE.size() - 1)
	return maxi(5, int(round(draw_price * CREDIT_SHARE[i] / 5.0)) * 5)


## Recompensa de uma corrida de liga/livre conforme posição.
static func race_reward(stage: Dictionary, pos: int, field: int, free_race: bool, draw_price := 0) -> Dictionary:
	var m: float = POS_MULT[clampi(pos - 1, 0, POS_MULT.size() - 1)]
	if field > 8:
		m = POS_MULT[clampi(int((pos - 1) * 8.0 / field), 0, 7)]
	var r: Dictionary = stage.reward
	var f := FREE_RACE_MULT if free_race else 1.0
	var base := draw_price if draw_price > 0 else int(r.credits)
	var cr := maxi(5, int(round(race_credits(base, pos, field) * f / 5.0)) * 5)
	return {"credits": cr, "xp": int(round(float(r.xp) * (0.5 + 0.5 * m)))}


## Peça bônus do pódio: é sorte, não garantia (nível da Oficina para o 1º; um abaixo para 2º e 3º).
static func podium_part(p: Dictionary, pos: int, rng: RandomNumberGenerator) -> Dictionary:
	if pos > 3 or rng.randf() >= PODIUM_PART_CHANCE[pos - 1]:
		return {}
	var lv := maxi(1, shop_level(p) - (0 if pos == 1 else 1))
	return {"cat": ShipStats.CATS[rng.randi() % 5], "level": lv}
