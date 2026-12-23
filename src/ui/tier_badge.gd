class_name TierBadge
extends Control
## Emblema da liga (assets/icons/game/league_<id>.png): escudo que ganha divisas, estrela, asas e
## coroa conforme a divisão sobe.

## Cor de cada liga, igual à dos emblemas (LEAGUES em tools/blender/render_game_icons.py).
const COLORS := {"bronze": Color("e0874a"), "prata": Color("c6d2ee"), "ouro": Color("ffc93a"), "platina": Color("4fe0cf"),
	"diamante": Color("4fb4ff"), "elite": Color("b06bff"), "campeao": Color("ff4d5e")}

var tier := "bronze"


func setup(t: String) -> TierBadge:
	tier = t
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	return self


func _draw() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# emblemas com asas são mais largos: crescem para o escudo ficar do mesmo tamanho
	var s := minf(size.x, size.y) * (1.08 if tier in ["bronze", "prata"] else 1.36)
	draw_texture_rect(MenuIcon.image("league_" + tier), Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s)), false)
