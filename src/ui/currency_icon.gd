class_name CurrencyIcon
extends Control
## Ícones das três moedas: renders 3D premium (assets/icons/premium/cur_*.png) — moeda de ouro
## com foguete (Moedas), peça de quebra-cabeça laranja com capacete (Peças de piloto, chave
## "tokens") e diamante lapidado (Diamantes). Fluent/IconArt ficam como reserva.

var kind := "credits"


const IMG := {"credits": "coin", "tokens": "puzzle_piece", "diamonds": "gem_stone"}


func _draw() -> void:
	# ícone premium renderizado em 3D (moeda, peça de piloto, diamante)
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
		"diamonds":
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
		_:
			a.solid(a.circle(0, 0, 45), col)
			a.flush()
