extends TestBase
## Hangar: ícones por nível, cinemática dos membros, equipe, efeitos e câmera.


func _hangar() -> HangarBuilder:
	var h := HangarBuilder.new()
	var w := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(w)
	h.build(w, Vector3.ZERO)
	return h


func test_part_icons() -> void:
	for c in ShipStats.CATS:
		for lv in range(1, ShipStats.MAX_LEVEL + 1):
			var t := MenuIcon.part_image(c, lv)
			check(t != null and t.get_width() == 256, "ícone %s nível %d" % [c, lv])
	check(MenuIcon.PARTS.size() == ShipStats.CATS.size(), "todas as peças têm ícone próprio")


func test_two_bone() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 60:
		var a := Vector3(rng.randf(), rng.randf(), rng.randf())
		var b := HangarKit.reach(a, a + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.8, 0.5, 0.4)
		if b.distance_to(a) < 0.11:
			continue
		var j := HangarKit.joint(a, b, 0.5, 0.4, Vector3(0.2, 1, 0.1))
		near(a.distance_to(j), 0.5, 0.005, "osso de cima mantém o tamanho")
		near(j.distance_to(b), 0.4, 0.005, "osso de baixo mantém o tamanho")
	var n := Node3D.new()
	HangarKit.aim(n, Vector3(1, 2, 3), Vector3(2, 0, 4), Vector3.BACK)
	check((n.transform * Vector3(0, -sqrt(6.0), 0)).distance_to(Vector3(2, 0, 4)) < 0.001 and n.basis.determinant() > 0.99, "membro aponta para o alvo sem deformar")
	n.free()


func test_crew_and_effects() -> void:
	var h := _hangar()
	var r := h.root
	check(r.crew.size() == 4 and r.bot != null, "4 mecânicos e o robô ajudante")
	var tablet: MechanicNPC = r.crew[2]
	var cart: MechanicNPC = r.crew[3]
	var p0 := tablet.position
	var c0 := cart.position
	var far := 0.0
	for i in 1500:
		for n in r.crew:
			n._process(1.0 / 30.0)
		r._process(1.0 / 30.0)
		far = maxf(far, tablet.position.distance_to(p0))
		if i % 50 == 0:
			var d := Vector2(cart.position.x, cart.position.z).length()
			check(d > 8.0 and d < 9.2, "carrinho segue o trilho (%.2f)" % d)
	check(far > 1.0, "quem anota dá a volta na nave")
	check(cart.position.distance_to(c0) > 0.5, "carrinho anda")
	for n in r.crew:
		var d := Vector2(n.position.x, n.position.z).length()
		check(d > 2.4 and is_finite(n._body.position.y), "%s fica fora da nave" % n.role)
	# instalar uma peça: o braço vai até ela e tudo volta ao normal
	var at := Vector3(1.1, 1.6, 0.3)
	r.work(at, Color.CYAN)
	var best := 9.0
	for i in 60:
		r._process(1.0 / 30.0)
		best = minf(best, r.arm_tip.distance_to(at))
	check(best < 0.6, "braço chega na peça (%.2f m)" % best)
	for i in 90:
		r._process(1.0 / 30.0)
	check(r.power == 0.0 and not r._scan.visible and not r._sparks.emitting, "efeito termina sozinho")
	# sair da frente da câmera e voltar ao tamanho certo
	var w: MechanicNPC = r.crew[1]
	for i in 30:
		w.set_clear(true, 1.0 / 30.0)
	check(not w.visible, "sai da frente da nave")
	for i in 30:
		w.set_clear(false, 1.0 / 30.0)
	check(w.visible and is_equal_approx(w.scale.x, 0.98), "volta no tamanho normal")
	r.get_parent().free()


func test_camera() -> void:
	var menu: GDScript = load("res://src/ui/main_menu.gd")
	var views: Dictionary = menu.PART_VIEW
	for c in ShipStats.CATS:
		check(views.has(c), "enquadramento de %s" % c)
	for fps: float in [20.0, 60.0]:
		var x := 0.0
		var v := 0.0
		var top := 0.0
		for i in int(fps * 4.0):
			var o: Array = menu.damp(x, v, 1.0, 0.7, 1.0 / fps)
			x = o[0]
			v = o[1]
			top = maxf(top, x)
		check(absf(x - 1.0) < 0.002 and top < 1.01, "câmera chega sem passar do ponto a %d fps (%.3f)" % [int(fps), top])
