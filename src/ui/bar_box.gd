class_name BarBox
extends StyleBox
## Barras de progresso do jogo: trilho escuro afundado (fill = false) ou preenchimento em
## degradê com brilho e faixas diagonais (fill = true).

var col := Color.WHITE
var fill := false


static func make(c: Color, is_fill: bool) -> BarBox:
	var b := BarBox.new()
	b.col = c
	b.fill = is_fill
	for s in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		b.set_content_margin(s, 0.0)
	return b


func _grad(ci: RID, r: Rect2, c0: Color, c1: Color) -> void:
	var pts := SkinBox._rrect(r, r.size.y * 0.5, 6)
	var cols := PackedColorArray()
	for p in pts:
		cols.append(c0.lerp(c1, clampf((p.y - r.position.y) / maxf(r.size.y, 1.0), 0.0, 1.0)))
	SkinBox.fill_convex(ci, pts, cols)


func _draw(ci: RID, rect: Rect2) -> void:
	if rect.size.x < 1.0 or rect.size.y < 1.0:
		return
	if not fill:
		_grad(ci, rect.grow(1.5), Color(0, 0, 0.02, 0.55), Color(1, 1, 1, 0.14))
		_grad(ci, rect, col.darkened(0.55), col.darkened(0.2))
		return
	var r := rect
	r.size.x = maxf(r.size.x, minf(r.size.y, r.size.x))
	_grad(ci, r, col.lightened(0.28), col.darkened(0.16))
	if r.size.y >= 9.0 and r.size.x > r.size.y * 1.6:
		# brilho na metade de cima e ponta luminosa
		var g := Rect2(r.position + Vector2(r.size.y * 0.35, r.size.y * 0.14), Vector2(r.size.x - r.size.y * 0.7, r.size.y * 0.3))
		_grad(ci, g, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.12))
		var tip := Rect2(Vector2(r.end.x - r.size.y, r.position.y), Vector2(r.size.y, r.size.y))
		_grad(ci, tip, Color(1, 1, 1, 0.2), Color(1, 1, 1, 0.05))
