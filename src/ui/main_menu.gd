extends Node3D
## Cena principal: showroom 3D (carro em plataforma giratória, luz cinematográfica) +
## barra superior persistente (nível, XP, moedas) + navegação entre telas.

const SCREENS := {
	"home": preload("res://src/ui/screens/home_screen.gd"),
	"garage": preload("res://src/ui/screens/garage_screen.gd"),
	"drivers": preload("res://src/ui/screens/drivers_screen.gd"),
	"leagues": preload("res://src/ui/screens/leagues_screen.gd"),
	"circuits": preload("res://src/ui/screens/circuits_screen.gd"),
	"gp": preload("res://src/ui/screens/gp_screen.gd"),
	"pass": preload("res://src/ui/screens/pass_screen.gd"),
	"missions": preload("res://src/ui/screens/missions_screen.gd"),
	"settings": preload("res://src/ui/screens/settings_screen.gd"),
	"prerace": preload("res://src/ui/screens/prerace_screen.gd"),
	"shop": preload("res://src/ui/screens/shop_screen.gd"),
}
const TITLES := {"garage": "HANGAR", "drivers": "PILOTOS", "leagues": "LIGAS", "circuits": "CIRCUITOS", "gp": "COSMOS PRIX",
	"pass": "RACING PASS", "missions": "MISSÕES", "settings": "CONFIGURAÇÕES", "shop": "LOJA"}

var car: ShipVisual
var turntable: Node3D
var cam: Camera3D
var holo: Node3D
var hangar: HangarBuilder
var _track_xf := Transform3D()
const HANGAR_ORIGIN := Vector3(9000, 0, 0)
var cam_dist := 7.2
var cam_target_dist := 7.2
var yaw := 0.6
var yaw_vel := 0.25
var auto_spin := true
var _spin_t := 0.0
## centro do arco da câmera automática no Hangar: 3/4 dianteiro da nave (+Z = traseira)
const GARAGE_YAW := PI - 0.6
var cam_focus := Vector3(0, 0.55, 0)
var screen_focus_y := -1.0   ## y (px de interface) onde o centro da nave deve aparecer; <0 = centro da tela
var ui_layer: CanvasLayer
var root_ui: Control
var topbar: Control
var screen_holder: Control
var current: Screen
var current_name := ""
var toast_box: VBoxContainer
var backdrop: ColorRect
var _touches := {}
var _pinch0 := 0.0
var _history: Array[String] = []


static var _opened := false


func _ready() -> void:
	if not _opened:
		_opened = true
		LoadingScreen.open(get_tree(), "CARREGANDO", 0.6)
	_build_showroom()
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	root_ui = Control.new()
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_PASS
	ui_layer.add_child(root_ui)
	backdrop = ColorRect.new()
	var bm := ShaderMaterial.new()
	bm.shader = load("res://assets/shaders/space_backdrop.gdshader")
	backdrop.material = bm
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.resized.connect(func(): bm.set_shader_parameter("aspect", backdrop.size.x / maxf(1.0, backdrop.size.y)))
	root_ui.add_child(backdrop)
	screen_holder = Control.new()
	screen_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_holder.mouse_filter = Control.MOUSE_FILTER_PASS
	root_ui.add_child(screen_holder)
	topbar = Control.new()
	topbar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	topbar.custom_minimum_size = Vector2(0, 190)
	topbar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_ui.add_child(topbar)
	toast_box = UI.vbox(8)
	UI.place(toast_box, Vector2(0.5, 1), Vector2(-320, -330), Vector2(640, 200))
	toast_box.alignment = BoxContainer.ALIGNMENT_END
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(toast_box)
	Events.screen_requested.connect(_on_screen)
	Events.toast.connect(_toast)
	Events.currencies_changed.connect(_build_topbar)
	Events.profile_changed.connect(_on_profile)
	Audio.music("music_menu")
	GameManager.refresh_time_systems()
	_on_screen(GameManager.return_screen if GameManager.return_screen != "" else "home", {})
	GameManager.return_screen = "home"
	if Save.last_status == "backup":
		_toast("Progresso recuperado do backup.", "warn")
	LoadingScreen.close(get_tree())
	QAAutoplay.attach_if_requested(self)


