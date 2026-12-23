extends Screen
## Racing Pass: temporada de 28 dias com duas trilhas lado a lado (grátis à esquerda, premium à
## direita) ligadas por uma linha de níveis no meio. Tocar no prêmio liberado resgata. A trilha
## premium é comprada com dinheiro real (Billing, produto PassSystem.PRODUCT).

const PREMIUM := Color("ffc23a")
const FREE := Color("6f8dff")

var tab := 0


func build() -> void:
	var pr := p()
	var now := GameManager.now()
	if PassSystem.refresh(pr, now):
		Save.mark_dirty()
	if not Billing.changed.is_connected(_on_billing):
		Billing.changed.connect(_on_billing)
		Billing.pass_unlocked.connect(_on_unlocked)
		Billing.failed.connect(_on_failed)
	var v := scroll_area(200, 20)
	var lv := PassSystem.levels()
	var level := int(pr.pass.level)
	v.add_child(_header(pr, lv, level, now))
	if not PassSystem.is_premium(pr):
		v.add_child(_offer(pr, level))
	v.add_child(ListKit.tabs(["RECOMPENSAS", "DESAFIOS"], tab, func(i):
		tab = i
		refresh(), [PassSystem.claimable_count(pr), 0], accent()))
	if tab == 0:
		var focus := _track(v, lv, level)
		if focus and PassSystem.is_premium(pr):   # sem premium, abre no topo (cartão do passe à vista)
			_scroll_to(focus)
	else:
		_challenges(v)
	v.add_child(UI.spacer(20))


func _on_billing() -> void:
	if is_inside_tree():
		refresh()


func _on_failed(msg: String) -> void:
	if is_inside_tree():
		toast(msg, "warn")


func _on_unlocked() -> void:
	if is_inside_tree():
		tab = 0
		refresh()


func _scroll_to(c: Control) -> void:
	await get_tree().process_frame   # espera o leiaute para saber a posição da linha
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(c):
		return
	var sc := content.get_parent() as ScrollContainer
	if sc and is_instance_valid(c):
		var y := c.position.y + (c.get_parent() as Control).position.y
		if y > 820.0:
			sc.scroll_vertical = int(y - 520.0)


# ───────────────────────── cabeçalho ─────────────────────────

func _header(pr: Dictionary, lv: Array, level: int, now: int) -> Control:
	var prem := PassSystem.is_premium(pr)
	var pnl := PanelContainer.new()
	pnl.add_theme_stylebox_override("panel", UI.card(Color("2a1a52") if prem else Color("1b1f4c"), 24, PREMIUM if prem else Color("6d7be0"), 2, 18, 14.0))
	var hv := UI.vbox(12)
	pnl.add_child(hv)
	var top := UI.hbox(12)
	top.add_child(ListKit.img("crown" if prem else "ticket", 46))
	top.add_child(UI.label("TEMPORADA %d" % int(pr.pass.season), 28, Color.WHITE, "Black"))
	if prem:
		top.add_child(_tag("PREMIUM", PREMIUM))
	top.add_child(UI.spacer())
	top.add_child(ListKit.info_pill("stopwatch", _time_left(pr, now)))
	hv.add_child(top)
	var mid := UI.hbox(16)
	var ring := LevelRing.new()
	ring.value = 1.0 if level >= lv.size() else float(pr.pass.xp) / float(lv[level].xp)
	ring.level = level
	ring.custom_minimum_size = Vector2(104, 104)
	mid.add_child(ring)
	var xv := UI.vbox(8)
	xv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if level < lv.size():
		xv.add_child(UI.label("Faltam %d XP para o nível %d" % [int(lv[level].xp) - int(pr.pass.xp), level + 1], 22, UI.TEXT, "Bold"))
	else:
		xv.add_child(UI.label("Passe completo!", 24, UI.GOLD, "Black"))
	xv.add_child(UI.bar(float(level) / lv.size(), PREMIUM, 16))
	xv.add_child(UI.label("%d de %d níveis%s" % [level, lv.size(), "  ·  +20% de XP ativo" if prem else ""], 18, UI.MUTED, "SemiBold"))
	mid.add_child(xv)
	hv.add_child(mid)
	var n := PassSystem.claimable_count(pr)
	if n > 1:
		var cb := UI.button("RESGATAR TUDO (%d)" % n, "gold", 24, 72)
		cb.pressed.connect(_claim_all)
		hv.add_child(cb)
	return pnl


