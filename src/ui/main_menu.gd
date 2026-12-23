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
## Tema de cada tela: título, frase, ícone, cor de destaque e segunda cor da nebulosa.
const THEME := {
	"home": ["", "", "flag", Color("ffc02e"), Color("7a4dff")],
	"garage": ["HANGAR", "Monte, funda e evolua sua nave", "wrench", Color("22c4f0"), Color("3a5cff")],
	"drivers": ["PILOTOS", "Escolha quem assume o comando", "helmet", Color("ff7f45"), Color("c33dff")],
	"leagues": ["LIGAS", "Suba do Bronze até o Campeão", "trophy", Color("ffb52e"), Color("e0457a")],
	"circuits": ["CIRCUITOS", "24 pistas pela galáxia", "map", Color("1fcfb8"), Color("2f7bff")],
	"gp": ["COSMOS PRIX", "16 pilotos, 4 rodadas, sem cartas", "cup", Color("ff4f72"), Color("8a4dff")],
	"pass": ["RACING PASS", "Suba de nível e resgate prêmios", "ticket", Color("a06bff"), Color("ff4fb0")],
	"missions": ["MISSÕES", "Objetivos do dia e conquistas", "target", Color("37d684"), Color("1f8fff")],
	"settings": ["AJUSTES", "Som, controles e privacidade", "gear", Color("7d9be6"), Color("4d6bff")],
	"shop": ["LOJA", "Diamantes, ofertas e pilotos", "shop", Color("ff58c4"), Color("7a4dff")],
	"prerace": ["", "", "flag", Color("ffc02e"), Color("7a4dff")],
}
## Telas sem aba própria acendem a aba "Corrida".
const DOCK_OF := {"shop": "shop", "garage": "garage", "drivers": "drivers", "leagues": "leagues"}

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
## Enquadramento de cada peça no Hangar: giro, altura (fração da distância), distância e ponto.
const PART_VIEW := {
	"thruster": {"yaw": 0.72, "h": 0.30, "dist": 4.5, "at": Vector3(0.0, 0.62, 1.35)},
	"wings": {"yaw": 2.0, "h": 0.46, "dist": 4.5, "at": Vector3(0.7, 0.55, 0.3)},
	"hull": {"yaw": PI - 0.5, "h": 0.24, "dist": 4.5, "at": Vector3(0.0, 0.6, -0.75)},
	"shield": {"yaw": PI - 1.0, "h": 0.40, "dist": 4.2, "at": Vector3(0.0, 0.92, 0.0)},
	"reactor": {"yaw": 1.2, "h": 0.62, "dist": 4.2, "at": Vector3(0.0, 1.0, 0.75)},
}
var garage_zoom := 1.0        ## afasta a câmera do Hangar em telas curtas (16:9)
const GARAGE_DIST := 6.7
var focus_cat := ""        ## peça em foco no Hangar ("" = visão geral)
var _focus_left := 0.0     ## tempo até voltar sozinho à visão geral (0 = fica)
var _idle_t := 0.0
var _g := {"yaw": 0.0, "h": 0.28, "dist": 7.3, "at": Vector3.ZERO}   ## câmera do Hangar (suavizada)
var _gv := {"yaw": 0.0, "h": 0.0, "dist": 0.0, "at": Vector3.ZERO}   ## velocidades
var _track_sun: DirectionalLight3D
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
var backdrop_mat: ShaderMaterial
var dock: Dock
var overlay: Control            ## janelas (acima do cabeçalho e das abas)
var veil: ColorRect            ## clarão/escurecida ao trocar a cena 3D (pista ↔ hangar)
var _slide := 0.0              ## posição das camadas do fundo (paralaxe entre abas)
var _amounts: Dictionary = {}  ## moeda → {chip, lbl}
var _touches := {}
var _pinch0 := 0.0
var _history: Array[String] = []
var safe := Vector2.ZERO       ## recuo do entalhe (x) e da barra de gestos (y), ver SafeArea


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
	bm.set_shader_parameter("tex", load("res://assets/ui/tex/nebula.png"))
	backdrop.material = bm
	backdrop_mat = bm
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.resized.connect(func(): bm.set_shader_parameter("aspect", backdrop.size.x / maxf(1.0, backdrop.size.y)))
	veil = ColorRect.new()
	veil.color = Color(0.01, 0.015, 0.05)
	veil.modulate.a = 0.0
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(veil)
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
	dock = Dock.new()
	dock.picked.connect(func(id):
		if id == current_name:
			return
		_on_screen(id, {}))
	root_ui.add_child(dock)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(overlay)
	toast_box = UI.vbox(8)
	UI.place(toast_box, Vector2(0.5, 1), Vector2(-320, -200 - Dock.H - 24), Vector2(640, 200))
	toast_box.alignment = BoxContainer.ALIGNMENT_END
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(toast_box)
	Engine.max_fps = 60            # telas de 120 Hz: menu fluido sem gastar bateria à toa
	AutoQuality.apply_scale(get_viewport())
	Events.settings_changed.connect(func(): AutoQuality.apply_scale(get_viewport()))
	_apply_safe()
	root_ui.resized.connect(_apply_safe)
	# em alguns aparelhos o recuo da câmera só é informado depois do primeiro quadro
	get_tree().create_timer(0.7).timeout.connect(_apply_safe)
	Events.screen_requested.connect(_on_screen)
	Events.toast.connect(_toast)
	Events.currencies_changed.connect(_update_currencies)
	Events.profile_changed.connect(_on_profile)
	Audio.music("music_menu")
	GameManager.refresh_time_systems()
	_on_screen(GameManager.return_screen if GameManager.return_screen != "" else "home", {})
	GameManager.return_screen = "home"
	if Save.last_status == "backup":
		_toast("Progresso recuperado do backup.", "warn")
	LoadingScreen.close(get_tree())
	if OS.has_feature("mobile"):
		print("MENU PRONTO tela=%s recuo=%s qualidade=%d video=%s" % [DisplayServer.window_get_size(), safe, AutoQuality.level(), RenderingServer.get_video_adapter_name()])
	QAAutoplay.attach_if_requested(self)
	# acabou de vencer: bom momento para (de vez em quando) pedir uma avaliação na Play Store
	var last := GameManager.last_summary
	if int(last.get("pos", 99)) == 1 and not last.has("asked"):
		last.asked = true
		get_tree().create_timer(1.6).timeout.connect(func():
			if not is_instance_valid(coach):
				Play.maybe_ask_review(Save.profile, GameManager.now()))


