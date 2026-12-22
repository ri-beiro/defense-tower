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
var base_fov := 58.0
var dist := 9.8
var height := 4.6
var look_ahead := 20.0
var shake_enabled := true
var lateral := 0.0          ## posição lateral do carro (m), para o atraso na troca de faixa
var _rot := Quaternion()
var _lat := 0.0
var _lat_v := 0.0
var steer := 0.0            ## -1..1: quanto a nave está virando (inclina e adianta a câmera)
var _roll := 0.0
var _lead := 0.0
var intro := 0.0            ## 1 → 0 na contagem: a câmera sai da frente da nave e vai para trás
var outro := 0.0            ## 0 → 1 depois da bandeirada: a câmera dá a volta e mostra a nave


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
		_lat = lateral
		_lat_v = 0.0
		_has_pos = true
	_rot = _rot.slerp(q, 1.0 - exp(-dt * 6.0))
	var sb := Basis(_rot)
	# deslocamento lateral do carro em relação ao centro da pista (atrasado → câmera "acompanha")
	# (mola crítica: a câmera ganha e perde velocidade de lado sem solavanco)
	var w := 6.5
	var x := w * dt
	var ex := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var d := _lat - lateral
	var tmp := (_lat_v + w * d) * dt
	_lat_v = (_lat_v - w * tmp) * ex
	_lat = lateral + (d + tmp) * ex
	var lat_off := clampf((lateral - _lat) * 0.6, -2.2, 2.2)
	_lead = lerpf(_lead, steer, 1.0 - exp(-dt * 4.0))
	_roll = lerpf(_roll, steer * 0.05, 1.0 - exp(-dt * 5.0))
	var off := Vector3.ZERO
	if _shake > 0.001:
		off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * _shake * 0.18
		_shake = maxf(0.0, _shake - dt * 2.5)
	var pos := o + sb * Vector3(-lat_off, height, dist)
	var look := o + sb * Vector3(-lat_off * 0.3 + _lead * 1.6, 0.6, -look_ahead)
	var orbit := maxf(intro * intro * (3.0 - 2.0 * intro), outro * outro * (3.0 - 2.0 * outro))
	if orbit > 0.0005:
		# volta em torno da nave: 150° na abertura, 130° na chegada; mais perto e mais baixo
		var ang := orbit * (2.62 if intro > 0.0 else -2.25)
		var rr := lerpf(dist, 6.4, orbit)
		pos = o + sb * Vector3(sin(ang) * rr - lat_off * (1.0 - orbit), lerpf(height, 2.0, orbit), cos(ang) * rr)
		look = look.lerp(o + sb * Vector3(0, 0.7, 0), smoothstep(0.0, 0.45, orbit))
	# acompanha parte da inclinação da pista: a curva "deita" sem marear
	var up := Vector3.UP.lerp(sb.y, 0.55).normalized()
	global_position = pos + off
	look_at(look + off * 0.5, up)
	if shake_enabled:
		rotate_object_local(Vector3.BACK, -_roll)
	_kick = maxf(0.0, _kick - dt * 2.0)
	var target_fov := base_fov + speed_ratio * 7.0 + boost * 7.0 + _kick * 4.0
	fov = lerpf(fov, target_fov, 1.0 - exp(-dt * 4.0))
