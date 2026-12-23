class_name QAAutoplay
extends Node
## Modo de verificação automática (QA): joga sozinho e salva capturas de tela.
## Uso: godot --path . <cena> -- --qa-shots=/caminho [--qa-times=1,4,9] [--qa-quit=30]
## Não é ativado em uso normal (só com o argumento na linha de comando).

var out_dir := ""
var times: Array[float] = [1.0, 4.0, 9.0, 16.0]
var quit_at := 40.0
var _warped := false
var t := 0.0
var shot_i := 0
var scene: Node


static func args() -> Dictionary:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--qa-"):
			var kv := s.substr(5).split("=", true, 1)
			a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	return a


static func attach_if_requested(parent: Node) -> QAAutoplay:
	var a := args()
	if not a.has("shots"):
		return null
	var q := QAAutoplay.new()
	q.out_dir = a.shots
	q.scene = parent
	if a.has("times"):
		q.times.clear()
		for x in String(a.times).split(","):
			q.times.append(float(x))
	if a.has("quit"):
		q.quit_at = float(a.quit)
	if a.has("speed"):
		Engine.time_scale = float(a.speed)
		Engine.max_physics_steps_per_frame = 32
	if a.has("screen") and parent.has_method("_on_screen"):
		if a.screen == "prerace":
			GameManager.call_deferred("start_league", int(Save.profile.leagues.unlocked))
		else:
			# --qa-id=<id>: abre a tela já com esse item selecionado (ex.: piloto)
			parent.call_deferred("_on_screen", String(a.screen), {"id": String(a.id)} if a.has("id") else {})
	if a.has("pass"):
		# --qa-pass=<nível>[,premium]: estado do passe para capturas
		PassSystem.refresh(Save.profile, GameManager.now())
		var pv := String(a.pass).split(",")
		Save.profile.pass.level = int(pv[0])
		Save.profile.pass.xp = 180
		Save.profile.pass.claimed = range(1, maxi(1, int(pv[0]) - 1))
		if pv.size() > 1:
			Save.profile.pass.premium = true
			Save.profile.pass.claimed_premium = range(1, maxi(1, int(pv[0]) - 2))
	if a.has("levels"):
		# --qa-levels=<n>[,n2..n5]: nível das peças equipadas (propulsor, casco, asas, escudo, reator)
		var lvs := String(a.levels).split(",")
		for i in ShipStats.CATS.size():
			PartInventory.find(Save.profile, int(Save.profile.equipped[ShipStats.CATS[i]])).level = int(lvs[mini(i, lvs.size() - 1)])
		if parent.has_method("_refresh_car"):
			parent.call_deferred("_refresh_car")
	if a.has("noui") and parent.get("ui_layer") != null:
		parent.ui_layer.visible = false
	if a.has("yaw") and parent.get("yaw") != null:
		parent.set_deferred("yaw", float(a.yaw))
		parent.set_deferred("auto_spin", false)
	q.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(q)
	DirAccess.make_dir_recursive_absolute(q.out_dir)
	return q


