class_name StarRow
extends Control
## Fileira de estrelas desenhadas (IconArt): cheias na cor dada, vazias em grafite.

var filled := 0
var total := 3
var color := Color("ffc233")


func setup(f: int, t: int, c := Color("ffc233"), h := 28.0) -> StarRow:
	filled = f
	total = t
	color = c
	custom_minimum_size = Vector2(h * t * 1.02, h)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	return self


func _draw() -> void:
	var h := minf(size.y, size.x / maxf(1.0, float(total)))
	var w0 := (size.x - h * total) * 0.5
	var t := MenuIcon.image("star") if color.is_equal_approx(UI.GOLD) else null
	if t:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for i in total:
			var on := i < filled
			var r := Rect2(w0 + h * i + h * 0.04, (size.y - h) * 0.5 + h * 0.04, h * 0.92, h * 0.92)
			draw_texture_rect(t, r, false, Color.WHITE if on else Color(0.22, 0.25, 0.38, 0.95))
		return
	for i in total:
		var a := IconArt.new(self, Vector2(h, h), 0.02)
		a.c = Vector2(w0 + h * (i + 0.5), size.y * 0.5)
		a.ow = maxf(1.2, h * 0.06)
		var on := i < filled
		a.solid(a.star(0, 3, 48, 22), color if on else Color("3a4466"), on)
		if on:
			a.detail(a.star(0, 3, 26, 12), color.lightened(0.4), 0.08)
		a.flush()
