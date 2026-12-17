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
}
const TITLES := {"garage": "GARAGEM", "drivers": "PILOTOS", "leagues": "LIGAS", "circuits": "CIRCUITOS", "gp": "GRAND PRIX",
	"pass": "RACING PASS", "missions": "MISSÕES", "settings": "CONFIGURAÇÕES"}

var car: CarVisual
var turntable: Node3D
var cam: Camera3D
var cam_dist := 7.2
var cam_target_dist := 7.2
var yaw := 0.6
var yaw_vel := 0.25
var auto_spin := true
var cam_focus := Vector3(0, 0.55, 0)
var ui_layer: CanvasLayer
var root_ui: Control
var topbar: Control
var screen_holder: Control
var current: Screen
var current_name := ""
var toast_box: VBoxContainer
var backdrop: TextureRect
var _touches := {}
var _pinch0 := 0.0
var _history: Array[String] = []


func _ready() -> void:
	_build_showroom()
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	root_ui = Control.new()
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_PASS
	ui_layer.add_child(root_ui)
	backdrop = TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color("15161b"))
	grad.set_color(1, Color("060608"))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	gt.width = 8
	gt.height = 256
	backdrop.texture = gt
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	QAAutoplay.attach_if_requested(self)


func _build_showroom() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("070709")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("2a2e38")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.0
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("1a1c22")
	sm.sky_horizon_color = Color("3a3f4a")
	sm.ground_bottom_color = Color("050506")
	sm.ground_horizon_color = Color("2a2d34")
	sky.sky_material = sm
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# piso refletivo e anéis de luz
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("0e0f12")
	fm.metallic = 0.6
	fm.roughness = 0.22
	floor_mi.material_override = fm
	add_child(floor_mi)
	turntable = Node3D.new()
	add_child(turntable)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.9
	cm.bottom_radius = 4.0
	cm.height = 0.12
	cm.radial_segments = 64
	disc.mesh = cm
	disc.position.y = 0.06
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color("1b1d23")
	dm.metallic = 0.85
	dm.roughness = 0.3
	disc.material_override = dm
	turntable.add_child(disc)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.95
	tm.outer_radius = 4.05
	tm.rings = 64
	ring.mesh = tm
	ring.position.y = 0.12
	ring.material_override = TrackBuilder.solid(UI.RED, 0.0, 0.4, 3.0)
	add_child(ring)
	car = CarVisual.new()
	car.position.y = 0.12
	turntable.add_child(car)
	_refresh_car()
	# luzes de estúdio
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, 35, 0)
	key.light_energy = 1.4
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 25.0
	add_child(key)
	for s in [-1.0, 1.0]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(6.0 * s, 5.5, 2.0)
		sp.look_at_from_position(sp.position, Vector3(0, 0.4, 0))
		sp.spot_range = 20.0
		sp.spot_angle = 35.0
		sp.light_energy = 7.0
		sp.light_color = Color("ffe9d6") if s < 0 else Color("cfe0ff")
		add_child(sp)
	var rim := OmniLight3D.new()
	rim.position = Vector3(0, 2.5, -5.5)
	rim.light_color = UI.RED
	rim.light_energy = 3.0
	rim.omni_range = 9.0
	add_child(rim)
	# painéis de luz verticais ao fundo
	for i in 7:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.18, 5.0, 0.18)
		bar.mesh = bm
		bar.position = Vector3((i - 3) * 3.2, 2.5, -9.0)
		bar.material_override = TrackBuilder.solid(Color("ffffff") if i % 2 else UI.ORANGE, 0, 0.5, 2.2)
		add_child(bar)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 58.0
	add_child(cam)
	cam.make_current()


func _refresh_car() -> void:
	var pr := Save.profile
	var d := DataDB.driver(pr.active_driver)
	var team := Color(d.get("team_color", "#d7261e"))
	car.setup(Profile.equipped_levels(pr), team, Color("f2f2f2") if team.v > 0.35 else team.lightened(0.6), Color(d.get("helmet", "#ffcc00")))


func _on_profile() -> void:
	_refresh_car()
	_build_topbar()


## Posição de câmera por tela (o carro aparece em destaque em cima ou atrás do conteúdo).
func set_camera_mode(mode: String) -> void:
	match mode:
		"home":
			cam_target_dist = 8.4
			cam_focus = Vector3(0, -1.25, 0)
		"garage":
			cam_target_dist = 7.0
			cam_focus = Vector3(0, -1.6, 0)
		_:
			cam_target_dist = 9.5
			cam_focus = Vector3(0, -1.0, 0)


