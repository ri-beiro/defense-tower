class_name QAAutoplay
extends Node
## Modo de verificação automática (QA): joga sozinho e salva capturas de tela.
## Uso: godot --path . <cena> -- --qa-shots=/caminho [--qa-times=1,4,9] [--qa-quit=30]
## Não é ativado em uso normal (só com o argumento na linha de comando).

var out_dir := ""
var times: Array[float] = [1.0, 4.0, 9.0, 16.0]
var quit_at := 40.0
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
			parent.call_deferred("_on_screen", String(a.screen), {})
	q.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(q)
	DirAccess.make_dir_recursive_absolute(q.out_dir)
	return q


func _process(delta: float) -> void:
	t += delta
	_autoplay()
	var a := args()
	if a.has("finish") and t >= float(a.finish) and scene.has_method("_finish") and not bool(scene.get("_done")):
		scene.call("_finish")
	if shot_i < times.size() and t >= times[shot_i]:
		var img := get_viewport().get_texture().get_image()
		var name := "%s/%s_%02d.png" % [out_dir, String(args().get("screen", scene.name)).to_lower(), shot_i]
		img.save_png(name)
		print("QA shot ", name)
		var sm = scene.get("sim")
		if sm != null:
			var pc: Node3D = scene.get("cars")[sm.player.idx]
			print("  car=", pc.global_position, " cam=", scene.get("cam").global_position, " lane=", sm.player.lane, " x=", sm.player.x, " d=", sm.player.dist)
		shot_i += 1
	if t >= quit_at:
		get_tree().quit()


func _autoplay() -> void:
	if not ("sim" in scene) or scene.sim == null:
		return
	var sim: RaceSim = scene.sim
	if sim.phase == RaceSim.Phase.COUNTDOWN:
		sim.set_hold(sim.player.charge < 0.8)
	elif sim.phase == RaceSim.Phase.GATE and t > 0.0:
		# deixa a tela de cartas visível por um instante antes de escolher
		if fmod(t, 3.0) > 1.5:
			scene.hud._pick(0)
	elif sim.phase == RaceSim.Phase.RUNNING and sim.player.ai == null:
		sim.player.ai = AIBrain.from_driver(DataDB.driver(sim.player.driver_id), 5)