static func _time_left(pr: Dictionary, now: int) -> String:
	var left := maxi(0, PassSystem.season_end(int(pr.pass.season)) - maxi(now, int(pr.missions.get("max_seen", now))))
	return "%dd %dh" % [left / 86400, (left % 86400) / 3600]


static func _tag(text: String, col: Color) -> Control:
	var t := PanelContainer.new()
	t.add_theme_stylebox_override("panel", UI.box(col, 12, Color(0, 0, 0, 0), 0, 8))
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_child(UI.label(text, 16, UI.INK, "Black"))
	return t


## Cartão de compra do passe premium: o que vem dentro, preço e validade.
func _offer(pr: Dictionary, level: int) -> Control:
	var pnl := PanelContainer.new()
	var st := UI.card(Color("4a2a86"), 26, PREMIUM, 3, 18, 18.0)
	st.accent = PREMIUM
	pnl.add_theme_stylebox_override("panel", st)
	var v := UI.vbox(12)
	pnl.add_child(v)
	var h := UI.hbox(14)
	var crown := ListKit.img("crown", 92)
	h.add_child(crown)
	_float(crown)
	var tv := UI.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_child(UI.label("PASSE PREMIUM", 34, PREMIUM, "Black"))
	var sub := UI.label("Uma segunda trilha com 30 prêmios maiores e +20% de XP do passe.", 20, Color("e4dcff"), "Bold")
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(sub)
	h.add_child(tv)
	v.add_child(h)
	# total da trilha premium em quatro blocos
	var tot := PassSystem.track_total(pr, true)
	var row := UI.hbox(10)
	for it in [["diamonds", "Diamantes"], ["kit", "Peças da nave"], ["tokens", "Peças de piloto"], ["xp", "XP do passe"]]:
		var c := PanelContainer.new()
		c.add_theme_stylebox_override("panel", UI.box(Color(0.05, 0.02, 0.14, 0.55), 16, Color(1, 1, 1, 0.14), 1, 8))
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cv := UI.vbox(2)
		var ic := reward_icon(it[0], 50.0)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(ic)
		cv.add_child(UI.label("+20%" if it[0] == "xp" else UI.fmt_int(int(tot.get(it[0], 0))), 24, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
		cv.add_child(UI.label(it[1], 15, Color("cbbcf5"), "Bold", HORIZONTAL_ALIGNMENT_CENTER))
		c.add_child(cv)
		row.add_child(c)
	v.add_child(row)
	var b := UI.button("COMPRAR  ·  %s" % Billing.price_text(PassSystem.PRODUCT), "gold" if not Billing.busy() else "disabled", 28, 86)
	b.pressed.connect(func(): buy_real(PassSystem.PRODUCT))
	v.add_child(b)
	var note := "Compra única, vale até o fim desta temporada (%s)." % _time_left(pr, GameManager.now())
	if level > 0:
		note += " Você já recebe %d prêmio%s na hora." % [level, "" if level == 1 else "s"]
	var nl := UI.label(note, 17, Color("cbbcf5"), "SemiBold", HORIZONTAL_ALIGNMENT_CENTER)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nl)
	return pnl


func _float(c: Control) -> void:
	c.pivot_offset = c.custom_minimum_size * 0.5
	var tw := c.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(c, "rotation", 0.09, 1.3)
	tw.tween_property(c, "rotation", -0.09, 1.3)


# ───────────────────────── trilhas ─────────────────────────

## Monta as duas trilhas. Retorna a linha para onde a tela deve rolar.
func _track(v: VBoxContainer, lv: Array, level: int) -> Control:
	var pr := p()
	var head := UI.hbox(0)
	for it in [["GRÁTIS", FREE, "ticket", 1.0], ["PREMIUM", PREMIUM, "crown", 1.25]]:
		var c := PanelContainer.new()
		c.add_theme_stylebox_override("panel", UI.box(Color(it[1].r, it[1].g, it[1].b, 0.2), 16, it[1], 2, 8))
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = it[3]
		var h := UI.hbox(8)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(ListKit.img(it[2], 30))
		h.add_child(UI.label(it[0], 22, Color.WHITE, "Black"))
		c.add_child(h)
		if head.get_child_count() == 1:
			head.add_child(UI.spacer(0, 84))
		head.add_child(c)
	v.add_child(head)
	var box := UI.vbox(0)
	v.add_child(box)
	var focus: Control = null
	for i in lv.size():
		var n := i + 1
		var row := UI.hbox(0)
		row.custom_minimum_size.y = 126
		row.add_child(_tile(n, false))
		var sp := Spine.new()
		sp.n = n
		sp.level = level
		sp.last = n == lv.size()
		sp.frac = float(pr.pass.xp) / float(lv[mini(level, lv.size() - 1)].xp)
		sp.custom_minimum_size = Vector2(84, 0)
		row.add_child(sp)
		row.add_child(_tile(n, true))
		box.add_child(row)
		if focus == null and (PassSystem.can_claim(pr, n) or PassSystem.can_claim(pr, n, true) or n == level + 1):
			focus = row
	return focus


static func reward_icon(kind: String, sz: float) -> Control:
	if kind == "kit":
		return ListKit.img("package", sz)
	if kind == "xp":
		return ListKit.img("glowing_star", sz)
	var ic := CurrencyIcon.new()
	ic.kind = kind
	ic.custom_minimum_size = Vector2(sz, sz)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ic


func _tile(n: int, prem: bool) -> Control:
	var pr := p()
	var col := PREMIUM if prem else FREE
	var reached := n <= int(pr.pass.level)
	var ready := PassSystem.can_claim(pr, n, prem)
	var claimed := PassSystem.is_claimed(pr, n, prem)
	var locked_buy := prem and not PassSystem.is_premium(pr)
	var wrap := MarginContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_stretch_ratio = 1.25 if prem else 1.0
	wrap.add_theme_constant_override("margin_top", 6)
	wrap.add_theme_constant_override("margin_bottom", 6)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	wrap.add_child(b)
	var bg := Color("4a2590") if prem else Color("1f3076")
	if claimed:
		bg = bg.darkened(0.45)
	elif ready:
		bg = bg.lightened(0.12)
	var st := SkinBox.make(bg, 20, UI.GREEN if ready else (col if not claimed else col.darkened(0.55)), 3 if ready else 2, 8.0, 5.0, 0.09, 6)
	for k in ["normal", "hover"]:
		b.add_theme_stylebox_override(k, st)
	b.add_theme_stylebox_override("pressed", st.tinted(bg.lightened(0.1), true))
	var h := UI.hbox(10)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_bottom = -5 if not ready else -34
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var r := Economy.resolve(pr, PassSystem.reward(n, prem))
	var kit: Array = r.get("kit", [])
	var two := r.size() > 1 or kit.size() > 1
	# peças do kit: a arte da peça de verdade e o nível que ela vai ter (nada sorteado)
	for cat in kit:
		var kl := Economy.kit_level(pr)
		var kb: BoxContainer = UI.vbox(0) if two else UI.hbox(6)
		kb.alignment = BoxContainer.ALIGNMENT_CENTER
		kb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pi := MenuIcon.new().part(String(cat), kl)
		var ps := 48.0 if ready else 58.0
		pi.custom_minimum_size = Vector2(ps, ps)
		pi.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kb.add_child(pi)
		if not (ready and two):
			var kn := UI.label("Nv %d" % kl, 20 if two else 24, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
			kn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			kb.add_child(kn)
		h.add_child(kb)
	for k in ["diamonds", "tokens", "credits"]:
		if int(r.get(k, 0)) <= 0:
			continue
		var one: BoxContainer = UI.vbox(0) if two else UI.hbox(6)
		one.alignment = BoxContainer.ALIGNMENT_CENTER
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var isz := 46.0 if ready else 56.0
		var ic := reward_icon(k, isz)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		one.add_child(ic)
		var amount := UI.fmt_int(int(r[k]))
		if not (ready and two):
			var al := UI.label(amount, 22 if two else 28, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER)
			al.mouse_filter = Control.MOUSE_FILTER_IGNORE
			one.add_child(al)
		h.add_child(one)
	if claimed:
		h.modulate = Color(0.6, 0.62, 0.75, 0.55)
		var ck := ListKit.done_mark(44.0)
		UI.place(ck, Vector2(1, 0), Vector2(-50, 6), Vector2(42, 42))
		b.add_child(ck)
	elif ready:
		var tag := UI.label("RESGATAR", 19, UI.INK, "Black", HORIZONTAL_ALIGNMENT_CENTER)
		var tp := PanelContainer.new()
		tp.add_theme_stylebox_override("panel", UI.box(UI.GREEN, 13, Color(0, 0, 0, 0), 0, 2))
		tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tp.add_child(tag)
		tp.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		tp.offset_left = 12
		tp.offset_right = -12
		tp.offset_top = -40
		tp.offset_bottom = -12
		b.add_child(tp)
		var tw := h.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		tw.tween_property(h, "position:y", -4.0, 0.55).as_relative()
		tw.tween_property(h, "position:y", 4.0, 0.55).as_relative()
	else:
		if not reached and not (n == int(pr.pass.level) + 1):
			h.modulate = Color(0.86, 0.88, 1.0, 0.72)
		if locked_buy or not reached:
			var lk := MenuIcon.new().setup("lock", Color.WHITE if locked_buy else Color(1, 1, 1, 0.5))
			UI.place(lk, Vector2(1, 0), Vector2(-36, 6), Vector2(30, 30))
			b.add_child(lk)
	UI.press_fx(b)
	b.pressed.connect(func():
		if PassSystem.can_claim(pr, n, prem):
			var got := PassSystem.claim(pr, n, prem)
			_burst(b, col)
			_done("Nível %d: %s" % [n, _got_text(got)])
		elif locked_buy:
			toast("Prêmio do Passe Premium.", "info")
		elif not reached:
			toast("Chegue ao nível %d do passe para liberar." % n, "info"))
	return wrap


## Texto do que foi recebido, com o nome das peças da nave.
func _got_text(r: Dictionary) -> String:
	var t: Array[String] = []
	for k in ["credits", "tokens", "diamonds"]:
		if int(r.get(k, 0)) > 0:
			t.append("+%s %s" % [UI.fmt_int(int(r[k])), Economy.NAMES[k]])
	for pt in r.get("parts", []):
		t.append("%s nível %d" % [ShipStats.CAT_NAMES[pt.cat], int(pt.level)])
	return "  ·  ".join(t.slice(0, 4)) + (" …" if t.size() > 4 else "")


func _claim_all() -> void:
	_done("Recebido: " + _got_text(PassSystem.claim_all(p())))


## Fagulhas na cor da trilha saindo do prêmio resgatado (ficam acima da tela, sobrevivem ao refresh).
func _burst(at: Control, col: Color) -> void:
	var host: Node = main.overlay if main else self
	var fx := CPUParticles2D.new()
	fx.position = at.get_global_rect().get_center()
	fx.amount = 26
	fx.lifetime = 0.7
	fx.one_shot = true
	fx.explosiveness = 0.95
	fx.spread = 180.0
	fx.gravity = Vector2(0, 420)
	fx.initial_velocity_min = 140.0
	fx.initial_velocity_max = 340.0
	fx.texture = load("res://assets/textures/glow.png")
	fx.scale_amount_min = 0.05
	fx.scale_amount_max = 0.16
	fx.color = col.lightened(0.25)
	host.add_child(fx)
	fx.emitting = true
	fx.finished.connect(fx.queue_free)


# ───────────────────────── desafios ─────────────────────────

func _challenges(v: VBoxContainer) -> void:
	var pr := p()
	var list: Array = DataDB.progression().pass.challenges.duplicate()
	var left := 0
	for c in list:
		if not pr.pass.challenges_done.has(c.id):
			left += 1
	v.add_child(UI.label("%d desafio%s em aberto nesta temporada" % [left, "" if left == 1 else "s"], 19, UI.MUTED, "Bold"))
	list.sort_custom(func(a, b): return int(pr.pass.challenges_done.has(a.id)) < int(pr.pass.challenges_done.has(b.id)))
	for c in list:
		v.add_child(_challenge_row(c))


func _challenge_row(c: Dictionary) -> Control:
	var pr := p()
	var done: bool = pr.pass.challenges_done.has(c.id)
	var prog := PassSystem.challenge_progress(pr, c)
	var pnl := ListKit.row("done" if done else "normal")
	var h := UI.hbox(14)
	pnl.add_child(h)
	h.add_child(ListKit.badge(ListKit.STAT_ICON.get(String(c.get("stat", "")), "missions"), UI.GREEN if done else Color("8f7bff"), 60.0, done))
	var info := UI.vbox(6)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UI.label(c.desc, 22, Color.WHITE if not done else UI.MUTED, "Bold"))
	if done:
		info.add_child(UI.label("Concluído", 18, UI.GREEN, "Bold"))
	else:
		info.add_child(ListKit.progress(prog, int(c.target), Color("8f7bff"), 10))
	h.add_child(info)
	h.add_child(ListKit.xp_chip(int(c.xp), 22, done))
	return pnl


func _done(msg: String) -> void:
	Audio.play("reward")
	Save.save_now()
	Events.currencies_changed.emit()
	toast(msg, "good")
	var sc := content.get_parent() as ScrollContainer
	var y := sc.scroll_vertical if sc else 0
	refresh()
	# fica no mesmo ponto da trilha depois de resgatar
	await get_tree().process_frame
	if is_instance_valid(content):
		(content.get_parent() as ScrollContainer).scroll_vertical = y


## Linha dos níveis: trilho vertical que se enche até o nível atual e disco com o número.
class Spine extends Control:
	var n := 1
	var level := 0
	var frac := 0.0
	var last := false

	func _draw() -> void:
		var cx := size.x * 0.5
		var cy := size.y * 0.5
		var off := Color(0.1, 0.12, 0.28)
		var on := Color("ffc23a")
		if n > 1:
			_seg(cx, 0.0, cy, on if n <= level else off, (n - 1 == level), 0.5, 0.5)
		if not last:
			_seg(cx, cy, size.y, on if n < level else off, n == level, 0.0, 0.5)
		var reached := n <= level
		var nxt := n == level + 1
		var r := 27.0
		draw_circle(Vector2(cx, cy + 3), r + 3.0, Color(0, 0, 0.05, 0.45), true, -1.0, true)
		draw_circle(Vector2(cx, cy), r + 3.0, on if reached else (Color("8f7bff") if nxt else Color("39457e")), true, -1.0, true)
		draw_circle(Vector2(cx, cy), r - 1.0, Color("e79a12") if reached else Color("1a2250"), true, -1.0, true)
		if reached:
			draw_circle(Vector2(cx, cy - 3), r - 5.0, Color("ffc23a"), true, -1.0, true)
		var f := UI.font("Black")
		var fs := 27
		var w := f.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(cx - w * 0.5, cy + fs * 0.36), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("3a2204") if reached else Color.WHITE)

	## Trecho do trilho; partial = o nível em andamento enche conforme o XP (f0..f0+span do intervalo).
	func _seg(cx: float, y0: float, y1: float, col: Color, partial: bool, f0: float, span: float) -> void:
		draw_line(Vector2(cx, y0), Vector2(cx, y1), Color(0.02, 0.03, 0.1), 16.0)
		draw_line(Vector2(cx, y0), Vector2(cx, y1), col, 10.0)
		if partial:
			var k := clampf((frac - f0) / span, 0.0, 1.0)
			if k > 0.0:
				draw_line(Vector2(cx, y0), Vector2(cx, lerpf(y0, y1, k)), Color("ffc23a"), 10.0)


## Anel do nível atual: arco que mostra o XP até o próximo nível.
class LevelRing extends Control:
	var value := 0.0
	var level := 0
	var _shown := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		create_tween().tween_method(func(x: float):
			_shown = x
			queue_redraw(), 0.0, value, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 7.0
		draw_circle(c, r + 5.0, Color(0.02, 0.02, 0.1, 0.7), true, -1.0, true)
		draw_arc(c, r, 0, TAU, 64, Color(1, 1, 1, 0.14), 9.0, true)
		if _shown > 0.005:
			draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * _shown, 64, Color("ffc23a"), 9.0, true)
			for a in [-PI * 0.5, -PI * 0.5 + TAU * _shown]:
				draw_circle(c + Vector2(cos(a), sin(a)) * r, 4.5, Color("ffc23a"), true, -1.0, true)
		var f := UI.font("Black")
		var s := "NÍVEL"
		draw_string(f, Vector2(c.x - f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x * 0.5, c.y - 14), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("ffdf94"))
		s = str(level)
		draw_string(f, Vector2(c.x - f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x * 0.5, c.y + 28), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 42, Color.WHITE)
