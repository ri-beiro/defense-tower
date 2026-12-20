extends Screen
## Loja: tudo é pago com Diamantes. Diamantes vêm de pacotes com dinheiro real (Play Store,
## autoload Billing) ou de anúncios (até ShopSystem.AD_DAILY_CAP por dia).
## Seções: Diamantes (anúncio + pacotes), ofertas do dia, pacotes de Peças de piloto e
## atalho para recrutar pilotos.

const AD_SECONDS := 5.0

const SECTIONS := [
	["tokens", "Peças de piloto", "Junte peças para recrutar novos pilotos"],
]


func build() -> void:
	var pr := p()
	var now := GameManager.now()
	ShopSystem.refresh(pr, now)
	if not Billing.changed.is_connected(_on_billing):
		Billing.changed.connect(_on_billing)
		Billing.purchased.connect(func(_n): refresh())
		Billing.failed.connect(func(msg): toast(msg, "warn"))
	if not Ads.changed.is_connected(_on_billing):
		Ads.changed.connect(_on_billing)
		Ads.finished.connect(_on_ad_finished)
	var v := scroll_area(200, 20)
	_diamond_section(v)
	v.add_child(UI.spacer(4))
	# ── ofertas do dia ──
	var head := UI.hbox(10)
	head.add_child(_title("Ofertas do dia"))
	head.add_child(UI.spacer())
	var eff := MissionSystem.effective_now(pr, now)
	var tz := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var left := 86400 - ((int(eff.now) + tz) % 86400)
	head.add_child(ListKit.info_pill("stopwatch", "%dh %02dm" % [left / 3600, (left % 3600) / 60]))
	v.add_child(head)
	var row := UI.hbox(12)
	for o in ShopSystem.daily_offers(pr, now):
		row.add_child(_offer_tile(o, now))
	v.add_child(row)
	# ── pacotes por moeda ──
	for sec in SECTIONS:
		v.add_child(UI.spacer(4))
		var sh := UI.vbox(0)
		sh.add_child(_title(sec[1]))
		sh.add_child(UI.label(sec[2], 18, UI.MUTED, "SemiBold"))
		v.add_child(sh)
		var g := UI.hbox(12)
		var n := 0
		for k in ShopSystem.PACKS:
			if k.give.has(sec[0]):
				g.add_child(_pack_tile(k, sec[0], n))
				n += 1
		v.add_child(g)
	# ── recrutar pilotos ──
	v.add_child(UI.spacer(4))
	v.add_child(_title("Recrutar pilotos"))
	v.add_child(_recruit_card())
	v.add_child(UI.spacer(24))


func _title(text: String) -> Control:
	var h := UI.hbox(10)
	var bar := ColorRect.new()
	bar.color = UI.YELLOW
	bar.custom_minimum_size = Vector2(6, 30)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bar)
	h.add_child(UI.label(text, 28, Color.WHITE, "Black"))
	return h


## Cartão base das ofertas/pacotes (fundo azul com aro claro).
func _tile(highlight := false) -> PanelContainer:
	var pnl := PanelContainer.new()
	pnl.add_theme_stylebox_override("panel", UI.card(Color("15203c"), 20, UI.GOLD if highlight else Color(1, 1, 1, 0.16), 2, 12, 10.0))
	pnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return pnl


## Botão de preço: ícone da moeda + valor (ou texto). Fica cinza se não der para pagar.
func _price_button(cost: Dictionary, text := "", can := true) -> Button:
	var b := UI.button("", "gold" if can else "secondary", 22, 58)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UI.hbox(6)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_bottom = -6
	if text != "":
		h.add_child(UI.label(text, 22, UI.INK if can else UI.METAL, "Black"))
	else:
		for k in cost:
			var ic := CurrencyIcon.new()
			ic.kind = k
			ic.custom_minimum_size = Vector2(30, 30)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(ic)
			h.add_child(UI.label(UI.fmt_int(int(cost[k])), 22, UI.INK if can else UI.METAL, "Black"))
	for c in h.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	return b


