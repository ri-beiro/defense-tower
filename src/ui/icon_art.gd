class_name IconArt
extends RefCounted
## Arte vetorial dos ícones no estilo "adesivo" de jogo mobile: formas cheias com contorno escuro
## arredondado, gradiente vertical, brilho no topo e sombra projetada. Tudo desenhado em código
## (nítido em qualquer resolução, sem assets de terceiros).
##
## Uso: var a := IconArt.new(self, size); a.solid(...); a.detail(...); a.flush(); ...
## As coordenadas das formas são unidades de -50..50 (centro = 0,0; y para baixo).
## Cada flush() desenha um "grupo" (sombra → contorno → preenchimento → brilho → detalhes →
## linhas), então grupos posteriores ficam por cima dos anteriores.

const INK := Color(0.035, 0.04, 0.1)

var ci: CanvasItem
var c := Vector2.ZERO
var k := 1.0
var ow := 2.0
var shadow := true
var _solids: Array = []
var _details: Array = []
var _lines: Array = []


func _init(canvas: CanvasItem, size: Vector2, margin := 0.07) -> void:
	ci = canvas
	var s := minf(size.x, size.y)
	c = size * 0.5
	k = s * (1.0 - margin * 2.0) / 100.0
	ow = maxf(1.4, s * 0.042)


# ───────────────────────── formas (unidades → tela) ─────────────────────────

func pt(x: float, y: float) -> Vector2:
	return c + Vector2(x, y) * k


func poly(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, flat.size() - 1, 2):
		out.append(pt(flat[i], flat[i + 1]))
	return out


func circle(x: float, y: float, r: float, n := 32) -> PackedVector2Array:
	return ellipse(x, y, r, r, n)


func ellipse(x: float, y: float, rx: float, ry: float, n := 32, a0 := 0.0, a1 := TAU) -> PackedVector2Array:
	var out := PackedVector2Array()
	var full := absf(a1 - a0) >= TAU - 0.001
	var cnt := n if full else n + 1
	for i in cnt:
		var a := a0 + (a1 - a0) * float(i) / float(n)
		out.append(pt(x + cos(a) * rx, y + sin(a) * ry))
	return out


func rrect(x: float, y: float, w: float, h: float, rad: float, seg := 5) -> PackedVector2Array:
	var out := PackedVector2Array()
	rad = minf(rad, minf(w, h) * 0.5)
	var cs := [Vector2(x + w - rad, y + rad), Vector2(x + w - rad, y + h - rad), Vector2(x + rad, y + h - rad), Vector2(x + rad, y + rad)]
	for q in 4:
		for i in seg + 1:
			var a := -PI * 0.5 + (q + float(i) / seg) * PI * 0.5
			out.append(pt(cs[q].x + cos(a) * rad, cs[q].y + sin(a) * rad))
	return out


func star(x: float, y: float, ro: float, ri: float, n := 5, rot := -PI * 0.5) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n * 2:
		var r := ro if i % 2 == 0 else ri
		var a := rot + TAU * float(i) / float(n * 2)
		out.append(pt(x + cos(a) * r, y + sin(a) * r))
	return out


## Gira pontos (já em tela) em torno de um ponto em unidades.
func rotated(pts: PackedVector2Array, ang: float, px := 0.0, py := 0.0) -> PackedVector2Array:
	var pv := pt(px, py)
	var out := PackedVector2Array()
	for p in pts:
		out.append(pv + (p - pv).rotated(ang))
	return out


