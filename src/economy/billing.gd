extends Node
## Autoload "Billing": compra de diamantes e do passe premium com dinheiro real (Google Play Billing).
##
## Usa o plugin oficial GodotGooglePlayBilling (singleton Java "GodotGooglePlayBilling").
## Sem o plugin (editor, PC, APK de teste sem build Gradle) nada é cobrado: available()
## fica falso e a loja mostra que as compras só funcionam na versão da Play Store.
##
## Plugin 3.3 (Google Play Billing Library 9.1, addons/GodotGooglePlayBilling), exportado com
## build Gradle. Com [Billing] license_key em config/monetizacao.cfg, cada compra tem a assinatura
## RSA (SHA1withRSA da Play) conferida antes de creditar.
##
## Fluxo: conectar → consultar produtos (preço local formatado) → purchase(id) →
## on_purchase_updated → creditar diamantes (deduplicado pelo token) → consumir a compra
## (consumível: pode ser comprada de novo). Compras não consumidas (app fechou no meio)
## são recuperadas por queryPurchases ao conectar.

signal changed  ## conexão ou preços mudaram (a loja redesenha)
signal purchased(diamonds: int)
signal pass_unlocked  ## passe premium liberado
signal failed(message: String)

const SINGLETON := "GodotGooglePlayBilling"
const OK := 0
const USER_CANCELED := 1
const PURCHASED := 1
const PENDING := 2

var _bp: Object = null
var _connected := false
var _queried := false
var _prices := {}  ## product_id → preço formatado pela Play Store ("R$ 4,90")
var _busy := false
var _restoring := false
var _pending_told := {}    ## avisa uma vez por compra pendente
var _refused_told := {}    ## idem para compra com assinatura inválida


func _ready() -> void:
	if not Engine.has_singleton(SINGLETON):
		return
	_bp = Engine.get_singleton(SINGLETON)
	_bp.initPlugin()
	_bp.connect("connected", _on_connected)
	_bp.connect("disconnected", _on_disconnected)
	_bp.connect("connect_error", _on_connect_error)
	_bp.connect("query_product_details_response", _on_product_details)
	_bp.connect("query_purchases_response", _on_query_purchases)
	_bp.connect("on_purchase_updated", _on_purchase_updated)
	_bp.connect("consume_purchase_response", _on_consumed)
	_bp.startConnection()


## O plugin existe neste APK (build da Play Store).
func has_plugin() -> bool:
	return _bp != null


## Pronto para comprar: conectado e com os produtos consultados.
func available() -> bool:
	return _bp != null and _connected and _queried


func busy() -> bool:
	return _busy


## Preço do pacote: o da Play Store quando disponível, senão o de referência.
func price_text(id: String) -> String:
	return String(_prices.get(id, ShopSystem.ref_price(id)))


func buy(id: String) -> void:
	if not Play.purchases_allowed():
		failed.emit("Compras com dinheiro não estão disponíveis para esta conta.")
		return
	if _bp == null:
		failed.emit("Compras com dinheiro real só funcionam na versão baixada da Play Store.")
		return
	if not available():
		failed.emit("Conectando à Play Store… tente de novo em instantes.")
		if not _connected:
			_bp.startConnection()
		return
	var r: Dictionary = _bp.purchase(id, "", "", false)
	var code := int(r.get("response_code", -1))
	if code != OK:
		if code == 7:  # compra anterior não consumida: recupera e credita
			_bp.queryPurchases("inapp", false)
		failed.emit(_error_text(code))
		return
	_busy = true
	changed.emit()


## Botão "Restaurar compras": busca na Play Store compras pagas que ainda não chegaram.
func restore() -> bool:
	if _bp == null:
		failed.emit("Compras só funcionam na versão baixada da Play Store.")
		return false
	_restoring = true
	if _connected:
		_bp.queryPurchases("inapp", false)
	else:
		_bp.startConnection()   # _on_connected consulta as compras
	return true


## Voltou para o app: um pagamento pendente (boleto, Pix) pode ter sido aprovado enquanto isso.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and _bp != null:
		if _connected:
			_bp.queryPurchases("inapp", false)
		else:
			_bp.startConnection()


func _on_connected() -> void:
	_connected = true
	_bp.queryProductDetails(ShopSystem.product_ids(), "inapp")
	_bp.queryPurchases("inapp", false)
	changed.emit()


func _on_disconnected() -> void:
	_connected = false
	_busy = false
	changed.emit()


func _on_connect_error(code: int, _msg: String) -> void:
	_connected = false
	if _restoring:
		_restoring = false
		failed.emit(_error_text(code if code != OK else -1))
	changed.emit()


