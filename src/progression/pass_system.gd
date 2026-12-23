class_name PassSystem
extends RefCounted
## Racing Pass: temporadas locais de 28 dias (pelo relógio efetivo), 30 níveis e duas trilhas.
## - Grátis: agrados pequenos para todo mundo.
## - Premium: comprada com dinheiro real (Google Play, produto PRODUCT) e válida pela temporada em
##   que foi comprada; dá peças da nave definidas (o cartão mostra qual e o nível), diamantes,
##   Peças de piloto e +20% de XP do passe. Nada pago é sorteado, e por isso também não dá Moedas.
##   Quem compra no meio da temporada recebe também os níveis que já alcançou, e o que ficar sem
##   resgatar na trilha premium é entregue sozinho na virada da temporada (foi pago, não se perde).

const EPOCH := 1767225600  # 2026-01-01 00:00 UTC
## Produto no Google Play Console (consumível: uma compra por temporada).
const PRODUCT := "racing_pass"
const PRICE_REF := "R$ 14,90"
const PREMIUM_XP := 1.2


static func season_of(unix: int) -> int:
	var days := int(DataDB.progression().pass.season_days)
	return maxi(1, int(floor(float(unix - EPOCH) / (days * 86400.0))) + 1)


static func season_end(season: int) -> int:
	var days := int(DataDB.progression().pass.season_days)
	return EPOCH + season * days * 86400


static func is_premium(p: Dictionary) -> bool:
	return bool(p.pass.get("premium", false))


## Libera a trilha premium. Se esta temporada já é premium, a compra vale para a próxima.
static func activate(p: Dictionary) -> void:
	if is_premium(p):
		p.pass.queued = int(p.pass.get("queued", 0)) + 1
	else:
		p.pass.premium = true


static func refresh(p: Dictionary, now: int) -> bool:
	var eff := maxi(now, int(p.missions.get("max_seen", now)))
	var s := season_of(eff)
	if int(p.pass.season) == s:
		return false
	if is_premium(p):
		for lv in int(p.pass.level):
			claim(p, lv + 1, true)
	var q := int(p.pass.get("queued", 0))
	p.pass.premium = q > 0
	p.pass.queued = maxi(0, q - 1)
	p.pass.season = s
	p.pass.start = eff
	p.pass.xp = 0
	p.pass.level = 0
	p.pass.claimed = []
	p.pass.claimed_premium = []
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
	p.pass.xp = int(p.pass.xp) + (int(round(xp * PREMIUM_XP)) if is_premium(p) else xp)
	var lv := levels()
	while int(p.pass.level) < lv.size() and int(p.pass.xp) >= int(lv[int(p.pass.level)].xp):
		p.pass.xp = int(p.pass.xp) - int(lv[int(p.pass.level)].xp)
		p.pass.level = int(p.pass.level) + 1
		ups += 1
	if int(p.pass.level) >= lv.size():
		p.pass.xp = 0
	return ups


static func reward(level: int, premium := false) -> Dictionary:
	return levels()[level - 1]["premium" if premium else "reward"]


static func _claimed(p: Dictionary, premium: bool) -> Array:
	return p.pass["claimed_premium" if premium else "claimed"]


## Números lidos do JSON do save voltam como float: compara pelo valor, não pelo tipo.
static func is_claimed(p: Dictionary, level: int, premium := false) -> bool:
	for n in _claimed(p, premium):
		if int(n) == level:
			return true
	return false


static func can_claim(p: Dictionary, level: int, premium := false) -> bool:
	if level < 1 or level > int(p.pass.level) or (premium and not is_premium(p)):
		return false
	return not is_claimed(p, level, premium)


static func claim(p: Dictionary, level: int, premium := false) -> Dictionary:
	if not can_claim(p, level, premium):
		return {}
	_claimed(p, premium).append(level)
	return Economy.grant(p, reward(level, premium))


## Resgata tudo o que está liberado nas duas trilhas. Retorna a soma (moedas, peças...).
static func claim_all(p: Dictionary) -> Dictionary:
	var total := {"parts": []}
	for lv in int(p.pass.level):
		for prem in [false, true]:
			var r := claim(p, lv + 1, prem)
			for k in Economy.CURRENCIES:
				if int(r.get(k, 0)) > 0:
					total[k] = int(total.get(k, 0)) + int(r[k])
			total.parts.append_array(r.get("parts", []))
	return total


## Soma de uma trilha inteira ou de um trecho (para mostrar o que o passe pago entrega).
static func track_total(p: Dictionary, premium: bool, up_to := 99) -> Dictionary:
	var t := {}
	for i in mini(up_to, levels().size()):
		var r := Economy.resolve(p, reward(i + 1, premium))
		for k in r:
			t[k] = int(t.get(k, 0)) + ((r[k] as Array).size() if k == "kit" else int(r[k]))
	return t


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
	for lv in int(p.pass.level):
		for prem in [false, true]:
			if can_claim(p, lv + 1, prem):
				n += 1
	return n
