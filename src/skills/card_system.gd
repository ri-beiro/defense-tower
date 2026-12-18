class_name CardSystem
extends RefCounted
## Cartas dos portões: 6 tipos (3 de ritmo + 3 de combate), cada um em 4 raridades.
##   reta    — velocidade máxima maior nas retas
##   curva   — mais aderência: freia menos nas curvas
##   saida   — aceleração extra por 2,5 s ao sair de cada curva
##   escudo  — bolha que bloqueia mísseis e reduz a perda nas batidas
##   missil  — acerta a nave logo à frente (projétil com tempo de voo)
##   impulso — cada ultrapassagem dá um impulso curto
## O portão sorteia 3 tipos distintos e uma raridade (ponderada) para cada um.

const CATEGORY_NAMES := {"ritmo": "Ritmo", "combate": "Combate"}
const CATEGORY_COLORS := {"ritmo": Color("ff8a1f"), "combate": Color("ff2d6f")}
const TYPE_COLORS := {"reta": Color("ff8a1f"), "curva": Color("2ed47a"), "saida": Color("ffcf2a"),
	"escudo": Color("38b6ff"), "missil": Color("ff3b5c"), "impulso": Color("b35cff")}
const RARITY_NAMES := {"comum": "Comum", "raro": "Raro", "ultrarraro": "Ultrarraro", "lendario": "Lendário"}
const RARITY_COLORS := {"comum": Color("9aa3ad"), "raro": Color("3d8bff"), "ultrarraro": Color("c04dff"), "lendario": Color("ffb020")}
const RARITY_LEVEL := {"comum": 1, "raro": 2, "ultrarraro": 3, "lendario": 4}
const EXIT_TIME := 2.5          ## duração do bônus de saída de curva (s)
const PASS_TIME := 1.5          ## duração do impulso de ultrapassagem (s)
const MISSILE_SPEED := 65.0     ## velocidade relativa do míssil (m/s)


static func type_color(c: Dictionary) -> Color:
	return TYPE_COLORS.get(String(c.get("type", "")), Color.WHITE)


## Sorteia `n` cartas de tipos distintos. Sem mísseis quando `attacks` é falso.
static func offer(r: Racer, n: int, attacks: bool, rng: RandomNumberGenerator) -> Array[String]:
	var types := DataDB.card_types()
	if not attacks:
		types.erase("missil")
	var fav: Array = r.drv.get("cards", [])
	var w: Array[float] = []
	for t in types:
		w.append(2.0 if fav.has(t) else 1.0)
	var weights := DataDB.rarity_weights()
	var out: Array[String] = []
	while out.size() < n and not types.is_empty():
		var i := _roll(w, rng)
		var rar := _roll_rarity(weights, rng)
		out.append("%s_%s" % [types[i], rar])
		types.remove_at(i)
		w.remove_at(i)
	return out


