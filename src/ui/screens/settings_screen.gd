extends Screen
## Configurações: volumes independentes, qualidade gráfica, estratégia com/sem ataques,
## câmera/vibração, informações do save, apagar progresso (com confirmação) e privacidade
## (política + revisão do consentimento de anúncios, exigida na UE/Reino Unido).


func build() -> void:
	var v := scroll_area()
	var s: Dictionary = p().settings
	section("ÁUDIO")
	v.add_child(_slider("Música", float(s.music), func(x): _put("music", x)))
	v.add_child(_slider("Efeitos sonoros", float(s.sfx), func(x): _put("sfx", x)))
	section("JOGO")
	v.add_child(_option("Estratégia das cartas", ["Com ataques", "Sem ataques"], 0 if s.attacks else 1, func(i): _put("attacks", i == 0)))
	var note := UI.label("Sem ataques: os portões nunca oferecem cartas de Ataque e a IA também não ataca você.", 20, UI.MUTED, "SemiBold")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	v.add_child(_toggle("Tremor de câmera", bool(s.shake), func(on): _put("shake", on)))
	v.add_child(_toggle("Vibração", bool(s.vibration), func(on): _put("vibration", on)))
	section("GRÁFICOS")
	var qs := ["auto", "low", "medium", "high"]
	v.add_child(_option("Qualidade", ["Automática", "Baixa (30 FPS)", "Média", "Alta"], maxi(0, qs.find(String(s.quality))), func(i): _put("quality", qs[i])))
	section("PROGRESSO")
	var pr := p()
	var info := UI.label("Perfil salvo neste aparelho (offline). Versão do save: %d · Corridas: %d · Último salvamento: %s" % [int(pr.version), int(pr.stats.races), Time.get_datetime_string_from_unix_time(int(pr.updated)).replace("T", " ")], 20, UI.MUTED, "SemiBold")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info)
	var save_b := UI.button("SALVAR AGORA", "secondary", 24, 76)
	save_b.pressed.connect(func():
		if Save.save_now():
			toast("Progresso salvo.", "good"))
	v.add_child(save_b)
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
	v.add_child(del)
	section("PRIVACIDADE")
	var pv := UI.label("Seu progresso fica só neste aparelho. Anúncios (AdMob) e pagamentos (Google Play) seguem as políticas do Google.", 20, UI.MUTED, "SemiBold")
	pv.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(pv)
	var pol := UI.button("POLÍTICA DE PRIVACIDADE", "secondary", 24, 76)
	pol.pressed.connect(func(): OS.shell_open(MonetizationConfig.privacy_url()))
	v.add_child(pol)
	if Ads.privacy_options_available():
		var adp := UI.button("PRIVACIDADE DOS ANÚNCIOS", "secondary", 24, 76)
		adp.pressed.connect(Ads.show_privacy_options)
		v.add_child(adp)
	section("SOBRE")
	var ab := UI.label("COSMO RACERS v%s — jogo original. Naves, pistas, planetas e céus criados para o projeto.\nMúsica: \"Daybreak\", \"Syntheticity\" e \"Now or Never\" — music by Tanner Helland (CC BY 4.0, github.com/tannerhelland/free-music).\nEfeitos sonoros: Kenney (kenney.nl, CC0). Ícones 3D próprios com silhuetas de game-icons.net por Lorc, Delapouite e Skoll (CC BY 3.0) e Fluent Emoji © Microsoft (MIT). Fontes: Lilita One e Nunito (OFL)." % ProjectSettings.get_setting("application/config/version"), 20, UI.MUTED, "SemiBold")
	ab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(ab)


func _put(k: String, val) -> void:
	p().settings[k] = val
	Save.mark_dirty()
	Audio.apply_settings()
	Events.settings_changed.emit()


func _row(text: String) -> HBoxContainer:
	var h := UI.hbox(12)
	h.custom_minimum_size = Vector2(0, 76)
	var l := UI.label(text, 26, UI.TEXT, "Bold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


func _slider(text: String, val: float, cb: Callable) -> Control:
	var h := _row(text)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = val
	sl.custom_minimum_size = Vector2(300, 60)
	sl.add_theme_stylebox_override("slider", UI.box(UI.GRAPHITE, 6, Color(), 0, 4))
	sl.add_theme_stylebox_override("grabber_area", UI.box(UI.ORANGE, 6, Color(), 0, 4))
	sl.add_theme_stylebox_override("grabber_area_highlight", UI.box(UI.ORANGE, 6, Color(), 0, 4))
	sl.value_changed.connect(cb)
	h.add_child(sl)
	return h


func _toggle(text: String, on: bool, cb: Callable) -> Control:
	var h := _row(text)
	var b := UI.button("LIGADO" if on else "DESLIGADO", "green" if on else "secondary", 22, 64)
	b.custom_minimum_size.x = 200
	b.pressed.connect(func():
		cb.call(not on)
		refresh())
	h.add_child(b)
	return h


func _option(text: String, opts: Array, idx: int, cb: Callable) -> Control:
	var v := UI.vbox(8)
	v.add_child(UI.label(text, 26, UI.TEXT, "Bold"))
	var h := UI.hbox(8)
	for i in opts.size():
		var b := UI.button(opts[i], "primary" if i == idx else "secondary", 20, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ii := i
		b.pressed.connect(func():
			cb.call(ii)
			refresh())
		h.add_child(b)
	v.add_child(h)
	return v
