class_name CurrencyIcon
extends Control
## Ícones das moedas: renders 3D premium (assets/icons/premium/cur_*.png) — moeda de ouro com
## foguete, diamante lapidado, peça de quebra-cabeça (fragmentos), lingotes (materiais) e
## medalhão com capacete (tokens). Fluent/IconArt ficam como reserva.

var kind := "credits"


const IMG := {"credits": "coin", "fragments": "puzzle_piece", "materials": "nut_and_bolt", "tokens": "glowing_star", "diamonds": "gem_stone"}


func _draw() -> void:
	# ícone premium renderizado em 3D (moeda, diamante, quebra-cabeça, lingotes, medalhão)
	var pt := MenuIcon.game_image("cur_" + kind)
	if pt:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var ps := minf(size.x, size.y) * 1.18
		draw_texture_rect(pt, Rect2((size - Vector2(ps, ps)) * 0.5, Vector2(ps, ps)), false)
		return
	var t := MenuIcon.image(IMG.get(kind, ""))
	if t:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var s := minf(size.x, size.y) * 1.08
		draw_texture_rect(t, Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s)), false)
		return
	var a := IconArt.new(self, size, 0.04)
	var col: Color = Economy.COLORS.get(kind, Color.WHITE)
	match kind:
		"credits":
			a.solid(a.circle(0, 0, 47), col.darkened(0.12))
			a.detail(a.circle(0, 0, 37), col.darkened(0.3), 0.12)
			a.detail(a.circle(0, 1, 33), col, 0.18)
			a.detail(a.star(0, 2, 22, 9.5), col.lightened(0.55), 0.06)
			a.flush()
		"fragments", "diamonds":
			var gem := a.poly([0, -48, 37, -16, 30, 26, 0, 48, -30, 26, -37, -16])
			a.solid(gem, col, false)
			a.detail(a.poly([0, -48, 37, -16, 0, -4]), col.lightened(0.45), 0.0)
			a.detail(a.poly([0, -48, 0, -4, -37, -16]), col.lightened(0.2), 0.0)
			a.detail(a.poly([37, -16, 30, 26, 0, -4]), col.darkened(0.18), 0.0)
			a.detail(a.poly([30, 26, 0, 48, 0, -4]), col.darkened(0.32), 0.0)
			a.detail(a.poly([0, 48, -30, 26, 0, -4]), col.darkened(0.12), 0.0)
			a.detail(a.poly([-30, 26, -37, -16, 0, -4]), col.lightened(0.05), 0.0)
			a.detail(a.poly([-10, -34, -2, -40, -16, -18]), Color(1, 1, 1, 0.7), 0.0)
			a.flush()
		"materials":
			var hex := PackedVector2Array()
			for i in 6:
				var ang := TAU * i / 6.0 + PI / 6.0
				hex.append(a.pt(cos(ang) * 47.0, sin(ang) * 47.0))
			a.solid(hex, col)
			var inner := PackedVector2Array()
			for i in 6:
				var ang := TAU * i / 6.0 + PI / 6.0
				inner.append(a.pt(cos(ang) * 32.0, sin(ang) * 32.0))
			a.detail(inner, col.darkened(0.22), 0.1)
			a.detail(a.circle(0, 0, 15, 20), IconArt.INK.lightened(0.15), 0.1)
			a.detail(a.ellipse(-3, -4, 8, 5, 12), Color(1, 1, 1, 0.25), 0.0)
			a.flush()
		"tokens":
			a.solid(a.star(0, 3, 50, 24), col)
			a.detail(a.star(0, 3, 30, 14), col.lightened(0.45), 0.1)
			a.flush()
		_:
			a.solid(a.circle(0, 0, 45), col)
			a.flush()
