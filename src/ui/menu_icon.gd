class_name MenuIcon
extends Control
## Ícones vetoriais simples do menu (desenhados em código): wrench, helmet, trophy, flag,
## target, map, gear, cup, lock.

var icon := "flag"
var color := Color.WHITE
var width := 3.5


func setup(i: String, c := Color.WHITE) -> MenuIcon:
	icon = i
	color = c
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	return self


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var r := s * 0.42
	var w := maxf(2.0, s * 0.085)
	match icon:
		"wrench":
			var a := c + Vector2(-r * 0.7, r * 0.7)
			var b := c + Vector2(r * 0.35, -r * 0.35)
			draw_line(a, b, color, w * 1.3, true)
			draw_arc(c + Vector2(r * 0.45, -r * 0.45), r * 0.42, PI * 0.95, PI * 2.55, 16, color, w, true)
		"helmet":
			draw_arc(c + Vector2(0, r * 0.15), r * 0.82, PI, TAU, 20, color, w, true)
			draw_line(c + Vector2(-r * 0.82, r * 0.15), c + Vector2(r * 0.82, r * 0.15), color, w, true)
			draw_line(c + Vector2(-r * 0.1, -r * 0.2), c + Vector2(r * 0.82, -r * 0.2), color, w, true)
			draw_line(c + Vector2(-r * 0.82, r * 0.15), c + Vector2(-r * 0.82, r * 0.55), color, w, true)
			draw_line(c + Vector2(-r * 0.82, r * 0.55), c + Vector2(r * 0.4, r * 0.55), color, w, true)
		"trophy", "cup":
			draw_arc(c + Vector2(0, -r * 0.25), r * 0.55, 0, PI, 16, color, w, true)
			draw_line(c + Vector2(-r * 0.55, -r * 0.25), c + Vector2(-r * 0.55, -r * 0.7), color, w, true)
			draw_line(c + Vector2(r * 0.55, -r * 0.25), c + Vector2(r * 0.55, -r * 0.7), color, w, true)
			draw_line(c + Vector2(-r * 0.62, -r * 0.7), c + Vector2(r * 0.62, -r * 0.7), color, w, true)
			draw_line(c + Vector2(0, r * 0.3), c + Vector2(0, r * 0.65), color, w, true)
			draw_line(c + Vector2(-r * 0.4, r * 0.7), c + Vector2(r * 0.4, r * 0.7), color, w, true)
			draw_arc(c + Vector2(-r * 0.7, -r * 0.4), r * 0.22, PI * 0.5, PI * 1.5, 10, color, w * 0.8, true)
			draw_arc(c + Vector2(r * 0.7, -r * 0.4), r * 0.22, -PI * 0.5, PI * 0.5, 10, color, w * 0.8, true)
		"flag":
			draw_line(c + Vector2(-r * 0.6, r * 0.85), c + Vector2(-r * 0.6, -r * 0.85), color, w, true)
			var pts := PackedVector2Array([c + Vector2(-r * 0.6, -r * 0.8), c + Vector2(r * 0.7, -r * 0.55), c + Vector2(-r * 0.6, -r * 0.05)])
			pts.append(pts[0])
			draw_polyline(pts, color, w, true)
		"target":
			draw_arc(c, r * 0.85, 0, TAU, 28, color, w, true)
			draw_arc(c, r * 0.45, 0, TAU, 20, color, w, true)
			draw_circle(c, r * 0.12, color)
		"map":
			var pts := PackedVector2Array([c + Vector2(-r * 0.85, -r * 0.6), c + Vector2(-r * 0.3, -r * 0.8), c + Vector2(r * 0.3, -r * 0.6),
				c + Vector2(r * 0.85, -r * 0.8), c + Vector2(r * 0.85, r * 0.6), c + Vector2(r * 0.3, r * 0.8), c + Vector2(-r * 0.3, r * 0.6),
				c + Vector2(-r * 0.85, r * 0.8)])
			pts.append(pts[0])
			draw_polyline(pts, color, w, true)
			draw_line(c + Vector2(-r * 0.3, -r * 0.8), c + Vector2(-r * 0.3, r * 0.6), color, w * 0.8, true)
			draw_line(c + Vector2(r * 0.3, -r * 0.6), c + Vector2(r * 0.3, r * 0.8), color, w * 0.8, true)
		"gear":
			for i in 8:
				var a := TAU * i / 8.0
				draw_line(c + Vector2.from_angle(a) * r * 0.55, c + Vector2.from_angle(a) * r * 0.95, color, w * 1.6, true)
			draw_circle(c, r * 0.62, color)
			draw_circle(c, r * 0.28, Color(0.08, 0.12, 0.22))
		"thruster":
			# bocal com chama
			var body := PackedVector2Array([c + Vector2(-r * 0.45, -r * 0.85), c + Vector2(r * 0.45, -r * 0.85),
				c + Vector2(r * 0.45, -r * 0.05), c + Vector2(r * 0.7, r * 0.3), c + Vector2(-r * 0.7, r * 0.3), c + Vector2(-r * 0.45, -r * 0.05)])
			body.append(body[0])
			draw_polyline(body, color, w, true)
			draw_line(c + Vector2(-r * 0.45, -r * 0.45), c + Vector2(r * 0.45, -r * 0.45), color, w * 0.8, true)
			var fl := PackedVector2Array([c + Vector2(-r * 0.45, r * 0.45), c + Vector2(0, r * 0.98), c + Vector2(r * 0.45, r * 0.45)])
			draw_polyline(fl, color, w, true)
			draw_line(c + Vector2(0, r * 0.45), c + Vector2(0, r * 0.72), color, w * 0.8, true)
		"hull":
			# casco visto de cima com cabine
			var pts := PackedVector2Array()
			for i in 25:
				var a := TAU * i / 24.0
				pts.append(c + Vector2(cos(a) * r * 0.48, sin(a) * r * 0.92 + (r * 0.1 if sin(a) > 0 else 0.0)))
			draw_polyline(pts, color, w, true)
			draw_arc(c + Vector2(0, -r * 0.3), r * 0.24, 0, TAU, 16, color, w * 0.8, true)
			draw_line(c + Vector2(0, r * 0.15), c + Vector2(0, r * 0.75), color, w * 0.8, true)
		"wings":
			var pts := PackedVector2Array([c + Vector2(0, -r * 0.8), c + Vector2(r * 0.95, r * 0.45), c + Vector2(r * 0.85, r * 0.65),
				c + Vector2(0, r * 0.3), c + Vector2(-r * 0.85, r * 0.65), c + Vector2(-r * 0.95, r * 0.45)])
			pts.append(pts[0])
			draw_polyline(pts, color, w, true)
			draw_line(c + Vector2(0, -r * 0.55), c + Vector2(0, r * 0.3), color, w * 0.8, true)
		"shield":
			var pts := PackedVector2Array([c + Vector2(0, -r * 0.9), c + Vector2(r * 0.75, -r * 0.6), c + Vector2(r * 0.68, r * 0.1),
				c + Vector2(0, r * 0.92), c + Vector2(-r * 0.68, r * 0.1), c + Vector2(-r * 0.75, -r * 0.6)])
			pts.append(pts[0])
			draw_polyline(pts, color, w, true)
			draw_arc(c + Vector2(0, -r * 0.05), r * 0.3, 0, TAU, 16, color, w * 0.8, true)
		"reactor":
			draw_arc(c, r * 0.85, 0, TAU, 28, color, w, true)
			var bolt := PackedVector2Array([c + Vector2(r * 0.12, -r * 0.6), c + Vector2(-r * 0.28, r * 0.06), c + Vector2(r * 0.05, r * 0.06),
				c + Vector2(-r * 0.12, r * 0.6), c + Vector2(r * 0.3, -r * 0.08), c + Vector2(-r * 0.02, -r * 0.08)])
			bolt.append(bolt[0])
			draw_colored_polygon(bolt, color)
		"lock":
			draw_rect(Rect2(c + Vector2(-r * 0.6, -r * 0.1), Vector2(r * 1.2, r * 0.9)), color)
			draw_arc(c + Vector2(0, -r * 0.15), r * 0.38, PI, TAU, 12, color, w, true)
