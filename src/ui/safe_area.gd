class_name SafeArea
extends RefCounted
## Faixas do aparelho que o jogo não pode cobrir com botões: câmera/entalhe no topo e barra de
## gestos embaixo. O fundo continua ocupando a tela toda; só o conteúdo recua.

## Folga que os próprios leiautes já deixam na borda (px de interface).
const SLACK := 10.0


## Recuos em px de interface: x = topo, y = base.
static func insets(vp: Viewport) -> Vector2:
	var qa := QAAutoplay.args()
	if qa.has("safe"):
		var v := String(qa.safe).split(",")
		return Vector2(float(v[0]), float(v[1]) if v.size() > 1 else 0.0)
	if vp == null or not OS.has_feature("mobile"):
		return Vector2.ZERO
	return from_rects(DisplayServer.window_get_size(), DisplayServer.get_display_safe_area(), vp.get_visible_rect().size)


## Converte a área segura (px do aparelho) para px de interface. Separado para os testes.
static func from_rects(win: Vector2i, safe: Rect2i, ui: Vector2) -> Vector2:
	if win.x <= 0 or win.y <= 0 or safe.size.y <= 0:
		return Vector2.ZERO
	var k := ui.x / win.x
	var top := maxf(0.0, safe.position.y * k - SLACK)
	var bottom := maxf(0.0, (win.y - safe.end.y) * k - SLACK)
	# leitura absurda (janela dividida, rotação no meio): melhor ignorar
	return Vector2(minf(top, 160.0), minf(bottom, 120.0))