func _process(delta: float) -> void:
	t += delta
	_autoplay()
	var a := args()
	if a.has("warp") and t >= float(a.warp) and scene.get("sim") != null and not _warped:
		# pula para os últimos metros (testa a chegada sem correr a prova toda)
		_warped = true
		var sm: RaceSim = scene.get("sim")
		var jump := sm.race_len - 130.0 - sm.player.dist
		for r in sm.racers:
			r.dist += jump
	if a.has("finish") and t >= float(a.finish) and scene.has_method("_finish") and not bool(scene.get("_done")):
		scene.call("_finish")
	if a.has("rewards") and t >= float(a.rewards) and not has_meta("rew"):
		var hud = scene.get("hud")
		if hud != null and not hud.last_summary.is_empty():
			set_meta("rew", true)
			hud._rewards_page(hud.last_summary)
	# --qa-pause=t: abre a pausa da corrida no instante t
	if a.has("pause") and t >= float(a.pause) and not has_meta("paused") and scene.get("hud") != null:
		set_meta("paused", true)
		scene.get("hud").show_pause(true)
	# --qa-call=metodo[:metodo2]: chama métodos da tela atual (verificação de pop-ups);
	# no Hangar: inspect_<peça> foca a peça, install_<peça> toca o efeito, tap_<x>_<y> toca na tela
	if a.has("call") and t >= 0.8 and not has_meta("called"):
		set_meta("called", true)
		var cur = scene.get("current")
		if cur != null:
			for m in String(a.call).split(":"):
				if m == "select_first":
					var parts: Array = cur.call("_inv_parts")
					if not parts.is_empty():
						cur.set("selected", int(parts[0].uid))
						cur.call("refresh")
				elif m == "back":
					scene.call("go_back")
				elif m.begins_with("inspect_"):
					cur.call("_inspect", m.trim_prefix("inspect_"))
				elif m.begins_with("install_"):
					cur.call("_install_fx", m.trim_prefix("install_"), int(cur.call("_levels")[m.trim_prefix("install_")]))
				elif m.begins_with("tap_"):
					# tap_<x>_<y>: toque curto de verdade (px de interface)
					for down in [true, false]:
						var te := InputEventScreenTouch.new()
						te.position = Vector2(float(m.get_slice("_", 1)), float(m.get_slice("_", 2)))
						te.pressed = down
						get_viewport().push_input(te, true)
				elif m == "scroll_end":
					for sc in cur.find_children("*", "ScrollContainer", true, false):
						(sc as ScrollContainer).scroll_vertical = 100000
				elif m == "tab1":
					cur.set("tab", 1)
					cur.call("refresh")
				elif cur.has_method(m):
					cur.call(m)
	# --qa-nav=tela@segundos: troca de tela no meio da execução (verificação das transições)
	if a.has("nav") and not has_meta("nav") and t >= float(String(a.nav).get_slice("@", 1)):
		set_meta("nav", true)
		scene.call("_on_screen", String(a.nav).get_slice("@", 0), {})
	# --qa-swipe=x0,y0,x1,y1@segundos: arrasta um dedo simulado (0,3 s) e imprime a tela resultante
	if a.has("swipe") and t >= float(String(a.swipe).get_slice("@", 1)):
		_sim_swipe(String(a.swipe).get_slice("@", 0).split_floats(","))
	if shot_i < times.size() and t >= times[shot_i]:
		var img := get_viewport().get_texture().get_image()
		var name := "%s/%s_%02d.png" % [out_dir, String(args().get("screen", scene.name)).to_lower(), shot_i]
		img.save_png(name)
		print("QA shot ", name, "  draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		var sm = scene.get("sim")
		if sm != null:
			var pc: Node3D = scene.get("cars")[sm.player.idx]
			print("  car=", pc.global_position, " cam=", scene.get("cam").global_position, " lane=", sm.player.lane, " x=", sm.player.x, " d=", sm.player.dist)
		shot_i += 1
	if t >= quit_at:
		get_tree().quit()


var _sw := -1

func _sim_swipe(q: PackedFloat64Array) -> void:
	const N := 14
	_sw += 1
	if _sw > N + 40:
		return
	var a0 := Vector2(q[0], q[1])
	var a1 := Vector2(q[2], q[3])
	var xf := get_viewport().get_final_transform()   # eventos crus chegam em pixels da janela
	var mk := func(ev: InputEvent, pos: Vector2) -> void:
		ev.set("index", 0)
		ev.set("position", xf * pos)
		Input.parse_input_event(ev)
	if _sw == 0 or _sw == N:
		var ev := InputEventScreenTouch.new()
		ev.pressed = _sw == 0
		mk.call(ev, a0 if _sw == 0 else a1)
	elif _sw < N:
		var ev := InputEventScreenDrag.new()
		ev.relative = xf.basis_xform((a1 - a0) / N)
		ev.velocity = ev.relative * 60.0
		mk.call(ev, a0.lerp(a1, float(_sw) / N))
	elif _sw == N + 40:
		print("QA swipe -> ", scene.get("current_name"), " cena=", get_tree().current_scene.name, " x=", scene.get("current").position.x)


## Tutorial da corrida (--qa-coach): fotografa cada lição e faz o gesto pedido.
var _learn_t := 0.0
var _learn_n := 0

func _autolearn(sim: RaceSim, l: RaceCoach) -> void:
	if l.coach == null:
		_learn_t = 0.0
		if sim.phase == RaceSim.Phase.RUNNING and l.step in [3, 4]:
			return
		if l.step == 5:
			scene.hud.steer.emit(0, false)
		return
	_learn_t += get_process_delta_time()
	if _learn_t < 1.1:
		return
	_learn_t = -99.0
	get_viewport().get_texture().get_image().save_png("%s/lesson_%d.png" % [out_dir, _learn_n])
	print("QA lição ", _learn_n, " passo ", l.step, " d=", sim.player.dist, " t=", sim.time)
	_learn_n += 1
	if sim.phase == RaceSim.Phase.GATE:
		scene.hud._pick(0)
	elif l.step == 1:
		scene.hud.hold.emit(true)
	elif l.step in [3, 4]:
		scene.hud.steer.emit(1 if l.step == 3 else -1, true)
	else:
		l.coach.tapped.emit()


func _autoplay() -> void:
	if not ("sim" in scene) or scene.sim == null:
		return
	var sim: RaceSim = scene.sim
	if is_instance_valid(scene.get("lesson")):
		_autolearn(sim, scene.lesson)
		return
	if sim.phase == RaceSim.Phase.RUNNING and args().has("give") and not has_meta("given") and sim.time > float(args().get("giveat", 2.5)):
		# --qa-give=escudo_lendario,missil_raro,rear,...: aplica cartas ao jogador (e "rear" põe um rival
		# lento logo à frente na mesma faixa, para mostrar a batida traseira)
		set_meta("given", true)
		for id in String(args().give).split(","):
			if id == "rear":
				var o: Racer = sim.nearest_ahead(sim.player, 200.0)
				if o == null:
					o = sim.racers[(sim.player.idx + 1) % sim.racers.size()]
				o.dist = sim.player.dist + 9.0
				o.lane = sim.player.lane
				o.lane_from = o.lane
				o.lane_t = 1.0
				o.x = sim.player.x
				o.speed = sim.player.speed * 0.6
			elif id == "target":
				var o2: Racer = sim.nearest_ahead(sim.player, 200.0)
				if o2 == null:
					o2 = sim.racers[(sim.player.idx + 1) % sim.racers.size()]
				o2.dist = sim.player.dist + 45.0
			else:
				sim.events.append_array(CardSystem.apply(sim, sim.player, id))
	if sim.phase == RaceSim.Phase.COUNTDOWN:
		sim.set_hold(sim.player.charge < 0.8)
	elif sim.phase == RaceSim.Phase.RUNNING and args().has("steer"):
		# --qa-steer=<t0>,<t1>,<dir>: segura a direção entre t0 e t1 (s de simulação)
		var sv := String(args().steer).split(",")
		var want := int(sv[2]) if sim.time >= float(sv[0]) and sim.time < float(sv[1]) else 0
		if want != sim.player.steer_dir:
			sim.player_steer(want, true)
	elif sim.phase == RaceSim.Phase.RUNNING and args().has("jump") and not has_meta("jumped") and sim.time > 2.0:
		# --qa-jump=<m>: leva o pelotão para <m> metros da linha de chegada (testa a chegada)
		set_meta("jumped", true)
		var pd: float = sim.player.dist
		for r in sim.racers:
			r.dist = sim.race_len - float(args().jump) + (r.dist - pd)
			var gi := 0
			for gd in sim.gate_dists:
				if gd < r.dist:
					gi += 1
			r.gate_idx = gi
			var pi := 0
			for pd2 in sim.pad_dists:
				if pd2 < r.dist:
					pi += 1
			r.pad_idx = pi
		if scene.has_method("_snap_prev"):
			scene.call("_snap_prev")
	elif sim.phase == RaceSim.Phase.GATE and t > 0.0:
		# deixa a tela de cartas visível por um instante antes de escolher
		if not has_meta("gate_t"):
			set_meta("gate_t", t)
		if t - float(get_meta("gate_t")) > float(args().get("cardhold", 1.2)):
			remove_meta("gate_t")
			scene.hud._pick(0)
	elif sim.phase == RaceSim.Phase.RUNNING and sim.player.ai == null:
		sim.player.ai = AIBrain.from_driver(DataDB.driver(sim.player.driver_id), 5)
