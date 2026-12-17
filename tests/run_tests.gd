extends SceneTree
## Executor da suíte: godot --headless --path . -s res://tests/run_tests.gd [-- filtro]

const SUITES := [
	"res://tests/test_track.gd",
	"res://tests/test_race.gd",
	"res://tests/test_progression.gd",
]


func _initialize() -> void:
	var filter := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0]
	var total_p := 0
	var total_f := 0
	var all_fail: Array[String] = []
	var t0 := Time.get_ticks_msec()
	for path in SUITES:
		if filter != "" and not path.contains(filter):
			continue
		var scr: GDScript = load(path)
		if scr == null or not scr.can_instantiate():
			print("%-34s ERRO DE COMPILAÇÃO" % path.get_file())
			total_f += 1
			all_fail.append(path + ": não compilou")
			continue
		var s: TestBase = scr.new()
		var t1 := Time.get_ticks_msec()
		s.run_all()
		print("%-34s %4d ok  %3d falhas  (%d ms)" % [path.get_file(), s.passed, s.failed, Time.get_ticks_msec() - t1])
		total_p += s.passed
		total_f += s.failed
		all_fail.append_array(s.failures)
	print("TOTAL: %d asserções ok, %d falhas (%d ms)" % [total_p, total_f, Time.get_ticks_msec() - t0])
	for f in all_fail:
		print("  - " + f)
	quit(1 if total_f > 0 else 0)
