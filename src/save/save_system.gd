extends Node
## Autoload "Save": mantém o perfil em memória e o persiste em user:// (armazenamento
## persistente do app no Android). Sobrevive a fechar/matar o app, reiniciar e atualizar.
## Grava: perfil principal + backup rotativo; na leitura tenta principal → backup → novo perfil.

const PATH := "user://apexrush_profile.save"
const BACKUP := "user://apexrush_profile.bak"
const AUTOSAVE_DELAY := 1.5

var profile: Dictionary = {}
var last_status := ""          ## "ok", "backup", "new", "migrated"
var _dirty := false
var _timer := 0.0


func _ready() -> void:
	load_profile()


func now() -> int:
	return int(Time.get_unix_time_from_system())


func load_profile() -> void:
	var main := SaveCodec.read(PATH)
	if not main.is_empty():
		profile = main
		last_status = "ok"
	else:
		var bak := SaveCodec.read(BACKUP)
		if not bak.is_empty():
			profile = bak
			last_status = "backup"
			push_warning("Save: arquivo principal inválido; recuperado do backup.")
		else:
			profile = Profile.create(now())
			last_status = "new"
	var v_before := int(profile.get("version", 1))
	profile = Profile.migrate(profile, now())
	if v_before < Profile.VERSION and last_status != "new":
		last_status = "migrated"
	save_now()


## Marca para salvar em breve (agrupa várias mudanças seguidas).
func mark_dirty() -> void:
	_dirty = true
	_timer = AUTOSAVE_DELAY


func _process(delta: float) -> void:
	if _dirty:
		_timer -= delta
		if _timer <= 0.0:
			save_now()


func save_now() -> bool:
	_dirty = false
	profile.updated = now()
	var text := SaveCodec.encode(profile)
	# o arquivo principal atual (válido) vira o backup antes de ser substituído
	if FileAccess.file_exists(PATH) and not SaveCodec.read(PATH).is_empty():
		SaveCodec.write_atomic(BACKUP, FileAccess.get_file_as_string(PATH))
	var ok := SaveCodec.write_atomic(PATH, text)
	if not ok:
		push_error("Save: falha ao gravar o perfil.")
	return ok


## Recomeça do zero, mas o que foi pago com dinheiro continua (Profile.keep_purchases).
func reset_progress() -> void:
	var old := profile
	for p in [PATH, BACKUP, PATH + ".tmp", BACKUP + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	profile = Profile.keep_purchases(Profile.create(now()), old)
	last_status = "new"
	save_now()


func _notification(what: int) -> void:
	# Android: app indo para segundo plano / sendo fechado → grava imediatamente
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_PREDELETE]:
		if not profile.is_empty():
			save_now()