## Recua o conteúdo para longe da câmera e da barra de gestos; fundos continuam em tela cheia.
func _apply_safe() -> void:
	var s := SafeArea.insets(get_viewport())
	if s == safe:
		return
	safe = s
	screen_holder.offset_top = s.x
	screen_holder.offset_bottom = -s.y
	topbar.offset_top = s.x
	topbar.offset_bottom = s.x + 190.0
	dock.offset_top = -Dock.H - s.y
	dock.offset_bottom = -s.y
	toast_box.offset_top = -200 - Dock.H - 24 - s.y
	toast_box.offset_bottom = -Dock.H - 24 - s.y
	if current:
		current.refresh()


## Showroom: o carro do jogador parado no grid de largada do circuito da próxima etapa
## (pista, arquibancadas, cenário e luz do próprio circuito). A câmera orbita o carro.
func _build_showroom() -> void:
	var pr := Save.profile
	var cid: String = DataDB.stage(int(pr.leagues.unlocked)).get("circuit", "reta_trovao")
	var track := DataDB.track(cid)
	var builder := TrackBuilder.new()
	builder.build(track, self)
	var envb := EnvironmentBuilder.new()
	envb.build(track, builder, self, "medium" if OS.has_feature("mobile") else "high")
	_track_sun = envb.sun
	builder.set_start_lights(0)
	turntable = Node3D.new()
	turntable.transform = track.transform_at(-7.0, 0.0)
	_track_xf = turntable.transform
	add_child(turntable)
	car = ShipVisual.new()
	car.showroom = true
	turntable.add_child(car)
	_refresh_car()
	holo = _holo_platform()
	turntable.add_child(holo)
	# luz de vitrine: a nave se destaca da pista em qualquer mundo (chave quente + recorte frio)
	for l in [[Vector3(3.4, 4.2, 4.6), Color(1.0, 0.95, 0.86), 5.5], [Vector3(-3.6, 2.6, 2.2), Color(0.55, 0.8, 1.0), 3.6]]:
		var key := OmniLight3D.new()
		key.position = l[0]
		key.light_color = l[1]
		key.light_energy = l[2]
		key.omni_range = 9.0
		key.omni_attenuation = 1.4
		key.shadow_enabled = false
		holo.add_child(key)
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
			_hangar_env = hangar.environment()
		hangar.root.visible = true
		turntable.global_transform = hangar.lift_transform()
		cam.environment = _hangar_env
		_track_sun.visible = false
		# entrada: a câmera chega de longe, girando até a frente da nave
		focus_cat = ""
		_g = {"yaw": GARAGE_YAW + 0.95, "h": 0.46, "dist": 12.0, "at": Vector3(0, 0.6, 0)}
		_gv = {"yaw": 0.0, "h": 0.0, "dist": 0.0, "at": Vector3.ZERO}
		cam_target_dist = GARAGE_DIST
	else:
		if hangar:
			hangar.root.visible = false
		cam.environment = null
		_track_sun.visible = true
		turntable.transform = _track_xf


