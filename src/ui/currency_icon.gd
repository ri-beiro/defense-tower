class_name CurrencyIcon
extends Control
## Ícones das moedas (assets/icons/game/cur_*.png): moeda de ouro com estrela (Moedas), peça de
## quebra-cabeça com capacete (Peças de piloto, chave "tokens") e diamante lapidado (Diamantes).

var kind := "credits"


func _draw() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var s := minf(size.x, size.y) * 1.2
	draw_texture_rect(MenuIcon.image("cur_" + kind), Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s)), false)
