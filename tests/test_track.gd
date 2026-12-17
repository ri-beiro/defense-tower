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
