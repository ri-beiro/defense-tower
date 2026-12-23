extends Node
## Botão voltar do Android, num lugar só (autoload Back). Com a barra de três botões, o Godot avisa duas
## vezes o mesmo toque: ao apertar (tecla) e ao soltar (sistema). Sem este filtro a janela de saída e a
## pausa abriam e fechavam no mesmo instante. O gesto de voltar avisa uma vez só e passa direto.

signal pressed

const GAP := 350          ## ms: avisos mais próximos que isto são o mesmo toque

var _last := -100000      ## último toque aceito
var _down_at := -100000   ## tecla voltar apertada pela última vez
var _up_at := -100000     ## e solta
var _held := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and accept(Time.get_ticks_msec()):
		DeviceLog.mark("VOLTAR")
		pressed.emit()


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.keycode == KEY_BACK and not ev.echo:
		key(ev.pressed, Time.get_ticks_msec())


func key(down: bool, now: int) -> void:
	_held = down
	if down:
		_down_at = now
	else:
		_up_at = now


## Este aviso é um toque novo?
func accept(now: int) -> bool:
	if now - _last < GAP:
		return false
	# a tecla ainda está apertada (ou acabou de ser solta) e este toque já valeu
	if (_held or now - _up_at < GAP) and _last > _down_at - GAP:
		return false
	_last = now
	return true
