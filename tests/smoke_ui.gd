extends SceneTree
## Passeio completo pela interface, como uma pessoa usaria (sem tela): abre todas as telas, usa o botão
## voltar, corre a primeira corrida com o tutorial, pausa, continua, termina e volta ao menu.
## Uso: XDG_DATA_HOME=<pasta vazia> godot --headless --path . -s res://tests/smoke_ui.gd
## Erros de script não derrubam o Godot: a CI também procura "SCRIPT ERROR" na saída.

const LIMIT := 240.0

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
	await process_frame
	return true


## Espera a condição valer (máquinas lentas demoram mais) e conta como verificação.
func ck_until(cond: Callable, limit: float, msg: String) -> void:
	ck(await until(cond, limit), msg)


## Um toque no botão voltar como o Android com três botões manda: avisa ao apertar e de novo ao soltar.
func voltar() -> void:
	for down in [true, false]:
		root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		var k := InputEventKey.new()
		k.keycode = KEY_BACK
		k.pressed = down
		Input.parse_input_event(k)
		await wait(0.12)
	await wait(0.4)


func _initialize() -> void:
	# um erro de script interrompe o passeio no meio: não deixa a CI esperando
	create_timer(LIMIT, true, false, true).timeout.connect(func():
		print("FALHA: passeio parado há %d s (%d ok, %d falhas)" % [int(LIMIT), oks, fails])
		quit(1))
	_go.call_deferred()


func _go() -> void:
	var save: Node = root.get_node("Save")
	var events: Node = root.get_node("Events")
	ck(int(save.profile.stats.races) == 0, "o passeio precisa de um perfil novo (XDG_DATA_HOME vazio)")
	change_scene_to_file("res://scenes/main.tscn")
	await until(func(): return current_scene != null and current_scene.get("current") != null, 40.0)
	var m := current_scene
	await ck_until(func(): return is_instance_valid(m.coach), 20.0, "primeira abertura: a instrutora recebe o jogador")
	# janela aberta antes da lição: ao fechar, a lição aparece
	await until(func(): return not root.get_children().any(func(n): return "bar" in n and "_root" in n), 10.0)   # capa de carregamento
	save.profile.tutorial.erase("start")
	m.coach_later(0.5)
	m.go_back()
	ck(m.overlay.get_child_count() == 1, "voltar no início pergunta antes de sair")
	await wait(0.9)
	ck(not is_instance_valid(m.coach), "a lição espera a janela fechar")
	m.go_back()
	await ck_until(func(): return is_instance_valid(m.coach), 8.0, "fechou a janela: a lição aparece")
	# voltar durante a lição: a pergunta de saída aparece por cima dela
	await wait(0.6)
	await voltar()
	ck(m.overlay.get_child_count() == 1, "voltar durante a lição também pergunta")
	ck(m.coach.get_index() < m.overlay.get_index(), "a janela fica por cima da lição")
	await voltar()
	ck(m.overlay.get_child_count() == 0, "voltar de novo fecha a pergunta")
	m.coach.skipped.emit()
	await ck_until(func(): return not is_instance_valid(m.coach), 5.0, "pular fecha a lição")
	# dica com ENTENDI e holofote: tocar no próprio destaque também segue em frente
	var c: Control = load("res://src/ui/coach.gd").new()
	m.overlay.add_child(c)
	c.size = m.overlay.size
	var spot := Rect2(c.size * 0.4, Vector2(160, 160))
	c.target = func() -> Rect2: return spot
	var taps := [0]
	c.tapped.connect(func(): taps[0] += 1)
	c.say("Teste", "Teste", "ENTENDI")
	await wait(0.4)
	ck(c._has_point(spot.get_center()), "dica recebe o toque no destaque")
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	c._gui_input(ev)
	ck(taps[0] == 1, "qualquer toque fecha a dica")
	c.queue_free()
	save.profile.tutorial = {"start": true}     # mantém a lição da corrida
	# todas as telas abrem, atualizam e voltam
	for s in ["shop", "garage", "drivers", "leagues", "circuits", "gp", "pass", "missions", "settings"]:
		events.screen_requested.emit(s, {})
		await ck_until(func(): return m.current_name == s, 10.0, "abre " + s)
		await wait(0.4)
		m.current.refresh()
		await process_frame
		m.go_back()
		await ck_until(func(): return m.current_name == "home", 10.0, "voltar de %s chega ao início" % s)
		await wait(0.4)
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
	await ck_until(func(): return m.current_name == "prerace", 10.0, "INICIAR CORRIDA abre a preparação")
	await wait(0.4)
	var gm: Node = root.get_node("GameManager")
	gm.go_race_now()
	ck(await until(func(): return current_scene != null and current_scene.get("sim") != null and current_scene.get("engine") != null, 60.0), "a corrida carrega")
	var r := current_scene
	ck(is_instance_valid(r.lesson), "primeira corrida tem tutorial")
	ck(await until(func(): return r.lesson.frozen, 40.0), "lição do turbo congela a contagem")
	var t0: float = r.sim.time
	await wait(0.4)
	ck(r.sim.time == t0, "a simulação espera o jogador")
	r.hud.hold.emit(true)
	ck(await until(func(): return r.sim.phase == RaceSim.Phase.RUNNING, 10.0), "segurar a tela larga")
	ck(r.sim.player.launch_q >= 1.0, "seguir a lição dá largada perfeita (%.2f)" % r.sim.player.launch_q)
	ck(await until(func(): return r.lesson.frozen and r.lesson.step == 3, 40.0), "lição de virar")
	r.hud.steer.emit(1, true)
	ck(await until(func(): return r.lesson.frozen and r.lesson.step == 4, 40.0), "depois da direita vem a esquerda")
	r.hud.steer.emit(-1, true)
	await wait(0.9)
	r.hud.steer.emit(0, false)
	r.lesson.finish()
	await process_frame
	ck(bool(save.profile.tutorial.get("race", false)), "tutorial da corrida fica marcado")
	# pausa pelo botão voltar e volta com contagem
	await voltar()
	ck(paused and r.hud.pause_layer != null and r.hud._resume_layer == null, "voltar na corrida pausa e fica pausado")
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
	await ck_until(func(): return r.hud.result_layer != null and int(save.profile.stats.races) == 1, 15.0, "resultado aparece e conta a corrida")
	await wait(0.4)
	r.hud.go_back()
	await ck_until(func(): return r.hud._on_rewards, 15.0, "voltar no pódio mostra as recompensas")
	r.hud.go_back()
	ck(await until(func(): return current_scene != null and current_scene.get("current") != null, 60.0), "recompensas voltam ao menu")
	await wait(0.6)
	print("PASSEIO: %d ok, %d falhas" % [oks, fails])
	quit(1 if fails > 0 else 0)
