class_name ChaseCamera
extends Camera3D
## Câmera de perseguição: suave, desloca-se lateralmente na troca de faixa, abre o FOV com
## turbo/velocidade, reage a ultrapassagens e treme levemente em colisões.

var target_xf := Transform3D()
var speed_ratio := 0.0
var boost := 0.0
var _shake := 0.0
var _kick := 0.0
var _pos := Vector3.ZERO
var _look := Vector3.ZERO
var _has_pos := false
var base_fov := 62.0
var dist := 7.4
var height := 3.0
var look_ahead := 14.0
var shake_enabled := true
var lateral := 0.0          ## posição lateral do carro (m), para o atraso na troca de faixa
var _rot := Quaternion()
var _lat := 0.0


func _ready() -> void:
	keep_aspect = Camera3D.KEEP_WIDTH
	fov = base_fov
	near = 0.15
	far = 2600.0


func snap() -> void:
	_has_pos = false


func shake(amount: float) -> void:
	if shake_enabled:
		_shake = maxf(_shake, amount)


func kick(amount := 1.0) -> void:
	_kick = maxf(_kick, amount)


func follow(dt: float) -> void:
	# Suaviza a ORIENTAÇÃO e o deslocamento lateral no referencial do carro (não a posição
	# absoluta): assim não há atraso proporcional à velocidade.
	var b := target_xf.basis.orthonormalized()
	var o := target_xf.origin
	var q := b.get_rotation_quaternion()
	if not _has_pos:
		_rot = q
		_lat = 0.0
		_has_pos = true
	_rot = _rot.slerp(q, 1.0 - exp(-dt * 6.0))
	var sb := Basis(_rot)
	# deslocamento lateral do carro em relação ao centro da pista (atrasado → câmera "acompanha")
	_lat = lerpf(_lat, lateral, 1.0 - exp(-dt * 5.0))
	var lat_off := (lateral - _lat) * 0.55
	var off := Vector3.ZERO
	if _shake > 0.001:
		off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * _shake * 0.18
		_shake = maxf(0.0, _shake - dt * 2.5)
	var pos := o + sb * Vector3(-lat_off, height, dist)
	var look := o + sb * Vector3(-lat_off * 0.3, 0.6, -look_ahead)
	global_position = pos + off
	look_at(look + off * 0.5, Vector3.UP)
	_kick = maxf(0.0, _kick - dt * 2.0)
	var target_fov := base_fov + speed_ratio * 7.0 + boost * 7.0 + _kick * 4.0
	fov = lerpf(fov, target_fov, 1.0 - exp(-dt * 4.0))