var _hangar_env: Environment


## Amortecimento crítico: parte e chega devagar, sem passar do ponto.
static func damp(cur, vel, to, time: float, dt: float) -> Array:
	var w := 2.0 / time
	var x := w * dt
	var ex := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var ch = cur - to
	var tmp = (vel + ch * w) * dt
	return [to + (ch + tmp) * ex, (vel - tmp * w) * ex]


## Hangar: a câmera viaja até a peça; hold > 0 volta sozinha à visão geral depois desse tempo.
func focus_part(cat: String, hold := 0.0) -> void:
	focus_cat = cat
	_focus_left = hold
	auto_spin = true
	_spin_t = 0.0
	if cat != "":
		car.highlight(cat)


## Ponto da peça na nave, no espaço do hangar.
func part_point(anchor: Vector3) -> Vector3:
	return hangar.root.to_local(car.global_transform * anchor)


func _garage_camera(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_spin_t += dt
	if focus_cat != "" and _focus_left > 0.0:
		_focus_left -= dt
		if _focus_left <= 0.0:
			focus_cat = ""
			_spin_t = 0.0
	if not auto_spin and _touches.is_empty():
		_idle_t += dt
		if _idle_t > 5.0:
			auto_spin = true
			_spin_t = 0.0
			cam_target_dist = GARAGE_DIST
	else:
		_idle_t = 0.0
	if not auto_spin:
		# dedo no comando: gira com inércia
		if _touches.is_empty():
			yaw_vel = lerpf(yaw_vel, 0.0, minf(1.0, dt * 3.0))
			_g.yaw += yaw_vel * dt
		_gv.yaw = 0.0
		focus_cat = ""
	else:
		var v: Dictionary = PART_VIEW.get(focus_cat, {})
		var ty: float = float(v.yaw) + sin(_spin_t * 0.5) * 0.10 if not v.is_empty() else GARAGE_YAW + sin(_spin_t * 0.24) * 0.62
		var to: float = float(_g.yaw) + angle_difference(float(_g.yaw), ty)
		var r := damp(float(_g.yaw), float(_gv.yaw), to, 0.75, dt)
		_g.yaw = r[0]
		_gv.yaw = r[1]
	var fv: Dictionary = PART_VIEW.get(focus_cat, {"h": 0.27, "dist": cam_target_dist, "at": Vector3(0, 0.36, 0)})
	for key: String in ["h", "dist", "at"]:
		var r := damp(_g[key], _gv[key], fv[key], 0.62, dt)
		_g[key] = r[0]
		_gv[key] = r[1]
	yaw = _g.yaw
	cam_dist = float(_g.dist) * garage_zoom
	cam_focus = _g.at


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
	root.set_meta("rings", root.get_child_count() - 1)
	return root


func _refresh_car() -> void:
	var pr := Save.profile
	var d := DataDB.driver(pr.active_driver)
	var team := Color(d.get("team_color", "#d7261e"))
	car.setup(Profile.equipped_levels(pr), team, Color("f2f2f2") if team.v > 0.35 else team.lightened(0.6), Color(d.get("helmet", "#ffcc00")))


func _on_profile() -> void:
	_refresh_car()
	_build_topbar(false)


## Posição de câmera por tela. Na tela inicial a câmera fica atrás do carro, levemente de lado
## (como a visão da largada); na garagem ela orbita o carro (arrastar gira, pinça aproxima).
func set_camera_mode(mode: String) -> void:
	match mode:
		"home":
			cam_target_dist = 6.5
			cam_focus = Vector3(0, -0.45, 0)
			yaw = 0.42
			yaw_vel = 0.0
		"garage":
			cam_target_dist = GARAGE_DIST
		_:
			cam_target_dist = 9.5
			cam_focus = Vector3(0, -1.0, 0)


func _process(delta: float) -> void:
	if current_name == "garage":
		_garage_camera(delta)
	elif current_name == "home":
		_spin_t += delta
		yaw_vel = lerpf(yaw_vel, 0.0, delta * 3.0)
		yaw += yaw_vel * delta + cos(_spin_t * 0.35) * 0.035 * delta
	if current_name != "garage":
		cam_dist = lerpf(cam_dist, cam_target_dist, minf(1.0, delta * 5.0))
	# órbita no referencial do carro (+Z = atrás do carro)
	var hk: float = float(_g.h) if current_name == "garage" else 0.4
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
		for i in int(holo.get_meta("rings")):
			holo.get_child(i).rotation.y += delta * (0.6 if i % 2 == 0 else -0.45)


## Gestos no showroom (garagem): arrastar gira, pinça aproxima.
## Dedo encostou: só registra; a câmera automática continua até virar arrasto (toque curto escolhe).
func touch_began(ev: InputEventScreenTouch) -> void:
	_touches[ev.index] = ev.position
	if _touches.size() == 2:
		var pts: Array = _touches.values()
		_pinch0 = (pts[0] as Vector2).distance_to(pts[1])


func showroom_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_touches[ev.index] = ev.position
		else:
			_touches.erase(ev.index)
		if _touches.size() == 2:
			var pts: Array = _touches.values()
			_pinch0 = (pts[0] as Vector2).distance_to(pts[1])
	elif ev is InputEventScreenDrag:
		_touches[ev.index] = ev.position
		if auto_spin:
			auto_spin = false
			yaw_vel = 0.0
			cam_target_dist = clampf(float(_g.dist), 4.4, 9.2)
		if _touches.size() == 1:
			_g.yaw += ev.relative.x * 0.008
			yaw_vel = ev.velocity.x * 0.004
		elif _touches.size() == 2:
			var pts: Array = _touches.values()
			var d := (pts[0] as Vector2).distance_to(pts[1])
			if _pinch0 > 0.0:
				cam_target_dist = clampf(cam_target_dist * _pinch0 / d, 4.4, 9.2)
			_pinch0 = d
	elif ev is InputEventMagnifyGesture:
		cam_target_dist = clampf(cam_target_dist / ev.factor, 4.4, 9.2)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_target_dist = clampf(cam_target_dist - 0.5, 4.4, 9.2)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_target_dist = clampf(cam_target_dist + 0.5, 4.4, 9.2)


func _on_screen(name: String, a: Dictionary) -> void:
	if not SCREENS.has(name):
		name = "home"
	var going_back := bool(a.get("no_history", false))
	var old := current
	var old_name := current_name
	if name == "home":
		_history.clear()
	elif old_name != "" and old_name != name and not going_back:
		_history.append(old_name)
	var first := old_name == ""
	# lado de onde a tela nova vem: segue a ordem das abas; fora delas, avança/volta
	var from_i := Dock.index_of(DOCK_OF.get(old_name, "home"))
	var to_i := Dock.index_of(DOCK_OF.get(name, "home"))
	var dir := signi(to_i - from_i)
	if dir == 0:
		dir = -1 if going_back or name == "home" else 1
	current_name = name
	screen_focus_y = -1.0
	var s: Screen = SCREENS[name].new()
	s.main = self
	s.args = a
	s.title = THEME[name][0]
	s.animate_entry = not first
	UI.animate_bars = not first
	screen_holder.add_child(s)
	UI.animate_bars = false
	current = s
	auto_spin = name == "garage"
	_spin_t = 0.0
	set_camera_mode(name)
	car.visible = name in ["home", "garage", "prerace"]
	holo.visible = name == "home"
	_place_ship(name == "garage")
	topbar.visible = name != "prerace"
	dock.visible = name != "prerace"
	dock.select(DOCK_OF.get(name, "home"), THEME[name][3], not first)
	_refresh_badges()
	_build_topbar(not first)
	if not first:
		Audio.play("swipe", -9.0, 1.0 + 0.05 * dir, 0.03)
	_transition(old, old_name, s, name, dir, first)
	coach_later(0.7)


# ───────────────────────── tutorial dos menus ─────────────────────────

var coach: Coach


## Mostra a próxima lição que fizer sentido nesta tela, depois que ela terminou de entrar.
func coach_later(delay: float) -> void:
	if is_instance_valid(coach):
		coach.queue_free()
	coach = null
	if not Coach.enabled():
		return
	var at := current
	get_tree().create_timer(delay).timeout.connect(func():
		if at == current and is_instance_valid(at) and not at.has_meta("modal") and not is_instance_valid(coach):
			_coach_step())


func _coach_step() -> void:
	var pr := Save.profile
	var can_draw: bool = int(pr.currencies.credits) >= Economy.draw_cost(pr) and int(pr.draw.count) == 0
	match current_name:
		"home":
			if int(pr.stats.races) == 0 and not Coach.done("start"):
				_lesson("start", _btn_rect.bind("play_btn", 8.0),
					"Eu sou a Nadia, sua instrutora. Sua nave já está no grid: vamos para a primeira corrida!", "Boas-vindas ao COSMO RACERS!")
			elif can_draw and not Coach.done("hangar"):
				_lesson("hangar", func() -> Rect2: return dock.tab_rect("garage"),
					"Suas Moedas já pagam uma peça nova. Abra o Hangar para deixar a nave mais rápida.", "Hora de evoluir!")
		"garage":
			Coach.mark("hangar")
			if can_draw and not Coach.done("draw"):
				_lesson("draw", _btn_rect.bind("draw_btn", 6.0),
					"Cada sorteio traz uma peça: propulsor, casco, asas, escudo ou reator.", "Sorteie sua primeira peça")
			elif int(pr.draw.count) > 0 and not Coach.done("parts"):
				_lesson("parts", Callable(), "Toque numa peça para instalar na nave. Duas peças iguais, do mesmo nível, se fundem numa mais forte!", "Instalar e fundir")


## Área de um botão da tela atual (vazia no quadro em que a tela acabou de trocar).
func _btn_rect(prop: String, grow: float) -> Rect2:
	var b = current.get(prop) if is_instance_valid(current) else null
	return (b as Control).get_global_rect().grow(grow) if b is Control and is_instance_valid(b) else Rect2()


## target vazio = lição de leitura, com botão "ENTENDI".
func _lesson(id: String, target: Callable, text: String, head: String) -> void:
	Coach.mark(id)
	coach = Coach.new()
	coach.target = target
	coach.gesture = Coach.Gesture.TAP if target.is_valid() else Coach.Gesture.NONE
	root_ui.add_child(coach)
	root_ui.move_child(coach, overlay.get_index())     # janelas (ex.: "sair do jogo?") abrem por cima da lição
	var close := func() -> void:
		if is_instance_valid(coach):
			coach.queue_free()
		coach = null
	coach.tapped.connect(close)
	coach.skipped.connect(func():
		for k in ["start", "race", "hangar", "draw", "parts"]:
			Coach.mark(k)
		close.call())
	coach.say(text, head, "" if target.is_valid() else "ENTENDI")


## Troca de tela: a antiga sai inteira para um lado enquanto a nova entra pelo outro (mesma curva,
## como páginas lado a lado); o fundo desliza em paralaxe e muda de cor.
const TR := 0.36

func _transition(old: Screen, old_name: String, s: Screen, name: String, dir: int, first: bool) -> void:
	var th: Array = THEME[name]
	var had_bd := old_name != "" and not old_name in ["home", "garage", "prerace"]
	var has_bd := not name in ["home", "garage", "prerace"]
	var w := maxf(root_ui.size.x, 720.0)
	if first:
		backdrop.visible = has_bd
		_slide = Dock.index_of(DOCK_OF.get(name, "home"))
		backdrop_mat.set_shader_parameter("slide", _slide)
		_set_accents(th[3], th[4])
		s.modulate.a = 0.0
		s.create_tween().tween_property(s, "modulate:a", 1.0, 0.25)
		return
	if old:
		old.propagate_call("set_mouse_filter", [Control.MOUSE_FILTER_IGNORE])
		old.set_process_input(false)
	s.position.x = dir * w
	if (name == "garage") != (old_name == "garage"):
		veil.modulate.a = 1.0
		veil.create_tween().set_trans(Tween.TRANS_SINE).tween_property(veil, "modulate:a", 0.0, 0.5)
	# montar a tela pode custar um quadro longo: o movimento só começa depois dele (sem salto)
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(s) or s != current:
		if is_instance_valid(old):
			old.queue_free()
		return
	if is_instance_valid(old):
		var x0 := old.position.x
		var to := old.create_tween().set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		to.tween_property(old, "position:x", -dir * w, TR * (1.0 - 0.35 * minf(absf(x0) / w, 1.0)))
		to.tween_callback(old.queue_free)
	s.create_tween().set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT).tween_property(s, "position:x", 0.0, TR)
	# fundo: fica parado entre duas telas de lista; entra/sai junto quando a outra mostra o 3D
	if _bd_tw:
		_bd_tw.kill()
	_bd_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	if has_bd:
		var same := had_bd and backdrop.visible
		if not same:
			_set_accents(th[3], th[4])
			backdrop.position.x = dir * w
		backdrop.visible = true
		_bd_tw.tween_property(backdrop, "position:x", 0.0, TR)
		if same:
			var c0: Color = _acc[0]
			var c1: Color = _acc[1]
			_bd_tw.tween_method(func(k: float): _set_accents(c0.lerp(th[3], k), c1.lerp(th[4], k)), 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE)
	elif backdrop.visible:
		_bd_tw.tween_property(backdrop, "position:x", -dir * w, TR)
		_bd_tw.chain().tween_callback(func(): backdrop.visible = false)
	var target := _slide + dir
	_bd_tw.tween_method(func(k: float):
		_slide = k
		backdrop_mat.set_shader_parameter("slide", k), _slide, target, 0.7)


