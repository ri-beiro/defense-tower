extends Node
## Autoload "Ads": anúncio premiado ("Assista e ganhe" da loja) pela AdMob.
##
## Usa o plugin oficial AdmobPlugin (addons/AdmobPlugin, singleton Java "AdmobPlugin"). Fluxo:
##   1. consentimento (UMP: GDPR/UE, Reino Unido, estados regulados dos EUA) — o formulário só
##      aparece onde a lei exige; o SDK só inicia depois dele;
##   2. inicializa o SDK e deixa um anúncio premiado pré-carregado;
##   3. show_rewarded(): a recompensa só vale se o SDK avisar que o jogador assistiu até o fim
##      (rewarded_ad_user_earned_reward); ao fechar, carrega o próximo.
##
## Sem o plugin (editor, PC, testes) e só em builds de depuração, simulated() é verdadeiro e a loja
## mostra um anúncio de teste local. Num build de release sem plugin nada é concedido.
## IDs em config/monetizacao.cfg: com is_real=false (ou build de depuração) usa os IDs de teste
## oficiais do Google — nunca mostrar anúncio real em aparelho de teste.

signal changed                    ## carregou / falhou / consentimento mudou (a loja redesenha)
signal finished(earned: bool)     ## anúncio fechado; earned = assistiu até o fim

const SINGLETON := "AdmobPlugin"
const ADMOB_SCRIPT := "res://addons/AdmobPlugin/Admob.gd"
const RETRY_DELAYS := [5.0, 15.0, 30.0, 60.0, 120.0]

var _admob: Node = null
var _initialized := false
var _loading := false
var _showing := false
var _earned := false
var _fails := 0
var _consent := "UNKNOWN"          ## UNKNOWN, NOT_REQUIRED, REQUIRED, OBTAINED
var last_error := ""


func _ready() -> void:
	if not Engine.has_singleton(SINGLETON) or not ResourceLoader.exists(ADMOB_SCRIPT):
		return
	var real := MonetizationConfig.is_real() and not MonetizationConfig.is_test_build() and MonetizationConfig.problems().is_empty()
	var node: Node = load(ADMOB_SCRIPT).new()
	node.set("is_real", real)
	node.set("android_real_rewarded_id", MonetizationConfig.rewarded_id())
	node.set("android_debug_rewarded_id", MonetizationConfig.TEST_REWARDED_ID)
	node.set("max_ad_content_rating", ["G", "PG", "T", "MA"].find(MonetizationConfig.max_rating()))
	node.set("child_directed", 0)        # jogo não é direcionado a crianças (público 13+)
	if not MonetizationConfig.personalized_ads():
		node.set("personalization_state", 2)   # 2 = DISABLED: só anúncios não personalizados
	node.set("max_rewarded_ad_cache", 1)
	node.set("remove_rewarded_ads_after_scene", false)
	node.name = "Admob"
	add_child(node)
	_admob = node
	_admob.connect("consent_info_updated", _on_consent_info_updated)
	_admob.connect("consent_info_update_failed", _on_consent_failed)
	_admob.connect("consent_form_loaded", _on_consent_form_loaded)
	_admob.connect("consent_form_failed_to_load", _on_consent_failed)
	_admob.connect("consent_form_dismissed", _on_consent_form_dismissed)
	_admob.connect("initialization_completed", _on_initialized)
	_admob.connect("rewarded_ad_loaded", _on_loaded)
	_admob.connect("rewarded_ad_failed_to_load", _on_failed_to_load)
	_admob.connect("rewarded_ad_user_earned_reward", _on_earned)
	_admob.connect("rewarded_ad_dismissed_full_screen_content", _on_dismissed)
	_admob.connect("rewarded_ad_failed_to_show_full_screen_content", _on_failed_to_show)
	_admob.update_consent_info()


## Plugin presente (build Android com Gradle).
func has_plugin() -> bool:
	return _admob != null


## Sem rede de anúncios: só em depuração a loja usa o anúncio de teste local.
func simulated() -> bool:
	return _admob == null and OS.is_debug_build()


## Há um anúncio pronto para mostrar agora.
func ready_to_show() -> bool:
	return Play.ads_allowed() and _admob != null and _initialized and not _showing and bool(_admob.is_rewarded_ad_loaded())


func loading() -> bool:
	return _admob != null and (_loading or not _initialized)


## Mostra o anúncio premiado. Responde com finished(earned) quando ele fecha.
func show_rewarded() -> bool:
	if not ready_to_show():
		_load()
		return false
	_showing = true
	_earned = false
	_admob.show_rewarded_ad()
	return true


## O jogador pode rever/alterar o consentimento (exigido na UE/Reino Unido).
func privacy_options_available() -> bool:
	return _admob != null and _consent in ["REQUIRED", "OBTAINED"]


func show_privacy_options() -> void:
	if _admob == null:
		return
	_admob.load_consent_form()


# ───────────── consentimento ─────────────

func _on_consent_info_updated() -> void:
	var st = _admob.get_consent_status()
	_consent = String(st.to_status_string()) if st != null else "UNKNOWN"
	if _consent == "REQUIRED" and bool(_admob.is_consent_form_available()):
		_admob.load_consent_form()
	else:
		_start_sdk()
	changed.emit()


func _on_consent_form_loaded() -> void:
	_admob.show_consent_form()


func _on_consent_form_dismissed(_err = null) -> void:
	var st = _admob.get_consent_status()
	_consent = String(st.to_status_string()) if st != null else _consent
	_start_sdk()
	changed.emit()


## Sem resposta do UMP (sem internet etc.): segue; o SDK serve anúncios não personalizados.
func _on_consent_failed(err = null) -> void:
	last_error = "consentimento: %s" % (err.get_message() if err != null and err.has_method("get_message") else "?")
	_start_sdk()


func _start_sdk() -> void:
	if _initialized or _admob == null:
		return
	if bool(_admob.get("is_initialization_completed")):
		_on_initialized(null)
		return
	_admob.initialize()


# ───────────── anúncio premiado ─────────────

func _on_initialized(_status) -> void:
	_initialized = true
	_load()
	changed.emit()


func _load() -> void:
	if _admob == null or not _initialized or _loading or bool(_admob.is_rewarded_ad_loaded()):
		return
	_loading = true
	_admob.load_rewarded_ad()
	changed.emit()


func _on_loaded(_info, _resp) -> void:
	_loading = false
	_fails = 0
	last_error = ""
	changed.emit()


func _on_failed_to_load(_info, err) -> void:
	_loading = false
	last_error = err.get_message() if err != null else "falha ao carregar"
	var wait: float = RETRY_DELAYS[mini(_fails, RETRY_DELAYS.size() - 1)]
	_fails += 1
	changed.emit()
	get_tree().create_timer(wait).timeout.connect(_load)


func _on_earned(_info, _reward) -> void:
	_earned = true


func _on_dismissed(_info) -> void:
	_showing = false
	# o SDK pode avisar a recompensa um instante depois de fechar: espera um quadro
	await get_tree().process_frame
	finished.emit(_earned)
	_earned = false
	_load()
	changed.emit()


func _on_failed_to_show(_info, err) -> void:
	_showing = false
	last_error = err.get_message() if err != null else "falha ao mostrar"
	finished.emit(false)
	_load()
	changed.emit()