func _offer_tile(o: Dictionary, now: int) -> Control:
	var pr := p()
	var done := ShopSystem.bought_today(pr, o.id)
	var pnl := _tile(o.kind == "gift" and not done)
	var vv := UI.vbox(6)
	pnl.add_child(vv)
	var art: Control
	match o.kind:
		"gift":
			art = ListKit.img("wrapped_gift", 84, done)
		"crate":
			art = ListKit.img("package", 84, done)
		_:
			var mi := MenuIcon.new().setup(String(o.cat), ShipStats.level_color(int(o.level)))
			mi.custom_minimum_size = Vector2(84, 84)
			art = mi
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vv.add_child(art)
	var t := UI.label(o.title, 19, Color.WHITE if not done else UI.MUTED, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(0, 50)
	vv.add_child(t)
	if o.kind == "gift":
		var rc := ListKit.reward_chips(o.give, 18, done)
		rc.alignment = BoxContainer.ALIGNMENT_CENTER
		vv.add_child(rc)
	elif o.kind == "part":
		var off := UI.label("peça do dia", 17, UI.GREEN, "Black", HORIZONTAL_ALIGNMENT_CENTER)
		vv.add_child(off)
	else:
		vv.add_child(UI.label("peça aleatória", 17, UI.METAL, "Bold", HORIZONTAL_ALIGNMENT_CENTER))
	var b: Button
	if done:
		b = UI.button("", "disabled", 20, 58)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.button_icon(b, "check", Color.WHITE, 30.0)
	elif o.cost.is_empty():
		b = _price_button({}, "GRÁTIS")
	else:
		b = _price_button(o.cost, "", Economy.can_afford(pr, o.cost))
	b.pressed.connect(func():
		if ShopSystem.bought_today(pr, o.id):
			toast("Volte amanhã para uma nova oferta.", "warn")
			return
		if (o.give.has("part") or o.give.has("part_crate")) and Economy.inv_full(pr):
			toast("Inventário cheio: funda ou venda peças no Hangar.", "warn")
			Audio.play("error")
			return
		var r := ShopSystem.buy_offer(pr, now, o.id)
		if r.is_empty():
			toast("Diamantes insuficientes.", "bad")
			Audio.play("error")
			return
		var msg := "Presente resgatado!" if o.kind == "gift" else "Comprado: %s" % o.title
		if not r.get("parts", []).is_empty():
			var pt: Dictionary = r.parts[0]
			msg = "Nova peça: %s nível %d" % [ShipStats.CAT_NAMES[pt.cat], int(pt.level)]
		_done(msg))
	vv.add_child(b)
	return pnl


func _pack_tile(k: Dictionary, cur: String, size_i: int) -> Control:
	var pr := p()
	var cost := ShopSystem.pack_cost(pr, k.id)
	var pnl := _tile()
	var vv := UI.vbox(6)
	pnl.add_child(vv)
	# pilha de ícones: 1, 2 ou 3 moedas conforme o tamanho do pacote
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(0, 86)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var offs: Array = [[Vector2(0, 0)], [Vector2(-16, 6), Vector2(14, -4)], [Vector2(-22, 10), Vector2(20, 8), Vector2(0, -10)]][size_i]
	var isz := 62.0 + size_i * 4.0
	for o: Vector2 in offs:
		var ic := CurrencyIcon.new()
		ic.kind = cur
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(ic, Vector2(0.5, 0.5), Vector2(-isz * 0.5, -isz * 0.5) + o, Vector2(isz, isz))
		stack.add_child(ic)
	vv.add_child(stack)
	vv.add_child(UI.label(UI.fmt_int(int(k.give[cur])), 30, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	var b := _price_button(cost, "", Economy.can_afford(pr, cost))
	b.pressed.connect(func():
		var r := ShopSystem.buy_pack(pr, k.id)
		if r.is_empty():
			toast("Diamantes insuficientes.", "bad")
			Audio.play("error")
			return
		_done("+%s %s" % [UI.fmt_int(int(k.give[cur])), Economy.NAMES[cur]]))
	vv.add_child(b)
	return pnl


func _recruit_card() -> Control:
	var pr := p()
	var pnl := _tile()
	var vv := UI.vbox(10)
	pnl.add_child(vv)
	var locked: Array = []
	for d in DataDB.drivers():
		if not pr.drivers[d.id].owned and String(d.rarity) != "mitico":
			locked.append(d)
	var top := UI.hbox(10)
	var tv := UI.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label("Recrute novos pilotos", 24, Color.WHITE, "Black"))
	tv.add_child(UI.label("%d pilotos esperando por você · pagos com peças de piloto" % locked.size(), 18, UI.MUTED, "SemiBold"))
	top.add_child(tv)
	top.add_child(UI.currency_chip("tokens", int(pr.currencies.tokens), 24))
	vv.add_child(top)
	# fileira de retratos sobrepostos
	var strip := Control.new()
	strip.custom_minimum_size = Vector2(0, 150)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var show: Array = locked.slice(0, 5)
	if show.is_empty():
		show = DataDB.drivers().slice(0, 5)
	var n := show.size()
	for i in n:
		var por := DriverPortrait.new().setup(show[i])
		var sz := 128.0 if i == n / 2 else 112.0
		var x := (float(i) - (n - 1) * 0.5) * 104.0
		UI.place(por, Vector2(0.5, 0.5), Vector2(x - sz * 0.5, -sz * 0.5 + (0.0 if i == n / 2 else 8.0)), Vector2(sz, sz))
		por.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_child(por)
	# o do meio por cima
	if n > 0:
		strip.move_child(strip.get_child(n / 2), n - 1)
	vv.add_child(strip)
	var b := UI.button("VER PILOTOS", "primary", 24, 70)
	b.pressed.connect(func(): go("drivers"))
	vv.add_child(b)
	return pnl


func _no_diamonds() -> void:
	toast("Diamantes insuficientes: veja os pacotes de diamantes no topo da loja.", "bad")
	Audio.play("error")


func _on_billing() -> void:
	if is_inside_tree():
		refresh()


# ───────────── diamantes ─────────────

func _diamond_section(v: VBoxContainer) -> void:
	var pr := p()
	var head := UI.hbox(10)
	head.add_child(_title("Diamantes"))
	head.add_child(UI.spacer())
	head.add_child(UI.currency_chip("diamonds", int(pr.currencies.get("diamonds", 0)), 24))
	v.add_child(head)
	v.add_child(UI.label("Todos os itens da loja são comprados com diamantes", 18, UI.MUTED, "SemiBold"))
	v.add_child(_ad_card())
	for r in 2:
		var row := UI.hbox(12)
		for i in 3:
			row.add_child(_diamond_tile(ShopSystem.DIAMOND_PACKS[r * 3 + i], r * 3 + i))
		v.add_child(row)
	if not Billing.has_plugin():
		var note := UI.label("Pagamento pela Google Play: ativo na versão baixada da Play Store.", 17, UI.METAL, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(note)


## Cartão do anúncio premiado: +2 diamantes por anúncio, até 10 por dia.
func _ad_card() -> Control:
	var pr := p()
	var now := GameManager.now()
	var left := ShopSystem.ad_left(pr, now)
	var got := ShopSystem.AD_DAILY_CAP - left
	var pnl := _tile(left > 0)
	var h := UI.hbox(14)
	pnl.add_child(h)
	var tv := ListKit.img("television", 76, left <= 0)
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(tv)
	var tx := UI.vbox(4)
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tx.add_child(UI.label("Assista e ganhe", 24, Color.WHITE, "Black"))
	var rw := UI.hbox(6)
	var ic := CurrencyIcon.new()
	ic.kind = "diamonds"
	ic.custom_minimum_size = Vector2(28, 28)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rw.add_child(ic)
	rw.add_child(UI.label("+%d por anúncio" % ShopSystem.AD_REWARD, 19, UI.TEXT, "Bold"))
	tx.add_child(rw)
	tx.add_child(ListKit.progress(got, ShopSystem.AD_DAILY_CAP, Economy.COLORS.diamonds, 12))
	tx.add_child(UI.label("diamantes ganhos hoje", 16, UI.MUTED, "SemiBold"))
	h.add_child(tx)
	var waiting := left > 0 and Ads.has_plugin() and not Ads.ready_to_show()
	var label := "AMANHÃ" if left <= 0 else ("CARREGANDO" if waiting else "ASSISTIR")
	var b := UI.button(label, "green" if left > 0 and not waiting else "disabled", 20 if waiting else 22, 64)
	b.custom_minimum_size.x = 170
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(_watch_ad)
	h.add_child(b)
	return pnl


func _diamond_tile(k: Dictionary, i: int) -> Control:
	var pnl := _tile(k.has("tag"))
	var vv := UI.vbox(6)
	pnl.add_child(vv)
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(0, 86)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n := clampi(1 + i / 2, 1, 3)
	var offs: Array = [[Vector2(0, 0)], [Vector2(-16, 6), Vector2(14, -4)], [Vector2(-22, 10), Vector2(20, 8), Vector2(0, -10)]][n - 1]
	var isz := 58.0 + i * 3.0
	for o: Vector2 in offs:
		var ic := CurrencyIcon.new()
		ic.kind = "diamonds"
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(ic, Vector2(0.5, 0.5), Vector2(-isz * 0.5, -isz * 0.5) + o, Vector2(isz, isz))
		stack.add_child(ic)
	if k.has("tag"):
		var tag := UI.label(String(k.tag), 16, UI.INK, "Black", HORIZONTAL_ALIGNMENT_CENTER)
		var tp := PanelContainer.new()
		tp.add_theme_stylebox_override("panel", UI.card(UI.GREEN, 10, Color(0, 0, 0, 0), 0, 0, 2.0))
		tp.add_child(tag)
		tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(tp, Vector2(1, 0), Vector2(-62, -4), Vector2(60, 26))
		stack.add_child(tp)
	vv.add_child(stack)
	vv.add_child(UI.label(UI.fmt_int(int(k.diamonds)), 30, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	var b := _price_button({}, Billing.price_text(String(k.id)), not Billing.busy())
	b.pressed.connect(func():
		if Billing.busy():
			return
		Billing.buy(String(k.id)))
	vv.add_child(b)
	return pnl


## Botão "Assistir": anúncio premiado da AdMob; sem o plugin, só em depuração, o anúncio de teste local.
func _watch_ad() -> void:
	if ShopSystem.ad_left(p(), GameManager.now()) <= 0:
		toast("Limite de diamantes por anúncio atingido hoje.", "warn")
		return
	if Ads.has_plugin():
		if not Ads.show_rewarded():
			toast("Carregando anúncio… tente de novo em instantes." if Ads.loading() else "Nenhum anúncio disponível agora. Tente mais tarde.", "info")
		return
	if Ads.simulated():
		_play_ad()
		return
	toast("Anúncios indisponíveis nesta versão.", "warn")


## Resposta do anúncio real: só concede se o SDK confirmou que o jogador assistiu até o fim.
func _on_ad_finished(earned: bool) -> void:
	if not is_inside_tree():
		if earned:
			# loja fechou enquanto o anúncio passava: credita mesmo assim
			if ShopSystem.claim_ad(p(), GameManager.now()) > 0:
				Save.save_now()
				Events.currencies_changed.emit()
		return
	if not earned:
		toast("Assista até o fim para ganhar os diamantes.", "info")
		return
	var n := ShopSystem.claim_ad(p(), GameManager.now())
	if n > 0:
		_done("+%d diamantes!" % n)


## Anúncio de TESTE local (editor/PC/APK de depuração sem rede de anúncios): contagem e recompensa.
func _play_ad() -> void:
	var ov := ColorRect.new()
	ov.color = Color(0.01, 0.02, 0.06, 0.96)
	ov.top_level = true
	ov.z_index = 100
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.position = Vector2.ZERO
	ov.size = get_viewport_rect().size
	add_child(ov)
	var box := UI.vbox(18)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(box)
	var tv := ListKit.img("television", 160)
	tv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(tv)
	box.add_child(UI.label("ANÚNCIO", 44, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UI.label("versão de teste · sem rede de anúncios", 18, UI.METAL, "SemiBold", HORIZONTAL_ALIGNMENT_CENTER))
	var cnt := UI.label("", 64, UI.YELLOW, "Black", HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(cnt)
	var t := AD_SECONDS
	while t > 0.0 and is_inside_tree() and is_instance_valid(cnt):
		cnt.text = str(ceili(t))
		await get_tree().create_timer(0.25).timeout
		t -= 0.25
	if not is_inside_tree() or not is_instance_valid(ov):
		return
	ov.queue_free()
	var n := ShopSystem.claim_ad(p(), GameManager.now())
	if n > 0:
		_done("+%d diamantes!" % n)


func _done(msg: String) -> void:
	Audio.play("reward")
	Save.save_now()
	Events.currencies_changed.emit()
	toast(msg, "good")
	refresh()
