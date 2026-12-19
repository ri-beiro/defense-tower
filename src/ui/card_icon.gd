class_name CardIcon
extends Control
## Ícones das cartas (IconArt): reta, curva, chama, míssil, ultrapassagem e escudo — formas
## cheias com contorno e brilho, na cor do tipo da carta.

## Arte pronta (Fluent Emoji 3D, MIT — ver ASSET_CREDITS.md). Sem imagem: desenho vetorial.
const IMG := {"road": "high_voltage", "curve": "cyclone", "flame": "fire", "rocket": "rocket",
	"overtake": "dashing_away", "shield": "shield", "bolt": "high_voltage", "warning": "warning",
	"collision": "collision", "sparkles": "sparkles", "stopwatch": "stopwatch", "flag": "chequered_flag"}

var icon := "bolt"
var color := Color.WHITE
## false = sempre vetorial (recebe a cor do tipo)
var use_image := true


func _draw() -> void:
	if use_image and IMG.has(icon):
		var t := MenuIcon.image(IMG[icon])
		if t:
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var s := minf(size.x, size.y)
			var r := Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s))
			# sombra suave + arte
			draw_texture_rect(t, Rect2(r.position + Vector2(0, s * 0.05), r.size), false, Color(0, 0, 0, 0.35))
			draw_texture_rect(t, r, false)
			return
	var a := IconArt.new(self, size)
	var m := color
	match icon:
		"road":
			a.solid(a.poly([-14, -46, 14, -46, 46, 46, -46, 46]), Color("2c3556"), false)
			for i in 3:
				var y := -36.0 + i * 28.0
				var w := 2.0 + i * 1.4
				a.detail(a.poly([-w, y, w, y, w * 1.2, y + 16, -w * 1.2, y + 16]), Color.WHITE, 0.0)
			a.detail(a.poly([-14, -46, -10, -46, -38, 46, -46, 46]), m.darkened(0.1), 0.0)
			a.detail(a.poly([10, -46, 14, -46, 46, 46, 38, 46]), m.darkened(0.1), 0.0)
			a.flush()
			a.solid(a.poly([0, -40, 26, -8, 11, -8, 11, 20, -11, 20, -11, -8, -26, -8]), m)
			a.flush()
		"curve":
			var arc := a.ellipse(26, 30, 50, 50, 14, PI * 1.02, PI * 1.43)
			a.line(arc, m, 15)
			a.flush()
			var tip := arc[arc.size() - 1]
			var dir := (tip - arc[arc.size() - 2]).normalized()
			var nrm := Vector2(-dir.y, dir.x)
			var u := a.k
			a.solid(PackedVector2Array([tip + dir * 20.0 * u, tip + nrm * 17.0 * u - dir * 2.0 * u, tip - nrm * 17.0 * u - dir * 2.0 * u]), m)
			a.flush()
		"flame":
			var f := a.poly([0, -48, 14, -24, 30, -12, 34, 12, 26, 34, 8, 46, -8, 46, -26, 34, -34, 12, -26, -8, -18, 4, -14, -22])
			a.solid(f, m)
			a.detail(a.poly([0, -10, 12, 8, 16, 24, 8, 38, -8, 38, -16, 24, -12, 8]), m.lightened(0.55), 0.1)
			a.detail(a.poly([0, 14, 6, 26, 3, 36, -3, 36, -6, 26]), Color(1, 1, 0.9), 0.0)
			a.flush()
		"rocket":
			var body := a.rrect(-11, -30, 22, 62, 11)
			body = IconArt.union(body, a.poly([-11, -20, 0, -48, 11, -20]))
			a.solid(a.rotated(a.poly([-6, 30, 6, 30, 10, 42, 0, 54, -10, 42]), PI * 0.25), Color("ff8a1f"), false)
			a.flush()
			a.solid(a.rotated(a.poly([-11, 10, -26, 30, -26, 38, -11, 30]), PI * 0.25), m.darkened(0.25))
			a.solid(a.rotated(a.poly([11, 10, 26, 30, 26, 38, 11, 30]), PI * 0.25), m.darkened(0.25))
			a.solid(a.rotated(body, PI * 0.25), Color("eef2f8"))
			a.detail(a.rotated(a.poly([-11, -20, 0, -48, 11, -20]), PI * 0.25), m, 0.1)
			a.detail(a.rotated(a.rrect(-11, 4, 22, 7, 1), PI * 0.25), m, 0.05)
			a.detail(a.rotated(a.circle(0, -8, 5, 12), PI * 0.25), Color("7fe3ff"), 0.1)
			a.flush()
		"overtake":
			a.solid(a.poly([-22, -6, -4, 18, -14, 18, -14, 46, -30, 46, -30, 18, -40, 18]), m.darkened(0.35))
			a.flush()
			a.solid(a.poly([14, -46, 42, -12, 26, -12, 26, 46, 2, 46, 2, -12, -14, -12]), m)
			a.flush()
		"shield":
			a.solid(a.poly([0, -46, 36, -34, 38, -12, 30, 16, 0, 46, -30, 16, -38, -12, -36, -34]), m)
			a.detail(a.poly([0, -32, 24, -24, 25, -9, 19, 10, 0, 31, -19, 10, -25, -9, -24, -24]), m.darkened(0.25), 0.1)
			a.detail(a.star(0, -3, 15, 6.5), m.lightened(0.6), 0.05)
			a.flush()
		_:
			a.solid(a.poly([8, -46, -24, 6, -4, 6, -12, 46, 24, -8, 4, -8]), m)
			a.flush()
