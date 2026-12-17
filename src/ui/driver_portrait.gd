class_name DriverPortrait
extends Control
## Retrato desenhado do piloto: capacete com as cores da equipe, viseira, faixa com a cor da
## nação e moldura na cor da raridade. (Arte procedural original — sem assets de terceiros.)

var helmet := Color("f4c430")
var team := Color("d7261e")
var nation := Color("c8102e")
var rarity := Color("9aa3ad")
var initials := ""
var locked := false


func setup(d: Dictionary, is_locked := false) -> DriverPortrait:
	helmet = Color(d.get("helmet", "#f4c430"))
	team = Color(d.get("team_color", "#d7261e"))
	nation = Color(d.get("nation_color", "#c8102e"))
	rarity = DriverSystem.RARITY_COLORS.get(d.get("rarity", "comum"), Color.GRAY)
	var parts := String(d.get("name", "?")).split(" ")
	initials = (parts[0].substr(0, 1) + (parts[1].substr(0, 1) if parts.size() > 1 else "")).to_upper()
	locked = is_locked
	queue_redraw()
	return self


func _draw() -> void:
	var s := size
	var r := Rect2(Vector2.ZERO, s)
	draw_style_box(UI.box(Color("15161b"), 16, rarity, 3, 0), r)
	# fundo com gradiente simples (faixas)
	for i in 6:
		var t := float(i) / 6.0
		draw_rect(Rect2(4, 4 + t * (s.y - 8), s.x - 8, (s.y - 8) / 6.0 + 1), team.darkened(0.55 + t * 0.3) * Color(1, 1, 1, 0.9))
	var c := Vector2(s.x * 0.5, s.y * 0.56)
	var rad := minf(s.x, s.y) * 0.34
	# ombros / macacão
	# (recortado na moldura: nada desenhado fora do retângulo)
	var sc := Vector2(c.x, s.y + rad * 0.55)
	var body := PackedVector2Array()
	for i in 33:
		var a := PI + PI * float(i) / 32.0
		var pt := sc + Vector2.from_angle(a) * rad * 1.25
		body.append(Vector2(clampf(pt.x, 4.0, s.x - 4.0), minf(pt.y, s.y - 4.0)))
	body.append(Vector2(clampf(sc.x + rad * 1.25, 4.0, s.x - 4.0), s.y - 4.0))
	body.append(Vector2(clampf(sc.x - rad * 1.25, 4.0, s.x - 4.0), s.y - 4.0))
	draw_colored_polygon(body, team)
	draw_rect(Rect2(c.x - rad * 0.32, s.y - rad * 0.62, rad * 0.64, rad * 0.25), nation)
	# capacete
	draw_circle(c, rad, helmet)
	draw_circle(c + Vector2(-rad * 0.25, -rad * 0.3), rad * 0.42, helmet.lightened(0.35) * Color(1, 1, 1, 0.55))
	# faixa central
	draw_rect(Rect2(c.x - rad * 0.12, c.y - rad, rad * 0.24, rad * 1.1), team)
	# viseira
	var vis := PackedVector2Array([c + Vector2(-rad * 0.92, -rad * 0.05), c + Vector2(rad * 0.92, -rad * 0.05),
		c + Vector2(rad * 0.8, rad * 0.38), c + Vector2(-rad * 0.8, rad * 0.38)])
	draw_colored_polygon(vis, Color("101820"))
	draw_line(c + Vector2(-rad * 0.6, rad * 0.04), c + Vector2(rad * 0.2, rad * 0.04), Color(1, 1, 1, 0.35), 3.0)
	# queixeira
	draw_rect(Rect2(c.x - rad * 0.55, c.y + rad * 0.45, rad * 1.1, rad * 0.32), helmet.darkened(0.25))
	# iniciais
	var f := UI.font("Black")
	var fs := int(rad * 0.42)
	draw_string(f, Vector2(6, fs + 4), initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if locked:
		draw_rect(Rect2(3, 3, s.x - 6, s.y - 6), Color(0, 0, 0, 0.55))
		var lc := Vector2(s.x * 0.5, s.y * 0.5)
		draw_rect(Rect2(lc.x - 14, lc.y - 4, 28, 22), Color(1, 1, 1, 0.85))
		draw_arc(lc + Vector2(0, -4), 9, PI, TAU, 12, Color(1, 1, 1, 0.85), 4.0)