func _on_product_details(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) != OK:
		return
	for d in r.get("product_details", []):
		if not d is Dictionary:
			continue
		var offers = d.get("one_time_purchase_offer_details_list")
		if offers is Array and not offers.is_empty() and offers[0] is Dictionary:
			_prices[String(d.get("product_id", ""))] = String(offers[0].get("formatted_price", ""))
	_queried = true
	changed.emit()


func _on_query_purchases(r: Dictionary) -> void:
	var asked := _restoring
	_restoring = false
	if int(r.get("response_code", -1)) == OK:
		var before := (Save.profile.shop.granted as Array).size()
		_handle_purchases(r.get("purchases", []), asked)
		if asked and (Save.profile.shop.granted as Array).size() == before:
			Events.toast.emit("Tudo certo: nenhuma compra pendente para entregar.", "info")
	elif asked:
		failed.emit(_error_text(int(r.get("response_code", -1))))


func _on_purchase_updated(r: Dictionary) -> void:
	_busy = false
	var code := int(r.get("response_code", -1))
	if code == OK:
		_handle_purchases(r.get("purchases", []))
	elif code != USER_CANCELED:
		failed.emit(_error_text(code))
	changed.emit()


## Credita (uma vez por token) e consome cada compra concluída.
func _handle_purchases(purchases: Array, tell_pending := true) -> void:
	var total := 0
	var got_pass := false
	var tokens: Array[String] = []
	for pu in purchases:
		if not pu is Dictionary:
			continue
		var state := int(pu.get("purchase_state", 0))
		var token := String(pu.get("purchase_token", ""))
		if state == PENDING:
			if tell_pending and not _pending_told.has(token):
				_pending_told[token] = true
				Events.toast.emit("Pagamento pendente: a compra chega quando ele for aprovado.", "info")
			continue
		if state != PURCHASED or token == "":
			continue
		if not verify_signature(String(pu.get("original_json", "")), String(pu.get("signature", "")), MonetizationConfig.license_key()):
			if not _refused_told.has(token):   # a consulta se repete a cada volta ao app
				_refused_told[token] = true
				failed.emit("Não foi possível confirmar esta compra com a Play Store. Fale com o suporte se foi cobrado.")
			continue
		var ids := Array(pu.get("product_ids", []))
		var fresh: bool = not (Save.profile.shop.granted as Array).has(token)
		if ids.has(PassSystem.PRODUCT):
			PassSystem.refresh(Save.profile, GameManager.now())  # vale para a temporada atual
		total += ShopSystem.grant_purchase(Save.profile, token, ids)
		got_pass = got_pass or (fresh and ids.has(PassSystem.PRODUCT))
		tokens.append(token)
	if tokens.is_empty():
		return
	# grava antes de consumir: se o app cair aqui, a Play reenvia a compra e o token evita duplicar
	Save.save_now()
	for t in tokens:
		_bp.consumePurchase(t)
	if got_pass:
		Audio.play("win", -4.0)
		Events.toast.emit("Passe Premium liberado!", "good")
		Events.currencies_changed.emit()
		pass_unlocked.emit()
	if total > 0:
		Events.currencies_changed.emit()
		Audio.play("reward")
		Events.toast.emit("+%s diamantes!" % UI.fmt_int(total), "good")
		purchased.emit(total)


## Confere a assinatura da Play (RSA + SHA-1 sobre o JSON original da compra) com a chave pública
## de licenciamento do app. Sem chave configurada, confia na resposta da Play Store.
static func verify_signature(json: String, signature_b64: String, key_b64: String) -> bool:
	if key_b64 == "":
		return true
	if json == "" or signature_b64 == "":
		return false
	var body := ""
	for i in range(0, key_b64.length(), 64):
		body += key_b64.substr(i, 64) + "\n"
	var key := CryptoKey.new()
	if key.load_from_string("-----BEGIN PUBLIC KEY-----\n" + body + "-----END PUBLIC KEY-----\n", true) != OK:
		return false
	var sig := Marshalls.base64_to_raw(signature_b64)
	if sig.is_empty():
		return false
	return Crypto.new().verify(HashingContext.HASH_SHA1, json.sha1_buffer(), sig, key)


func _on_consumed(_r: Dictionary) -> void:
	pass  # crédito já foi feito antes de consumir; se falhar, queryPurchases tenta de novo


func _error_text(code: int) -> String:
	match code:
		2, 12, -1, -3:
			return "Sem conexão com a Play Store. Tente de novo."
		3:
			return "Pagamentos indisponíveis nesta conta ou aparelho."
		4:
			return "Pacote indisponível no momento."
		7:
			return "Compra anterior ainda sendo processada. Tente de novo."
		_:
			return "Não foi possível concluir a compra (código %d)." % code