## Showroom: o carro do jogador parado no grid de largada do circuito da próxima etapa
## (pista, arquibancadas, cenário e luz do próprio circuito). A câmera orbita o carro.
func _build_showroom() -> void:
	var pr := Save.profile
	var cid: String = DataDB.stage(int(pr.leagues.unlocked)).get("circuit", "reta_trovao")
	if DataDB.circuit(cid).get("lighting", "") in ["noite", "por_do_sol"]:
		cid = "reta_trovao"
	var track := DataDB.track(cid)
	var builder := TrackBuilder.new()
	builder.build(track, self)
	var envb := EnvironmentBuilder.new()
	envb.build(track, builder, self, "medium" if OS.has_feature("mobile") else "high")
	builder.set_start_lights(0)
	turntable = Node3D.new()
	turntable.transform = track.transform_at(-7.0, 0.0)
	_track_xf = turntable.transform
	add_child(turntable)
	car = ShipVisual.new()
	turntable.add_child(car)
	_refresh_car()
	holo = _holo_platform()
	turntable.add_child(holo)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 55.0
	cam.far = 2600.0
	add_child(cam)
	cam.make_current()
	yaw = 0.3
	yaw_vel = 0.0


## No Hangar a nave vai para o elevador da oficina (construída na primeira visita);
## nas outras telas volta ao grid de largada do circuito.
func _place_ship(in_hangar: bool) -> void:
	if in_hangar:
		if hangar == null:
			hangar = HangarBuilder.new()
			hangar.build(self, HANGAR_ORIGIN, "medium" if OS.has_feature("mobile") else "high")
		hangar.root.visible = true
		turntable.global_transform = hangar.lift_transform()
	else:
		if hangar:
			hangar.root.visible = false
		turntable.transform = _track_xf


## Plataforma holográfica do Hangar: anéis luminosos girando sob a nave.
func _holo_platform() -> Node3D:
	var root := Node3D.new()
	root.visible = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.2, 0.85, 1.0, 0.85)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var radii := [1.7, 2.35, 3.1, 4.0]
	for i in radii.size():
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		var r: float = radii[i]
		var th := 0.05 if i % 2 == 0 else 0.03
		tm.inner_radius = r - th
		tm.outer_radius = r + th
		tm.rings = 64
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position.y = 0.04 + 0.01 * i
		ring.scale = Vector3(1.0, 0.3, 1.0)
		root.add_child(ring)
	var disc := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(9.5, 9.5)
	disc.mesh = pm
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_texture = TrackBuilder.tex("glow")
	dm.albedo_color = Color(0.1, 0.55, 1.0, 0.7)
	disc.material_override = dm
	disc.position.y = 0.03
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	return root


func _refresh_car() -> void:
	var pr := Save.profile
	var d := DataDB.driver(pr.active_driver)
	var team := Color(d.get("team_color", "#d7261e"))
	car.setup(Profile.equipped_levels(pr), team, Color("f2f2f2") if team.v > 0.35 else team.lightened(0.6), Color(d.get("helmet", "#ffcc00")))


func _on_profile() -> void:
	_refresh_car()
	_build_topbar()


## Posição de câmera por tela. Na tela inicial a câmera fica atrás do carro, levemente de lado
## (como a visão da largada); na garagem ela orbita o carro (arrastar gira, pinça aproxima).
func set_camera_mode(mode: String) -> void:
	match mode:
		"home":
			cam_target_dist = 8.0
			cam_focus = Vector3(0, -1.7, 0)
			yaw = 0.3
			yaw_vel = 0.0
		"garage":
			cam_target_dist = 8.4
			cam_focus = Vector3(0, 0.3, 0)
		_:
			cam_target_dist = 9.5
			cam_focus = Vector3(0, -1.0, 0)


func _process(delta: float) -> void:
	if current_name == "garage":
		if auto_spin:
			# vaivém suave pelo arco da frente do hangar (a equipe trabalha atrás da nave)
			_spin_t += delta
			yaw = lerpf(yaw, GARAGE_YAW + sin(_spin_t * 0.21) * 0.75, minf(1.0, delta * 1.6))
		else:
			yaw_vel = lerpf(yaw_vel, 0.0, delta * 3.0)
			yaw += yaw_vel * delta
	cam_dist = lerpf(cam_dist, cam_target_dist, minf(1.0, delta * 5.0))
	# órbita no referencial do carro (+Z = atrás do carro)
	var hk := 0.24 if current_name == "garage" else 0.4
	var local := Vector3(sin(yaw), 0.0, cos(yaw)) * cam_dist * 0.92 + Vector3(0, cam_dist * hk, 0)
	var focus := cam_focus + Vector3(0, 0.6, 0)
	var xf := turntable.global_transform
	cam.global_position = xf * (focus + local)
	cam.look_at(xf * focus, Vector3.UP)
	if screen_focus_y >= 0.0:
		# inclina a câmera para a nave cair no ponto pedido da tela (vale para qualquer proporção)
		var vis := get_viewport().get_visible_rect().size
		var tan_v := tan(deg_to_rad(cam.fov) * 0.5) * vis.y / maxf(vis.x, 1.0)
		var ndc_y := 1.0 - 2.0 * screen_focus_y / maxf(vis.y, 1.0)
		cam.rotate_object_local(Vector3.RIGHT, -atan(ndc_y * tan_v))
	car.animate(0.0, 0.0, 0.0, delta)
	if holo.visible:
		holo.rotation.y += delta * 0.25
		for i in holo.get_child_count() - 1:
			holo.get_child(i).rotation.y += delta * (0.6 if i % 2 == 0 else -0.45)


