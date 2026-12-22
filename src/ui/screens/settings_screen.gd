extends Screen
## Configurações: volumes independentes, qualidade gráfica, estratégia com/sem ataques,
## câmera/vibração, informações do save, apagar progresso (com confirmação) e privacidade
## (política + revisão do consentimento de anúncios, exigida na UE/Reino Unido).


func build() -> void:
	var v := scroll_area()
	var s: Dictionary = p().settings
	section("Áudio")
	var c := _card(v)
	c.add_child(_slider("Música", float(s.music), func(x): _put("music", x)))
	c.add_child(_line())
	c.add_child(_slider("Efeitos", float(s.sfx), func(x): _put("sfx", x)))
	section("Jogo")
	c = _card(v)
	c.add_child(_toggle("Cartas de ataque", "Desligado: ninguém ataca, nem você nem os rivais", bool(s.attacks), func(on): _put("attacks", on)))
	c.add_child(_line())
	c.add_child(_toggle("Movimento de câmera", "Tremor nas batidas e inclinação nas curvas", bool(s.shake), func(on): _put("shake", on)))
	c.add_child(_line())
	c.add_child(_toggle("Vibração", "Resposta no aparelho em batidas e turbos", bool(s.vibration), func(on): _put("vibration", on)))
	section("Gráficos")
	c = _card(v)
	var qs := ["auto", "low", "medium", "high"]
	c.add_child(UI.label("Qualidade", 25, UI.TEXT, "Black"))
	c.add_child(ListKit.tabs(["Auto", "Baixa", "Média", "Alta"], maxi(0, qs.find(String(s.quality))), func(i):
		_put("quality", qs[i])
		refresh(), [], accent()))
	c.add_child(_note("Automática escolhe pelo aparelho. Baixa limita a 30 quadros por segundo e poupa bateria."))
	section("Progresso")
	c = _card(v)
	var pr := p()
	var info := UI.label("Perfil salvo neste aparelho (offline). Versão do save: %d · Corridas: %d · Último salvamento: %s" % [int(pr.version), int(pr.stats.races), Time.get_datetime_string_from_unix_time(int(pr.updated)).replace("T", " ")], 20, UI.MUTED, "SemiBold")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(info)
	var save_b := UI.button("SALVAR AGORA", "green", 26, 80)
	save_b.pressed.connect(func():
		if Save.save_now():
			toast("Progresso salvo.", "good"))
	c.add_child(save_b)
	var del := UI.button("APAGAR PROGRESSO", "ghost", 24, 76)
	del.add_theme_color_override("font_color", Color("ff6060"))
	del.pressed.connect(func():
		confirm("Apagar TODO o progresso? Peças, pilotos, ligas e moedas serão perdidos. Esta ação não pode ser desfeita.", func():
			confirm("Tem certeza absoluta?", func():
				Save.reset_progress()
				GameManager.refresh_time_systems()
				Events.profile_changed.emit()
				toast("Progresso apagado. Novo perfil criado.", "warn")
				go("home"), "APAGAR"), "CONTINUAR"))
	c.add_child(del)
	section("Privacidade")
	c = _card(v)
	var pv := UI.label("Seu progresso fica só neste aparelho. Anúncios (AdMob) e pagamentos (Google Play) seguem as políticas do Google.", 20, UI.MUTED, "SemiBold")
	pv.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(pv)
	var pol := UI.button("POLÍTICA DE PRIVACIDADE", "secondary", 24, 76)
	pol.pressed.connect(func(): OS.shell_open(MonetizationConfig.privacy_url()))
	c.add_child(pol)
	if Ads.privacy_options_available():
		var adp := UI.button("PRIVACIDADE DOS ANÚNCIOS", "secondary", 24, 76)
		adp.pressed.connect(Ads.show_privacy_options)
		c.add_child(adp)
	section("Sobre")
	c = _card(v)
	var ab := UI.label("COSMO RACERS v%s — jogo original. Naves, pistas, planetas e céus criados para o projeto.\nMúsica: \"Daybreak\", \"Syntheticity\" e \"Now or Never\" — music by Tanner Helland (CC BY 4.0, github.com/tannerhelland/free-music).\nEfeitos sonoros: Kenney (kenney.nl, CC0). Ícones 3D próprios com silhuetas de game-icons.net por Lorc, Delapouite e Skoll (CC BY 3.0) e Fluent Emoji © Microsoft (MIT). Fontes: Lilita One e Nunito (OFL)." % ProjectSettings.get_setting("application/config/version"), 20, UI.MUTED, "SemiBold")
	ab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(ab)
	v.add_child(UI.spacer(24))


