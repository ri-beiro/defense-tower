extends SceneTree
## Sonda de balanceamento: godot --headless -s res://tools/probe/balance_probe.gd -- <offset> <n>
## Imprime a taxa de objetivo cumprido por etapa com o nível recomendado e com nível -3.

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	RaceSetup.level_offset = float(a[0]) if a.size() > 0 else -0.6
	var n := int(a[1]) if a.size() > 1 else 8
	var T = load("res://tests/test_race.gd").new()
	for sn in [1, 3, 5, 10, 15, 20, 25, 30]:
		var st := DataDB.stage(sn)
		var lv := int(round(st.ai_level))
		var ok := 0
		var weak := 0
		var avg := 0.0
		for s in n:
			var sim: RaceSim = T._sim(sn, lv, 1000 + s * 17 + sn)
			sim.run_to_end()
			avg += sim.player.position
			if sim.player.position <= int(st.objective.max):
				ok += 1
			var w: RaceSim = T._sim(sn, maxi(1, lv - 3), 1000 + s * 17 + sn)
			w.run_to_end()
			if w.player.position <= int(st.objective.max):
				weak += 1
		print("off %.2f etapa %2d obj top%d lv %2d: %d/%d  avg %.1f  weak %d/%d" % [RaceSetup.level_offset, sn, int(st.objective.max), lv, ok, n, avg / n, weak, n])
	quit()
