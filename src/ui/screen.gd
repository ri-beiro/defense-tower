class_name Screen
extends Control
## Base das telas do menu. Cada tela constrói sua interface em build() e se atualiza em refresh().

var main: Node            ## MainMenu (showroom + navegação)
var args: Dictionary = {}
var title := ""
var show_car := false     ## a tela usa o carro do showroom como fundo
var content: VBoxContainer
var animate_entry := true   ## itens da lista entram em cascata na primeira montagem


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	build()
	if animate_entry:
		cascade()


## Entrada em cascata: a tela já chega montada; cada item "assenta" com uma mola curta, um
## depois do outro (nada some: o conteúdo fica legível desde o primeiro quadro).
func cascade(items: Array = []) -> void:
	if items.is_empty() and content:
		items = content.get_children()
	var i := 0
	for c in items:
		if not (c is Control) or not c.visible:
			continue
		var ctl: Control = c
		var delay := 0.04 + minf(i, 9) * 0.035
		i += 1
		ctl.scale = Vector2(0.9, 0.9)
		var pivot := func(): ctl.pivot_offset = ctl.size * 0.5
		ctl.resized.connect(pivot)
		var tw := ctl.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(ctl, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func build() -> void:
	pass


func refresh() -> void:
	_close_modals()
	animate_entry = false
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
func scroll_area(top := 206, bottom := 20) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.offset_top = HeaderBar.H + 2
	sc.offset_bottom = -Dock.H
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.offset_left = 24
	sc.offset_right = -24
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var v := UI.vbox(14)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	content = v
	# folga dentro da rolagem: o conteúdo passa por baixo do cabeçalho e da barra de abas
	v.add_child(UI.spacer(maxi(4, top - int(HeaderBar.H) - 14)))
	return v


func section(text: String) -> Label:
	var l := UI.label(text, 25, Color.WHITE, "Black")
	content.add_child(section_row(l, accent()))
	return l


## Cor de destaque da tela (ver MainMenu.THEME).
func accent() -> Color:
	return main.THEME[main.current_name][3] if main and main.current_name != "" else UI.ORANGE


## Título de seção: losango na cor da tela + texto + linha que some.
static func section_row(l: Label, col: Color, right: Control = null) -> HBoxContainer:
	var h := UI.hbox(10)
	h.custom_minimum_size.y = 40
	var d := SectionMark.new()
	d.col = col
	d.custom_minimum_size = Vector2(26, 26)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(d)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.09, 0.85))
	h.add_child(l)
	var ln := SectionLine.new()
	ln.col = col
	ln.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ln)
	if right:
		h.add_child(right)
	return h


class SectionMark extends Control:
	var col := Color.WHITE
	func _draw() -> void:
		var c := size * 0.5
		var r := 11.0
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)
		r = 5.0
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), Color(1, 1, 1, 0.9))


class SectionLine extends Control:
	var col := Color.WHITE
	func _draw() -> void:
		var y := size.y * 0.5
		draw_polygon(PackedVector2Array([Vector2(4, y - 1), Vector2(size.x, y - 1), Vector2(size.x, y + 1), Vector2(4, y + 1)]),
			PackedColorArray([Color(col, 0.6), Color(col, 0.0), Color(col, 0.0), Color(col, 0.6)]))


## Camada escurecida por cima de tudo (inclusive cabeçalho e barra de abas) para janelas.
func modal_layer() -> Control:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host: Node = main.overlay if main else self
	host.add_child(layer)
	Audio.play("open", -6.0)
	set_meta("modal", true)
	layer.tree_exited.connect(func():
		if is_instance_valid(self) and has_meta("modal"):
			remove_meta("modal")
			# a janela abriu antes da lição desta tela: a lição aparece agora
			if main and main.is_inside_tree() and is_inside_tree() and main.current == self and not is_instance_valid(main.coach):
				main.coach_later(0.35))
	_modals.append(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.05, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	dim.modulate.a = 0.0
	dim.create_tween().tween_property(dim, "modulate:a", 1.0, 0.16)
	return layer


var _modals: Array[Control] = []

## Botão voltar do Android: a tela pode tratar primeiro (fecha a janela de cima). false = sair da tela.
func handle_back() -> bool:
	for i in range(_modals.size() - 1, -1, -1):
		if is_instance_valid(_modals[i]) and not _modals[i].is_queued_for_deletion():
			_modals[i].queue_free()
			_modals.remove_at(i)
			return true
	return false


func _close_modals() -> void:
	for m in _modals:
		if is_instance_valid(m):
			m.queue_free()
	_modals.clear()


func _exit_tree() -> void:
	_close_modals()


## Compra com dinheiro de verdade. Menor de idade (informado pela Play): pede o responsável antes.
func buy_real(id: String) -> void:
	if Billing.busy():
		return
	if Play.is_minor() and Play.purchases_allowed():
		confirm("Esta compra usa dinheiro de verdade: %s por %s.\n\nChame seu responsável para autorizar." % [ShopSystem.product_name(id), Billing.price_text(id)],
			func(): Billing.buy(id), "MEU RESPONSÁVEL AUTORIZOU")
		return
	Billing.buy(id)


## Com stay_text, a pergunta é de sair ou apagar: o botão em destaque é o que não perde nada.
func confirm(text: String, on_yes: Callable, yes_text := "CONFIRMAR", stay_text := "") -> void:
	var layer := modal_layer()
	var pnl := UI.panel(UI.PANEL2, 20, UI.LINE, 2, 28)
	UI.place(pnl, Vector2(0.5, 0.5), Vector2(-300, -220), Vector2(600, 0))
	pnl.custom_minimum_size = Vector2(600, 0)
	layer.add_child(pnl)
	var v := UI.vbox(18)
	pnl.add_child(v)
	var l := UI.label(text, 28, UI.TEXT, "Bold", HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	var yes := UI.button(yes_text, "primary") if stay_text == "" else UI.button(yes_text, "ghost", 26, 76)
	yes.pressed.connect(func():
		layer.queue_free()
		on_yes.call())
	var no := UI.button("CANCELAR", "ghost", 26, 76) if stay_text == "" else UI.button(stay_text, "primary")
	no.pressed.connect(layer.queue_free)
	for b in ([yes, no] if stay_text == "" else [no, yes]):
		v.add_child(b)
	UI.pop(pnl)
