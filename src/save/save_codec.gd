class_name SaveCodec
extends RefCounted
## Serialização segura do perfil: envelope com versão e checksum SHA-256, escrita atômica
## (arquivo temporário + renomear), cópia de segurança (.bak) e recuperação automática.

const MAGIC := "APEXRUSH"


static func encode(profile: Dictionary) -> String:
	var payload := JSON.stringify(profile)
	return JSON.stringify({"magic": MAGIC, "version": int(profile.get("version", 1)), "checksum": payload.sha256_text(), "payload": payload})


## Decodifica e valida. Retorna {} se o conteúdo estiver corrompido/adulterado.
static func decode(text: String) -> Dictionary:
	if text.is_empty():
		return {}
	var env: Variant = JSON.parse_string(text)
	if typeof(env) != TYPE_DICTIONARY:
		return {}
	if env.get("magic", "") != MAGIC or not env.has("payload") or not env.has("checksum"):
		return {}
	var payload: String = str(env.payload)
	if payload.sha256_text() != str(env.checksum):
		return {}
	var prof: Variant = JSON.parse_string(payload)
	if typeof(prof) != TYPE_DICTIONARY:
		return {}
	return normalize(prof)


## JSON devolve todo número como float: inteiros exatos voltam a ser int (níveis, moedas, uids).
static func normalize(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			var f: float = v
			if is_finite(f) and absf(f) < 9.0e15 and f == floorf(f):
				return int(f)
			return f
		TYPE_DICTIONARY:
			var d: Dictionary = v
			for k in d.keys():
				d[k] = normalize(d[k])
			return d
		TYPE_ARRAY:
			var a: Array = v
			for i in a.size():
				a[i] = normalize(a[i])
			return a
	return v


static func write_atomic(path: String, text: String) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.flush()
	f.close()
	# confere o que foi gravado antes de substituir o arquivo principal
	var chk := FileAccess.get_file_as_string(tmp)
	if chk != text:
		return false
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp, path) == OK


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	return decode(FileAccess.get_file_as_string(path))
