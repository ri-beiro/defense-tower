class_name AutoQuality
extends Node
## Qualidade "Automática": mede a fluidez de verdade durante a corrida e ajusta a resolução do 3D
## (a interface continua nítida). Aparelho que não dá conta nem na menor resolução passa a montar as
## próximas pistas em "Baixa", travada em 30 quadros estáveis. Depois de várias corridas folgadas,
## tenta subir um degrau de novo.

const SCALES: Array[float] = [1.0, 0.86, 0.74, 0.62]
const LOW := 3                 ## último degrau: monta a pista em "Baixa"
const WINDOW := 2.0            ## s por medição
const DROP_FPS := 49.0         ## média abaixo disto derruba um degrau
const GOOD_FPS := 57.0
const GOOD_RACES := 3          ## corridas folgadas até tentar subir (dobra a cada tentativa frustrada)
const MAX_WIDTH := 1080.0      ## telas 1440p não precisam de 3D em resolução cheia

var active := false            ## só conta com a corrida andando (sem pausa, cartas, contagem)
var _t := 0.0
var _frames := 0
var _skip := 1                 ## ignora a primeira janela (carregamento de shaders)
var _last_us := 0
var _worst := 999.0


static func is_auto() -> bool:
	return String(QAAutoplay.args().get("quality", Save.profile.settings.get("quality", "auto"))) == "auto"


static func level() -> int:
	return clampi(int(Save.profile.settings.get("auto_level", 0)), 0, LOW)


## Qualidade com que as cenas são montadas.
static func resolve() -> String:
	if not is_auto():
		return String(QAAutoplay.args().get("quality", Save.profile.settings.get("quality", "auto")))
	if not OS.has_feature("mobile"):
		return "high"
	return "low" if level() == LOW else "medium"


static func apply_scale(vp: Viewport) -> void:
	var cap := clampf(MAX_WIDTH / maxf(1.0, DisplayServer.window_get_size().x), 0.5, 1.0) if OS.has_feature("mobile") else 1.0
	vp.scaling_3d_scale = cap * (SCALES[level()] if is_auto() else 1.0)


## Só mede em aparelhos de verdade (ou com --qa-autoq, na verificação).
static func attach(parent: Node) -> AutoQuality:
	if not is_auto() or level() == LOW or not (OS.has_feature("mobile") or QAAutoplay.args().has("autoq")):
		return null
	var a := AutoQuality.new()
	parent.add_child(a)
	return a


func _process(_delta: float) -> void:
	var us := Time.get_ticks_usec()
	var dt := (us - _last_us) / 1.0e6
	_last_us = us
	if not active or dt > 1.0:
		_t = 0.0
		_frames = 0
		return
	_t += dt
	_frames += 1
	if _t >= WINDOW:
		sample(_frames / _t)
		_t = 0.0
		_frames = 0


## Uma medição (quadros por segundo). Devolve true se mudou de degrau.
func sample(fps: float) -> bool:
	if _skip > 0:
		_skip -= 1
		return false
	_worst = minf(_worst, fps)
	if fps >= DROP_FPS or level() == LOW:
		return false
	var st: Dictionary = Save.profile.settings
	st.auto_level = level() + 1
	st.auto_good = 0
	if int(st.get("auto_tried", 0)) == 1:
		st.auto_need = mini(24, int(st.get("auto_need", GOOD_RACES)) * 2)   # subir não deu: espera mais
	st.auto_tried = 0
	Save.mark_dirty()
	_skip = 1
	if is_inside_tree():
		apply_scale(get_viewport())
	return true


## Fim da corrida: folga em todas as medições conta para subir um degrau.
func race_done() -> void:
	active = false
	var st: Dictionary = Save.profile.settings
	if level() == 0 or level() == LOW or _worst > 900.0:
		return
	if _worst < GOOD_FPS:
		st.auto_good = 0
		return
	st.auto_good = int(st.get("auto_good", 0)) + 1
	if int(st.auto_good) >= int(st.get("auto_need", GOOD_RACES)):
		st.auto_level = level() - 1
		st.auto_good = 0
		st.auto_tried = 1
	Save.mark_dirty()
