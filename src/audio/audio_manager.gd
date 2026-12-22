extends Node
## Autoload "Audio": efeitos com pool de players, música com crossfade e volumes
## independentes (barramentos Music e SFX) controlados pelas configurações.

const SFX := ["turbo", "charge", "overheat", "lane", "overtake", "overtaken", "collision", "bump", "count", "go",
	"gate", "card", "attack", "shield", "merge", "win", "lose", "click", "back", "reward", "error",
	"missile_launch", "explosion", "shield_up", "shield_break", "boost", "exit_burst", "lock_warn",
	"confirm", "tab", "swipe", "toggle_on", "toggle_off", "open", "tick", "coins", "star", "turn"]
const LOOPS := ["engine_loop", "engine_idle", "charge", "wind", "music_menu", "music_race", "music_race2"]
## Faixas alternativas: music("music_race") sorteia entre music_race e music_race2.
const VARIANTS := {"music_race": ["music_race", "music_race2"]}
const POOL := 12

var streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_name := ""
var _duck: Tween
const MUSIC_DB := -9.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for n in SFX + ["engine_loop", "engine_idle", "wind", "music_menu", "music_race", "music_race2"]:
		var s := _load(n)
		if s == null:
			continue
		if n in LOOPS:
			if s is AudioStreamWAV:
				var w := s as AudioStreamWAV
				w.loop_mode = AudioStreamWAV.LOOP_FORWARD
				w.loop_begin = 0
				w.loop_end = int(w.get_length() * w.mix_rate)
			elif s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = true
		streams[n] = s
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	apply_settings()


## Sons em .ogg (fontes livres, ver ASSET_CREDITS.md) ou .wav (loops sem emenda).
func _load(n: String) -> AudioStream:
	for ext in ["ogg", "wav"]:
		var path := "res://assets/audio/%s.%s" % [n, ext]
		if ResourceLoader.exists(path):
			return load(path) as AudioStream
	return null


func apply_settings() -> void:
	var s: Dictionary = Save.profile.get("settings", {})
	_set_bus("Music", float(s.get("music", 0.7)))
	_set_bus("SFX", float(s.get("sfx", 0.9)))


func _set_bus(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.001, v)))


## Toca um efeito com pequena variação de tom (evita repetição mecânica).
func play(n: String, vol_db := 0.0, pitch := 1.0, variation := 0.05) -> void:
	if not streams.has(n):
		return
	var p := _pool[_next]
	_next = (_next + 1) % POOL
	p.stream = streams[n]
	p.volume_db = vol_db
	p.pitch_scale = pitch * randf_range(1.0 - variation, 1.0 + variation)
	p.play()


func music(n: String, fade := 0.8) -> void:
	if n == _music_name:
		return
	_music_name = n
	var pick := n
	if VARIANTS.has(n):
		var opts: Array = VARIANTS[n].filter(func(v): return streams.has(v))
		if not opts.is_empty():
			pick = opts[randi() % opts.size()]
	var tw := create_tween()
	if _music.playing:
		tw.tween_property(_music, "volume_db", -40.0, fade * 0.5)
	tw.tween_callback(func():
		_music.stream = streams.get(pick)
		_music.volume_db = -40.0
		if _music.stream:
			_music.play())
	tw.tween_property(_music, "volume_db", MUSIC_DB, fade)


## Abaixa a música por um instante para uma vinheta/aviso aparecer (volta sozinha).
func duck(db := -10.0, hold := 1.2) -> void:
	if _duck:
		_duck.kill()
	_duck = create_tween()
	_duck.tween_property(_music, "volume_db", MUSIC_DB + db, 0.12)
	_duck.tween_interval(hold)
	_duck.tween_property(_music, "volume_db", MUSIC_DB, 0.9)


## Toque curto de vibração na interface (se ligado nos ajustes).
func haptic(ms := 12) -> void:
	if OS.has_feature("mobile") and bool(Save.profile.get("settings", {}).get("vibration", true)):
		Input.vibrate_handheld(ms)


func stop_music() -> void:
	_music_name = ""
	_music.stop()


## Player em loop (motor, carga do turbo) para a cena gerenciar.
func loop_player(n: String, parent: Node, positional := false) -> Node:
	var p: Node
	if positional:
		var p3 := AudioStreamPlayer3D.new()
		p3.unit_size = 12.0
		p3.max_distance = 120.0
		p3.bus = "SFX"
		p3.stream = streams.get(n)
		p = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.bus = "SFX"
		p2.stream = streams.get(n)
		p = p2
	parent.add_child(p)
	return p
