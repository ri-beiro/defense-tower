class_name ShopSystem
extends RefCounted
## Loja: tudo é comprado com Diamantes (moeda premium).
## - Todo jogador começa com 0 diamantes.
## - Diamantes só entram por compra com dinheiro real (Google Play Billing, ver Billing)
##   ou assistindo anúncios: no máximo AD_DAILY_CAP diamantes por dia.
## - Presente diário grátis (não é compra) e 2 peças do dia (renovam pela data). O cartão mostra
##   a peça e o nível exatos: nada que se paga aqui é sorteado.
## - Pacotes de Peças de piloto com preço fixo em diamantes.

## Pacotes fixos: moeda entregue e preço em diamantes.
const PACKS := [
	{"id": "tok_s", "give": {"tokens": 1}, "price": 15},
	{"id": "tok_m", "give": {"tokens": 5}, "price": 60},
	{"id": "tok_l", "give": {"tokens": 12}, "price": 130},
]
const PART_PRICE := 20       ## peça do dia (nível do Hangar), abaixo da peça à escolha
const PART_PLUS_PRICE := 40  ## peça do dia um nível acima
const GIFT_DRAWS := 0.15  ## presente diário, em fração de sorteio

## Pacotes de diamantes vendidos por dinheiro real. Os ids precisam existir como
## "produtos no app" (consumíveis) no Google Play Console. "brl" é só o preço de referência
## mostrado enquanto a Play Store não responde; o preço real vem da loja.
const DIAMOND_PACKS := [
	{"id": "diamonds_30", "diamonds": 30, "brl": "R$ 1,99"},
	{"id": "diamonds_80", "diamonds": 80, "brl": "R$ 4,90"},
	{"id": "diamonds_250", "diamonds": 250, "brl": "R$ 12,90", "tag": "+15%"},
	{"id": "diamonds_550", "diamonds": 550, "brl": "R$ 24,90", "tag": "+25%"},
	{"id": "diamonds_1200", "diamonds": 1200, "brl": "R$ 49,90", "tag": "+35%"},
	{"id": "diamonds_2600", "diamonds": 2600, "brl": "R$ 99,90", "tag": "+45%"},
]

## Anúncios premiados: AD_REWARD diamantes por anúncio, no máximo AD_DAILY_CAP por dia.
const AD_REWARD := 2
const AD_DAILY_CAP := 10


static func pack(id: String) -> Dictionary:
	for k in PACKS:
		if k.id == id:
			return k
	return {}


static func pack_cost(_p: Dictionary, id: String) -> Dictionary:
	var k := pack(id)
	return {} if k.is_empty() else {"diamonds": int(k.price)}


## Compra um pacote. Retorna o que foi concedido ou {} se faltaram diamantes.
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
		shop.ads = 0


static func bought_today(p: Dictionary, id: String) -> bool:
	return (p.shop.get("bought", []) as Array).has(id)


## Ofertas do dia (determinísticas pela data): presente grátis, uma peça no nível do Hangar e
## outra, de categoria diferente, um nível acima.
static func daily_offers(p: Dictionary, now: int) -> Array:
	refresh(p, now)
	var key := String(p.shop.day)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var a := rng.randi() % ShipStats.CATS.size()
	var b := (a + 1 + rng.randi() % (ShipStats.CATS.size() - 1)) % ShipStats.CATS.size()
	var lv := Economy.draw_base(p)
	return [
		{"id": "gift", "kind": "gift", "title": "Presente diário", "give": {"credits": Economy.draws_value(p, GIFT_DRAWS)}, "cost": {}},
		_part_offer("part", ShipStats.CATS[a], lv, PART_PRICE),
		_part_offer("part_plus", ShipStats.CATS[b], mini(lv + 1, ShipStats.MAX_LEVEL - 1), PART_PLUS_PRICE),
	]


static func _part_offer(id: String, cat: String, lv: int, price: int) -> Dictionary:
	return {"id": id, "kind": "part", "title": "%s nível %d" % [ShipStats.CAT_NAMES[cat], lv], "cat": cat, "level": lv,
		"give": {"part": {"cat": cat, "level": lv}}, "cost": {"diamonds": price}}


## Compra (ou resgata) uma oferta do dia. Retorna o resultado de Economy.grant ou {}.
static func buy_offer(p: Dictionary, now: int, id: String) -> Dictionary:
	var offers := daily_offers(p, now)
	for o in offers:
		if o.id != id:
			continue
		if bought_today(p, id):
			return {}
		if o.give.has("part") and Economy.inv_full(p):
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


# ───────────── diamantes ─────────────

static func diamond_pack(id: String) -> Dictionary:
	for k in DIAMOND_PACKS:
		if k.id == id:
			return k
	return {}


static func diamond_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for k in DIAMOND_PACKS:
		out.append(String(k.id))
	return out


## Todos os produtos vendidos por dinheiro real (pacotes de diamantes + passe premium).
static func product_ids() -> PackedStringArray:
	var out := diamond_ids()
	out.append(PassSystem.PRODUCT)
	return out


## Nome do produto para recibos e avisos.
static func product_name(id: String) -> String:
	return "Passe Premium" if id == PassSystem.PRODUCT else "%d diamantes" % int(diamond_pack(id).get("diamonds", 0))


## Preço de referência, mostrado enquanto a Play Store não responde.
static func ref_price(id: String) -> String:
	return PassSystem.PRICE_REF if id == PassSystem.PRODUCT else String(diamond_pack(id).get("brl", ""))


## Credita uma compra confirmada pela Play Store. O token da compra fica registrado para
## nunca creditar a mesma compra duas vezes (a Play Store pode reenviá-la).
## Retorna quantos diamantes foram creditados (0 se já tinha sido creditada). O passe premium é
## liberado aqui também (não soma diamantes).
static func grant_purchase(p: Dictionary, token: String, product_ids: Array) -> int:
	var granted: Array = p.shop.granted
	if token == "" or granted.has(token):
		return 0
	var total := 0
	var passes := 0
	for id in product_ids:
		total += int(diamond_pack(String(id)).get("diamonds", 0))
		if String(id) == PassSystem.PRODUCT:
			passes += 1
	if total <= 0 and passes == 0:
		return 0
	granted.append(token)
	if granted.size() > 200:
		granted.pop_front()
	# recibo local (Ajustes › Compras): o que chegou e quando
	for id in product_ids:
		(p.shop.history as Array).push_front({"id": String(id), "ts": int(Time.get_unix_time_from_system())})
	(p.shop.history as Array).resize(mini((p.shop.history as Array).size(), 20))
	for i in passes:
		PassSystem.activate(p)
	if total > 0:
		Economy.grant(p, {"diamonds": total})
	return total


## Diamantes que ainda dá para ganhar com anúncios hoje.
static func ad_left(p: Dictionary, now: int) -> int:
	refresh(p, now)
	return maxi(0, AD_DAILY_CAP - int(p.shop.get("ads", 0)))


## Recompensa de um anúncio assistido até o fim. Retorna os diamantes ganhos (0 = limite do dia).
static func claim_ad(p: Dictionary, now: int) -> int:
	var n := mini(AD_REWARD, ad_left(p, now))
	if n <= 0:
		return 0
	p.shop.ads = int(p.shop.get("ads", 0)) + n
	Economy.grant(p, {"diamonds": n})
	return n
