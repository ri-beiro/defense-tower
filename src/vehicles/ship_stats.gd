class_name ShipStats
extends RefCounted
## Converte níveis de peças (1..13) em atributos e em parâmetros físicos da simulação.
## Fonte única de verdade: garagem, IA e corrida usam exatamente estas fórmulas.

const CATS: Array[String] = ["thruster", "hull", "wings", "shield", "reactor"]
const CAT_NAMES := {"thruster": "Propulsor", "hull": "Casco", "wings": "Asas", "shield": "Escudo", "reactor": "Reator"}
## Mapeamento das categorias antigas (perfis v2, tema de carros) para as da nave.
const LEGACY_CATS := {"motor": "thruster", "body": "hull", "tires": "wings", "fwing": "shield", "rwing": "reactor"}
const MAX_LEVEL := 13
const STAT_NAMES := {"top": "Velocidade", "accel": "Aceleração", "grip": "Curvas", "stability": "Estabilidade",
	"control": "Agilidade", "downforce": "Energia", "durability": "Resistência"}


static func points(level: int) -> float:
	if level <= 0:
		return 0.0  # só para comparação (peça ausente) nas etiquetas do Hangar
	return 10.0 + 7.0 * float(clampi(level, 1, MAX_LEVEL) - 1)


## Cor da pintura de cada nível (1..13): a peça muda de cor na nave a cada nível instalado.
## Segue as faixas de raridade da interface: prata → azul → verde → roxo → ouro.
const LEVEL_COLORS: Array[Color] = [Color("98a3b4"), Color("c6d2e4"), Color("6ab8ff"), Color("2f7bff"), Color("2546c8"),
	Color("45de8e"), Color("13b56b"), Color("0e9a8c"), Color("bd8cff"), Color("8a45ff"), Color("d23cff"),
	Color("ffc233"), Color("ff7a1a")]
## Primeiro nível de cada tier visual (troca de modelo); os níveis seguintes do tier ganham detalhes.
const TIER_START := [1, 3, 6, 9, 12]


static func level_color(level: int) -> Color:
	return LEVEL_COLORS[clampi(level, 1, MAX_LEVEL) - 1]


## Degrau dentro do tier (0, 1 ou 2): cada degrau acrescenta detalhes à peça.
static func sub_level(level: int) -> int:
	return clampi(level, 1, MAX_LEVEL) - int(TIER_START[visual_tier(level)])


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
	var th := points(levels.get("thruster", 1))
	var h := points(levels.get("hull", 1))
	var w := points(levels.get("wings", 1))
	var sh := points(levels.get("shield", 1))
	var r := points(levels.get("reactor", 1))
	return {
		"top": th * 0.6 + r * 0.25 + h * 0.15,
		"accel": th * 0.6 + r * 0.2 + h * 0.2,
		"grip": w * 0.7 + h * 0.3,
		"stability": sh * 0.6 + h * 0.4,
		"control": w * 0.6 + r * 0.4,
		"downforce": r * 0.8 + sh * 0.2,
		"durability": h * 0.7 + sh * 0.3,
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
	var lane_time := clampf(0.46 - 0.0024 * s.control, 0.24, 0.46) * (1.0 - float(drv.get("lane", 0.0)))
	var col_loss: float = 0.16 * (1.0 - s.stability / 220.0) * (1.0 - float(drv.get("armor", 0.0)))
	var debuff_res: float = s.stability / 400.0  # reduz efeitos de ataque recebidos (0..0.23)
	var energy: float = 1.0 + s.downforce / 1000.0  # reator: potência da largada turbo (1.01..1.094)
	return {"v_top": v_top, "accel": accel, "grip": grip, "lane_time": lane_time, "col_loss": col_loss,
		"debuff_res": debuff_res, "energy": energy, "durability": s.durability}


## Efeito principal de uma peça sobre a nave (em %), comparado à nave sem essa peça
## (demais peças no nível 1). Usado nas etiquetas do Hangar.
const BONUS_NAMES := {"thruster": "Velocidade", "hull": "Impacto", "wings": "Curvas", "shield": "Defesa", "reactor": "Largada"}


static func part_bonus(cat: String, level: int) -> float:
	var base := {}
	for c in CATS:
		base[c] = 1
	var lv := base.duplicate()
	lv[cat] = level
	var none := base.duplicate()
	none[cat] = 0
	var a := physics(none)
	var b := physics(lv)
	match cat:
		"thruster":
			return (b.v_top / a.v_top - 1.0) * 100.0
		"hull":
			return (1.0 - b.col_loss / a.col_loss) * 100.0
		"wings":
			return (b.grip / a.grip - 1.0) * 100.0
		"shield":
			return (b.debuff_res - a.debuff_res) * 100.0
		_:
			return (b.energy / a.energy - 1.0) * 100.0
