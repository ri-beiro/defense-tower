class_name DriverSystem
extends RefCounted
## Pilotos: atributos efetivos (com maestria), condição física, maestria e modificadores de corrida.
## Opera sobre o dicionário de perfil salvo (profile.drivers[id]).

const MAX_MASTERY := 10
const COND_MAX := 100.0
const COND_PER_RACE := 6.0
const COND_REGEN_PER_HOUR := 15.0
const ATTRS: Array[String] = ["largada", "ritmo", "curvas", "estrategia"]
const ATTR_NAMES := {"largada": "Largada", "ritmo": "Ritmo", "curvas": "Curvas", "estrategia": "Estratégia"}
const RARITY_NAMES := {"comum": "Comum", "incomum": "Incomum", "raro": "Raro", "epico": "Épico", "lendario": "Lendário", "mitico": "Mítico"}
const RARITY_COLORS := {"comum": Color("9aa3ad"), "incomum": Color("4cc27a"), "raro": Color("3d8bff"), "epico": Color("b25cff"), "lendario": Color("ffb020"), "mitico": Color("ff2e7e")}


static func new_state(owned: bool) -> Dictionary:
	return {"owned": owned, "mastery": 1, "mastery_xp": 0, "condition": COND_MAX, "cond_ts": 0,
		"races": 0, "wins": 0, "podiums": 0, "best": 0, "history": []}


## XP de maestria necessário para subir do nível m para m+1.
static func mastery_xp_needed(m: int) -> int:
	return 120 + 90 * (m - 1)


## Diamantes exigidos para concluir a subida de maestria (além do XP).
static func mastery_cost(m: int) -> int:
	return 2 + m * 2


static func attrs(driver_id: String, mastery: int) -> Dictionary:
	var d := DataDB.driver(driver_id)
	var out := {}
	for a in ATTRS:
		out[a] = mini(99, int(d.attrs[a]) + int(round((mastery - 1) * 1.6)))
	return out


## Regenera a condição com base no tempo real decorrido (ignora relógio voltando para trás).
static func regen(st: Dictionary, now: int) -> void:
	var ts: int = int(st.get("cond_ts", 0))
	if ts <= 0 or now <= ts:
		st.cond_ts = maxi(ts, now)
		return
	var hours := float(now - ts) / 3600.0
	st.condition = minf(COND_MAX, float(st.condition) + hours * COND_REGEN_PER_HOUR)
	st.cond_ts = now


static func condition_penalty(cond: float) -> float:
	if cond < 25.0:
		return 0.025
	if cond < 50.0:
		return 0.01
	return 0.0


## Modificadores usados pela simulação.
static func race_mods(driver_id: String, mastery: int, condition: float) -> Dictionary:
	var d := DataDB.driver(driver_id)
	var a := attrs(driver_id, mastery)
	var mods := {
		"top": (a.ritmo - 50) * 0.0006 - condition_penalty(condition),
		"grip": (a.curvas - 50) * 0.0012,
		"accel": 0.0, "lane": 0.0, "armor": 0.0,
		"launch_window": 1.0 + (a.largada - 50) / 200.0,
		"launch_power": 1.0 + (a.largada - 50) / 400.0,
		"card_power": 1.0 + (a.estrategia - 50) * 0.004 + (mastery - 1) * 0.01,
		"ability": d.get("ability", ""),
		"cards": d.get("cards", []),
	}
	match mods.ability:
		"curva_rapida": mods.grip += 0.04
		"defesa_firme": mods.armor = 0.3
		"ultrapassadora": mods.lane = 0.2
		"reflexo": mods.launch_window *= 1.2
		"largada_janela":
			mods.launch_window *= 1.3
			mods.launch_power *= 1.1
	return mods


## Ao fim de uma corrida: condição, estatísticas e XP de maestria.
static func on_race(st: Dictionary, position: int, field: int, now: int, stage_label: String) -> Dictionary:
	regen(st, now)
	st.condition = maxf(0.0, float(st.condition) - COND_PER_RACE)
	st.cond_ts = now
	st.races = int(st.races) + 1
	if position == 1:
		st.wins = int(st.wins) + 1
	if position <= 3:
		st.podiums = int(st.podiums) + 1
	if int(st.best) == 0 or position < int(st.best):
		st.best = position
	var xp := 30 + int(round(50.0 * float(field - position) / float(maxi(1, field - 1))))
	var hist: Array = st.get("history", [])
	hist.push_front({"pos": position, "field": field, "label": stage_label, "ts": now})
	if hist.size() > 15:
		hist.resize(15)
	st.history = hist
	var before := int(st.mastery)
	if int(st.mastery) < MAX_MASTERY:
		st.mastery_xp = mini(int(st.mastery_xp) + xp, mastery_xp_needed(int(st.mastery)))
	return {"mastery_xp": xp, "mastery_before": before}


static func can_level_mastery(st: Dictionary, diamonds: int) -> bool:
	var m := int(st.mastery)
	return m < MAX_MASTERY and int(st.mastery_xp) >= mastery_xp_needed(m) and diamonds >= mastery_cost(m)


## Sobe a maestria (consome diamantes). Retorna "" em caso de sucesso ou o motivo da falha.
static func level_mastery(p: Dictionary, driver_id: String) -> String:
	var st: Dictionary = p.drivers.get(driver_id, {})
	if st.is_empty() or not st.owned:
		return "Piloto não recrutado."
	var m := int(st.mastery)
	if m >= MAX_MASTERY:
		return "Maestria máxima."
	if int(st.mastery_xp) < mastery_xp_needed(m):
		return "XP de maestria insuficiente (corra com este piloto)."
	var cost := mastery_cost(m)
	if int(p.currencies.diamonds) < cost:
		return "Diamantes insuficientes (%d)." % cost
	p.currencies.diamonds = int(p.currencies.diamonds) - cost
	st.mastery = m + 1
	st.mastery_xp = 0
	return ""


## Recruta um piloto juntando Peças de piloto ("tokens" no save).
static func recruit(p: Dictionary, driver_id: String) -> String:
	var st: Dictionary = p.drivers.get(driver_id, {})
	if st.is_empty():
		return "Piloto inválido."
	if st.owned:
		return "Já recrutado."
	var cost := int(DataDB.driver(driver_id).get("cost_tokens", 0))
	var req := int(DataDB.driver(driver_id).get("unlock_stage", 0))
	if req > 0 and MissionSystem.stat_value(p, "stage_cleared") < req:
		return "Conclua %d etapas da liga para liberar." % req
	if int(p.currencies.tokens) < cost:
		return "Peças de piloto insuficientes (%d)." % cost
	p.currencies.tokens = int(p.currencies.tokens) - cost
	st.owned = true
	return ""


## Recupera a condição física imediatamente pagando moedas.
static func recover(p: Dictionary, driver_id: String, now: int, cost: int) -> String:
	var st: Dictionary = p.drivers.get(driver_id, {})
	if st.is_empty() or not st.owned:
		return "Piloto não recrutado."
	regen(st, now)
	if float(st.condition) >= COND_MAX - 0.5:
		return "Condição já está cheia."
	if int(p.currencies.credits) < cost:
		return "Moedas insuficientes."
	p.currencies.credits = int(p.currencies.credits) - cost
	st.condition = COND_MAX
	st.cond_ts = now
	return ""
