class_name CardIcon
extends Control
## Ícones das cartas e dos efeitos na corrida (mesmo conjunto 3D do MenuIcon): reta, curva,
## chama, míssil, ultrapassagem, escudo e avisos, com sombra solta para destacar na pista.

const IMG := {"road": "bolt", "flame": "fire"}

var icon := "bolt"
var color := Color.WHITE


func _draw() -> void:
	var t := MenuIcon.image(IMG.get(icon, icon))
	if t == null:
		t = MenuIcon.image("bolt")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var s := minf(size.x, size.y) * 1.06
	var r := Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s))
	draw_texture_rect(t, Rect2(r.position + Vector2(0, s * 0.05), r.size), false, Color(0, 0, 0, 0.35))
	draw_texture_rect(t, r, false)