var _bd_tw: Tween
var _acc := [Color("ffc02e"), Color("7a4dff")]

func _set_accents(a: Color, b: Color) -> void:
	_acc = [a, b]
	backdrop_mat.set_shader_parameter("accent", a)
	backdrop_mat.set_shader_parameter("accent2", b)


func _refresh_badges() -> void:
	var pr := Save.profile
	dock.set_badge("shop", ShopSystem.free_count(pr, GameManager.now()))
	var home_n := MissionSystem.claimable_count(pr) + PassSystem.claimable_count(pr)
	dock.set_badge("home", home_n if current_name != "home" else 0)


# ───────────────────────── deslizar o dedo entre abas ─────────────────────────
# Um arrasto horizontal leva a tela junto com o dedo; ao soltar passado o limite (ou com
# velocidade) troca para a aba vizinha, senão volta com mola.
const SWIPE_START := 26.0
const SWIPE_GO := 110.0
var _sw_id := -1
var _sw_p0 := Vector2.ZERO
var _sw_on := false
var _sw_v := 0.0


func _swipe_allowed(pos: Vector2) -> bool:
	if current == null or current_name == "prerace" or current.has_meta("modal") or is_instance_valid(coach):
		return false
	if pos.y < 190.0 + safe.x or pos.y > root_ui.size.y - Dock.H - safe.y:
		return false
	if current_name == "settings":
		return false      # controles deslizantes de volume
	if current_name == "garage":
		return pos.x < 44.0 or pos.x > root_ui.size.x - 44.0   # o hangar usa arrastar (girar nave, peças)
	return true