func _process(delta: float) -> void:
	if auto_spin:
		yaw += yaw_vel * delta
	else:
		yaw_vel = lerpf(yaw_vel, 0.0, delta * 3.0)
		yaw += yaw_vel * delta
	turntable.rotation.y = yaw
	cam_dist = lerpf(cam_dist, cam_target_dist, minf(1.0, delta * 5.0))
	var dir := Vector3(0.0, 0.42, 1.0).normalized()
	cam.position = cam_focus + Vector3(0, 0.6, 0) + dir * cam_dist
	cam.look_at(cam_focus + Vector3(0, 0.6, 0), Vector3.UP)
	car.animate(0.0, 0.0, 0.0, delta)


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
	if current:
		current.queue_free()
	if name == "home":
		_history.clear()
	elif current_name != "" and current_name != name and not a.get("no_history", false):
		_history.append(current_name)
	current_name = name
	var s: Screen = SCREENS[name].new()
	s.main = self
	s.args = a
	s.title = TITLES.get(name, "")
	screen_holder.add_child(s)
	current = s
	auto_spin = name in ["home", "garage"]
	set_camera_mode(name)
	car.visible = name in ["home", "garage"]
	backdrop.visible = not car.visible
	_build_topbar()
	s.modulate.a = 0.0
	s.create_tween().tween_property(s, "modulate:a", 1.0, 0.18)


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
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.04, 0.0 if current_name == "home" else 0.92)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	topbar.add_child(bg)
	var line := ColorRect.new()
	line.color = UI.RED
	line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	line.offset_top = -3
	line.visible = current_name != "home"
	topbar.add_child(line)
	var row := UI.hbox(14)
	row.position = Vector2(22, 26)
	row.size = Vector2(676, 64)
	topbar.add_child(row)
	if current_name != "home":
		var b := Button.new()
		b.text = "‹"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(72, 64)
		b.add_theme_font_override("font", UI.font("Black"))
		b.add_theme_font_size_override("font_size", 48)
		b.add_theme_stylebox_override("normal", UI.box(UI.GRAPHITE, 12, UI.LINE, 1, 0))
		b.add_theme_stylebox_override("hover", UI.box(UI.LINE, 12, UI.LINE, 1, 0))
		b.add_theme_stylebox_override("pressed", UI.box(UI.LINE, 12, UI.LINE, 1, 0))
		b.pressed.connect(back)
		row.add_child(b)
	else:
		# nível do jogador
		var lv := PanelContainer.new()
		lv.add_theme_stylebox_override("panel", UI.box(UI.RED, 12, Color(), 0, 10))
		lv.custom_minimum_size = Vector2(72, 64)
		lv.add_child(UI.label(str(pr.level), 32, Color.WHITE, "Black", HORIZONTAL_ALIGNMENT_CENTER))
		row.add_child(lv)
		var xv := UI.vbox(4)
		xv.custom_minimum_size = Vector2(130, 0)
		xv.add_child(UI.label("NÍVEL", 18, UI.MUTED, "Bold"))
		xv.add_child(UI.bar(float(pr.xp) / Economy.xp_needed(int(pr.level)), UI.ORANGE, 10))
		row.add_child(xv)
	row.add_child(UI.spacer())
	for k in ["credits", "fragments", "materials", "tokens"]:
		var chip := UI.panel(Color(0, 0, 0, 0.5), 22, UI.LINE, 1, 10)
		chip.add_child(UI.currency_chip(k, int(pr.currencies[k]), 22))
		row.add_child(chip)
	if current_name != "home" and current:
		var t := UI.label(current.title, 44, Color.WHITE, "Black")
		t.position = Vector2(26, 108)
		topbar.add_child(t)


func _toast(text: String, kind: String) -> void:
	var col := UI.TEXT
	match kind:
		"good": col = UI.GREEN
		"warn": col = UI.GOLD
		"bad": col = Color("ff6060")
	var pnl := UI.panel(Color(0.06, 0.06, 0.08, 0.95), 14, col, 2, 16)
	var l := UI.label(text, 26, col, "Bold", HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pnl.add_child(l)
	pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_child(pnl)
	UI.pop(pnl)
	var tw := pnl.create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(pnl, "modulate:a", 0.0, 0.4)
	tw.tween_callback(pnl.queue_free)
