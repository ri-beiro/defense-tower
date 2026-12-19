class_name ShopSystem
extends RefCounted
## Loja offline, só com moedas do jogo (sem dinheiro real e sem anúncios).
## Preços em créditos acompanham o custo do sorteio de peças (o mesmo valor que o
## vencedor de uma corrida recebe), então a loja continua relevante em todas as ligas.
## - Presente diário grátis e 2 ofertas do dia (renovam pela data, uma compra cada).
## - Pacotes de Fragmentos, Materiais e Tokens comprados com créditos (sem limite).

## Pacotes fixos: moeda, quantidade e preço em "sorteios" (multiplicador do custo do sorteio).
const PACKS := [
	{"id": "frag_s", "give": {"fragments": 10}, "draws": 0.6},
	{"id": "frag_m", "give": {"fragments": 30}, "draws": 1.6},
	{"id": "frag_l", "give": {"fragments": 80}, "draws": 4.0},
	{"id": "mat_s", "give": {"materials": 4}, "draws": 0.8},
	{"id": "mat_m", "give": {"materials": 12}, "draws": 2.2},
	{"id": "mat_l", "give": {"materials": 30}, "draws": 5.0},
	{"id": "tok_s", "give": {"tokens": 1}, "draws": 1.5},
	{"id": "tok_m", "give": {"tokens": 5}, "draws": 6.5},
	{"id": "tok_l", "give": {"tokens": 12}, "draws": 14.0},
]


static func price(p: Dictionary, draws: float) -> int:
	return maxi(10, int(round(Economy.draw_cost(p) * draws / 10.0)) * 10)


static func pack(id: String) -> Dictionary:
	for k in PACKS:
		if k.id == id:
			return k
	return {}


static func pack_cost(p: Dictionary, id: String) -> Dictionary:
	var k := pack(id)
	return {} if k.is_empty() else {"credits": price(p, float(k.draws))}


## Compra um pacote. Retorna o que foi concedido ou {} se faltou crédito.
static func buy_pack(p: Dictionary, id: String) -> Dictionary:
	var k := pack(id)
	if k.is_empty() or not Economy.spend(p, pack_cost(p, id)):
		return {}
	Economy.grant(p, k.give)
	return k.give


# ───────────── ofertas do dia ─────────────

static func _day(p: Dictionary, now: int) -> String:
	return MissionSystem.day_key(int(MissionSystem.effective_now(p, now).now))


## Renova o registro de compras quando o dia muda.
static func refresh(p: Dictionary, now: int) -> void:
	var key := _day(p, now)
	var shop: Dictionary = p.shop
	if String(shop.get("day", "")) != key:
		shop.day = key
		shop.bought = []


static func bought_today(p: Dictionary, id: String) -> bool:
	return (p.shop.get("bought", []) as Array).has(id)


## Ofertas do dia (determinísticas pela data): presente grátis, caixa de peça e uma peça
## de categoria sorteada no nível da Oficina com desconto.
static func daily_offers(p: Dictionary, now: int) -> Array:
	refresh(p, now)
	var key := String(p.shop.day)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var cat: String = ShipStats.CATS[rng.randi() % ShipStats.CATS.size()]
	var lv := Economy.draw_base(p)
	var dc := Economy.draw_cost(p)
	return [
		{"id": "gift", "kind": "gift", "title": "Presente diário", "give": {"credits": maxi(50, int(round(dc * 0.25 / 10.0)) * 10), "fragments": 5}, "cost": {}},
		{"id": "crate", "kind": "crate", "title": "Caixa de peça", "give": {"part_crate": 1}, "cost": {"credits": price(p, 0.7)}},
		{"id": "part", "kind": "part", "title": "%s nível %d" % [ShipStats.CAT_NAMES[cat], lv], "cat": cat, "level": lv,
			"give": {"part": {"cat": cat, "level": lv}}, "cost": {"credits": price(p, 0.8)}, "full": dc},
	]


## Compra (ou resgata) uma oferta do dia. Retorna o resultado de Economy.grant ou {}.
static func buy_offer(p: Dictionary, now: int, id: String) -> Dictionary:
	var offers := daily_offers(p, now)
	for o in offers:
		if o.id != id:
			continue
		if bought_today(p, id):
			return {}
		if o.give.has("part") or o.give.has("part_crate"):
			if Economy.inv_full(p):
				return {}
		if not Economy.spend(p, o.cost):
			return {}
		(p.shop.bought as Array).append(id)
		return Economy.grant(p, o.give)
	return {}


## Quantos itens da loja estão disponíveis de graça agora (para a bolinha no menu).
static func free_count(p: Dictionary, now: int) -> int:
	refresh(p, now)
	return 0 if bought_today(p, "gift") else 1