## Gestos no showroom (garagem): arrastar gira, pinça aproxima.
func showroom_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_touches[ev.index] = ev.position
		else:
			_touches.erase(ev.index)
		if _touches.size() == 2:
			var pts: Array = _touches.values()
			_pinch0 = (pts[0] as Vector2).distance_to(pts[1])
		auto_spin = false
	elif ev is InputEventScreenDrag:
		_touches[ev.index] = ev.position
		if _touches.size() == 1:
			yaw += ev.relative.x * 0.008
			yaw_vel = ev.velocity.x * 0.004
		elif _touches.size() == 2:
			var pts: Array = _touches.values()
			var d := (pts[0] as Vector2).distance_to(pts[1])
			if _pinch0 > 0.0:
				cam_target_dist = clampf(cam_target_dist * _pinch0 / d, 4.2, 11.0)
			_pinch0 = d
	elif ev is InputEventMagnifyGesture:
		cam_target_dist = clampf(cam_target_dist / ev.factor, 4.2, 11.0)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_target_dist = clampf(cam_target_dist - 0.5, 4.2, 11.0)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_target_dist = clampf(cam_target_dist + 0.5, 4.2, 11.0)


func _on_screen(name: String, a: Dictionary) -> void:
	if not SCREENS.has(name):
		name = "home"
	var going_back := bool(a.get("no_history", false))
	var old := current
	if old:
		_dismiss(old, going_back)
	if name == "home":
		_history.clear()
	elif current_name != "" and current_name != name and not going_back:
		_history.append(current_name)
	var first := current_name == ""
	current_name = name
	screen_focus_y = -1.0
	var s: Screen = SCREENS[name].new()
	s.main = self
	s.args = a
	s.title = TITLES.get(name, "")
	s.animate_entry = not first
	screen_holder.add_child(s)
	current = s
	auto_spin = name == "garage"
	_spin_t = 0.0
	set_camera_mode(name)
	car.visible = name in ["home", "garage", "prerace"]
	holo.visible = false
	_place_ship(name == "garage")
	backdrop.visible = not car.visible and name != "prerace"
	topbar.visible = name != "prerace"
	_build_topbar()
	# entrada: desliza do lado de onde veio + fade
	var dx := -70.0 if going_back else 70.0
	s.modulate.a = 0.0
	s.position.x = dx
	var tw := s.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 1.0, 0.22)
	tw.tween_property(s, "position:x", 0.0, 0.32)


## Saída da tela anterior: desliza para o lado oposto e some (sem receber toques).
func _dismiss(old: Screen, going_back: bool) -> void:
	old.propagate_call("set_mouse_filter", [Control.MOUSE_FILTER_IGNORE])
	old.set_process_input(false)
	var tw := old.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(old, "modulate:a", 0.0, 0.16)
	tw.tween_property(old, "position:x", 60.0 if going_back else -60.0, 0.16)
	tw.chain().tween_callback(old.queue_free)


func back() -> void:
	Audio.play("back", -4.0)
	var prev: String = "home" if _history.is_empty() else _history.pop_back()
	_on_screen(prev, {"no_history": true})


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE and current_name != "home":
		back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if current_name != "home":
			back()
		else:
			Save.save_now()
			get_tree().quit()


