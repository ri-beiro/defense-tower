class_name DeviceLog
## Marcos do jogo no registro do aparelho (adb logcat): tela aberta, largada, tutorial, pausa, chegada,
## com a fluidez do momento. A CI usa para saber que a corrida rodou mesmo no Android; num relato de
## problema, mostram onde o jogo estava. Nada disso sai do aparelho.


static func mark(what: String) -> void:
	if OS.has_feature("mobile") or QAAutoplay.args().has("log"):
		print("JOGO %s | fps=%d qualidade=%d" % [what, int(Engine.get_frames_per_second()), AutoQuality.level()])
