class_name MenuIcon
extends Control
## Ícones do menu e das peças, desenhados com IconArt (formas cheias, contorno, brilho).
## setup(nome) usa a paleta própria do ícone; setup(nome, cor) pinta o ícone na cor dada
## (ex.: peças na cor do nível); branco com alfa < 1 = bloqueado (cinza translúcido).
## Ícones: wrench, helmet, trophy/cup, flag, target, map, gear, lock, thruster, hull, wings,
## shield, reactor, check, star, medal.

const STEEL := Color("cdd6e6")
const GOLD := Color("ffc233")
const RED := Color("ff4d5e")
const DARK := Color("1f2846")
const FLAME := Color("ff8a1f")
const FLAME_CORE := Color("ffe066")
const GLASS := Color("7fe3ff")

## Ícones de menu com arte pronta (Fluent Emoji 3D, licença MIT — ver ASSET_CREDITS.md).
const IMG := {"wrench": "hammer_and_wrench", "helmet": "astronaut", "trophy": "trophy", "cup": "1st_place_medal",
	"flag": "chequered_flag", "ticket": "ticket", "target": "bullseye", "map": "ringed_planet", "gear": "gear",
	"lock": "locked", "check": "check_mark_button", "star": "star", "medal": "sports_medal", "shop": "shopping_bags"}
## Ícones premium renderizados em 3D (Blender/Cycles, tools/blender/render_icons.py — ver
## assets/icons/premium/LICENSE.txt): medalhões com luz, reflexo e sombra. Têm prioridade sobre
## os Fluent.
const GAME := {"wrench": "hangar", "helmet": "pilots", "trophy": "leagues", "cup": "cosmos_prix",
	"flag": "flag", "ticket": "pass", "target": "missions", "map": "circuits", "gear": "settings",
	"lock": "lock", "shop": "shop"}
## Peças da nave: um render por nível (assets/icons/parts/<peça>_<nível>.png, gerados por
## tools/blender/render_part_icons.py) — o modelo evolui a cada tier e já vem na cor do nível.
const PARTS := ["thruster", "hull", "wings", "shield", "reactor"]
static var _tex: Dictionary = {}

var icon := "flag"
var color := Color.WHITE
var width := 3.5
var level := 4


static func image(name: String) -> Texture2D:
	if not _tex.has(name):
		var p := "res://assets/icons/fluent/%s.png" % name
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


## Cor efetiva: paleta própria (branco), cinza (bloqueado) ou a tinta pedida.
func _col(own: Color) -> Color:
	if color.r >= 0.99 and color.g >= 0.99 and color.b >= 0.99:
		if color.a < 0.99:
			var g := own.get_luminance() * 0.55 + 0.25
			return Color(g, g * 1.02, g * 1.1)
		return own
	return color


static func game_image(name: String) -> Texture2D:
	var key := "game/" + name
	if not _tex.has(key):
		var p := "res://assets/icons/premium/%s.png" % name
		_tex[key] = load(p) if ResourceLoader.exists(p) else null
	return _tex[key]