static func _roll(w: Array[float], rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for x in w:
		total += x
	var roll := rng.randf() * total
	var i := 0
	while i < w.size() - 1 and roll > w[i]:
		roll -= w[i]
		i += 1
	return i


static func _roll_rarity(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var keys: Array = RARITY_NAMES.keys()
	var w: Array[float] = []
	for k in keys:
		w.append(float(weights.get(k, 1)))
	return keys[_roll(w, rng)]


## Aplica a carta escolhida. Retorna eventos para HUD/VFX.
static func apply(sim: RaceSim, r: Racer, card_id: String) -> Array[Dictionary]:
	var ev: Array[Dictionary] = []
	var c := DataDB.card(card_id)
	if c.is_empty():
		return ev
	var power: float = float(r.drv.get("card_power", 1.0))
	if r.drv.get("cards", []).has(c.type):
		power *= 1.15
	var k: float = float(c.intensity) * power
	var k2: float = float(c.power2) * power
	var dur: float = float(c.duration)
	if r.ability == "combo_mestre" and c.type in ["reta", "curva", "saida", "impulso"]:
		dur *= 1.25
	r.cards_used.append(card_id)
	r.categories[c.category] = int(r.categories.get(c.category, 0)) + 1
	ev.append({"type": "card", "racer": r.idx, "card": card_id, "kind": c.type, "rarity": c.rarity})
	match String(c.type):
		"reta":
			r.add_effect({"id": card_id, "t": dur, "top": k, "cond": "straight", "fx": "reta"})
		"curva":
			r.add_effect({"id": card_id, "t": dur, "grip": k, "fx": "curva"})
		"saida":
			r.add_effect({"id": card_id, "t": dur, "exit_accel": k, "exit_top": k2, "fx": "saida"})
		"escudo":
			r.add_effect({"id": card_id, "t": dur, "shield": int(c.intensity), "armor": minf(0.85, float(c.power2)), "fx": "escudo"})
		"missil":
			ev.append_array(fire_missile(sim, r, card_id, k, float(c.power2) * (1.3 if r.ability == "ataque_preciso" else 1.0)))
		"impulso":
			r.add_effect({"id": card_id, "t": dur, "on_pass": k, "fx": "impulso"})
	return ev


## Dispara um míssil contra a nave mais próxima à frente (qualquer faixa) dentro do alcance.
## O impacto acontece depois do tempo de voo (RaceSim.missiles).
static func fire_missile(sim: RaceSim, r: Racer, card_id: String, k: float, rng_m: float) -> Array[Dictionary]:
	if r.ability == "ataque_preciso":
		k *= 1.25
	var target: Racer = sim.nearest_ahead(r, rng_m)
	if target == null:
		return [{"type": "missile_fire", "racer": r.idx, "target": -1, "eta": 1.2, "card": card_id}]
	var gap := target.dist - r.dist
	var eta := clampf(gap / MISSILE_SPEED, 0.6, 1.8)
	sim.missiles.append({"from": r.idx, "to": target.idx, "at": sim.time + eta, "k": k, "id": card_id})
	return [{"type": "missile_fire", "racer": r.idx, "target": target.idx, "eta": eta, "card": card_id}]


## Impacto do míssil: imunidade (Sangue Frio), escudo ou perda de velocidade + máxima reduzida.
static func missile_hit(sim: RaceSim, attacker: Racer, o: Racer, k: float, card_id: String) -> Array[Dictionary]:
	if o.finished:
		return []
	if o.first_attack_free:
		o.first_attack_free = false
		return [{"type": "attack_blocked", "racer": o.idx, "by": attacker.idx}]
	if o.consume_shield():
		return [{"type": "attack_blocked", "racer": o.idx, "by": attacker.idx}]
	var res := 1.0 - o.debuff_res
	o.speed *= 1.0 - k * res
	o.add_effect({"id": card_id, "t": 1.0 + k * 5.0, "top": -0.04 * res, "debuff": true})
	o.attacks_hit += 1
	return [{"type": "attack_hit", "racer": o.idx, "by": attacker.idx, "card": card_id}]


## Ultrapassagem feita por `r`: dispara o impulso das cartas ativas.
static func on_overtake(sim: RaceSim, r: Racer) -> void:
	var k := 0.0
	for e in r.effects:
		k = maxf(k, float(e.get("on_pass", 0.0)))
	if k <= 0.0:
		return
	r.speed = minf(r.speed + r.v_top * k * 0.35, r.v_top * 1.2)
	r.add_effect({"id": "impulso_pass", "t": PASS_TIME, "top": k, "accel": k * 4.0})
	sim.push_event({"type": "pass_boost", "racer": r.idx})


## Escolha da IA entre as cartas oferecidas, conforme estilo e situação de corrida.
static func ai_pick(sim: RaceSim, r: Racer, offered: Array[String]) -> String:
	var best := ""
	var best_s := -INF
	var style: String = r.ai.style if r.ai else "equilibrado"
	# o trecho que a carta vai cobrir (~12 s à frente) decide entre reta e curva
	var sf := sim.track.straight_frac_ahead(r.dist, maxf(r.speed, 30.0) * 12.0)
	for id in offered:
		var c := DataDB.card(id)
		var s: float = float(RARITY_LEVEL.get(c.rarity, 1)) * 0.9
		if c.category == style:
			s += 1.2
		if r.drv.get("cards", []).has(c.type):
			s += 1.0
		match String(c.type):
			"missil":
				# a IA só gasta míssil em disputa próxima
				if sim.nearest_ahead(r, minf(float(c.power2), 40.0)) == null:
					s -= 6.0
				else:
					s += 0.4
			"escudo":
				if sim.nearest_behind(r, 40.0) != null:
					s += 0.8
				if r.position <= 2:
					s += 1.4
			"impulso":
				if r.position > 2:
					s += 0.8
			"curva", "saida":
				s += 2.0 * (0.55 - sf)
			"reta":
				s += 2.0 * (sf - 0.45)
		if r.ai:
			s += sim.rng.randf_range(-1.0, 1.0) * (1.2 - r.ai.consistency)
		if s > best_s:
			best_s = s
			best = id
	return best