func _build_topbar() -> void:
	for c in topbar.get_children():
		c.queue_free()
	var pr := Save.profile
	if current_name != "home":
		# vidro escuro com gradiente, filete âmbar e sombra projetada sobre o conteúdo
		var grad := Gradient.new()
		grad.set_color(0, Color(0.03, 0.05, 0.12, 0.98))
		grad.set_color(1, Color(0.07, 0.1, 0.22, 0.94))
		var gt := GradientTexture2D.new()
		gt.gradient = grad
		gt.fill_from = Vector2(0.5, 0.0)
		gt.fill_to = Vector2(0.5, 1.0)
		gt.width = 4
		gt.height = 64
		var bg := TextureRect.new()
		bg.texture = gt
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		topbar.add_child(bg)
		var sg := Gradient.new()
		sg.set_color(0, Color(0, 0, 0.03, 0.55))
		sg.set_color(1, Color(0, 0, 0.03, 0.0))
		var st := GradientTexture2D.new()
		st.gradient = sg
		st.fill_from = Vector2(0.5, 0.0)
		st.fill_to = Vector2(0.5, 1.0)
		st.width = 4
		st.height = 32
		var shadow := TextureRect.new()
		shadow.texture = st
		shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shadow.stretch_mode = TextureRect.STRETCH_SCALE
		shadow.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		shadow.offset_top = 0
		shadow.offset_bottom = 26
		shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		topbar.add_child(shadow)
		var lg := Gradient.new()
		lg.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		lg.colors = PackedColorArray([UI.YELLOW, UI.ORANGE, Color(UI.ORANGE, 0.0)])
		var lt := GradientTexture2D.new()
		lt.gradient = lg
		lt.width = 128
		lt.height = 2
		var line := TextureRect.new()
		line.texture = lt
		line.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		line.stretch_mode = TextureRect.STRETCH_SCALE
		line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		line.offset_top = -4
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		topbar.add_child(line)
		line.scale.x = 0.0
		line.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(line, "scale:x", 1.0, 0.5)
	var row := UI.hbox(10)
	row.position = Vector2(18, 22)
	row.size = Vector2(684, 64)
	topbar.add_child(row)
	if current_name != "home":
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(72, 64)
		b.add_theme_font_override("font", UI.font("Black"))
		b.add_theme_font_size_override("font_size", 48)
		var bn := SkinBox.make(UI.PANEL2, 18, UI.LINE, 2, 6.0, 5.0, 0.1, 0)
		b.add_theme_stylebox_override("normal", bn)
		b.add_theme_stylebox_override("hover", bn.tinted(UI.GRAPHITE))
		b.add_theme_stylebox_override("pressed", bn.tinted(UI.GRAPHITE, true))
		b.pressed.connect(back)
		UI.press_fx(b)
		UI.button_icon(b, "back", Color.WHITE, 34.0)
		row.add_child(b)
	else:
		# piloto ativo (bandeira da nação fictícia) + nível do jogador
		var d := DataDB.driver(pr.active_driver)
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", SkinBox.make(Color(0.035, 0.05, 0.13, 0.95), 31, Color(1.0, 0.8, 0.32, 0.5), 2, 10.0, 0.0, 0.14, 14))
		chip.custom_minimum_size = Vector2(0, 62)
		var ch := UI.hbox(10)
		chip.add_child(ch)
		var flag := ColorRect.new()
		flag.color = Color(d.get("nation_color", "#c8102e"))
		flag.custom_minimum_size = Vector2(30, 20)
		flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ch.add_child(flag)
		var nm := UI.label(String(d.get("name", "")).split(" ")[0], 24, Color.WHITE, "Bold")
		ch.add_child(nm)
		ch.add_child(UI.label("Nv %d" % int(pr.level), 18, UI.YELLOW, "Bold"))
		chip.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed:
				_on_screen("drivers", {}))
		row.add_child(chip)
	row.add_child(UI.spacer())
	# moedas agrupadas numa única barra premium (vidro escuro, filete dourado, divisórias)
	var pill := PanelContainer.new()
	var pst := SkinBox.make(Color(0.035, 0.05, 0.13, 0.95), 31, Color(1.0, 0.8, 0.32, 0.5), 2, 10.0, 0.0, 0.14, 0)
	pst.content_margin_left = 8
	pst.content_margin_right = 16
	pst.content_margin_top = 4
	pst.content_margin_bottom = 4
	pill.add_theme_stylebox_override("panel", pst)
	pill.custom_minimum_size = Vector2(0, 62)
	var ph := UI.hbox(0)
	pill.add_child(ph)
	var keys := ["diamonds", "credits", "fragments", "materials", "tokens"]
	for i in keys.size():
		var k: String = keys[i]
		if i > 0:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(12, 0)
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var dv := ColorRect.new()
			dv.color = Color(1, 1, 1, 0.13)
			dv.position = Vector2(5, 14)
			dv.size = Vector2(2, 26)
			gap.add_child(dv)
			ph.add_child(gap)
		var e := UI.hbox(4)
		var ic := CurrencyIcon.new()
		ic.kind = k
		ic.custom_minimum_size = Vector2(32, 32)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		e.add_child(ic)
		UI.shine(ic, 6.0, float(i) * 0.9, 0.45)
		# toque numa moeda: diz para que serve (diamantes também abrem a loja)
		e.mouse_filter = Control.MOUSE_FILTER_STOP
		e.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed:
				Events.toast.emit(Economy.USES.get(k, ""), "info")
				ic.pivot_offset = ic.size * 0.5
				var tw := ic.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(ic, "scale", Vector2(1.3, 1.3), 0.1)
				tw.tween_property(ic, "scale", Vector2.ONE, 0.25)
				if k == "diamonds" and current_name != "shop":
					_on_screen("shop", {}))
		var amt := UI.label(UI.fmt_int(int(pr.currencies.get(k, 0))), 20, Color.WHITE, "Black")
		amt.name = "Amount"
		amt.add_theme_constant_override("outline_size", 5)
		amt.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.08))
		amt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		e.add_child(amt)
		ph.add_child(e)
		_animate_currency(k, int(pr.currencies.get(k, 0)), e, amt)
	row.add_child(pill)
	if current_name == "home":
		var gear := Button.new()
		gear.focus_mode = Control.FOCUS_NONE
		gear.custom_minimum_size = Vector2(56, 56)
		gear.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		gear.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		gear.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		var gi := MenuIcon.new().setup("gear")
		gi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		gear.add_child(gi)
		gear.pressed.connect(func(): _on_screen("settings", {}))
		row.add_child(gear)
	if current_name != "home" and current:
		var acc := ColorRect.new()
		acc.color = UI.YELLOW
		acc.position = Vector2(26, 120)
		acc.size = Vector2(8, 40)
		acc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		topbar.add_child(acc)
		var t := UI.label(current.title, 46, Color.WHITE, "Black")
		t.position = Vector2(46, 106)
		t.add_theme_constant_override("outline_size", 6)
		t.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.1, 0.9))
		t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		t.add_theme_constant_override("shadow_offset_y", 4)
		t.add_theme_constant_override("shadow_offset_x", 0)
		topbar.add_child(t)
		t.modulate.a = 0.0
		t.position.x = 80
		var tw := t.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(t, "position:x", 46.0, 0.4)
		tw.tween_property(t, "modulate:a", 1.0, 0.25)


