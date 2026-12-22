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
## Texturas próprias (tools/ui/gen_ui_tex.py): malha hexagonal nos painéis, faixas nos botões.
static var _hex: StyleBoxTexture
static var _stripe: StyleBoxTexture
var tex_a := 1.0        ## intensidade da textura (0 = liso)
var accent := Color(0, 0, 0, 0)   ## filete luminoso no topo do painel


static func _tex_box(path: String, m: float) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load(path)
	s.set_texture_margin_all(m)
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return s


static func hex_tex() -> StyleBoxTexture:
	if _hex == null:
		_hex = _tex_box("res://assets/ui/tex/panel_hex.png", 28.0)
	return _hex


static func stripe_tex() -> StyleBoxTexture:
	if _stripe == null:
		_stripe = _tex_box("res://assets/ui/tex/btn_stripe.png", 18.0)
	return _stripe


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
	b.ink_box = _flat(Color(0.012, 0.018, 0.05, 0.72 * base.a), r + INK_W)
	if lip_px > 0.0 and base.a > 0.5:
		b.bevel = true
		# cores claras clareiam pouco (não desbotar o amarelo); escuras ganham mais luz no topo
		# face: degradê limpo (claro em cima → cor base embaixo), sem faixa escura
		b.top_col = base.lightened(lerpf(0.3, 0.16, clampf((base.v - 0.4) / 0.6, 0.0, 1.0)))
		b.bot_col = base.darkened(0.05)
		if base.r > 0.85 and base.g > 0.7 and base.b < 0.5:
			b.bot_col = Color(base.r, base.g * 0.84, base.b * 0.45, base.a)   # amarelo → âmbar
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
	var solid := face.bg_color.a > 0.5 and rect.size.y > 40.0
	if solid and face.border_width_top > 0:
		ink_box.draw(ci, rect.grow(INK_W))   # contorno escuro por fora: o painel "descola" do fundo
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
		_band(ci, inner, rad, false, inner.position.y + inner.size.y * 0.5, Color(0, 0.01, 0.05, 0.0), Color(0, 0.01, 0.05, 0.24))
		if tex_a > 0.0 and inner.size.y > 58.0 and inner.size.x > 90.0:
			var hx := hex_tex()
			var lum := face.bg_color.get_luminance()
			hx.modulate_color = Color(0.7, 0.85, 1.0, (0.05 + lum * 0.12) * tex_a)
			hx.draw(ci, inner)
	elif gloss.bg_color.a > 0.0:
		gloss.draw(ci, Rect2(inner.position, Vector2(inner.size.x, inner.size.y * gloss_frac)))
	rim.draw(ci, inner)
	if solid and inner.size.x > 200.0 and inner.size.y > 84.0:
		# filete luminoso no topo à esquerda, na cor do contorno do painel
		var ac := accent if accent.a > 0.0 else (face.border_color.lightened(0.25) if face.border_width_top > 0 else Color(0, 0, 0, 0))
		if ac.a > 0.05:
			var x0 := fr.position.x + radius
			var x1 := x0 + minf(fr.size.x * 0.42, 260.0)
			var y0 := fr.position.y
			var c0 := Color(ac.lightened(0.35), ac.a)
			var c1 := Color(ac, 0.0)
			fill_convex(ci, PackedVector2Array([Vector2(x0, y0), Vector2(x0 + 40, y0), Vector2(x1, y0), Vector2(x1, y0 + 3), Vector2(x0 + 40, y0 + 3), Vector2(x0, y0 + 3)]),
				PackedColorArray([c1, c0, c1, c1, c0, c1]))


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
	fill_convex(ci, pts, cols)
	# faixas diagonais discretas (textura) e luz que sobe da base
	if tex_a > 0.0 and fr.size.y > 40.0 and fr.size.x > 60.0:
		var st := stripe_tex()
		st.modulate_color = Color(1, 1, 1, 0.055 * tex_a) if top_col.v > 0.35 else Color(0.8, 0.9, 1.0, 0.04 * tex_a)
		st.draw(ci, fr.grow(-3.0))
	if fr.size.y > 34.0:
		var glow := bot_col.lightened(0.35)
		var gr := fr.grow(-2.0)
		_band(ci, gr, maxf(radius - 2.0, 3.0), false, gr.position.y + gr.size.y * 0.62, Color(glow, 0.0), Color(glow, 0.34 * bot_col.a))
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
		fill_convex(ci, pp, pc)
	rim.draw(ci, fr.grow(-1.0))
	# reflexo de "bala": pílula + ponto brilhante no canto superior esquerdo
	if fr.size.y > 50.0 and fr.size.x > 90.0 and pill_a > 0.09:
		var ga := clampf(pill_a * 2.2, 0.18, 0.45)
		var h := clampf(fr.size.y * 0.075, 4.0, 7.0)
		var gx := fr.position.x + radius * 0.62
		var gy := fr.position.y + fr.size.y * 0.13
		fill_convex(ci, _rrect(Rect2(gx + h * 2.0, gy, h * 3.6, h), h * 0.5, 4), PackedColorArray([Color(1, 1, 1, ga)]))
		fill_convex(ci, _rrect(Rect2(gx, gy + h * 0.25, h * 1.1, h), h * 0.5, 4), PackedColorArray([Color(1, 1, 1, ga)]))
	if ink_ring.border_width_top > 0:
		ink_ring.draw(ci, fr)


