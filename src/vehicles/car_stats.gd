class_name CarStats
extends RefCounted
## Converte níveis de peças (1..13) em atributos e em parâmetros físicos da simulação.
## Fonte única de verdade: garagem, IA e corrida usam exatamente estas fórmulas.

const CATS: Array[String] = ["motor", "body", "tires", "fwing", "rwing"]
const CAT_NAMES := {"motor": "Motor", "body": "Carroceria", "tires": "Pneus", "fwing": "Asa dianteira", "rwing": "Asa traseira"}
const MAX_LEVEL := 13
const STAT_NAMES := {"top": "Velocidade", "accel": "Aceleração", "grip": "Aderência", "stability": "Estabilidade",
	"control": "Controle", "downforce": "Downforce", "durability": "Resistência"}


static func points(level: int) -> float:
	return 10.0 + 7.0 * float(clampi(level, 1, MAX_LEVEL) - 1)


## Tier visual (0..4) de uma peça a partir do nível.
static func visual_tier(level: int) -> int:
	if level <= 2:
		return 0
	if level <= 5:
		return 1
	if level <= 8:
		return 2
	if level <= 11:
		return 3
	return 4


## Atributos (0..94) — médias ponderadas das peças.
static func stats(levels: Dictionary) -> Dictionary:
	var m := points(levels.get("motor", 1))
	var b := points(levels.get("body", 1))
	var t := points(levels.get("tires", 1))
	var fw := points(levels.get("fwing", 1))
	var rw := points(levels.get("rwing", 1))
	return {
		"top": m * 0.6 + rw * 0.25 + b * 0.15,
		"accel": m * 0.6 + b * 0.2 + t * 0.2,
		"grip": t * 0.7 + fw * 0.3,
		"stability": b * 0.5 + t * 0.3 + rw * 0.2,
		"control": fw * 0.8 + t * 0.2,
		"downforce": rw * 0.8 + fw * 0.2,
		"durability": b * 0.7 + t * 0.3,
	}


static func power(levels: Dictionary) -> int:
	var s := 0.0
	for c in CATS:
		s += points(levels.get(c, 1))
	return int(round(s))


## Parâmetros físicos (SI). `drv` = modificadores do piloto (ver DriverSystem.race_mods).
static func physics(levels: Dictionary, drv: Dictionary = {}) -> Dictionary:
	var s := stats(levels)
	var v_top: float = (70.0 + 0.16 * s.top) * (1.0 + float(drv.get("top", 0.0)))
	var accel: float = (8.0 + 0.06 * s.accel) * (1.0 + float(drv.get("accel", 0.0)))
	var grip: float = (20.0 + 0.09 * s.grip + 0.04 * s.downforce) * (1.0 + float(drv.get("grip", 0.0)))
	var lane_time := clampf(0.62 - 0.0032 * s.control, 0.28, 0.62) * (1.0 - float(drv.get("lane", 0.0)))
	var col_loss: float = 0.16 * (1.0 - s.stability / 220.0) * (1.0 - float(drv.get("armor", 0.0)))
	var debuff_res: float = s.stability / 400.0  # reduz efeitos de ataque recebidos (0..0.23)
	return {"v_top": v_top, "accel": accel, "grip": grip, "lane_time": lane_time, "col_loss": col_loss,
		"debuff_res": debuff_res, "durability": s.durability}