var _shown_currency: Dictionary = {}


## Valor de moeda que mudou: conta do valor antigo ao novo e o chip dá um pulo.
func _animate_currency(k: String, val: int, chip: Control, lbl: Label) -> void:
	var prev := int(_shown_currency.get(k, val))
	_shown_currency[k] = val
	if prev == val or lbl == null:
		return
	lbl.text = UI.fmt_int(prev)
	var tw := lbl.create_tween()
	tw.tween_method(func(x: float): lbl.text = UI.fmt_int(int(round(x))), float(prev), float(val), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	get_tree().process_frame.connect(func():
		if not is_instance_valid(chip):
			return
		chip.pivot_offset = chip.size * 0.5
		chip.scale = Vector2(1.2, 1.2)
		chip.modulate = Color(1.6, 1.5, 1.0) if val > prev else Color(1.3, 0.8, 0.8)
		var t2 := chip.create_tween().set_parallel(true).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		t2.tween_property(chip, "scale", Vector2.ONE, 0.7)
		t2.tween_property(chip, "modulate", Color.WHITE, 0.5).set_trans(Tween.TRANS_QUAD), CONNECT_ONE_SHOT)


func _toast(text: String, kind: String) -> void:
	var col := UI.TEXT
	match kind:
		"good": col = UI.GREEN
		"warn": col = UI.GOLD
		"bad": col = Color("ff6060")
	var pnl := PanelContainer.new()
	pnl.add_theme_stylebox_override("panel", SkinBox.make(Color(0.05, 0.07, 0.14, 0.96), 18, col, 2, 12.0, 0.0, 0.08, 16))
	var l := UI.label(text, 26, col, "Bold", HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pnl.add_child(l)
	pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_child(pnl)
	UI.pop(pnl, 0.7)
	var tw := pnl.create_tween()
	tw.tween_interval(2.2)
	tw.set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(pnl, "modulate:a", 0.0, 0.35)
	tw.tween_property(pnl, "scale", Vector2(0.85, 0.85), 0.35)
	tw.chain().tween_callback(pnl.queue_free)