func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if _sw_id == -1 and _swipe_allowed(ev.position):
				_sw_id = ev.index
				_sw_p0 = ev.position
				_sw_on = false
				_sw_v = 0.0
		elif ev.index == _sw_id:
			_sw_id = -1
			if _sw_on:
				_sw_on = false
				get_viewport().set_input_as_handled()
				_swipe_end(ev.position.x - _sw_p0.x)
	elif ev is InputEventScreenDrag and ev.index == _sw_id:
		var d: Vector2 = ev.position - _sw_p0
		_sw_v = lerpf(_sw_v, ev.velocity.x, 0.5)
		if not _sw_on:
			if absf(d.y) > SWIPE_START:
				_sw_id = -1       # é rolagem vertical
			elif absf(d.x) > SWIPE_START and absf(d.x) > absf(d.y) * 1.8:
				_sw_on = true
				_release_presses()
		if _sw_on and current:
			var x := d.x - signf(d.x) * SWIPE_START
			if _swipe_target(-signi(int(d.x))) == "":
				x *= 0.25          # fim das abas: resistência
			current.position.x = x
			get_viewport().set_input_as_handled()
	elif ev is InputEventMouse and _sw_on and ev.device != -77:
		get_viewport().set_input_as_handled()


## Solta qualquer botão que já estava sob o dedo quando o gesto virou "deslizar".
func _release_presses() -> void:
	var far := Vector2(-5000, -5000)
	var mv := InputEventMouseMotion.new()
	mv.device = -77
	mv.position = far
	mv.global_position = far
	mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(mv, true)
	var up := InputEventMouseButton.new()
	up.device = -77
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = far
	up.global_position = far
	get_viewport().push_input(up, true)


