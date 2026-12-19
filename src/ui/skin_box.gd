class_name SkinBox
extends StyleBox
## Caixa em camadas, vetorial (nítida em qualquer resolução): sombra projetada, "lábio" 3D
## inferior (botões), face com borda, sombreado inferior, brilho superior e friso de luz no topo.
## Substitui o StyleBoxFlat chapado nos painéis e botões do jogo.

var face: StyleBoxFlat
var lip_box: StyleBoxFlat
var gloss: StyleBoxFlat
var shade: StyleBoxFlat
var rim: StyleBoxFlat
var lip := 0.0          ## altura do lábio 3D (px)
var press := 0.0        ## 0..1: rosto afundado (botão pressionado)
var gloss_frac := 0.5
var shadow := 0.0
## Botão chanfrado (quando há lábio 3D): contorno escuro, face em degradê vertical, faixa de
## brilho "vidro" e linha de luz interna — visual de botão de jogo mobile.
var bevel := false
var top_col := Color.WHITE
var bot_col := Color.WHITE
var ink_box: StyleBoxFlat
var ink_ring: StyleBoxFlat
var pill_a := 0.2
var radius := 18.0
const INK_OUT := Color(0.03, 0.035, 0.08)
const INK_W := 2.0


static func _flat(c: Color, radius: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(int(radius))
	s.anti_aliasing = true
	s.corner_detail = 10
	return s


## base: cor da face. border/bw: contorno. shadow_px: sombra projetada. lip_px: lábio 3D (0 = painel).
## gloss_a: intensidade do brilho superior. pad: margem interna.
static func make(base: Color, radius := 18.0, border := Color(0, 0, 0, 0), bw := 0, shadow_px := 10.0,
		lip_px := 0.0, gloss_a := 0.07, pad := 20.0, pressed := false) -> SkinBox:
	var b := SkinBox.new()
	b.lip = lip_px
	b.press = 1.0 if pressed else 0.0
	b.shadow = shadow_px
	var r := radius
	b.face = _flat(base, r)
	if bw > 0 and border.a > 0.0:
		b.face.border_color = border
		b.face.set_border_width_all(bw)
	if lip_px > 0.0:
		b.lip_box = _flat(Color(base.darkened(0.42), base.a), r)
		if bw > 0 and border.a > 0.0:
			b.lip_box.border_color = border.darkened(0.3)
			b.lip_box.set_border_width_all(bw)
	var sh_owner: StyleBoxFlat = b.lip_box if b.lip_box else b.face
	if shadow_px > 0.0 and base.a > 0.3:
		# sombra curta e suave, deslocada para baixo (sem "auréola" escura em volta)
		sh_owner.shadow_color = Color(0.0, 0.01, 0.05, 0.3 * base.a)
		sh_owner.shadow_size = int(maxf(shadow_px * 0.6, 3.0))
		sh_owner.shadow_offset = Vector2(0, maxf(shadow_px * 0.4, 2.0))
	# brilho superior (suave nas bordas) e sombreado inferior
	b.gloss = _flat(Color(1, 1, 1, gloss_a), r)
	b.gloss.corner_radius_bottom_left = int(r * 0.6)
	b.gloss.corner_radius_bottom_right = int(r * 0.6)
	b.gloss.anti_aliasing_size = 6.0
	# sombreado inferior na própria cor (não "suja" botões claros)
	var sc := base.darkened(0.28)
	if base.v > 0.6:
		sc = Color(base.r * 0.92, base.g * 0.72, base.b * 0.55)
	b.shade = _flat(Color(sc, clampf(gloss_a * 4.0, 0.2, 0.6) * base.a), r)
	b.shade.anti_aliasing_size = 8.0
	# friso de luz no topo (acompanha o arredondamento)
	b.rim = _flat(Color(0, 0, 0, 0), r)
	b.rim.draw_center = false
	b.rim.border_width_top = 2
	b.rim.border_color = Color(1, 1, 1, clampf(gloss_a * 3.2, 0.08, 0.34))
	b.radius = r
	if lip_px > 0.0 and base.a > 0.5:
		b.bevel = true
		# cores claras clareiam pouco (não desbotar o amarelo); escuras ganham mais luz no topo
		# face: degradê limpo (claro em cima → cor base embaixo), sem faixa escura
		b.top_col = base.lightened(lerpf(0.3, 0.16, clampf((base.v - 0.4) / 0.6, 0.0, 1.0)))
		b.bot_col = base.darkened(0.05)
		# contorno na própria cor, bem escurecida (não preto chapado)
		var edge := Color(base.darkened(0.62), base.a)
		edge.s = minf(edge.s * 1.15, 1.0)
		b.ink_box = _flat(edge, r + INK_W)
		var shp: StyleBoxFlat = sh_owner
		if shadow_px > 0.0:
			b.ink_box.shadow_color = Color(0.0, 0.01, 0.05, 0.32 * base.a)
			b.ink_box.shadow_size = 4
			b.ink_box.shadow_offset = Vector2(0, 3)
			shp.shadow_size = 0
		# espessura 3D: a cor do botão mais escura (não marrom/preta)
		b.lip_box.bg_color = Color(base.darkened(0.34), base.a)
		b.lip_box.border_width_top = 0
		b.ink_ring = _flat(Color(0, 0, 0, 0), r)
		b.ink_ring.draw_center = false
		b.ink_ring.set_border_width_all(0)
		if bw > 0 and border.a > 0.0:
			b.ink_ring.border_color = border
			b.ink_ring.set_border_width_all(maxi(bw, 2))
		b.pill_a = clampf(gloss_a * 1.4, 0.1, 0.26) * lerpf(0.6, 1.0, clampf(base.v * 1.3, 0.0, 1.0))
		b.rim.border_width_top = 2
		b.rim.border_color = Color(1, 1, 1, 0.42)
	b.content_margin_left = pad
	b.content_margin_right = pad
	b.content_margin_top = pad * 0.7 + lip_px * 0.7 * b.press
	b.content_margin_bottom = pad * 0.7 + lip_px * (1.0 - 0.7 * b.press)
	return b


func _face_rect(rect: Rect2) -> Rect2:
	if lip <= 0.0:
		return rect
	var down := lip * 0.7 * press
	return Rect2(rect.position + Vector2(0, down), rect.size - Vector2(0, lip))


func _draw(ci: RID, rect: Rect2) -> void:
	if bevel:
		_draw_bevel(ci, rect)
		return
	if lip_box:
		lip_box.draw(ci, rect)
	var fr := _face_rect(rect)
	face.draw(ci, fr)
	var inset := float(face.border_width_top) if face.border_width_top > 0 else 0.0
	var inner := fr.grow(-inset)
	if inner.size.y < 6.0:
		return
	# luz de cima para baixo: véu claro no topo → leve escurecimento na base (sem faixas/costuras)
	var rad := maxf(radius - inset, 2.0)
	if face.bg_color.a > 0.3 and inner.size.x > 12.0 and inner.size.y * 0.5 > rad + 2.0:
		var top_a := clampf(gloss.bg_color.a * 1.6, 0.05, 0.16)
		_band(ci, inner, rad, true, inner.position.y + inner.size.y * 0.5, Color(1, 1, 1, top_a), Color(1, 1, 1, 0.0))
		_band(ci, inner, rad, false, inner.position.y + inner.size.y * 0.5, Color(0, 0.01, 0.05, 0.0), Color(0, 0.01, 0.05, 0.18))
	elif gloss.bg_color.a > 0.0:
		gloss.draw(ci, Rect2(inner.position, Vector2(inner.size.x, inner.size.y * gloss_frac)))
	rim.draw(ci, inner)


func _draw_bevel(ci: RID, rect: Rect2) -> void:
	ink_box.draw(ci, rect.grow(INK_W))
	lip_box.draw(ci, rect)
	var fr := _face_rect(rect)
	# face em degradê vertical (polígono com cor por vértice)
	var pts := _rrect(fr, radius)
	var cols := PackedColorArray()
	for p in pts:
		var t := clampf((p.y - fr.position.y) / maxf(fr.size.y, 1.0), 0.0, 1.0)
		cols.append(top_col.lerp(bot_col, t))
	RenderingServer.canvas_item_add_polygon(ci, pts, cols)
	# faixa de brilho tipo vidro na metade de cima
	# (degradê de opacidade: forte no topo, some até o meio do botão)
	var ins := Vector2(5.0, 3.5)
	if fr.size.y > 18.0 and fr.size.x > 18.0:
		var pr := Rect2(fr.position + ins, Vector2(fr.size.x - ins.x * 2.0, fr.size.y * 0.46))
		var pp := _rrect(pr, maxf(radius - 4.0, 3.0))
		var pc := PackedColorArray()
		for p in pp:
			var t := clampf((p.y - pr.position.y) / maxf(pr.size.y, 1.0), 0.0, 1.0)
			pc.append(Color(1, 1, 1, pill_a * pow(1.0 - t, 1.6)))
		RenderingServer.canvas_item_add_polygon(ci, pp, pc)
	rim.draw(ci, fr.grow(-1.0))
	if ink_ring.border_width_top > 0:
		ink_ring.draw(ci, fr)


## Metade de cima (top=true) ou de baixo de um retângulo arredondado, cortada em y_cut, com
## degradê vertical c0 (topo da faixa) → c1 (base da faixa).
static func _band(ci: RID, r: Rect2, rad: float, top: bool, y_cut: float, c0: Color, c1: Color, seg := 7) -> void:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	var pts := PackedVector2Array()
	var cs := [Vector2(r.end.x - rad, r.position.y + rad), Vector2(r.end.x - rad, r.end.y - rad),
		Vector2(r.position.x + rad, r.end.y - rad), Vector2(r.position.x + rad, r.position.y + rad)]
	if top:
		_arc(pts, cs[0], rad, 0, seg)
		pts.append(Vector2(r.end.x, y_cut))
		pts.append(Vector2(r.position.x, y_cut))
		_arc(pts, cs[3], rad, 3, seg)
	else:
		pts.append(Vector2(r.end.x, y_cut))
		_arc(pts, cs[1], rad, 1, seg)
		_arc(pts, cs[2], rad, 2, seg)
		pts.append(Vector2(r.position.x, y_cut))
	var y0 := r.position.y if top else y_cut
	var y1 := y_cut if top else r.end.y
	var cols := PackedColorArray()
	for p in pts:
		cols.append(c0.lerp(c1, clampf((p.y - y0) / maxf(y1 - y0, 1.0), 0.0, 1.0)))
	RenderingServer.canvas_item_add_polygon(ci, pts, cols)


static func _arc(pts: PackedVector2Array, c: Vector2, rad: float, i: int, seg: int) -> void:
	var a0 := -PI * 0.5 + PI * 0.5 * i
	for k in seg + 1:
		var a := a0 + PI * 0.5 * float(k) / float(seg)
		pts.append(c + Vector2(cos(a), sin(a)) * rad)


static func _rrect(r: Rect2, rad: float, seg := 7) -> PackedVector2Array:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	var pts := PackedVector2Array()
	var cs := [Vector2(r.end.x - rad, r.position.y + rad), Vector2(r.end.x - rad, r.end.y - rad),
		Vector2(r.position.x + rad, r.end.y - rad), Vector2(r.position.x + rad, r.position.y + rad)]
	for i in 4:
		var a0 := -PI * 0.5 + PI * 0.5 * i
		for k in seg + 1:
			var a := a0 + PI * 0.5 * float(k) / float(seg)
			pts.append(cs[i] + Vector2(cos(a), sin(a)) * rad)
	return pts


func _get_draw_rect(rect: Rect2) -> Rect2:
	if shadow <= 0.0:
		return rect.grow(INK_W) if bevel else rect
	return rect.grow(shadow * 1.6 + (INK_W if bevel else 0.0))


## Cópia com outra cor de face (hover / pressionado).
func tinted(base: Color, pressed := false) -> SkinBox:
	var r := float(face.corner_radius_top_left)
	var bw := face.border_width_top
	return SkinBox.make(base, r, face.border_color, bw, shadow, lip, gloss.bg_color.a,
		content_margin_left, pressed)
