class_name TierBadge
extends Control
## Emblema hexagonal da liga (cor do metal da divisão) com divisa.

const COLORS := {"bronze": Color("cd7f45"), "prata": Color("c3cbd6"), "ouro": Color("ffc83d"), "platina": Color("7fe3d6"),
	"diamante": Color("6fb6ff"), "elite": Color("ff7a3d"), "campeao": Color("ff3d5a")}

var tier := "bronze"


func setup(t: String) -> TierBadge:
	tier = t
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	return self


func _hex(c: Vector2, r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 6:
		p.append(c + Vector2.from_angle(TAU * i / 6.0 - PI / 2.0) * r)
	return p


func _draw() -> void:
	var col: Color = COLORS.get(tier, Color("cd7f45"))
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.48
	draw_colored_polygon(_hex(c, r), col.darkened(0.45))
	draw_colored_polygon(_hex(c, r * 0.86), col)
	draw_colored_polygon(_hex(c + Vector2(0, -r * 0.08), r * 0.66), col.lightened(0.25))
	draw_colored_polygon(_hex(c, r * 0.6), col.darkened(0.1))
	# divisa
	var w := r * 0.5
	var pts := PackedVector2Array([c + Vector2(-w, r * 0.22), c + Vector2(0, -r * 0.25), c + Vector2(w, r * 0.22),
		c + Vector2(w * 0.6, r * 0.38), c + Vector2(0, 0.0), c + Vector2(-w * 0.6, r * 0.38)])
	draw_colored_polygon(pts, col.lightened(0.55))
