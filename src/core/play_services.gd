extends Node
## Autoload "Play": serviços do Google Play chamados direto pelo GDScript (JavaClassWrapper), com as
## bibliotecas acrescentadas ao build por addons/CosmoPlay.
##
## 1. Faixa etária (Play Age Signals). A Play informa se o jogador é menor onde a lei manda as lojas
##    compartilharem a idade (no Brasil, ECA Digital, a partir de janeiro de 2027). O jogo só pergunta
##    quando a própria Play diz que a regra vale para aquele usuário, então ninguém vê um pedido à toa.
##    A resposta fica só na memória, nunca é salva nem enviada, e só serve para adequar o jogo:
##      até 12 anos  → compras com dinheiro e anúncios desligados (o jogo é para 13+);
##      13 a 17 anos → pede a autorização do responsável antes de abrir a compra.
##    Sem resposta (fora da Play, sem internet, país sem a regra) vale o padrão seguro do jogo:
##    nada pago é sorteado e os anúncios não usam perfil.
## 2. Avaliação dentro do app (In-App Review), pedida depois de uma vitória, sem interromper corrida.
##
## Fora do Android tudo aqui fica quieto: age_known = false e nenhuma chamada é feita.

signal age_changed

const AGE_PKG := "com.google.android.play.agesignals."
const REVIEW_FACTORY := "com.google.android.play.core.review.ReviewManagerFactory"
const TASK_TIMEOUT := 20.0
const REVIEW_MIN_RACES := 8            ## só depois de conhecer o jogo
const REVIEW_COOLDOWN := 45 * 86400    ## s entre pedidos (a Play também limita por conta própria)

var age_known := false
var age_lower := -1
var age_upper := -1        ## -1 = sem limite superior (18+)
var last_error := ""
var _asking := false


func _ready() -> void:
	# deixa a abertura do jogo respirar antes de falar com a Play
	if _android():
		get_tree().create_timer(2.0).timeout.connect(refresh_age)


func _android() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime")


# ───────────── regras de idade ─────────────

## Aplica a faixa devolvida pela Play (null nos dois limites = não informada).
func apply_age(lower: Variant, upper: Variant) -> void:
	age_lower = int(lower) if lower != null else -1
	age_upper = int(upper) if upper != null else -1
	age_known = lower != null or upper != null
	age_changed.emit()


func is_child() -> bool:
	return age_known and age_upper >= 0 and age_upper < 13


func is_minor() -> bool:
	return age_known and age_upper >= 0 and age_upper < 18


## Compras com dinheiro de verdade permitidas.
func purchases_allowed() -> bool:
	return not is_child()


func ads_allowed() -> bool:
	return not is_child()


# ───────────── Play Age Signals ─────────────

func refresh_age() -> void:
	if _asking or not _android():
		return
	_asking = true
	await _query_age()
	_asking = false


func _query_age() -> void:
	var rt := Engine.get_singleton("AndroidRuntime")
	var factory: Variant = _wrap(AGE_PKG + "AgeSignalsManagerFactory")
	if factory == null:
		return
	var mgr: Variant = factory.create(rt.getApplicationContext())
	if _failed(mgr, "gerenciador"):
		return
	# a regra de compartilhamento obrigatório vale para este usuário?
	var freq: Variant = _built(AGE_PKG + "ApplicableAgeFeaturesRequest")
	if freq == null:
		return
	var feats: Variant = await _await_task(mgr.getApplicableAgeFeatures(freq), "regras do país")
	if feats == null:
		return
	var set_: Variant = feats.features()
	if set_ == null or bool(set_.isEmpty()):
		return
	var ab: Variant = _wrap(AGE_PKG + "AgeSignalsAccessRequest")
	if ab == null:
		return
	var req: Variant = ab.builder().setActivity(rt.getActivity()).build()
	var access: Variant = await _await_task(mgr.requestAgeSignalsAccess(req), "acesso")
	if access == null or int(access.ageSignalsStatus()) != 1:   # 1 = SHARED
		return
	var areq: Variant = _built(AGE_PKG + "AgeSignalsRequest")
	if areq == null:
		return
	var res: Variant = await _await_task(mgr.checkAgeSignals(areq), "faixa etária")
	if res != null:
		apply_age(res.ageLower(), res.ageUpper())


# ───────────── avaliação no app ─────────────

## Chame num bom momento (vitória, liga concluída). Decide sozinho se é hora de pedir.
func maybe_ask_review(p: Dictionary, now: int) -> bool:
	if not review_due(p, now):
		return false
	p.review_at = now
	Save.mark_dirty()
	if _android():
		_launch_review()
	return true


static func review_due(p: Dictionary, now: int) -> bool:
	return int(p.stats.races) >= REVIEW_MIN_RACES and int(p.stats.wins) >= 2 \
		and now - int(p.get("review_at", 0)) >= REVIEW_COOLDOWN


func _launch_review() -> void:
	var rt := Engine.get_singleton("AndroidRuntime")
	var factory: Variant = _wrap(REVIEW_FACTORY)
	if factory == null:
		return
	var mgr: Variant = factory.create(rt.getApplicationContext())
	if _failed(mgr, "avaliação"):
		return
	var info: Variant = await _await_task(mgr.requestReviewFlow(), "avaliação")
	if info != null:
		mgr.launchReviewFlow(rt.getActivity(), info)


# ───────────── ponte Java ─────────────

func _wrap(name: String) -> Variant:
	var c := JavaClassWrapper.wrap(name)
	if c == null:
		last_error = "classe ausente: " + name
		print("Play: ", last_error)
	return c


## XRequest.builder().build()
func _built(name: String) -> Variant:
	var c: Variant = _wrap(name)
	return null if c == null else c.builder().build()


func _failed(obj: Variant, what: String) -> bool:
	var ex := JavaClassWrapper.get_exception()
	if obj != null and ex == null:
		return false
	last_error = "%s: %s" % [what, str(ex) if ex != null else "sem resposta"]
	print("Play: ", last_error)
	return true


## Espera uma Task do Google Play Services sem travar o jogo. null = falhou ou demorou demais.
func _await_task(task: Variant, what: String) -> Variant:
	if _failed(task, what):
		return null
	var t := 0.0
	while not bool(task.isComplete()):
		await get_tree().create_timer(0.25, true, false, true).timeout
		t += 0.25
		if t > TASK_TIMEOUT:
			last_error = what + ": tempo esgotado"
			print("Play: ", last_error)
			return null
	if not bool(task.isSuccessful()):
		var ex: Variant = task.getException()
		last_error = "%s: %s" % [what, str(ex.getMessage()) if ex != null else "falhou"]
		print("Play: ", last_error)
		return null
	return task.getResult()
