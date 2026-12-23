class_name RaceDash
extends Control
## Painel de bordo horizontal (rodapé da corrida), no espírito dos painéis de corrida
## retrô: velocidade digital grande à esquerda, rampa de segmentos de velocidade e a
## barra de carga da largada só durante a contagem (faixa verde = soltar). Depois da
## largada o painel mostra apenas o velocímetro (rampa maior com escala).
## Tudo desenhado em _draw (um nó só, barato no celular).

const SEGS := 28
const CELLS := 14
const NEON := Color("35e0ff")
const HOT := Color("ff8a1f")

var kmh := 0
var max_kmh := 200.0          ## velocidade que acende a rampa inteira (escala)
var ratio := 0.0              ## velocidade / velocidade máxima (0..1.1)
var countdown := false
var charge := 0.0
var window := Vector2(0.72, 0.9)
var overheat := false
var boost := 0.0              ## 0..1: quanto resta do turbo ativo
var boost_label := "TURBO"    ## origem do turbo ativo (largada, placa, saída...)
var _t := 0.0
var _shown_ratio := 0.0
var _boost_glow := 0.0
var _kick := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func kick() -> void:
	_kick = 1.0


func _process(delta: float) -> void:
	_t += delta
	_shown_ratio = lerpf(_shown_ratio, clampf(ratio, 0.0, 1.1), minf(1.0, delta * 10.0))
	_boost_glow = lerpf(_boost_glow, 1.0 if boost > 0.01 and not countdown else 0.0, minf(1.0, delta * 6.0))
	_kick = maxf(0.0, _kick - delta * 2.5)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var f := UI.font("Black")
	var warm := _boost_glow
	# ── console: trapézio com topo chanfrado ──
	var top := 22.0
	var shape := PackedVector2Array([Vector2(0, h), Vector2(0, top + 30), Vector2(30, top), Vector2(w - 30, top), Vector2(w, top + 30), Vector2(w, h)])
	var c_top := Color(0.05, 0.08, 0.2, 0.9)
	var c_bot := Color(0.01, 0.02, 0.07, 0.96)
	draw_polygon(shape, PackedColorArray([c_bot, c_top, c_top, c_top, c_top, c_bot]))
	draw_rect(Rect2(0, h - 0.5, w, 130), c_bot)       # atrás da barra de gestos
	var rim := NEON.lerp(HOT, warm)
	var pulse := 0.65 + 0.35 * sin(_t * 9.0) * warm
	var rim_line := PackedVector2Array([Vector2(0, top + 30), Vector2(30, top), Vector2(w - 30, top), Vector2(w, top + 30)])
	draw_polyline(rim_line, Color(rim.r, rim.g, rim.b, 0.25 * pulse), 10.0, true)
	draw_polyline(rim_line, Color(rim.r, rim.g, rim.b, 0.95 * pulse), 3.0, true)
	# divisória entre o mostrador digital e as barras
	var split := 232.0
	draw_line(Vector2(split, top + 22), Vector2(split, h - 18), Color(1, 1, 1, 0.1), 2.0)
	# ── velocidade digital (com "888" apagado atrás, estilo LCD) ──
	var shake := Vector2(sin(_t * 60.0), cos(_t * 53.0)) * 3.0 * _kick
	var big := 86
	var base := Vector2(split - 22, top + 104) + shake
	var ghost_w := f.get_string_size("888", HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	draw_string(f, base - Vector2(ghost_w, 0), "888", HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(0.5, 0.7, 1.0, 0.07))
	var s := str(kmh)
	var sw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var dig := Color.WHITE.lerp(Color("ffd27a"), warm)
	draw_string_outline(f, base - Vector2(sw, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 10, Color(0.02, 0.04, 0.12, 0.9))
	draw_string(f, base - Vector2(sw, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, big, dig)
	var fb := UI.font("Bold")
	draw_string(fb, Vector2(split - 22 - f.get_string_size("KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, top + 134), "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.7, 0.85, 1.0, 0.8))
	# ── rampa de segmentos de velocidade ──
	var x0 := split + 22.0
	var x1 := w - 24.0
	var seg_w := (x1 - x0) / SEGS
	var big_ramp := not countdown
	var bottom := top + (118.0 if big_ramp else 76.0)
	var h_min := 18.0 if big_ramp else 12.0
	var h_max := 72.0 if big_ramp else 40.0
	var lit := int(round(clampf(_shown_ratio / 1.1, 0.0, 1.0) * SEGS))
	draw_string(fb, Vector2(x0, top + 26), "VELOCIDADE", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.7, 0.85, 1.0, 0.6))
	for i in SEGS:
		var t := float(i) / (SEGS - 1)
		var sh := lerpf(h_min, h_max, pow(t, 0.8))
		var sx := x0 + i * seg_w
		var skew := 5.0
		var quad := PackedVector2Array([Vector2(sx + skew, bottom - sh), Vector2(sx + seg_w - 3 + skew, bottom - sh),
			Vector2(sx + seg_w - 3, bottom), Vector2(sx, bottom)])
		var col := _seg_color(t)
		if i < lit:
			var hl := 1.0 if i == lit - 1 else 0.85
			draw_colored_polygon(quad, Color(col.r * hl + (1.0 - hl) * 0.1, col.g * hl, col.b * hl, 1.0))
			# brilho na ponta
			draw_line(quad[0], quad[1], col.lightened(0.5), 2.0, true)
		else:
			draw_colored_polygon(quad, Color(col.r, col.g, col.b, 0.13))
	if big_ramp:
		# escala em km/h sob a rampa
		var step := 50.0
		var v := 0.0
		while v <= max_kmh + 0.1:
			var tx := x0 + (x1 - x0) * v / max_kmh
			draw_line(Vector2(tx, bottom + 4), Vector2(tx, bottom + 10), Color(1, 1, 1, 0.4), 2.0)
			var lbl := str(int(v))
			var lw := fb.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string(fb, Vector2(clampf(tx - lw * 0.5, x0, x1 - lw), bottom + 28), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.7, 0.85, 1.0, 0.6))
			v += step
		return
	# ── carga da largada (só na contagem) ──
	var ty := top + 96.0
	var th := 30.0
	_draw_turbo(Rect2(x0, ty, x1 - x0, th), f)


func _draw_turbo(r: Rect2, f: Font) -> void:
	var fb := UI.font("Black")
	# rótulo com chama (ícone pronto)
	var icon := MenuIcon.image("fire")
	var lab_w := 124.0
	var in_win := countdown and not overheat and charge >= window.x and charge <= window.y
	var label := "TURBO"
	var lcol := Color(1, 1, 1, 0.85)
	if countdown:
		if overheat:
			label = "QUENTE!"
			lcol = Color("ff5050")
		elif in_win:
			label = "SOLTE!"
			lcol = UI.GREEN.lerp(Color.WHITE, 0.5 + 0.5 * sin(_t * 18.0))
		else:
			label = "SEGURE"
	elif _boost_glow > 0.05:
		lcol = Color("ffd27a").lerp(Color.WHITE, 0.5 + 0.5 * sin(_t * 14.0))
	if icon:
		var isz := r.size.y + 8.0
		var ip := Vector2(r.position.x - 4, r.position.y - 4)
		var a := 0.45 + 0.55 * maxf(_boost_glow, 1.0 if countdown and charge > 0.05 else 0.0)
		draw_texture_rect(icon, Rect2(ip, Vector2(isz, isz)), false, Color(1, 1, 1, a))
	draw_string(fb, Vector2(r.position.x + r.size.y + 6, r.position.y + r.size.y * 0.74), label, HORIZONTAL_ALIGNMENT_LEFT, lab_w - r.size.y - 10, 18, lcol)
	var bar := Rect2(r.position + Vector2(lab_w, 0), Vector2(r.size.x - lab_w, r.size.y))
	# fundo da barra (cápsula)
	draw_style_box(_cap(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.18)), bar.grow(3))
	var cell_w := bar.size.x / CELLS
	var fill := charge if countdown else boost
	for i in CELLS:
		var t0 := float(i) / CELLS
		var t1 := float(i + 1) / CELLS
		var cr := Rect2(bar.position + Vector2(i * cell_w + 2, 3), Vector2(cell_w - 4, bar.size.y - 6))
		var col: Color
		if countdown:
			if t0 >= 0.97 - 1.0 / CELLS:
				col = Color("ff3b3b")
			elif t1 > window.x and t0 < window.y:
				col = UI.GREEN
			else:
				col = HOT.lerp(UI.YELLOW, t0)
		else:
			col = HOT.lerp(UI.YELLOW, t0)
		var amt := clampf((fill - t0) / (t1 - t0), 0.0, 1.0)
		draw_rect(cr, Color(col.r, col.g, col.b, 0.14))
		if amt > 0.0:
			var fr := Rect2(cr.position, Vector2(cr.size.x * amt, cr.size.y))
			var c2 := Color("ff3b3b") if overheat and countdown else col
			if not countdown:
				# energia correndo pelas células enquanto o turbo está ativo
				var wave := 0.75 + 0.25 * sin(_t * 16.0 - i * 0.9)
				c2 = Color(c2.r * wave + 0.25 * (1.0 - wave), c2.g * wave, c2.b * wave)
			draw_rect(fr, c2)
			draw_rect(Rect2(fr.position, Vector2(fr.size.x, fr.size.y * 0.35)), Color(1, 1, 1, 0.25))
	if countdown:
		# colchetes da faixa verde + ponteiro da carga
		var gx0 := bar.position.x + bar.size.x * window.x
		var gx1 := bar.position.x + bar.size.x * window.y
		var gl := Color(UI.GREEN.r, UI.GREEN.g, UI.GREEN.b, 0.9 if in_win else 0.55)
		draw_rect(Rect2(Vector2(gx0, bar.position.y - 6), Vector2(gx1 - gx0, bar.size.y + 12)), gl, false, 3.0)
		var px := bar.position.x + bar.size.x * clampf(charge, 0.0, 1.0)
		var tri := PackedVector2Array([Vector2(px - 9, bar.position.y - 14), Vector2(px + 9, bar.position.y - 14), Vector2(px, bar.position.y - 2)])
		draw_colored_polygon(tri, Color.WHITE)
		if in_win:
			draw_style_box(_cap(Color(0, 0, 0, 0), Color(UI.GREEN.r, UI.GREEN.g, UI.GREEN.b, 0.5 + 0.5 * sin(_t * 18.0)), 4), bar.grow(6))
	elif _boost_glow > 0.05:
		draw_style_box(_cap(Color(0, 0, 0, 0), Color(HOT.r, HOT.g, HOT.b, 0.6 * _boost_glow), 3), bar.grow(6))


func _cap(bg: Color, border: Color, bw := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(10)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.anti_aliasing = true
	return sb


static func _seg_color(t: float) -> Color:
	if t < 0.55:
		return Color("2ed47a").lerp(Color("c6f03a"), t / 0.55)
	if t < 0.8:
		return Color("c6f03a").lerp(Color("ffc233"), (t - 0.55) / 0.25)
	return Color("ff9a1f").lerp(Color("ff3b4e"), (t - 0.8) / 0.2)
