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
}
const TITLES := {"garage": "HANGAR", "drivers": "PILOTOS", "leagues": "LIGAS", "circuits": "CIRCUITOS", "gp": "GRAND PRIX",
	"pass": "RACING PASS", "missions": "MISSÕES", "settings": "CONFIGURAÇÕES"}

var car: ShipVisual
var turntable: Node3D
var cam: Camera3D
var holo: Node3D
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
	backdrop = TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color("17233f"))
	grad.set_color(1, Color("080d1a"))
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
			cam_target_dist = 7.4
			cam_focus = Vector3(0, -1.5, 0)
		_:
			cam_target_dist = 9.5
			cam_focus = Vector3(0, -1.0, 0)


func _process(delta: float) -> void:
	if current_name == "garage":
		if auto_spin:
			yaw += 0.22 * delta
		else:
			yaw_vel = lerpf(yaw_vel, 0.0, delta * 3.0)
			yaw += yaw_vel * delta
	cam_dist = lerpf(cam_dist, cam_target_dist, minf(1.0, delta * 5.0))
	# órbita no referencial do carro (+Z = atrás do carro)
	var local := Vector3(sin(yaw), 0.0, cos(yaw)) * cam_dist * 0.92 + Vector3(0, cam_dist * 0.4, 0)
	var focus := cam_focus + Vector3(0, 0.6, 0)
	var xf := turntable.global_transform
	cam.global_position = xf * (focus + local)
	cam.look_at(xf * focus, Vector3.UP)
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
	auto_spin = name == "garage"
	set_camera_mode(name)
	car.visible = name in ["home", "garage", "prerace"]
	holo.visible = name == "garage"
	backdrop.visible = not car.visible and name != "prerace"
	topbar.visible = name != "prerace"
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
	bg.color = Color(0.05, 0.08, 0.15, 0.0 if current_name == "home" else 0.95)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	topbar.add_child(bg)
	var line := ColorRect.new()
	line.color = UI.YELLOW
	line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	line.offset_top = -3
	line.visible = current_name != "home"
	topbar.add_child(line)
	var row := UI.hbox(10)
	row.position = Vector2(18, 22)
	row.size = Vector2(684, 64)
	topbar.add_child(row)
	if current_name != "home":
		var b := Button.new()
		b.text = "‹"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(72, 64)
		b.add_theme_font_override("font", UI.font("Black"))
		b.add_theme_font_size_override("font_size", 48)
		b.add_theme_stylebox_override("normal", UI.box(UI.PANEL2, 16, UI.LINE, 2, 0))
		b.add_theme_stylebox_override("hover", UI.box(UI.GRAPHITE, 16, UI.LINE, 2, 0))
		b.add_theme_stylebox_override("pressed", UI.box(UI.GRAPHITE, 16, UI.YELLOW, 2, 0))
		b.pressed.connect(back)
		row.add_child(b)
	else:
		# piloto ativo (bandeira da nação fictícia) + nível do jogador
		var d := DataDB.driver(pr.active_driver)
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UI.box(Color(0.06, 0.09, 0.17, 0.85), 32, Color(1, 1, 1, 0.25), 2, 14))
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
	for k in ["credits", "fragments", "materials", "tokens"]:
		var cc := PanelContainer.new()
		cc.add_theme_stylebox_override("panel", UI.box(Color(0.06, 0.09, 0.17, 0.85), 30, Color(1, 1, 1, 0.18), 2, 10))
		cc.add_child(UI.currency_chip(k, int(pr.currencies[k]), 20))
		row.add_child(cc)
	if current_name == "home":
		var gear := Button.new()
		gear.focus_mode = Control.FOCUS_NONE
		gear.custom_minimum_size = Vector2(56, 56)
		gear.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		gear.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		gear.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		var gi := MenuIcon.new().setup("gear", Color(0.85, 0.88, 0.95))
		gi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		gear.add_child(gi)
		gear.pressed.connect(func(): _on_screen("settings", {}))
		row.add_child(gear)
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
