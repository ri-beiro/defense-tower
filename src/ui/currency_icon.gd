class_name CurrencyIcon
extends Control
## Ícones vetoriais das moedas desenhados em código (nítidos em qualquer resolução).

var kind := "credits"


func _draw() -> void:
	var s := size
	var c := s * 0.5
	var r := minf(s.x, s.y) * 0.5
	var col: Color = Economy.COLORS.get(kind, Color.WHITE)
	match kind:
		"credits":
			draw_circle(c, r, col.darkened(0.35))
			draw_circle(c, r * 0.82, col)
			draw_rect(Rect2(c - Vector2(r * 0.12, r * 0.45), Vector2(r * 0.24, r * 0.9)), col.darkened(0.45))
		"fragments":
			var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.8, -r * 0.1), c + Vector2(r * 0.35, r), c + Vector2(-r * 0.6, r * 0.6), c + Vector2(-r * 0.85, -r * 0.3)])
			draw_colored_polygon(pts, col)
			draw_line(c + Vector2(0, -r), c + Vector2(r * 0.35, r), col.lightened(0.5), 2.0)
		"materials":
			var hex := PackedVector2Array()
			for i in 6:
				hex.append(c + Vector2.from_angle(TAU * i / 6.0 + PI / 6.0) * r)
			draw_colored_polygon(hex, col)
			draw_circle(c, r * 0.35, col.darkened(0.4))
		"tokens":
			var star := PackedVector2Array()
			for i in 10:
				var rr := r if i % 2 == 0 else r * 0.45
				star.append(c + Vector2.from_angle(TAU * i / 10.0 - PI / 2.0) * rr)
			draw_colored_polygon(star, col)
		_:
			draw_circle(c, r, col)
