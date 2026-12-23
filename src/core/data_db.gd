class_name DataDB
extends RefCounted
## Acesso estático e com cache aos dados de conteúdo (data/*.json).
## Não depende de autoloads, então funciona igual no jogo e nos testes headless.

static var _cards: Dictionary = {}
static var _card_list: Array = []
static var _rarity_weights: Dictionary = {}
static var _synergies: Dictionary = {}
static var _drivers: Dictionary = {}
static var _driver_list: Array = []
static var _stages: Array = []
static var _tiers: Array = []
static var _gp: Dictionary = {}
static var _circuits: Dictionary = {}
static var _circuit_list: Array = []
static var _tracks: Dictionary = {}
static var _progression: Dictionary = {}
static var _loaded := false


static func load_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("DataDB: não abriu %s" % path)
		return null
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v == null:
		push_error("DataDB: JSON inválido em %s" % path)
	return v


static var _ships: Dictionary = {}


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var c: Dictionary = load_json("res://data/cards.json")
	_card_list = c.cards
	for card in _card_list:
		_cards[card.id] = card
	_rarity_weights = c.rarity_weights
	_synergies = c.synergies
	var d: Dictionary = load_json("res://data/drivers.json")
	_driver_list = d.drivers
	for drv in _driver_list:
		_drivers[drv.id] = drv
	var l: Dictionary = load_json("res://data/leagues.json")
	_stages = l.stages
	_tiers = l.tiers
	_gp = l.grand_prix
	var ci: Dictionary = load_json("res://data/circuits.json")
	_circuit_list = ci.circuits
	for cc in _circuit_list:
		_circuits[cc.id] = cc
	_progression = load_json("res://data/progression.json")
	for sh in (load_json("res://data/ships.json") as Dictionary).ships:
		_ships[sh.id] = sh


## Naves dos rivais (tools/blender/build_rivals.py): modelo, bocais e pontas das asas.
static func ship(id: String) -> Dictionary:
	ensure()
	return _ships.get(id, {})


static func ships() -> Array:
	ensure()
	return _ships.values()


static func cards() -> Array:
	ensure()
	return _card_list


static func card(id: String) -> Dictionary:
	ensure()
	if not _cards.has(id) and _cards.has(id + "_comum"):
		return _cards[id + "_comum"]   # tipo de carta (ex.: "missil") -> versão comum
	return _cards.get(id, {})


## Tipos de carta distintos, na ordem dos dados (reta, curva, saida, escudo, missil, impulso).
static func card_types() -> Array[String]:
	ensure()
	var out: Array[String] = []
	for c in _card_list:
		if not out.has(String(c.type)):
			out.append(String(c.type))
	return out


static func rarity_weights() -> Dictionary:
	ensure()
	return _rarity_weights


static func synergies() -> Dictionary:
	ensure()
	return _synergies


static func drivers() -> Array:
	ensure()
	return _driver_list


static func driver(id: String) -> Dictionary:
	ensure()
	return _drivers.get(id, {})


static func stages() -> Array:
	ensure()
	return _stages


static func stage(n: int) -> Dictionary:
	ensure()
	if n < 1 or n > _stages.size():
		return {}
	return _stages[n - 1]


static func tiers() -> Array:
	ensure()
	return _tiers


static func grand_prix() -> Dictionary:
	ensure()
	return _gp


static func circuits() -> Array:
	ensure()
	return _circuit_list


static func circuit(id: String) -> Dictionary:
	ensure()
	return _circuits.get(id, {})


## Pista com geometria construída (cacheada: Curve3D + curvatura são caros de refazer).
static func track(id: String) -> TrackData:
	ensure()
	if not _tracks.has(id):
		var cd: Dictionary = _circuits.get(id, {})
		if cd.is_empty():
			return null
		_tracks[id] = TrackData.from_dict(cd)
	return _tracks[id]


static func progression() -> Dictionary:
	ensure()
	return _progression