func _draw() -> void:
	if icon in PARTS:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var ps := minf(size.x, size.y)
		draw_texture_rect(part_image(icon, level), Rect2((size - Vector2(ps, ps)) * 0.5, Vector2(ps, ps)), false, Color(1, 1, 1, color.a))
		return
	if GAME.has(icon):
		var gt := game_image(GAME[icon])
		if gt:
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var s := minf(size.x, size.y) * 1.06
			var own := color.r >= 0.99 and color.g >= 0.99 and color.b >= 0.99
			var mod := color
			if own and color.a < 0.99:
				mod = Color(0.62, 0.65, 0.74, color.a)  # bloqueado: cinza
			draw_texture_rect(gt, Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s)), false, mod)
			return
	if IMG.has(icon):
		var t := image(IMG[icon])
		if t:
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var s := minf(size.x, size.y)
			var bright := 1.0 if color.a >= 0.99 else 0.8
			draw_texture_rect(t, Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s)), false, Color(bright, bright, bright, color.a))
			return
	var a := IconArt.new(self, size)
	var tinted := not (color.r >= 0.99 and color.g >= 0.99 and color.b >= 0.99)
	match icon:
		"wrench":
			var m := _col(STEEL)
			var head := a.circle(0, -27, 21)
			var handle := a.rrect(-8.5, -14, 17, 64, 8.5)
			var shape := IconArt.union(head, handle)
			shape = IconArt.cut(shape, a.rrect(-8, -56, 16, 26, 3))
			a.solid(a.rotated(shape, PI * 0.25), m)
			a.detail(a.rotated(a.rrect(-6, 16, 12, 28, 6), PI * 0.25), _col(Color("ff9f1c")) if not tinted else m.darkened(0.35))
			a.detail(a.rotated(a.circle(0, 40, 3.2, 12), PI * 0.25), IconArt.deep(m))
			a.flush()
		"helmet":
			var m := _col(RED)
			var dome := a.ellipse(-2, 4, 42, 42, 20, PI, TAU)
			dome.append_array(a.poly([42, 18, 34, 36, -12, 38, -34, 34, -42, 22]))
			a.solid(dome, m)
			a.detail(a.poly([-6, -10, 42, -10, 43, 14, 8, 18, -8, 8]), _col(DARK), 0.2)
			a.detail(a.poly([6, -6, 30, -6, 26, -1, 4, -1]), Color(1, 1, 1, 0.55), 0.0)
			a.line(a.ellipse(-2, 4, 30, 30, 10, PI * 1.12, PI * 1.62), Color(1, 1, 1, 0.92) if not tinted else m.lightened(0.5), 6)
			a.flush()
		"trophy", "cup":
			var m := _col(GOLD)
			a.line(a.ellipse(-31, -25, 13, 13, 10, PI * 0.5, PI * 1.5), m, 7)
			a.line(a.ellipse(31, -25, 13, 13, 10, -PI * 0.5, PI * 0.5), m, 7)
			a.flush()
			a.solid(a.rrect(-6, 2, 12, 22, 3), m.darkened(0.1), false)
			a.solid(a.rrect(-25, 22, 50, 16, 6), m.darkened(0.18))
			var cup := a.poly([-31, -42, 31, -42])
			cup.append_array(a.ellipse(0, -18, 30, 26, 16, 0.0, PI))
			a.solid(cup, m)
			a.detail(a.star(0, -20, 13, 5.6), m.lightened(0.55), 0.05)
			a.detail(a.rrect(-14, 26, 28, 7, 3), IconArt.deep(m), 0.05)
			a.flush()
		"flag":
			a.solid(a.rrect(-38, -42, 9, 90, 4.5), _col(STEEL))
			a.solid(a.circle(-33.5, -44, 6.5, 16), _col(GOLD))
			a.flush()
			var cloth := PackedVector2Array()
			var bottom := PackedVector2Array()
			for i in 9:
				var x := -29.0 + 72.0 * i / 8.0
				var w := sin(float(i) / 8.0 * TAU) * 5.0
				cloth.append(a.pt(x, -40 + w))
				bottom.append(a.pt(x, 10 + w))
			bottom.reverse()
			cloth.append_array(bottom)
			var cm := Color.WHITE if not tinted else color
			if color.a < 0.99 and not tinted:
				cm = _col(Color.WHITE)
			a.solid(cloth, cm)
			var ck := _col(DARK) if not tinted else IconArt.deep(color)
			for r in 2:
				for q in 4:
					if (r + q) % 2 == 1:
						continue
					var x0 := -29.0 + 18.0 * q
					var x1 := x0 + 18.0
					var y0 := -40.0 + 25.0 * r
					var y1 := y0 + 25.0
					var w0 := sin((x0 + 29.0) / 72.0 * TAU) * 5.0
					var w1 := sin((x1 + 29.0) / 72.0 * TAU) * 5.0
					a.detail(a.poly([x0, y0 + w0, x1, y0 + w1, x1, y1 + w1, x0, y1 + w0]), ck, 0.05)
			a.flush()
		"target":
			var m := _col(RED)
			a.solid(a.circle(0, 2, 44), m)
			a.detail(a.circle(0, 2, 32), _col(Color.WHITE) if not tinted else m.lightened(0.6), 0.08)
			a.detail(a.circle(0, 2, 21), m, 0.1)
			a.detail(a.circle(0, 2, 9), _col(Color.WHITE) if not tinted else m.lightened(0.6), 0.05)
			a.flush()
			a.line(a.poly([4, -2, 36, -34]), _col(GOLD), 6)
			a.flush()
			a.solid(a.poly([30, -44, 46, -44, 46, -28, 40, -34, 36, -36]), _col(Color("4fc3f7")) if not tinted else m.lightened(0.3), false)
			a.flush()
		"map":
			var l1 := _col(Color("8be0bf")) if not tinted else color
			var l2 := l1.darkened(0.16)
			a.solid(a.poly([-44, -32, -15, -42, -15, 40, -44, 48]), l1, false)
			a.solid(a.poly([-15, -42, 15, -32, 15, 48, -15, 40]), l2, false)
			a.solid(a.poly([15, -32, 44, -42, 44, 40, 15, 48]), l1, false)
			var dash := _col(Color.WHITE)
			for d in [[-36, 32, -28, 20], [-24, 12, -14, 6], [-8, 4, 2, 0], [8, -2, 14, -8]]:
				a.line(a.poly(d), dash, 3.5)
			a.flush()
			var pin := IconArt.union(a.circle(24, -20, 12, 20), a.poly([14, -14, 34, -14, 24, 4]))
			a.solid(pin, _col(RED))
			a.detail(a.circle(24, -20, 4.5, 12), Color.WHITE, 0.0)
			a.flush()
		"gear":
			var m := _col(STEEL)
			var g := a.circle(0, 0, 33, 32)
			for i in 8:
				g = IconArt.union(g, a.rotated(a.rrect(-7.5, -47, 15, 20, 3), TAU * i / 8.0))
			a.solid(g, m)
			a.detail(a.circle(0, 0, 21, 24), m.darkened(0.16), 0.1)
			a.detail(a.circle(0, 0, 11, 20), _col(DARK), 0.1)
			a.flush()
		"lock":
			var m := _col(GOLD)
			a.line(a.poly([-19, 6, -19, -12]) + a.ellipse(0, -12, 19, 19, 12, PI, TAU) + a.poly([19, -12, 19, 6]), _col(STEEL), 9)
			a.flush()
			a.solid(a.rrect(-30, -4, 60, 48, 10), m)
			a.detail(IconArt.union(a.circle(0, 14, 6.5, 14), a.poly([-3.5, 16, 3.5, 16, 4.5, 31, -4.5, 31])), IconArt.deep(m).darkened(0.3), 0.05)
			a.flush()
		"thruster":
			var m := _col(STEEL)
			var fl := a.poly([-17, 14, 17, 14, 13, 30, 0, 50, -13, 30])
			a.solid(fl, FLAME, false)
			a.detail(a.poly([-9, 16, 9, 16, 6, 28, 0, 40, -6, 28]), FLAME_CORE, 0.05)
			a.flush()
			a.solid(a.poly([-20, 2, 20, 2, 30, 22, -30, 22]), m.darkened(0.2))
			a.solid(a.rrect(-21, -46, 42, 52, 11), m)
			a.detail(a.rrect(-21, -16, 42, 8, 2), IconArt.deep(m), 0.05)
			a.detail(a.circle(0, -31, 7.5, 16), GLASS, 0.15)
			a.flush()
		"hull":
			var m := _col(Color("eef2f8"))
			var body := PackedVector2Array()
			for i in 13:
				var t := float(i) / 12.0
				var y := -46.0 + t * 88.0
				var w := 24.0 * pow(sin(minf(1.0, t * 1.25) * PI * 0.5), 0.8)
				body.append(a.pt(w, y))
			for i in range(12, -1, -1):
				var t := float(i) / 12.0
				var y := -46.0 + t * 88.0
				var w := 24.0 * pow(sin(minf(1.0, t * 1.25) * PI * 0.5), 0.8)
				body.append(a.pt(-w, y))
			for sg in [-1.0, 1.0]:
				a.solid(a.poly([sg * 18, 4, sg * 38, 30, sg * 36, 42, sg * 14, 36]), m.darkened(0.25))
			a.flush()
			a.solid(body, m)
			a.detail(a.rrect(-4, 8, 8, 32, 4), _col(RED) if not tinted else IconArt.deep(m), 0.05)
			a.detail(a.ellipse(0, -14, 10, 15, 20), GLASS, 0.2)
			a.detail(a.ellipse(-3, -19, 3, 5, 10), Color(1, 1, 1, 0.8), 0.0)
			a.flush()
		"wings":
			var m := _col(Color("4f9dff"))
			a.solid(a.poly([0, -44, 47, 22, 41, 34, 0, 22, -41, 34, -47, 22]), m)
			a.detail(a.rrect(-7, -30, 14, 56, 7), IconArt.deep(m), 0.08)
			a.detail(a.poly([30, 16, 44, 24, 40, 30, 28, 22]), m.lightened(0.45), 0.0)
			a.detail(a.poly([-30, 16, -44, 24, -40, 30, -28, 22]), m.lightened(0.45), 0.0)
			a.flush()
		"shield":
			var m := _col(Color("38d6c6"))
			var sh := a.poly([0, -46, 36, -34, 38, -12, 30, 16, 0, 46, -30, 16, -38, -12, -36, -34])
			a.solid(sh, m)
			a.detail(a.poly([0, -32, 24, -24, 25, -9, 19, 10, 0, 31, -19, 10, -25, -9, -24, -24]), m.darkened(0.25), 0.1)
			a.detail(a.star(0, -3, 15, 6.5), m.lightened(0.6), 0.05)
			a.flush()
		"reactor":
			var m := _col(Color("8f9bb8"))
			a.solid(a.circle(0, 0, 44), m)
			a.detail(a.circle(0, 0, 32), _col(DARK) if not tinted else IconArt.deep(m), 0.15)
			a.flush()
			a.solid(a.poly([8, -36, -20, 4, -3, 4, -10, 36, 20, -6, 3, -6]), _col(Color("ffe14d")) if not tinted else m.lightened(0.55))
			a.flush()
		"pause":
			a.solid(a.rrect(-24, -32, 16, 64, 6), _col(Color.WHITE))
			a.solid(a.rrect(8, -32, 16, 64, 6), _col(Color.WHITE))
			a.flush()
		"back":
			a.line(a.poly([14, -30, -14, 0, 14, 30]), _col(Color.WHITE), 13)
			a.flush()
		"check":
			a.line(a.poly([-30, 2, -8, 26, 32, -24]), _col(Color("2ed47a")), 15)
			a.flush()
		"star":
			var m := _col(GOLD)
			a.solid(a.star(0, 4, 48, 22), m)
			a.detail(a.star(0, 4, 26, 12), m.lightened(0.4), 0.08)
			a.flush()
		"medal":
			var m := _col(GOLD)
			a.solid(a.poly([-22, -46, -6, -46, 6, -14, -10, -14]), _col(Color("4f9dff")), false)
			a.solid(a.poly([22, -46, 6, -46, -6, -14, 10, -14]), _col(RED), false)
			a.flush()
			a.solid(a.circle(0, 14, 32), m)
			a.detail(a.circle(0, 14, 23), m.darkened(0.2), 0.1)
			a.detail(a.star(0, 15, 17, 7.5), m.lightened(0.5), 0.05)
			a.flush()
		_:
			a.solid(a.circle(0, 0, 40), _col(STEEL))
			a.flush()
