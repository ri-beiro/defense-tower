class_name ArtCard
extends Control
## Ilustração do circuito (assets/ui/cards) recortada em retângulo arredondado, com escurecimento
## vertical por vértice — uma só chamada de desenho, sem máscara.

var tex: Texture2D
var radius := 18.0
var top := Color.WHITE
var bottom := Color(0.25, 0.28, 0.45)
var focus_y := 0.35       ## 0..1: qual altura da arte fica no centro quando sobra


func setup(style: String, r := 18.0, open := true) -> ArtCard:
	var path := "res://assets/ui/cards/%s.png" % style
	tex = load(path) if ResourceLoader.exists(path) else load("res://assets/ui/cards/tecnico.png")
	radius = r
	if not open:
		top = Color(0.30, 0.33, 0.45)
		bottom = Color(0.09, 0.10, 0.17)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


func _draw() -> void:
	if tex == null or size.x < 4.0 or size.y < 4.0:
		return
	var pts := SkinBox._rrect(Rect2(Vector2.ZERO, size), radius, 8)
	var ts := tex.get_size()
	var sc := maxf(size.x / ts.x, size.y / ts.y)
	var vis := size / (ts * sc)               # fração visível da arte
	var o := Vector2((1.0 - vis.x) * 0.5, (1.0 - vis.y) * focus_y)
	var uv := PackedVector2Array()
	var cols := PackedColorArray()
	for q in pts:
		var k := q / size
		uv.append(o + k * vis)
		cols.append(top.lerp(bottom, smoothstep(0.25, 1.0, k.y)))
	draw_polygon(pts, cols, uv, tex)
