class_name MenuIcon
extends Control
## Ícones do jogo: um conjunto só, original, modelado em 3D (assets/icons/game, gerados por
## tools/blender/render_game_icons.py) — formas cheias e brilhantes, com contorno e sombra.
## setup(nome) desenha o ícone; setup(nome, cor) tinge; branco com alfa < 1 = bloqueado (cinza).
## Também desenha as peças da nave (part) e dois sinais simples em vetor: "pause" e "back".

## Nomes curtos usados pelos menus → arquivo do ícone. Os demais usam o próprio nome.
const NAMES := {"wrench": "hangar", "helmet": "pilots", "trophy": "leagues", "cup": "cosmos_prix", "ticket": "pass",
	"target": "missions", "map": "circuits", "gear": "settings"}
## Peças da nave: um render por nível (assets/icons/parts/<peça>_<nível>.png, gerados por
## tools/blender/render_part_icons.py) — o modelo evolui a cada tier e já vem na cor do nível.
const PARTS := ["thruster", "hull", "wings", "shield", "reactor"]
static var _tex: Dictionary = {}

var icon := "flag"
var color := Color.WHITE
var level := 0   ## > 0 = peça da nave nesse nível


static func image(name: String) -> Texture2D:
	if not _tex.has(name):
		var p := "res://assets/icons/game/%s.png" % NAMES.get(name, name)
		_tex[name] = load(p) if ResourceLoader.exists(p) else null
	return _tex[name]


func setup(i: String, c := Color.WHITE) -> MenuIcon:
	icon = i
	color = c
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	return self


## Ícone da peça da nave no nível dado.
func part(cat: String, lv: int) -> MenuIcon:
	level = clampi(lv, 1, ShipStats.MAX_LEVEL)
	return setup(cat)


static func part_image(cat: String, lv: int) -> Texture2D:
	var key := "part/%s_%d" % [cat, lv]
	if not _tex.has(key):
		_tex[key] = load("res://assets/icons/parts/%s_%02d.png" % [cat, lv])
	return _tex[key]


func _draw() -> void:
	var t := part_image(icon, level) if level > 0 else image(icon)
	if t:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var s := minf(size.x, size.y) * (1.0 if level > 0 else 1.08)
		var mod := color
		if color.r >= 0.99 and color.g >= 0.99 and color.b >= 0.99 and color.a < 0.99:
			mod = Color(0.62, 0.65, 0.74, color.a)  # bloqueado: cinza
		draw_texture_rect(t, Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s)), false, mod)
		return
	var a := IconArt.new(self, size)
	match icon:
		"pause":
			a.solid(a.rrect(-24, -32, 16, 64, 6), (Color.WHITE))
			a.solid(a.rrect(8, -32, 16, 64, 6), (Color.WHITE))
			a.flush()
		"back":
			a.line(a.poly([14, -30, -14, 0, 14, 30]), (Color.WHITE), 13)
			a.flush()
