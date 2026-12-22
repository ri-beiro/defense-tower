class_name WorldData
extends RefCounted
## Ficha visual dos 24 mundos (data/worlds.json): céu, luz, névoa, paleta da pista, relevo, água,
## planetas, construções, pórticos, túneis e clima. A mesma ficha alimenta tools/textures/gen_skies.py.

static var _all: Dictionary = {}


static func all() -> Dictionary:
	if _all.is_empty():
		_all = DataDB.load_json("res://data/worlds.json")
	return _all


static func of(circuit_id: String) -> Dictionary:
	var a := all()
	return a.get(circuit_id, a["porto_rubro"])


## Cor de identidade do mundo (HUD, luzes).
static func accent(circuit_id: String) -> Color:
	return Color(String(of(circuit_id).road[5]))
