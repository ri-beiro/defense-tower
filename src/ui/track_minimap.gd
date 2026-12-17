class_name TrackMinimap
extends Control
## Desenha o traçado (vista de cima) de um circuito a partir dos pontos de controle.

var pts := PackedVector2Array()
var color := Color("ff5a1f")
var width := 4.0


func setup(circuit_id: String, col := Color("ff5a1f")) -> TrackMinimap:
	color = col
	var t := DataDB.track(circuit_id)
	pts = PackedVector2Array()
	var n := 90
	for i in n + 1:
		var p3 := t.curve.sample_baked(t.length * float(i) / n)
		pts.append(Vector2(p3.x, p3.z))
	queue_redraw()
	return self


func _draw() -> void:
	if pts.size() < 2:
		return
	var mn := pts[0]
	var mx := pts[0]
	for q in pts:
		mn = mn.min(q)
		mx = mx.max(q)
	var ext := mx - mn
	var pad := 8.0
	var sc := minf((size.x - pad * 2) / maxf(ext.x, 1.0), (size.y - pad * 2) / maxf(ext.y, 1.0))
	var off := (size - ext * sc) * 0.5
	var out := PackedVector2Array()
	for q in pts:
		out.append(off + (q - mn) * sc)
	draw_polyline(out, Color(0, 0, 0, 0.5), width + 4.0, true)
	draw_polyline(out, color, width, true)
	draw_circle(out[0], width * 1.4, Color.WHITE)