func _swipe_target(dir: int) -> String:
	var i := Dock.index_of(DOCK_OF.get(current_name, "home"))
	if not DOCK_OF.has(current_name) and current_name != "home":
		return "home" if dir < 0 else ""     # subtela: deslizar para a direita volta
	i += dir
	return Dock.TABS[i][0] if i >= 0 and i < Dock.TABS.size() else ""


func _swipe_end(dx: float) -> void:
	var dir := -signi(int(dx))
	var to := _swipe_target(dir)
	if to != "" and (absf(dx) > SWIPE_GO or (absf(_sw_v) > 650.0 and signf(_sw_v) == signf(dx))):
		if to == "home" and not DOCK_OF.has(current_name):
			back()
		else:
			_on_screen(to, {})
	elif current:
		current.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(current, "position:x", 0.0, 0.3)


func back() -> void:
	Audio.play("back", -4.0)
	var prev: String = "home" if _history.is_empty() else _history.pop_back()
	_on_screen(prev, {"no_history": true})


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		go_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()


## Botão (ou gesto) voltar do Android: fecha a janela aberta, depois volta de tela e, na tela
## inicial, pergunta antes de sair.
func go_back() -> void:
	if current == null or LoadingScreen.current(get_tree()) != null:
		return
	if current.handle_back():
		Audio.play("back", -6.0)
	elif current_name != "home":
		back()
	else:
		DeviceLog.mark("PERGUNTA SAIR")
		current.confirm("Sair do COSMO RACERS?\nSeu progresso já está salvo.", func():
			Save.save_now()
			get_tree().quit(), "SAIR DO JOGO", "CONTINUAR JOGANDO")