func moved(pts: PackedVector2Array, dx: float, dy: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var d := Vector2(dx, dy) * k
	for p in pts:
		out.append(p + d)
	return out


static func _largest(polys: Array) -> PackedVector2Array:
	var best := PackedVector2Array()
	var ba := -1.0
	for p in polys:
		var a := absf(_area(p))
		if a > ba:
			ba = a
			best = p
	return best


static func _area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		s += a.x * b.y - b.x * a.y
	return s * 0.5


static func union(a: PackedVector2Array, b: PackedVector2Array) -> PackedVector2Array:
	return _largest(Geometry2D.merge_polygons(a, b))


static func cut(a: PackedVector2Array, b: PackedVector2Array) -> PackedVector2Array:
	return _largest(Geometry2D.clip_polygons(a, b))


static func inter(a: PackedVector2Array, b: PackedVector2Array) -> Array:
	return Geometry2D.intersect_polygons(a, b)


# ───────────────────────── camadas ─────────────────────────

## Forma principal: recebe contorno, sombra, gradiente e brilho.
func solid(pts: PackedVector2Array, col: Color, gloss := true) -> void:
	if pts.size() >= 3:
		_solids.append([pts, col, gloss])


## Detalhe interno (sem contorno), com gradiente suave.
func detail(pts: PackedVector2Array, col: Color, grad := 0.14) -> void:
	if pts.size() >= 3:
		_details.append([pts, col, grad])


## Traço grosso com contorno (alças, mastros, setas curvas). Largura em unidades.
func line(pts: PackedVector2Array, col: Color, width: float) -> void:
	if pts.size() >= 2:
		_lines.append([pts, col, width * k])


func flush() -> void:
	if shadow:
		for s in _solids:
			for o in Geometry2D.offset_polygon(s[0], ow, Geometry2D.JOIN_ROUND):
				ci.draw_colored_polygon(moved(o, 0.0, ow * 1.15 / k), Color(INK, 0.4))
		for l in _lines:
			_poly_line(moved(l[0], 0.0, ow * 1.15 / k), Color(INK, 0.4), l[2] + ow * 2.0)
	for s in _solids:
		for o in Geometry2D.offset_polygon(s[0], ow, Geometry2D.JOIN_ROUND):
			ci.draw_colored_polygon(o, INK)
	for l in _lines:
		_poly_line(l[0], INK, l[2] + ow * 2.0)
	for s in _solids:
		_grad(s[0], s[1], 0.3, 0.24)
	for s in _solids:
		if s[2]:
			_gloss(s[0])
	for d in _details:
		_grad(d[0], d[1], d[2], d[2])
	for l in _lines:
		_poly_line(l[0], l[1], l[2], true)
	_solids.clear()
	_details.clear()
	_lines.clear()


func _poly_line(pts: PackedVector2Array, col: Color, w: float, shade := false) -> void:
	if shade:
		ci.draw_polyline(pts, col.darkened(0.12), w, true)
		ci.draw_polyline(moved(pts, 0.0, -w * 0.12 / k), col.lightened(0.12), w * 0.6, true)
	else:
		ci.draw_polyline(pts, col, w, true)
	ci.draw_circle(pts[0], w * 0.5, col.darkened(0.12) if shade else col)
	ci.draw_circle(pts[pts.size() - 1], w * 0.5, col.darkened(0.12) if shade else col)


func _grad(pts: PackedVector2Array, col: Color, up: float, down: float) -> void:
	var y0 := INF
	var y1 := -INF
	for p in pts:
		y0 = minf(y0, p.y)
		y1 = maxf(y1, p.y)
	var top := col.lightened(up)
	var bot := col.darkened(down)
	var cols := PackedColorArray()
	for p in pts:
		var t := (p.y - y0) / maxf(1.0, y1 - y0)
		cols.append(top.lerp(bot, t))
	if Geometry2D.triangulate_polygon(pts).is_empty():
		ci.draw_colored_polygon(pts, col)
	else:
		ci.draw_polygon(pts, cols)


## Brilho: a parte de cima da forma recebe um véu branco que some para baixo.
func _gloss(pts: PackedVector2Array) -> void:
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	var e := PackedVector2Array()
	var ec := Vector2(r.position.x + r.size.x * 0.46, r.position.y + r.size.y * 0.08)
	for i in 28:
		var a := TAU * i / 28.0
		e.append(ec + Vector2(cos(a) * r.size.x * 0.6, sin(a) * r.size.y * 0.42))
	for gv in inter(pts, e):
		var g: PackedVector2Array = gv
		if Geometry2D.is_polygon_clockwise(g) != Geometry2D.is_polygon_clockwise(pts):
			continue
		var gy0 := INF
		var gy1 := -INF
		for p: Vector2 in g:
			gy0 = minf(gy0, p.y)
			gy1 = maxf(gy1, p.y)
		var cols := PackedColorArray()
		for p: Vector2 in g:
			var t: float = (p.y - gy0) / maxf(1.0, gy1 - gy0)
			cols.append(Color(1, 1, 1, lerpf(0.42, 0.0, t)))
		if not Geometry2D.triangulate_polygon(g).is_empty():
			ci.draw_polygon(g, cols)


# ───────────────────────── paleta ─────────────────────────

## Tom escuro de detalhe para uma cor base.
static func deep(col: Color) -> Color:
	return col.darkened(0.42 if col.v > 0.6 else 0.3)
