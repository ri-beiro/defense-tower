class_name CardSystem
extends RefCounted
## Cartas dos portões: geração ponderada por raridade, aplicação das mecânicas, ataques e sinergias.

const CATEGORY_NAMES := {"velocidade": "Velocidade", "defesa": "Defesa", "estrategia": "Estratégia", "ataque": "Ataque", "especial": "Especiais"}
const CATEGORY_COLORS := {"velocidade": Color("ff5a1f"), "defesa": Color("2fa8ff"), "estrategia": Color("2ed47a"), "ataque": Color("ff2d55"), "especial": Color("ffc400")}
const RARITY_NAMES := {"comum": "Comum", "raro": "Raro", "epico": "Épico", "lendario": "Lendário"}
const RARITY_COLORS := {"comum": Color("9aa3ad"), "raro": Color("3d8bff"), "epico": Color("b25cff"), "lendario": Color("ffb020")}
const ATTACK_RANGE := {"atk_slow": 80.0, "atk_lock": 60.0, "atk_grip": 40.0, "atk_accel": 60.0}


## Sorteia `n` cartas distintas. Sem ataques quando `attacks` é falso.
static func offer(r: Racer, n: int, attacks: bool, rng: RandomNumberGenerator) -> Array[String]:
	var weights := DataDB.rarity_weights()
	var pool: Array = []
	var w: Array[float] = []
	var assoc: Array = r.drv.get("cards", [])
	for c in DataDB.cards():
		if not attacks and c.category == "ataque":
			continue
		var wt := float(weights.get(c.rarity, 1))
		if assoc.has(c.id):
			wt *= 2.5
		# "Combo" e "Coração" não se repetem na mesma corrida
		if c.duration < 0 and r.cards_used.has(c.id):
			continue
		pool.append(c.id)
		w.append(wt)
	var out: Array[String] = []
	while out.size() < n and not pool.is_empty():
		var total := 0.0
		for x in w:
			total += x
		var roll := rng.randf() * total
		var i := 0
		while i < w.size() - 1 and roll > w[i]:
			roll -= w[i]
			i += 1
		out.append(pool[i])
		pool.remove_at(i)
		w.remove_at(i)
	return out