func _build_topbar(animate := true) -> void:
	for c in topbar.get_children():
		c.queue_free()
	_amounts.clear()
	var pr := Save.profile
	if current_name != "home" and THEME[current_name][0] != "":
		var th: Array = THEME[current_name]
		topbar.add_child(HeaderBar.new().setup(th[0], th[1], th[2], th[3], animate))
	var row := UI.hbox(10)
	row.position = Vector2(18, 22)
	row.size = Vector2(maxf(720.0, root_ui.size.x) - 36.0, 64)
	topbar.add_child(row)
	if current_name != "home":
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(72, 64)
		b.add_theme_font_override("font", UI.font("Black"))
		b.add_theme_font_size_override("font_size", 48)
		var bc: Color = Color("2a4088").lerp((THEME[current_name][3] as Color).darkened(0.35), 0.45)
		var bn := SkinBox.make(bc, 20, Color(0, 0, 0, 0), 0, 6.0, 6.0, 0.14, 0)
		b.add_theme_stylebox_override("normal", bn)
		b.add_theme_stylebox_override("hover", bn.tinted(bc.lightened(0.06)))
		b.add_theme_stylebox_override("pressed", bn.tinted(bc.darkened(0.05), true))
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
	var keys := ["credits", "tokens", "diamonds"]
	for i in keys.size():
		var k: String = keys[i]
		if i > 0:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(18, 0)
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var dv := ColorRect.new()
			dv.color = Color(1, 1, 1, 0.13)
			dv.position = Vector2(8, 14)
			dv.size = Vector2(2, 26)
			gap.add_child(dv)
			ph.add_child(gap)
		var e := UI.hbox(6)
		var ic := CurrencyIcon.new()
		ic.kind = k
		ic.custom_minimum_size = Vector2(40, 40)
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
		var amt := UI.label(UI.fmt_int(int(pr.currencies.get(k, 0))), 24, Color.WHITE, "Black")
		amt.name = "Amount"
		amt.add_theme_constant_override("outline_size", 5)
		amt.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.08))
		amt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		e.add_child(amt)
		ph.add_child(e)
		_amounts[k] = {"chip": e, "lbl": amt}
		_shown_currency[k] = int(pr.currencies.get(k, 0))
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


## Só os valores: o cabeçalho não é refeito quando uma moeda muda.
func _update_currencies() -> void:
	for k in _amounts:
		if is_instance_valid(_amounts[k].lbl):
			_animate_currency(k, int(Save.profile.currencies.get(k, 0)), _amounts[k].chip, _amounts[k].lbl)
	_refresh_badges()


var _shown_currency: Dictionary = {}


## Valor de moeda que mudou: conta do valor antigo ao novo e o chip dá um pulo.
func _animate_currency(k: String, val: int, chip: Control, lbl: Label) -> void:
	var prev := int(_shown_currency.get(k, val))
	_shown_currency[k] = val
	if prev == val or lbl == null:
		return
	lbl.text = UI.fmt_int(prev)
	if val > prev:
		Audio.play("coins", -7.0)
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
