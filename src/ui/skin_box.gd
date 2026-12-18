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
		sh_owner.shadow_color = Color(0.0, 0.01, 0.05, 0.42 * base.a)
		sh_owner.shadow_size = int(shadow_px)
		sh_owner.shadow_offset = Vector2(0, shadow_px * 0.45)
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
	if lip_box:
		lip_box.draw(ci, rect)
	var fr := _face_rect(rect)
	face.draw(ci, fr)
	var inset := float(face.border_width_top) if face.border_width_top > 0 else 0.0
	var inner := fr.grow(-inset)
	if inner.size.y < 6.0:
		return
	if shade.bg_color.a > 0.0:
		var sh_h := inner.size.y * 0.42
		shade.draw(ci, Rect2(inner.position + Vector2(0, inner.size.y - sh_h), Vector2(inner.size.x, sh_h)))
	if gloss.bg_color.a > 0.0:
		gloss.draw(ci, Rect2(inner.position, Vector2(inner.size.x, inner.size.y * gloss_frac)))
	rim.draw(ci, inner)


func _get_draw_rect(rect: Rect2) -> Rect2:
	if shadow <= 0.0:
		return rect
	return rect.grow(shadow * 1.6)


## Cópia com outra cor de face (hover / pressionado).
func tinted(base: Color, pressed := false) -> SkinBox:
	var r := float(face.corner_radius_top_left)
	var bw := face.border_width_top
	return SkinBox.make(base, r, face.border_color, bw, shadow, lip, gloss.bg_color.a,
		content_margin_left, pressed)
