class_name LoadingScreen
extends CanvasLayer
## Tela de carregamento (arte do jogo + barra). Fica na raiz da árvore, por cima de tudo,
## para cobrir a troca de cena (menu ↔ corrida) e a abertura do jogo.

const ART := preload("res://assets/ui/splash.png")

var bar: ProgressBar
var label: Label
var pct: Label
var _root: Control


static var _inst: LoadingScreen


static func current(_tree: SceneTree) -> LoadingScreen:
	return _inst if is_instance_valid(_inst) and not _inst.is_queued_for_deletion() else null


## Mostra (ou reaproveita) a tela de carregamento.
static func open(tree: SceneTree, text := "CARREGANDO", progress := 0.1) -> LoadingScreen:
	var ls := current(tree)
	if ls == null:
		ls = LoadingScreen.new()
		ls.name = "LoadingScreen"
		ls.layer = 100
		_inst = ls
		# deferred: a raiz pode estar ocupada montando a cena (chamado de _ready)
		tree.root.add_child.call_deferred(ls)
	ls.label.text = text
	ls.set_progress(progress)
	ls._root.modulate.a = 1.0
	return ls


## Completa a barra e some suavemente.
static func close(tree: SceneTree) -> void:
	var ls := current(tree)
	if ls == null:
		return
	var tw := ls.create_tween()
	tw.tween_method(ls.set_progress, ls.bar.value, 1.0, 0.35)
	tw.tween_property(ls._root, "modulate:a", 0.0, 0.3)
	tw.tween_callback(ls.queue_free)


func _init() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.04, 0.12)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var art := TextureRect.new()
	art.texture = ART
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(art)
	label = UI.label("CARREGANDO", 24, Color(1, 1, 1, 0.75), "Bold")
	label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_left = 70
	label.offset_right = -70
	label.offset_top = -190
	label.offset_bottom = -150
	_root.add_child(label)
	pct = UI.label("0%", 24, Color.WHITE, "Bold", HORIZONTAL_ALIGNMENT_RIGHT)
	pct.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	pct.offset_left = 70
	pct.offset_right = -70
	pct.offset_top = -190
	pct.offset_bottom = -150
	_root.add_child(pct)
	bar = UI.bar(0.1, UI.YELLOW, 16, Color(1, 1, 1, 0.2))
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 70
	bar.offset_right = -70
	bar.offset_top = -140
	bar.offset_bottom = -124
	_root.add_child(bar)


func set_progress(v: float) -> void:
	bar.value = clampf(v, 0.0, 1.0) * bar.max_value
	pct.text = "%d%%" % int(round(clampf(v, 0.0, 1.0) * 100.0))
