class_name MonetizationConfig
extends RefCounted
## Lê config/monetizacao.cfg (IDs da AdMob, chave de licença da Play, links). Um arquivo só,
## lido também pelo plugin AdmobPlugin na exportação (ID do app no manifesto).

const PATH := "res://config/monetizacao.cfg"
const TEST_APP_ID := "ca-app-pub-3940256099942544~3347511713"
const TEST_REWARDED_ID := "ca-app-pub-3940256099942544/5224354917"
const APP_ID_RE := "^ca-app-pub-\\d{16}~\\d{10}$"
const UNIT_ID_RE := "^ca-app-pub-\\d{16}/\\d{10}$"

static var _cfg: ConfigFile


static func cfg() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(PATH)
	return _cfg


static func get_str(section: String, key: String, def := "") -> String:
	return String(cfg().get_value(section, key, def))


## Anúncios reais ligados no arquivo (o Ads ainda usa teste em builds de depuração).
## APK de teste (fora da Play) e depuração: sempre anúncios de teste, mesmo com os IDs reais no lugar.
## Tocar nos próprios anúncios reais suspende a conta do AdMob.
static func is_test_build() -> bool:
	return OS.is_debug_build() or OS.has_feature("apk_teste")


static func is_real() -> bool:
	return bool(cfg().get_value("General", "is_real", false))


static func real_app_id() -> String:
	return get_str("Release", "app_id")


static func rewarded_id() -> String:
	return get_str("Ads", "rewarded_id")


static func license_key() -> String:
	return get_str("Billing", "license_key").strip_edges()


static func privacy_url() -> String:
	return get_str("Links", "privacy_url")


static func max_rating() -> String:
	return get_str("Ads", "max_rating", "PG")


## Anúncios personalizados pelo perfil do usuário (padrão: não, ver config/monetizacao.cfg).
static func personalized_ads() -> bool:
	return bool(cfg().get_value("Ads", "personalized", false))


## Lista de problemas na configuração (vazia = pronta). Com is_real=true um ID inválido
## no manifesto derruba o app na abertura, por isso o teste automático barra o build.
static func problems() -> Array[String]:
	var out: Array[String] = []
	var re_app := RegEx.create_from_string(APP_ID_RE)
	var re_unit := RegEx.create_from_string(UNIT_ID_RE)
	if re_app.search(get_str("Debug", "app_id")) == null:
		out.append("[Debug] app_id inválido")
	if is_real():
		if re_app.search(real_app_id()) == null:
			out.append("[Release] app_id vazio ou fora do formato ca-app-pub-…~…")
		if re_unit.search(rewarded_id()) == null:
			out.append("[Ads] rewarded_id vazio ou fora do formato ca-app-pub-…/…")
		if real_app_id().begins_with("ca-app-pub-3940256099942544"):
			out.append("[Release] app_id ainda é o de teste do Google")
	if not max_rating() in ["G", "PG", "T", "MA"]:
		out.append("[Ads] max_rating deve ser G, PG, T ou MA")
	var key := license_key()
	if key != "" and Marshalls.base64_to_raw(key).size() < 200:
		out.append("[Billing] license_key não parece uma chave pública Base64")
	if not privacy_url().begins_with("https://"):
		out.append("[Links] privacy_url precisa começar com https://")
	return out
