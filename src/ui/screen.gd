class_name Screen
extends Control
## Base das telas do menu. Cada tela constrói sua interface em build() e se atualiza em refresh().

var main: Node            ## MainMenu (showroom + navegação)
var args: Dictionary = {}
var title := ""
var show_car := false     ## a tela usa o carro do showroom como fundo
var content: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	build()


func build() -> void:
	pass


func refresh() -> void:
	for c in get_children():
		c.queue_free()
	build()


func p() -> Dictionary:
	return Save.profile


func toast(text: String, kind := "info") -> void:
	Events.toast.emit(text, kind)


func go(screen: String, a := {}) -> void:
	Events.screen_requested.emit(screen, a)


## Área rolável padrão abaixo da barra superior.
func scroll_area(top := 210, bottom := 30) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.offset_top = top
	sc.offset_bottom = -bottom
	sc.offset_left = 24
	sc.offset_right = -24
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var v := UI.vbox(14)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	content = v
	return v


func section(text: String) -> Label:
	var l := UI.label(text, 24, UI.ORANGE, "Black")
	content.add_child(l)
	return l


func confirm(text: String, on_yes: Callable, yes_text := "CONFIRMAR") -> void:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var pnl := UI.panel(UI.PANEL2, 20, UI.LINE, 2, 28)
	UI.place(pnl, Vector2(0.5, 0.5), Vector2(-300, -220), Vector2(600, 0))
	pnl.custom_minimum_size = Vector2(600, 0)
	layer.add_child(pnl)
	var v := UI.vbox(18)
	pnl.add_child(v)
	var l := UI.label(text, 28, UI.TEXT, "Bold", HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	var yes := UI.button(yes_text, "primary")
	yes.pressed.connect(func():
		layer.queue_free()
		on_yes.call())
	v.add_child(yes)
	var no := UI.button("CANCELAR", "ghost", 26, 76)
	no.pressed.connect(layer.queue_free)
	v.add_child(no)
	UI.pop(pnl)