## Aplica a carta escolhida. Retorna eventos (Array de Dictionary) para HUD/VFX.
static func apply(sim: RaceSim, r: Racer, card_id: String) -> Array[Dictionary]:
	var ev: Array[Dictionary] = []
	var c := DataDB.card(card_id)
	if c.is_empty():
		return ev
	var power: float = r.pending_mult * float(r.drv.get("card_power", 1.0))
	if r.drv.get("cards", []).has(card_id):
		power *= 1.15
	r.pending_mult = 1.0
	var k: float = float(c.intensity) * power
	var dur: float = float(c.duration)
	if dur < 0:
		dur = Racer.INF_T
	var atk_dur_mul := 1.0 + (0.3 if r.ability == "ataque_preciso" else 0.0)
	if r.synergies.has("cat_ataque"):
		atk_dur_mul += 0.25
	r.cards_used.append(card_id)
	r.categories[c.category] = int(r.categories.get(c.category, 0)) + 1
	ev.append({"type": "card", "racer": r.idx, "card": card_id})
	match c.mech:
		"burst":
			r.speed += r.v_top * k * 0.35
			r.add_effect({"id": card_id, "t": dur, "top": k, "accel": k * 3.0})
		"accel":
			r.add_effect({"id": card_id, "t": dur, "accel": k})
		"top":
			r.add_effect({"id": card_id, "t": dur, "top": k})
		"recover":
			r.add_effect({"id": card_id, "t": dur, "accel": k, "cond": "recover"})
		"double_burst":
			_burst_now(r, card_id, k, 2.0)
			r.bursts.append({"at": sim.time + 4.0, "amount": k, "dur": 2.0, "id": card_id})
		"triple_burst":
			_burst_now(r, card_id, k, 1.6)
			r.bursts.append({"at": sim.time + 3.0, "amount": k, "dur": 1.6, "id": card_id})
			r.bursts.append({"at": sim.time + 6.0, "amount": k, "dur": 1.6, "id": card_id})
		"straight":
			r.add_effect({"id": card_id, "t": dur, "top": k, "cond": "straight"})
		"rocket":
			r.speed += r.v_top * 0.05
			r.add_effect({"id": card_id, "t": dur, "top": k, "accel": 0.5 * power})
		"shield":
			r.add_effect({"id": card_id, "t": dur, "shield": int(c.intensity)})
		"armor":
			r.add_effect({"id": card_id, "t": dur, "armor": minf(0.85, k)})
		"immune":
			r.add_effect({"id": card_id, "t": dur, "immune": true, "grip": k})
		"reflect":
			r.add_effect({"id": card_id, "t": dur, "reflect": 1, "shield": 1})
		"lane":
			r.add_effect({"id": card_id, "t": dur, "lane": minf(0.6, k)})
			r.lane_cd = 0.0
		"slip":
			r.add_effect({"id": card_id, "t": dur, "slip": k})
		"chase":
			r.add_effect({"id": card_id, "t": dur, "top": k, "cond": "chase"})
		"lowdrag":
			r.add_effect({"id": card_id, "t": dur, "top": k, "grip": -0.05})
		"grip":
			r.add_effect({"id": card_id, "t": dur, "grip": k})
		"ideal_line":
			r.add_effect({"id": card_id, "t": dur, "grip": k, "lane": 0.3})
		"extra_choice":
			r.extra_choice = 1
			r.add_effect({"id": card_id, "t": 25.0, "grip": 0.03})
		"atk_slow", "atk_lock", "atk_grip", "atk_accel":
			ev.append_array(_attack(sim, r, c, k, dur * atk_dur_mul))
		"magnet":
			r.add_effect({"id": card_id, "t": dur, "slip": k * 0.8, "magnet": true})
		"atk_wave":
			for o in sim.racers:
				if o != r and not o.finished and absf(o.dist - r.dist) <= 30.0:
					ev.append_array(_hit(sim, r, o, {"id": card_id, "wave": k}))
		"multiplier":
			r.pending_mult = float(c.intensity)
		"emergency":
			if r.position >= 5:
				_burst_now(r, card_id, k * 1.4, 2.0)
				r.add_effect({"id": card_id, "t": dur, "top": k})
			else:
				_burst_now(r, card_id, 0.05, 1.5)
		"combo":
			r.add_effect({"id": card_id, "t": dur, "top": k * float(r.categories.size()), "combo": true})
		"champion":
			r.add_effect({"id": card_id, "t": dur, "top": k, "grip": k, "shield": 1})
	# o "Combo" cresce quando novas categorias aparecem
	for e in r.effects:
		if e.get("combo", false):
			e.top = float(DataDB.card("combo").intensity) * float(r.categories.size())
	ev.append_array(_check_synergies(r))
	return ev


static func _burst_now(r: Racer, id: String, k: float, d: float) -> void:
	r.speed += r.v_top * k * 0.35
	r.add_effect({"id": id, "t": d, "top": k, "accel": k * 3.0})


static func _attack(sim: RaceSim, r: Racer, c: Dictionary, k: float, dur: float) -> Array[Dictionary]:
	var rng_m: float = ATTACK_RANGE.get(c.mech, 60.0)
	var target: Racer = sim.nearest_ahead(r, rng_m)
	if target == null:
		return [{"type": "attack_miss", "racer": r.idx, "card": c.id}]
	var eff := {"id": c.id, "t": dur, "debuff": true}
	match c.mech:
		"atk_slow": eff.top = -k
		"atk_lock": eff.lock = true
		"atk_grip": eff.grip = -k
		"atk_accel":
			eff.accel = -k
			eff.lane = 0.0
	return _hit(sim, r, target, eff)