func _put(k: String, val) -> void:
	p().settings[k] = val
	Save.mark_dirty()
	Audio.apply_settings()
	Events.settings_changed.emit()


func _card(v: VBoxContainer) -> VBoxContainer:
	var pnl := UI.panel(UI.PANEL, 24, UI.LINE, 2, 22)
	var c := UI.vbox(12)
	pnl.add_child(c)
	v.add_child(pnl)
	return c


func _line() -> Control:
	var r := ColorRect.new()
	r.color = Color(1, 1, 1, 0.08)
	r.custom_minimum_size = Vector2(0, 2)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _note(text: String) -> Label:
	var l := UI.label(text, 18, UI.MUTED, "SemiBold")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _slider(text: String, val: float, cb: Callable) -> Control:
	var h := UI.hbox(16)
	h.custom_minimum_size = Vector2(0, 64)
	var l := UI.label(text, 25, UI.TEXT, "Black")
	l.custom_minimum_size.x = 120
	h.add_child(l)
	var sl := VolumeSlider.new().setup(val, accent())
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sl)
	var pc := UI.label("%d%%" % int(round(val * 100.0)), 22, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_RIGHT)
	pc.custom_minimum_size.x = 70
	h.add_child(pc)
	sl.value_changed.connect(func(x):
		pc.text = "%d%%" % int(round(x * 100.0))
		cb.call(x))
	return h


func _toggle(text: String, sub: String, on: bool, cb: Callable) -> Control:
	var h := UI.hbox(14)
	h.custom_minimum_size = Vector2(0, 74)
	var v := UI.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(UI.label(text, 25, UI.TEXT, "Black"))
	v.add_child(_note(sub))
	h.add_child(v)
	var t := ToggleSwitch.new().setup(on)
	t.toggled.connect(cb)
	h.add_child(t)
	return h


## Controle de volume grosso: trilho com preenchimento brilhante e botão redondo.
class VolumeSlider extends Control:
	signal value_changed(v: float)
	var value := 0.5
	var col := Color.WHITE
	var _last := -1.0
	func setup(v: float, c: Color) -> VolumeSlider:
		value = v
		col = c
		custom_minimum_size = Vector2(120, 60)
		return self
	func _gui_input(ev: InputEvent) -> void:
		var down: bool = (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed) or (ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT)
		if down:
			var nv := snappedf(clampf((ev.position.x - 22.0) / (size.x - 44.0), 0.0, 1.0), 0.05)
			if not is_equal_approx(nv, value):
				value = nv
				queue_redraw()
				value_changed.emit(value)
				Audio.play("tick", -10.0, 0.9 + value * 0.3, 0.0)
			accept_event()
	func _draw() -> void:
		var y := size.y * 0.5
		var tr := Rect2(8, y - 11, size.x - 16, 22)
		BarBox.make(Color("26365f"), false).draw(get_canvas_item(), tr)
		var x := lerpf(22.0, size.x - 22.0, value)
		if value > 0.0:
			BarBox.make(col, true).draw(get_canvas_item(), Rect2(tr.position, Vector2(x - tr.position.x, tr.size.y)))
		var p := Vector2(x, y)
		draw_circle(p + Vector2(0, 4), 22, Color(0, 0, 0.04, 0.45), true, -1.0, true)
		draw_circle(p, 22, Color("c4cde2"), true, -1.0, true)
		draw_circle(p + Vector2(0, -2), 19.5, Color.WHITE, true, -1.0, true)
		draw_circle(p, 8, col, true, -1.0, true)
