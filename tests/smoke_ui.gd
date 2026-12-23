extends SceneTree
## Passeio completo pela interface, como uma pessoa usaria (sem tela): abre todas as telas, usa o botão
## voltar, corre a primeira corrida com o tutorial, pausa, continua, termina e volta ao menu.
## Uso: XDG_DATA_HOME=<pasta vazia> godot --headless --path . -s res://tests/smoke_ui.gd
## Erros de script não derrubam o Godot: a CI também procura "SCRIPT ERROR" na saída.

var fails := 0
var oks := 0


func ck(cond: bool, msg: String) -> void:
	if cond:
		oks += 1
	else:
		fails += 1
		print("FALHA: ", msg)


func wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout


func until(cond: Callable, limit: float) -> bool:
	var t := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t > limit * 1000.0:
			return false
		await process_frame
	return true


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var save: Node = root.get_node("Save")
	var events: Node = root.get_node("Events")
	ck(int(save.profile.stats.races) == 0, "o passeio precisa de um perfil novo (XDG_DATA_HOME vazio)")
	change_scene_to_file("res://scenes/main.tscn")
	await until(func(): return current_scene != null and current_scene.get("current") != null, 40.0)
	var m := current_scene
	await wait(1.6)
	ck(is_instance_valid(m.coach), "primeira abertura: a instrutora recebe o jogador")
	m.coach.skipped.emit()
	await wait(0.2)
	ck(not is_instance_valid(m.coach), "pular fecha a lição")
	save.profile.tutorial = {"start": true}     # mantém a lição da corrida
	# todas as telas abrem, atualizam e voltam
	for s in ["shop", "garage", "drivers", "leagues", "circuits", "gp", "pass", "missions", "settings"]:
		events.screen_requested.emit(s, {})
		await wait(0.5)
		ck(m.current_name == s, "abre " + s)
		m.current.refresh()
		await process_frame
		m.go_back()
		await wait(0.45)
		ck(m.current_name == "home", "voltar de %s chega ao início" % s)
	# janela aberta: voltar fecha a janela, não a tela
	events.screen_requested.emit("garage", {})
	await wait(0.6)
	m.current._choice_modal()
	await process_frame
	ck(m.overlay.get_child_count() == 1, "janela aberta no Hangar")
	m.go_back()
	await wait(0.1)
	ck(m.current_name == "garage" and m.overlay.get_child_count() == 0, "voltar fecha só a janela")
	m.go_back()
	await wait(0.5)
	# início: voltar pergunta antes de sair
	m.go_back()
	await process_frame
	ck(m.overlay.get_child_count() == 1, "voltar no início pergunta antes de sair")
	m.go_back()
	await wait(0.1)
	ck(m.overlay.get_child_count() == 0, "segundo voltar cancela a saída")
	# primeira corrida, com o tutorial
	m.current.play_btn.pressed.emit()
	await wait(0.6)
	ck(m.current_name == "prerace", "INICIAR CORRIDA abre a preparação")
	var gm: Node = root.get_node("GameManager")
	gm.go_race_now()
	ck(await until(func(): return current_scene != null and current_scene.get("sim") != null and current_scene.get("engine") != null, 60.0), "a corrida carrega")
	var r := current_scene
	ck(is_instance_valid(r.lesson), "primeira corrida tem tutorial")
	ck(await until(func(): return r.lesson.frozen, 15.0), "lição do turbo congela a contagem")
	var t0: float = r.sim.time
	await wait(0.4)
	ck(r.sim.time == t0, "a simulação espera o jogador")
	r.hud.hold.emit(true)
	ck(await until(func(): return r.sim.phase == RaceSim.Phase.RUNNING, 10.0), "segurar a tela larga")
	ck(r.sim.player.launch_q >= 1.0, "seguir a lição dá largada perfeita (%.2f)" % r.sim.player.launch_q)
	ck(await until(func(): return r.lesson.frozen and r.lesson.step == 3, 15.0), "lição de virar")
	r.hud.steer.emit(1, true)
	ck(await until(func(): return r.lesson.frozen and r.lesson.step == 4, 15.0), "depois da direita vem a esquerda")
	r.hud.steer.emit(-1, true)
	await wait(0.9)
	r.hud.steer.emit(0, false)
	r.lesson.finish()
	await process_frame
	ck(bool(save.profile.tutorial.get("race", false)), "tutorial da corrida fica marcado")
	# pausa pelo botão voltar e volta com contagem
	r.hud.go_back()
	await process_frame
	ck(paused and r.hud.pause_layer != null, "voltar na corrida pausa")
	r.hud.go_back()
	await process_frame
	ck(paused and r.hud._resume_layer != null, "continuar conta 3, 2, 1 antes de soltar")
	ck(await until(func(): return not paused, 6.0), "a corrida continua depois da contagem")
	r.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await process_frame
	ck(paused, "sair do app pausa a corrida")
	r.hud.show_pause(false)
	await until(func(): return not paused, 6.0)
	r._finish()
	await wait(0.4)
	ck(r.hud.result_layer != null and int(save.profile.stats.races) == 1, "resultado aparece e conta a corrida")
	r.hud.go_back()
	await wait(0.4)
	ck(r.hud._on_rewards, "voltar no pódio mostra as recompensas")
	r.hud.go_back()
	ck(await until(func(): return current_scene != null and current_scene.get("current") != null, 60.0), "recompensas voltam ao menu")
	await wait(0.6)
	print("PASSEIO: %d ok, %d falhas" % [oks, fails])
	quit(1 if fails > 0 else 0)