## Metade de cima (top=true) ou de baixo de um retângulo arredondado, cortada em y_cut, com
## degradê vertical c0 (topo da faixa) → c1 (base da faixa).
static func _band(ci: RID, r: Rect2, rad: float, top: bool, y_cut: float, c0: Color, c1: Color, seg := 7) -> void:
	# recorta o contorno do retângulo arredondado na linha y_cut (vale mesmo com canto maior que a faixa)
	var src := _rrect(r, rad, seg)
	var pts := PackedVector2Array()
	for i in src.size():
		var p := src[i]
		var q := src[(i + 1) % src.size()]
		var p_in := p.y <= y_cut if top else p.y >= y_cut
		var q_in := q.y <= y_cut if top else q.y >= y_cut
		if p_in:
			pts.append(p)
		if p_in != q_in:
			pts.append(p.lerp(q, (y_cut - p.y) / (q.y - p.y)))
	var y0 := r.position.y if top else y_cut
	var y1 := y_cut if top else r.end.y
	var cols := PackedColorArray()
	for p in pts:
		cols.append(c0.lerp(c1, clampf((p.y - y0) / maxf(y1 - y0, 1.0), 0.0, 1.0)))
	fill_convex(ci, pts, cols)


## Preenche um polígono convexo em leque. O triangulador do motor recusa cantos com pontos
## coincidentes (barras finas, botões em formato de pílula) e deixava a peça sem desenho.
static func fill_convex(ci: RID, pts: PackedVector2Array, cols: PackedColorArray) -> void:
	if pts.size() < 3:
		return
	if cols.size() == 1:
		var c := cols[0]
		cols = PackedColorArray()
		cols.resize(pts.size())
		cols.fill(c)
	var idx := PackedInt32Array()
	for i in range(1, pts.size() - 1):
		idx.append_array(PackedInt32Array([0, i, i + 1]))
	RenderingServer.canvas_item_add_triangle_array(ci, idx, pts, cols)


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
		return rect.grow(INK_W)
	return rect.grow(shadow * 1.6 + INK_W)


## Cópia com outra cor de face (hover / pressionado).
func tinted(base: Color, pressed := false) -> SkinBox:
	var r := float(face.corner_radius_top_left)
	var bw := face.border_width_top
	var n := SkinBox.make(base, r, face.border_color, bw, shadow, lip, gloss.bg_color.a,
		content_margin_left, pressed)
	n.tex_a = tex_a
	n.accent = accent
	return n