## Resolve um ataque contra `o`: imunidade, sangue frio, escudo, reflexo, resistência.
static func _hit(sim: RaceSim, attacker: Racer, o: Racer, eff: Dictionary) -> Array[Dictionary]:
	var m := o.mods(true, false)
	if m.immune:
		return [{"type": "attack_immune", "racer": o.idx, "by": attacker.idx}]
	if o.first_attack_free:
		o.first_attack_free = false
		return [{"type": "attack_blocked", "racer": o.idx, "by": attacker.idx}]
	if o.consume_reflect():
		o.consume_shield()
		if attacker.mods(true, false).immune:
			return [{"type": "attack_blocked", "racer": o.idx, "by": attacker.idx}]
		var ev2: Array[Dictionary] = [{"type": "attack_reflect", "racer": o.idx, "by": attacker.idx}]
		_apply_debuff(attacker, eff)
		return ev2
	if o.consume_shield():
		return [{"type": "attack_blocked", "racer": o.idx, "by": attacker.idx}]
	_apply_debuff(o, eff)
	o.attacks_hit += 1
	return [{"type": "attack_hit", "racer": o.idx, "by": attacker.idx, "card": eff.id}]


static func _apply_debuff(o: Racer, eff: Dictionary) -> void:
	var res := 1.0 - o.debuff_res
	if eff.has("wave"):
		o.speed *= 1.0 - float(eff.wave) * res
		return
	var e := eff.duplicate()
	for k in ["top", "grip", "accel"]:
		if e.has(k):
			e[k] = float(e[k]) * res
	o.add_effect(e)


static func _check_synergies(r: Racer) -> Array[Dictionary]:
	var ev: Array[Dictionary] = []
	var syn := DataDB.synergies()
	var reduce := 1 if r.ability == "combo_mestre" and r.cards_used.size() >= 2 else 0
	for cat in syn.category:
		var key: String = "cat_" + cat
		if r.synergies.has(key):
			continue
		var need: int = maxi(1, int(syn.category[cat].need) - reduce)
		if int(r.categories.get(cat, 0)) >= need and r.cards_used.size() >= 2:
			r.synergies.append(key)
			_syn_effect(r, key, syn.category[cat].mods)
			ev.append({"type": "synergy", "racer": r.idx, "name": syn.category[cat].name, "desc": syn.category[cat].desc})
	for combo in syn.combos:
		if r.synergies.has(combo.id):
			continue
		var ok := true
		for cid in combo.cards:
			if not r.cards_used.has(cid):
				ok = false
		if ok:
			r.synergies.append(combo.id)
			_syn_effect(r, combo.id, combo.mods)
			ev.append({"type": "synergy", "racer": r.idx, "name": combo.name, "desc": combo.desc})
	return ev


static func _syn_effect(r: Racer, id: String, mods: Dictionary) -> void:
	var e := {"id": id, "t": Racer.INF_T}
	for k in mods:
		if k == "atk_dur":
			continue
		e[k] = mods[k]
	if e.size() > 2:
		r.add_effect(e)


## Escolha da IA entre as cartas oferecidas, conforme estilo e situação de corrida.
static func ai_pick(sim: RaceSim, r: Racer, offered: Array[String]) -> String:
	var best := ""
	var best_s := -INF
	var style: String = r.ai.style if r.ai else "equilibrado"
	var rar_score := {"comum": 1.0, "raro": 1.8, "epico": 2.6, "lendario": 3.4}
	for id in offered:
		var c := DataDB.card(id)
		var s: float = rar_score.get(c.rarity, 1.0)
		if c.category == style:
			s += 1.6
		elif style == "equilibrado":
			s += 0.5
		if r.drv.get("cards", []).has(id):
			s += 1.2
		if c.category == "ataque" and c.mech != "magnet":
			var rng_m: float = ATTACK_RANGE.get(c.mech, 30.0 if c.mech == "atk_wave" else 60.0)
			if sim.nearest_ahead(r, rng_m) == null:
				s -= 5.0
		if c.category == "defesa":
			var behind := sim.nearest_behind(r, 25.0)
			if behind != null:
				s += 0.8
			if r.position == 1:
				s += 0.8
		if c.category == "velocidade" and r.position > sim.racers.size() / 2:
			s += 0.9
		if c.mech == "emergency" and r.position < 5:
			s -= 1.5
		if r.ai:
			s += sim.rng.randf_range(-1.0, 1.0) * (1.2 - r.ai.consistency)
		if s > best_s:
			best_s = s
			best = id
	return best
