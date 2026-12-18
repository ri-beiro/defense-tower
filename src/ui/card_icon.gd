class_name CardIcon
extends Control
## Ícones das cartas desenhados em código (sem assets de terceiros).

var icon := "bolt"
var color := Color.WHITE


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.42
	var w := maxf(2.0, r * 0.14)
	match icon:
		"road":
			# reta: pista em perspectiva + seta de velocidade
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.25, -r), c + Vector2(r * 0.25, -r), c + Vector2(r * 0.85, r), c + Vector2(-r * 0.85, r)]), color.darkened(0.45))
			for i in 3:
				var y := -r * 0.75 + i * r * 0.62
				draw_line(c + Vector2(0, y), c + Vector2(0, y + r * 0.32), color, w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55, -r * 0.05), c + Vector2(0, -r * 0.6), c + Vector2(r * 0.55, -r * 0.05), c + Vector2(r * 0.3, -r * 0.05), c + Vector2(0, -r * 0.33), c + Vector2(-r * 0.3, -r * 0.05)]), color)
		"curve":
			# curva: arco com seta + "giroscópio"
			draw_arc(c + Vector2(r * 0.35, r * 0.35), r * 0.95, PI, PI * 1.5, 20, color, w * 1.6)
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.3, -r * 0.95), c + Vector2(r * 0.75, -r * 0.6), c + Vector2(r * 0.3, -r * 0.25)]), color)
			draw_arc(c + Vector2(r * 0.1, r * 0.2), r * 0.32, 0, TAU, 20, color, w * 0.8)
		"flame":
			# saída de curva: chama com setas
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.55, -r * 0.1), c + Vector2(r * 0.45, r * 0.6), c + Vector2(0, r), c + Vector2(-r * 0.45, r * 0.6), c + Vector2(-r * 0.55, -r * 0.1), c + Vector2(-r * 0.15, r * 0.05)]), color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.2), c + Vector2(r * 0.25, r * 0.35), c + Vector2(0, r * 0.7), c + Vector2(-r * 0.25, r * 0.35)]), color.lightened(0.5))
		"rocket":
			# míssil inclinado com aletas e fogo
			var dirv := Vector2(1, -1).normalized()
			var nrm := Vector2(dirv.y, -dirv.x)
			var tip := c + dirv * r
			var tail := c - dirv * r * 0.6
			draw_colored_polygon(PackedVector2Array([tip, c + dirv * r * 0.55 + nrm * r * 0.24, tail + nrm * r * 0.24, tail - nrm * r * 0.24, c + dirv * r * 0.55 - nrm * r * 0.24]), color)
			draw_colored_polygon(PackedVector2Array([tail + nrm * r * 0.24, tail + nrm * r * 0.55 - dirv * r * 0.2, tail + dirv * r * 0.25 + nrm * r * 0.24]), color.darkened(0.25))
			draw_colored_polygon(PackedVector2Array([tail - nrm * r * 0.24, tail - nrm * r * 0.55 - dirv * r * 0.2, tail + dirv * r * 0.25 - nrm * r * 0.24]), color.darkened(0.25))
			draw_colored_polygon(PackedVector2Array([tail + nrm * r * 0.16, tail - dirv * r * 0.45, tail - nrm * r * 0.16]), Color(1.0, 0.7, 0.2))
		"overtake":
			# impulso de ultrapassagem: duas setas, uma passando a outra
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.75, r * 0.95), c + Vector2(-r * 0.75, r * 0.1), c + Vector2(-r * 0.4, r * 0.1), c + Vector2(-r * 0.4, r * 0.95)]), color.darkened(0.45))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.95, r * 0.15), c + Vector2(-r * 0.575, -r * 0.3), c + Vector2(-r * 0.2, r * 0.15)]), color.darkened(0.45))
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.1, r * 0.95), c + Vector2(r * 0.1, -r * 0.2), c + Vector2(r * 0.55, -r * 0.2), c + Vector2(r * 0.55, r * 0.95)]), color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.15, -r * 0.15), c + Vector2(r * 0.325, -r), c + Vector2(r * 0.8, -r * 0.15)]), color)
		"bolt", "bolt2", "bolt3":
			var n := 1 if icon == "bolt" else (2 if icon == "bolt2" else 3)
			for i in n:
				var o := Vector2((i - (n - 1) * 0.5) * r * 0.55, 0)
				var s := r * (1.0 if n == 1 else 0.75)
				draw_colored_polygon(PackedVector2Array([c + o + Vector2(s * 0.15, -s), c + o + Vector2(-s * 0.45, s * 0.1), c + o + Vector2(-s * 0.02, s * 0.1), c + o + Vector2(-s * 0.2, s), c + o + Vector2(s * 0.45, -s * 0.15), c + o + Vector2(s * 0.02, -s * 0.15)]), color)
		"flame", "rocket":
			draw_circle(c + Vector2(0, r * 0.25), r * 0.55, color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55, r * 0.2), c + Vector2(0, -r), c + Vector2(r * 0.55, r * 0.2)]), color)
			draw_circle(c + Vector2(0, r * 0.35), r * 0.25, color.darkened(0.5))
		"gauge":
			draw_arc(c + Vector2(0, r * 0.2), r, PI, TAU, 24, color, w)
			draw_line(c + Vector2(0, r * 0.2), c + Vector2(r * 0.65, -r * 0.45), color, w)
			draw_circle(c + Vector2(0, r * 0.2), w, color)
		"arrow", "overtake", "road", "line", "curve":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.8, 0), c + Vector2(r * 0.3, 0), c + Vector2(r * 0.3, r), c + Vector2(-r * 0.3, r), c + Vector2(-r * 0.3, 0), c + Vector2(-r * 0.8, 0)]), color)
			if icon == "overtake":
				draw_line(c + Vector2(-r, r * 0.2), c + Vector2(-r * 0.5, -r * 0.6), color, w)
		"refresh", "medkit", "heart":
			if icon == "heart":
				draw_circle(c + Vector2(-r * 0.4, -r * 0.2), r * 0.45, color)
				draw_circle(c + Vector2(r * 0.4, -r * 0.2), r * 0.45, color)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.85, -r * 0.05), c + Vector2(r * 0.85, -r * 0.05), c + Vector2(0, r * 0.95)]), color)
			else:
				draw_rect(Rect2(c - Vector2(r * 0.25, r * 0.8), Vector2(r * 0.5, r * 1.6)), color)
				draw_rect(Rect2(c - Vector2(r * 0.8, r * 0.25), Vector2(r * 1.6, r * 0.5)), color)
		"shield", "armor", "bumper", "gyro", "reflect", "wall":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.8), c + Vector2(r * 0.8, -r * 0.8), c + Vector2(r * 0.8, 0), c + Vector2(0, r), c + Vector2(-r * 0.8, 0)]), color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.55), c + Vector2(r * 0.5, -r * 0.55), c + Vector2(r * 0.5, -r * 0.05), c + Vector2(0, r * 0.6), c + Vector2(-r * 0.5, -r * 0.05)]), color.darkened(0.35))
			if icon == "wall":
				draw_line(c + Vector2(-r * 0.5, -r * 0.2), c + Vector2(r * 0.5, -r * 0.2), color, w)
		"swap":
			draw_line(c + Vector2(-r, -r * 0.3), c + Vector2(r, -r * 0.3), color, w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(r, -r * 0.65), c + Vector2(r * 1.0, r * 0.05), c + Vector2(r * 1.35, -r * 0.3)]), color)
			draw_line(c + Vector2(-r, r * 0.4), c + Vector2(r, r * 0.4), color, w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r, r * 0.05), c + Vector2(-r, r * 0.75), c + Vector2(-r * 1.35, r * 0.4)]), color)
		"wind", "wing", "trail":
			for i in 3:
				draw_arc(c + Vector2(-r * 0.2, (i - 1) * r * 0.5), r * 0.7, -PI * 0.9, -PI * 0.1, 12, color, w)
		"eye":
			draw_arc(c, r, PI * 0.15, PI * 0.85, 16, color, w)
			draw_arc(c, r, -PI * 0.85, -PI * 0.15, 16, color, w)
			draw_circle(c, r * 0.35, color)
		"emp", "wave", "spiral", "pressure":
			for i in 3:
				draw_arc(c, r * (0.35 + i * 0.3), 0, TAU, 24, color, w * 0.8)
			draw_circle(c, r * 0.15, color)
		"lock":
			draw_rect(Rect2(c - Vector2(r * 0.7, r * 0.1), Vector2(r * 1.4, r * 1.0)), color)
			draw_arc(c + Vector2(0, -r * 0.1), r * 0.45, PI, TAU, 16, color, w)
		"magnet":
			draw_arc(c, r * 0.7, 0, PI, 16, color, w * 2.2)
			draw_rect(Rect2(c + Vector2(-r * 0.9, -r * 0.8), Vector2(r * 0.4, r * 0.8)), color)
			draw_rect(Rect2(c + Vector2(r * 0.5, -r * 0.8), Vector2(r * 0.4, r * 0.8)), color)
		"x", "combo":
			draw_line(c + Vector2(-r * 0.7, -r * 0.7), c + Vector2(r * 0.7, r * 0.7), color, w * 1.6)
			draw_line(c + Vector2(r * 0.7, -r * 0.7), c + Vector2(-r * 0.7, r * 0.7), color, w * 1.6)
			if icon == "combo":
				draw_arc(c, r, 0, TAU, 24, color, w)
		_:
			draw_circle(c, r * 0.7, color)
