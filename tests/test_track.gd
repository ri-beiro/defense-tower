extends TestBase


func test_circuits_load() -> void:
	check(DataDB.circuits().size() == 24, "24 circuitos")
	var styles := {}
	for c in DataDB.circuits():
		styles[c.style] = true
		var t := DataDB.track(c.id)
		check(t != null and t.length > 1500.0, "%s comprimento válido" % c.id)
		near(t.length, float(c.length), c.length * 0.03, "%s comprimento Godot ≈ Python" % c.id)
	check(styles.size() == 8, "8 estilos de ambiente")


func test_curvature_sign() -> void:
	# volta completa: soma da curvatura * passo = ±2π (circuito fechado)
	var t := DataDB.track("porto_rubro")
	var total := 0.0
	for k in t.curvature:
		total += k * TrackData.SAMPLE_STEP
	near(absf(total), TAU, 0.35, "giro total ≈ 2π")


func test_transform_lateral() -> void:
	var t := DataDB.track("reta_trovao")
	var a := t.transform_at(100.0, 0.0)
	var b := t.transform_at(100.0, 4.0)
	near(a.origin.distance_to(b.origin), 4.0, 0.05, "deslocamento lateral de uma faixa = 4 m")
	var fwd := -a.basis.z
	var right := a.basis.x
	check((b.origin - a.origin).normalized().dot(right) > 0.99, "lateral positivo = direita")
	var ahead := t.transform_at(110.0, 0.0)
	check((ahead.origin - a.origin).normalized().dot(fwd) > 0.95, "-Z aponta no sentido da corrida")


func test_right_turn_positive() -> void:
	# onde a curvatura é positiva, a direção gira para a direita (produto vetorial com UP)
	var t := DataDB.track("labirinto_kessel")
	var found := false
	for i in t.curvature.size():
		if t.curvature[i] > 0.012:
			var d := i * TrackData.SAMPLE_STEP - t.start_offset
			var f0 := -t.transform_at(d - 8.0, 0.0).basis.z
			var f1 := -t.transform_at(d + 8.0, 0.0).basis.z
			var turn := f0.cross(f1).y   # negativo = sentido horário visto de cima = direita
			check(turn < 0.0, "curvatura positiva gira à direita")
			found = true
			break
	check(found, "existe curva à direita")


func test_layout_variety() -> void:
	# traçados variados: todos com várias curvas, a maioria com grampos/chicanes (raio < 45 m)
	var tight := 0
	for c in DataDB.circuits():
		check(int(c.corners) >= 6, "%s tem curvas suficientes (%d)" % [c.id, int(c.corners)])
		if int(c.min_radius) < 45:
			tight += 1
	check(tight >= 18, "maioria dos circuitos com curvas fechadas (%d/24)" % tight)


func test_gates_and_pads() -> void:
	for c in DataDB.circuits():
		var t := DataDB.track(c.id)
		var g := t.gate_fracs()
		check(g.size() == RaceSim.GATE_FRACTIONS.size(), "%s: %d portões por volta" % [c.id, g.size()])
		for i in g.size():
			check(absf(g[i] - RaceSim.GATE_FRACTIONS[i]) <= 0.0701, "%s: portão %d perto da posição nominal" % [c.id, i])
		var pads := t.boost_pads()
		check(pads.size() >= 3, "%s: placas de turbo (%d)" % [c.id, pads.size()])
		var ok := true
		for p in pads:
			if p.x < 150.0 or p.x > t.length - 120.0 or absf(p.y) > TrackData.LANE_MAX:
				ok = false
			for f in g:
				if absf(f * t.length - p.x) < 40.0:
					ok = false
		check(ok, "%s: placas longe da largada e dos portões, em faixas válidas" % c.id)


## Cada circuito ganha vida própria: peças-assinatura além da torcida e das estrelas cadentes,
## sem repetir a mesma combinação, nas três qualidades gráficas.
func test_track_life_signatures() -> void:
	var generic := ["grandstand", "crowd", "camera_flashes", "shooting_stars"]
	var combos := {}
	for c in DataDB.circuits():
		var holder := Node3D.new()
		var t := DataDB.track(c.id)
		var tb := TrackBuilder.new()
		tb.build(t, holder)
		var env := EnvironmentBuilder.new()
		env.build(t, tb, holder, "low")
		var life := TrackLife.new()
		life.build(t, tb, env, holder, "low")
		var own := life.features.filter(func(f): return not generic.has(f))
		check(life.features.has("crowd"), "%s tem torcida na largada" % c.id)
		check(own.size() >= 1, "%s tem peça-assinatura própria (%s)" % [c.id, own])
		combos[",".join(own)] = true
		life.set_hype(1.0)
		life.celebrate()
		check(life.root.get_node_or_null("finish_fireworks") != null, "%s solta fogos na chegada" % c.id)
		holder.free()
	check(combos.size() >= 22, "assinaturas variadas entre circuitos (%d combinações)" % combos.size())


## Cada circuito tem um mundo próprio: ficha completa, céu exclusivo, relevo que nunca invade o vão da
## pista, túneis longe da largada e dos portões, e a inclinação das curvas é contínua e suave.
func test_worlds_are_unique_and_clear() -> void:
	var skies := {}
	var palettes := {}
	for c in DataDB.circuits():
		check(WorldData.all().has(c.id), "%s tem ficha de mundo" % c.id)
		var w := WorldData.of(c.id)
		check(ResourceLoader.exists("res://assets/textures/sky/%s.jpg" % c.id), "%s tem céu próprio" % c.id)
		skies[str(w.sky)] = true
		palettes[str(w.road)] = true
		var t := DataDB.track(c.id)
		var holder := Node3D.new()
		var tb := TrackBuilder.new()
		tb.build(t, holder)
		var env := EnvironmentBuilder.new()
		env.build(t, tb, holder, "low")
		var gap := INF
		var d := 0.0
		while d < t.length:
			var f := t.frame(d)
			for x in [-9.0, 0.0, 9.0]:
				var p := f * Vector3(x, 0, 0)
				gap = minf(gap, p.y - env.ter.surface(p.x, p.z))
			d += 15.0
		check(gap > 3.0, "%s: relevo livre sob a pista (folga mínima %.1f m)" % [c.id, gap])
		check(env.scenery.count >= 20, "%s: cenário montado (%d peças)" % [c.id, env.scenery.count])
		for tn in tb.tunnels:
			var mid := (tn.x + tn.y) * 0.5
			var ds := absf(wrapf(mid - t.start_offset, -t.length * 0.5, t.length * 0.5))
			check(ds > (tn.y - tn.x) * 0.5 + 100.0, "%s: túnel longe da largada" % c.id)
			for g in t.gate_fracs():
				var gd := absf(wrapf(mid - t.curve_dist(g * t.length), -t.length * 0.5, t.length * 0.5))
				check(gd > (tn.y - tn.x) * 0.5 + 20.0, "%s: túnel longe dos portões" % c.id)
		var jump := 0.0
		for i in t.bank.size():
			jump = maxf(jump, absf(t.bank[i] - t.bank[(i + 1) % t.bank.size()]))
		check(jump < 0.02, "%s: inclinação contínua (%.4f rad)" % [c.id, jump])
		holder.free()
	check(skies.size() == DataDB.circuits().size(), "céus todos diferentes")
	check(palettes.size() == DataDB.circuits().size(), "paletas de pista todas diferentes")
