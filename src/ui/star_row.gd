class_name StarRow
extends Control
## Fileira de estrelas desenhadas (IconArt): cheias na cor dada, vazias em grafite.

var filled := 0
var total := 3
var color := Color("ffc233")
var _k: Array = []      ## escala de cada estrela enquanto a entrada anima (vazio = parado)


## As estrelas ganhas caem uma a uma, com som que sobe de tom.
func pop_in(delay := 0.0) -> void:
	_k = []
	for i in filled:
		_k.append(0.0)
		var ii := i
		var tw := create_tween()
		tw.tween_interval(delay + 0.24 * i)
		tw.tween_callback(func(): Audio.play("star", -5.0, 1.0 + 0.14 * ii, 0.0))
		tw.tween_method(func(v: float):
			_k[ii] = v
			queue_redraw(), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
			var k: float = _k[i] if i < _k.size() else 1.0
			if not on or k < 1.0:
				draw_texture_rect(t, r, false, Color(0.22, 0.25, 0.38, 0.95))
			if on and k > 0.01:
				draw_texture_rect(t, r.grow(r.size.x * 0.5 * (k - 1.0)), false, Color.WHITE)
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
